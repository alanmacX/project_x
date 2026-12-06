import { artworkKey, validateLibraryValues, validateCanvas } from './LibraryValidation';
import { queueLibraryBackup } from './LibraryBackup';
import { relationalStore } from '@kit.ArkData';
import nativePreferences from '@ohos.data.preferences';
import { fileIo } from '@kit.CoreFileKit';

export class LibraryFault {
  kind: string = 'io_error';
  message: string = '';
  occurredAt: number = 0;
}

export class ConflictDraftRecord {
  id: number = 0;
  scope: string = '';
  payload: string = '';
  createdAt: number = 0;
}

const faultStates: Map<string, LibraryFault> = new Map<string, LibraryFault>();
const recoveryLocks: Set<string> = new Set<string>();

function classifyFault(msg: string): string {
  if (msg.includes('历史备份但当前数据库为空')) return 'unexpected_empty_with_backups';
  if (msg.includes('目录缺失')) return 'missing_directory';
  if (msg.includes('存储损坏')) return 'corrupt_storage';
  if (msg.includes('记录缺失') || msg.includes('记录损坏')) return 'corrupt_records';
  if (msg.includes('恢复保护')) return 'recovery_locked';
  return 'io_error';
}

function recordFault(key: string, message: string): void {
  const fault = new LibraryFault();
  fault.kind = classifyFault(message);
  fault.message = message;
  fault.occurredAt = Date.now();
  faultStates.set(key, fault);
  if (fault.kind !== 'io_error') recoveryLocks.add(key);
}

export function inspectLibraryFault(context: Context): LibraryFault | null {
  return faultStates.get(context.databaseDir) ?? null;
}

export function setLibraryRecoveryLock(context: Context, locked: boolean): void {
  if (locked) recoveryLocks.add(context.databaseDir);
  else recoveryLocks.delete(context.databaseDir);
}

function hasFirstRow(rs: relationalStore.ResultSet): boolean {
  return rs.rowCount !== 0 && rs.goToFirstRow();
}

async function readGeneration(store: relationalStore.RdbStore | relationalStore.Transaction): Promise<number> {
  const res = await store.querySql("SELECT value FROM library_values WHERE key='__library_generation'");
  try {
    if (!hasFirstRow(res)) return 1;
    const n = JSON.parse(res.getString(0)) as number;
    return Number.isSafeInteger(n) && n >= 1 ? n : 1;
  } finally {
    res.close();
  }
}

interface TelemetryCapRecord {
  k?: string;
  agendaSource?: string;
  percent?: number;
  charging?: boolean;
  chargeState?: string;
  updatedAt?: number;
  attemptedAt?: number;
  refreshState?: string;
  temp?: string;
  desc?: string;
  weatherSnapshot?: Object | null;
  events?: Object[];
}

interface TelemetryTemplateRecord {
  sources?: TelemetryCapRecord[];
}

interface TelemetryCardRecord {
  capability?: TelemetryCapRecord | null;
  template?: TelemetryTemplateRecord;
}

interface TelemetryStateRecord {
  cards?: TelemetryCardRecord[];
}

function scrubVolatileCap(cap: TelemetryCapRecord | null | undefined): void {
  if (!cap) return;
  if (cap.k === 'battery') {
    cap.percent = undefined;
    cap.charging = undefined;
    cap.chargeState = undefined;
    cap.updatedAt = undefined;
    cap.attemptedAt = undefined;
    cap.refreshState = undefined;
    cap.desc = undefined;
  } else if (cap.k === 'agenda' && cap.agendaSource === 'system') {
    cap.events = undefined;
    cap.updatedAt = undefined;
    cap.attemptedAt = undefined;
    cap.refreshState = undefined;
    cap.desc = undefined;
  } else if (cap.k === 'weatherLocal') {
    cap.weatherSnapshot = undefined;
    cap.temp = undefined;
    cap.desc = undefined;
    cap.updatedAt = undefined;
    cap.attemptedAt = undefined;
    cap.refreshState = undefined;
  }
}

function creativeStateSignature(encodedRow: string | null): string | null {
  if (encodedRow === null) return null;
  try {
    const stateJson = JSON.parse(encodedRow) as string;
    if (typeof stateJson !== 'string') return encodedRow;
    const state = JSON.parse(stateJson) as TelemetryStateRecord;
    if (!state || !Array.isArray(state.cards)) return encodedRow;
    for (const card of state.cards) {
      if (!card) continue;
      scrubVolatileCap(card.capability);
      if (card.template && Array.isArray(card.template.sources)) {
        for (const src of card.template.sources) scrubVolatileCap(src);
      }
    }
    return JSON.stringify(state);
  } catch (_) {
    return encodedRow;
  }
}

function sameCreativeRecord(key: string, currentRaw: string | null, observedRaw: string | null): boolean {
  if (currentRaw === observedRaw) return true;
  if (key === 'fridge_state_json' || (key.startsWith('fridge_canvas_') && key !== 'fridge_canvas_specs_json')) {
    return creativeStateSignature(currentRaw) === creativeStateSignature(observedRaw);
  }
  return false;
}
export interface LibraryPreferences {
  get(key: string, fallback: nativePreferences.ValueType): Promise<nativePreferences.ValueType>;
  put(key: string, value: nativePreferences.ValueType): Promise<void>;
  delete(key: string): Promise<void>;
  flush(): Promise<void>;
}

class LibrarySession implements LibraryPreferences {
  private db: relationalStore.RdbStore;
  private dbKey: string;
  private sessionGeneration: number;
  private writes: Map<string, string | null> = new Map<string, string | null>();
  private observed: Map<string, string | null> = new Map<string, string | null>();
  private backupDir: string;
  private flushing: Promise<void> = Promise.resolve();
  constructor(db: relationalStore.RdbStore, dbKey: string, backupDir: string, generation: number) {
    this.db = db;
    this.dbKey = dbKey;
    this.backupDir = backupDir;
    this.sessionGeneration = generation;
  }
  async get(key: string, fallback: nativePreferences.ValueType): Promise<nativePreferences.ValueType> {
    if (this.writes.has(key)) { const value = this.writes.get(key); return value === null || value === undefined ? fallback : JSON.parse(value) as nativePreferences.ValueType; }
    const result = await this.db.querySql('SELECT value FROM library_values WHERE key=?', [key]);
    try { const raw = hasFirstRow(result) ? result.getString(0) : null; if (!this.observed.has(key)) this.observed.set(key, raw); return raw === null ? fallback : JSON.parse(raw) as nativePreferences.ValueType; } finally { result.close(); }
  }
  async put(key: string, value: nativePreferences.ValueType): Promise<void> { if (artworkKey(key) && !this.observed.has(key)) await this.get(key, ''); this.writes.set(key, JSON.stringify(value)); }
  async delete(key: string): Promise<void> { if (artworkKey(key) && !this.observed.has(key)) await this.get(key, ''); this.writes.set(key, null); }
  flush(): Promise<void> {
    const pending = this.flushing.catch(() => {}).then(() => this.commit()); this.flushing = pending; return pending;
  }
  private async commit(): Promise<void> {
    if (recoveryLocks.has(this.dbKey)) {
      throw new Error('作品库处于恢复保护状态，已暂停写入');
    }
    const batch = this.writes; this.writes = new Map<string, string | null>();
    if (batch.size === 0) return;
    let changedArtwork = false;
    try {
      const transaction = await this.db.createTransaction();
      try {
        const lockRow = await transaction.querySql("SELECT value FROM library_values WHERE key='__recovery_lock'");
        let locked = false;
        try { locked = hasFirstRow(lockRow); } finally { lockRow.close(); }
        if (locked) throw new Error('作品库处于恢复保护状态，已暂停写入');
        const liveGeneration = await readGeneration(transaction);
        if (liveGeneration !== this.sessionGeneration) {
          throw new Error('作品库已完成恢复更新，旧会话写入已拦截');
        }
        const unchangedArtwork = new Set<string>();
        for (const key of batch.keys()) if (artworkKey(key)) {
          const current = await transaction.querySql('SELECT value FROM library_values WHERE key=?', [key]); let raw: string | null = null;
          try { if (hasFirstRow(current)) raw = current.getString(0); } finally { current.close(); }
          if (!sameCreativeRecord(key, raw, this.observed.get(key) ?? null)) throw new Error('画布已由其他操作更新，请重新打开画布');
          if (raw === (batch.get(key) ?? null)) unchangedArtwork.add(key);
          else changedArtwork = true;
        }
        for (const key of batch.keys()) {
          if (unchangedArtwork.has(key)) continue;
          const value = batch.get(key);
          if (key === 'fridge_canvases_json' || key.startsWith('fridge_canvas_')) await transaction.execute('INSERT OR REPLACE INTO library_recovery(key,value) SELECT key,value FROM library_values WHERE key=?', [key]);
          if (value === null) await transaction.execute('DELETE FROM library_values WHERE key=?', [key]);
          else await transaction.execute('INSERT OR REPLACE INTO library_values(key,value) VALUES(?,?)', [key, value]);
        }
        if (changedArtwork) {
          for (const key of batch.keys()) if (!unchangedArtwork.has(key) && (key === 'fridge_state_json' || key.startsWith('fridge_canvas_') && key !== 'fridge_canvas_specs_json')) {
            const raw = batch.get(key); if (raw !== null && raw !== undefined) validateCanvas(JSON.parse(raw) as string, key === 'fridge_state_json' ? '' : key.slice('fridge_canvas_'.length));
          }
          // Directory changes/deletions must retain every referenced document in the same commit.
          if ((batch.has('fridge_canvases_json') && !unchangedArtwork.has('fridge_canvases_json')) || Array.from(batch.keys()).some((key: string): boolean => artworkKey(key) && !unchangedArtwork.has(key) && batch.get(key) === null)) {
            const records = await transaction.querySql('SELECT key,value FROM library_values'); const values: Record<string, string> = {};
            try { while (records.goToNextRow()) { const key = records.getString(0); if (artworkKey(key)) values[key] = JSON.parse(records.getString(1)) as string; } } finally { records.close(); }
            validateLibraryValues(values);
          }
          const counter = await transaction.querySql("SELECT value FROM library_values WHERE key='__commit_sequence'"); let sequence = 0;
          try { if (hasFirstRow(counter)) sequence = JSON.parse(counter.getString(0)) as number; } finally { counter.close(); }
          await transaction.execute("INSERT OR REPLACE INTO library_values(key,value) VALUES('__commit_sequence',?)", [JSON.stringify(sequence + 1)]);
        }
        await transaction.commit();
        for (const key of batch.keys()) this.observed.set(key, batch.get(key) ?? null);
      } catch (e) { await transaction.rollback(); throw e as Error; }
    } catch (e) {
      for (const key of batch.keys()) if (!this.writes.has(key)) this.writes.set(key, batch.get(key) ?? null);
      if ((e as Error).message.includes('其他操作更新')) {
        try { await preserveDraft(this.db, batch); } catch (_) { throw new Error((e as Error).message + '；恢复草稿写入失败，请立即导出当前画布'); }
        throw new Error((e as Error).message + '；当前改动已另存冲突草稿');
      }
      throw e as Error;
    }
    if (changedArtwork) queueLibraryBackup(this.db, this.backupDir);
  }
}

/** Conflict is not permission to discard the user's pending edit. Keep detached drafts. */
async function preserveDraft(db: relationalStore.RdbStore, batch: Map<string, string | null>): Promise<void> {
  const keys = Array.from(batch.keys()).filter((key: string): boolean => artworkKey(key)).sort(), scope = keys.join('|'), values: Record<string, string | null> = {};
  keys.forEach((key: string): void => { values[key] = batch.get(key) ?? null; }); const payload = JSON.stringify(values);
  const transaction = await db.createTransaction();
  try {
    const rows = await transaction.querySql('SELECT payload FROM library_drafts WHERE scope=? ORDER BY id DESC LIMIT 1', [scope]); let previous = '';
    try { if (hasFirstRow(rows)) previous = rows.getString(0); } finally { rows.close(); }
    if (previous !== payload) {
      await transaction.execute('INSERT INTO library_drafts(scope,payload,created_at) VALUES(?,?,?)', [scope, payload, Date.now()]);
      await transaction.execute('DELETE FROM library_drafts WHERE scope=? AND id NOT IN (SELECT id FROM library_drafts WHERE scope=? ORDER BY id DESC LIMIT 5)', [scope, scope]);
    }
    await transaction.commit();
  } catch (e) { await transaction.rollback(); throw e as Error; }
}

const connections: Map<string, Promise<relationalStore.RdbStore>> = new Map<string, Promise<relationalStore.RdbStore>>();

function hasExistingSnapshotsOnDisk(filesDir: string | undefined): boolean {
  if (!filesDir) return false;
  try {
    const recoveryDir = filesDir + '/library-recovery';
    if (!fileIo.accessSync(recoveryDir)) return false;
    const names = fileIo.listFileSync(recoveryDir);
    return names.some((name: string): boolean => /^library_[0-9]+\.json$/.test(name));
  } catch (_) {
    return false;
  }
}

async function libraryDatabase(context: Context): Promise<relationalStore.RdbStore> {
  const key = context.databaseDir; let pending = connections.get(key);
  if (!pending) {
    pending = (async () => {
      try {
        const db = await relationalStore.getRdbStore(context, { name: 'canvas_library_v1.db', securityLevel: relationalStore.SecurityLevel.S1 });
        await db.executeSql('CREATE TABLE IF NOT EXISTS library_values(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
        await db.executeSql('CREATE TABLE IF NOT EXISTS library_recovery(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
        await db.executeSql('CREATE TABLE IF NOT EXISTS library_drafts(id INTEGER PRIMARY KEY AUTOINCREMENT,scope TEXT NOT NULL,payload TEXT NOT NULL,created_at INTEGER NOT NULL)');
        const lockCheck = await db.querySql("SELECT value FROM library_values WHERE key='__recovery_lock'");
        let dbLocked = false;
        try { dbLocked = hasFirstRow(lockCheck); } finally { lockCheck.close(); }
        if (dbLocked) throw new Error('上次恢复尚未完成，已进入恢复保护并暂停写入');
        const result = await db.querySql("SELECT value FROM library_values WHERE key='__migrated_v1'"); let migrated = false; try { migrated = hasFirstRow(result); } finally { result.close(); }
        if (!migrated) {
          // Missing/corrupt legacy XML is not an empty new library. Never initialize over it.
          const broken = context.preferencesDir + '/fridge_store.broken';
          if (fileIo.accessSync(broken)) throw new Error('检测到本地存储损坏，已停止写入并保留原文件');
          const legacy = await nativePreferences.getPreferences(context, 'fridge_store');
          const values = await legacy.getAll() as Record<string, nativePreferences.ValueType>;
          const artwork: Record<string, string> = {};
          for (const k of Object.keys(values)) {
            if (!artworkKey(k)) continue;
            const rawVal = values[k];
            if (typeof rawVal === 'string' && rawVal.length > 0) artwork[k] = rawVal;
          }
          // Safe legacy 1.0/1.1 migration rescue: if active canvas lives only in fridge_state_json
          // or a legacy canvas document omits canvasId, repair in-memory before strict validation.
          if (artwork['fridge_canvases_json']) {
            try {
              const cat = JSON.parse(artwork['fridge_canvases_json']) as Record<string, Object>;
              const activeId = typeof cat['activeId'] === 'string' ? cat['activeId'] as string : '';
              if (activeId && !artwork['fridge_canvas_' + activeId] && artwork['fridge_state_json']) {
                artwork['fridge_canvas_' + activeId] = artwork['fridge_state_json'];
              }
            } catch (_) { /* Let validateLibraryValues handle truly corrupt catalog JSON. */ }
          }
          for (const k of Object.keys(artwork)) {
            if (!k.startsWith('fridge_canvas_') || k === 'fridge_canvas_specs_json') continue;
            const expectedId = k.slice('fridge_canvas_'.length);
            try {
              const parsed = JSON.parse(artwork[k]) as Record<string, Object>;
              if (parsed && Array.isArray(parsed['cards']) && !parsed['canvasId']) {
                parsed['canvasId'] = expectedId;
                artwork[k] = JSON.stringify(parsed);
              }
            } catch (_) { /* Let validateLibraryValues surface corrupt JSON safely. */ }
          }
          if (Object.keys(artwork).length === 0 && hasExistingSnapshotsOnDisk(context.filesDir)) {
            throw new Error('检测到历史备份但当前数据库为空，已停止初始化空库');
          }
          validateLibraryValues(artwork);
          const transaction = await db.createTransaction();
          try {
            // Recheck under the write transaction: a second process must not reimport stale XML.
            const check = await transaction.querySql("SELECT value FROM library_values WHERE key='__migrated_v1'"); let done = false; try { done = hasFirstRow(check); } finally { check.close(); }
            if (!done) {
              for (const k of Object.keys(values)) {
                const migratedVal: nativePreferences.ValueType = artworkKey(k) && artwork[k] !== undefined ? artwork[k] : values[k];
                await transaction.execute('INSERT OR IGNORE INTO library_values(key,value) VALUES(?,?)', [k, JSON.stringify(migratedVal)]);
              }
              for (const k of Object.keys(artwork)) {
                if (values[k] === undefined) {
                  await transaction.execute('INSERT OR IGNORE INTO library_values(key,value) VALUES(?,?)', [k, JSON.stringify(artwork[k])]);
                }
              }
              await transaction.execute("INSERT INTO library_values(key,value) VALUES('__migrated_v1','true')");
            }
            await transaction.commit();
          } catch (e) { await transaction.rollback(); throw e as Error; }
        }
        const records = await db.querySql('SELECT key,value FROM library_values'); const persisted: Record<string, string> = {}; let commits = 0;
        try {
          while (records.goToNextRow()) {
            const k = records.getString(0), raw = records.getString(1);
            if (k === '__commit_sequence') commits = JSON.parse(raw) as number;
            else if (artworkKey(k)) persisted[k] = JSON.parse(raw) as string;
          }
        } finally { records.close(); }
        if (commits > 0 && !persisted['fridge_canvases_json'] && !persisted['fridge_state_json']) throw new Error('已有画布目录缺失，已停止初始化');
        if (commits === 0 && Object.keys(persisted).length === 0 && hasExistingSnapshotsOnDisk(context.filesDir)) {
          throw new Error('检测到历史备份但当前数据库为空，已停止初始化空库');
        }
        validateLibraryValues(persisted);
        faultStates.delete(key);
        recoveryLocks.delete(key);
        return db;
      } catch (e) {
        recordFault(key, (e as Error).message);
        throw e as Error;
      }
    })();
    connections.set(key, pending);
    pending.catch(() => connections.delete(key));
  }
  return pending;
}

export async function getLibraryPreferences(context: Context): Promise<LibraryPreferences> {
  const db = await libraryDatabase(context);
  const generation = await readGeneration(db);
  return new LibrarySession(db, context.databaseDir, context.filesDir + '/library-recovery', generation);
}

export async function listConflictDrafts(context: Context): Promise<ConflictDraftRecord[]> {
  const db = await relationalStore.getRdbStore(context, { name: 'canvas_library_v1.db', securityLevel: relationalStore.SecurityLevel.S1 });
  await db.executeSql('CREATE TABLE IF NOT EXISTS library_drafts(id INTEGER PRIMARY KEY AUTOINCREMENT,scope TEXT NOT NULL,payload TEXT NOT NULL,created_at INTEGER NOT NULL)');
  const rows = await db.querySql('SELECT CAST(id AS TEXT),scope,payload,CAST(created_at AS TEXT) FROM library_drafts ORDER BY id DESC LIMIT 30');
  const out: ConflictDraftRecord[] = [];
  try {
    while (rows.goToNextRow()) {
      const rec = new ConflictDraftRecord();
      rec.id = Number(rows.getString(0));
      rec.scope = rows.getString(1);
      rec.payload = rows.getString(2);
      rec.createdAt = Number(rows.getString(3));
      if (Number.isFinite(rec.id) && rec.payload) out.push(rec);
    }
  } finally {
    rows.close();
  }
  return out;
}

export async function deleteConflictDraft(context: Context, draftId: number): Promise<void> {
  const db = await relationalStore.getRdbStore(context, { name: 'canvas_library_v1.db', securityLevel: relationalStore.SecurityLevel.S1 });
  const tx = await db.createTransaction();
  try {
    await tx.execute('DELETE FROM library_drafts WHERE id=?', [draftId]);
    await tx.commit();
  } catch (e) {
    await tx.rollback();
    throw e as Error;
  }
}

/** Atomically restore validated snapshot values into SQLite, preserving forensic rows and bumping generation. */
export async function recoverLibraryFromValues(context: Context, values: Record<string, string>): Promise<number> {
  validateLibraryValues(values);
  const key = context.databaseDir;
  recoveryLocks.add(key);
  connections.delete(key);
  const db = await relationalStore.getRdbStore(context, { name: 'canvas_library_v1.db', securityLevel: relationalStore.SecurityLevel.S1 });
  await db.executeSql('CREATE TABLE IF NOT EXISTS library_values(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
  await db.executeSql('CREATE TABLE IF NOT EXISTS library_recovery(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
  await db.executeSql('CREATE TABLE IF NOT EXISTS library_drafts(id INTEGER PRIMARY KEY AUTOINCREMENT,scope TEXT NOT NULL,payload TEXT NOT NULL,created_at INTEGER NOT NULL)');
  const tx = await db.createTransaction();
  let nextGen = 2;
  try {
    await tx.execute("INSERT OR REPLACE INTO library_values(key,value) VALUES('__recovery_lock','\"locked\"')");
    await tx.execute('INSERT OR REPLACE INTO library_recovery(key,value) SELECT key,value FROM library_values');
    const prevGen = await readGeneration(tx);
    nextGen = prevGen + 1;
    let prevSeq = 0;
    const seqRow = await tx.querySql("SELECT value FROM library_values WHERE key='__commit_sequence'");
    try { if (hasFirstRow(seqRow)) prevSeq = JSON.parse(seqRow.getString(0)) as number; } finally { seqRow.close(); }
    const existing = await tx.querySql('SELECT key FROM library_values');
    const toRemove: string[] = [];
    try {
      while (existing.goToNextRow()) {
        const k = existing.getString(0);
        if (artworkKey(k)) toRemove.push(k);
      }
    } finally { existing.close(); }
    for (const k of toRemove) await tx.execute('DELETE FROM library_values WHERE key=?', [k]);
    for (const k of Object.keys(values)) {
      if (artworkKey(k) && typeof values[k] === 'string' && values[k].length > 0) {
        await tx.execute('INSERT OR REPLACE INTO library_values(key,value) VALUES(?,?)', [k, JSON.stringify(values[k])]);
      }
    }
    await tx.execute("INSERT OR REPLACE INTO library_values(key,value) VALUES('__migrated_v1','true')");
    await tx.execute("INSERT OR REPLACE INTO library_values(key,value) VALUES('__library_generation',?)", [JSON.stringify(nextGen)]);
    await tx.execute("INSERT OR REPLACE INTO library_values(key,value) VALUES('__commit_sequence',?)", [JSON.stringify(Math.max(1, prevSeq + 1))]);
    await tx.execute("DELETE FROM library_values WHERE key='__recovery_lock'");
    const verifyRows = await tx.querySql('SELECT key,value FROM library_values');
    const verified: Record<string, string> = {};
    try {
      while (verifyRows.goToNextRow()) {
        const k = verifyRows.getString(0);
        if (artworkKey(k)) verified[k] = JSON.parse(verifyRows.getString(1)) as string;
      }
    } finally { verifyRows.close(); }
    validateLibraryValues(verified);
    await tx.commit();
  } catch (e) {
    await tx.rollback();
    throw e as Error;
  }
  faultStates.delete(key);
  recoveryLocks.delete(key);
  connections.delete(key);
  if (context.filesDir) queueLibraryBackup(db, context.filesDir + '/library-recovery');
  return nextGen;
}
