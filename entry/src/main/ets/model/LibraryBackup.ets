import { relationalStore } from '@kit.ArkData';
import { artworkKey, validateLibraryValues } from './LibraryValidation';
import { fileIo } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';

export interface LibraryBackup { version: number; sequence: number; values: Record<string, string>; }
export class LibraryBackupRecord {
  fileName: string = '';
  sequence: number = 0;
  savedAt: number = 0;
  values: Record<string, string> = {};
}
interface BackupEnvelope { payload: string; sha256: string; savedAt?: number; }
interface CheckpointEnvelope {
  version: number;
  createdAt: number;
  bucket: string;
  sequence: number;
  payload: string;
  sha256: string;
}

function digest(textValue: string): string {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: new util.TextEncoder().encodeInto(textValue) });
  return Array.from(md.digestSync().data).map((n: number): string => n.toString(16).padStart(2, '0')).join('');
}

/** Independent of SQLite/WAL. Atomic generations; never overwrite the last good snapshot in place. */
export async function writeLibraryBackup(dir: string, backup: LibraryBackup): Promise<void> {
  validateLibraryValues(backup.values);
  try { await fileIo.mkdir(dir); } catch (_) {}
  const payload = JSON.stringify(backup), name = 'library_' + backup.sequence + '.json', path = dir + '/' + name;
  const now = Date.now();
  const temp = path + '.' + now + '_' + Math.floor(Math.random() * 1000000) + '.tmp';
  try {
    const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try {
      const envelope: BackupEnvelope = { payload: payload, sha256: digest(payload), savedAt: now };
      await fileIo.write(file.fd, JSON.stringify(envelope));
      await fileIo.fsync(file.fd);
    } finally { await fileIo.close(file); }
    await fileIo.rename(temp, path);
  } catch (e) { try { await fileIo.unlink(temp); } catch (_) {} throw e as Error; }
  const names = await fileIo.listFile(dir), generations = names.filter((n: string): boolean => /^library_[0-9]+\.json$/.test(n)).sort((a: string, b: string): number => Number(b.slice(8, -5)) - Number(a.slice(8, -5)));
  // Keep three committed generations. A late older process must never prune a newer snapshot.
  for (const old of generations.slice(3)) { try { await fileIo.unlink(dir + '/' + old); } catch (_) {} }
}

export async function listLibraryBackups(dir: string): Promise<LibraryBackupRecord[]> {
  let names: string[];
  try { names = await fileIo.listFile(dir); } catch (_) { return []; }
  const generations = names.filter((n: string): boolean => /^library_[0-9]+\.json$/.test(n)).sort((a: string, b: string): number => Number(b.slice(8, -5)) - Number(a.slice(8, -5)));
  const out: LibraryBackupRecord[] = [];
  for (const name of generations) {
    try {
      const envelope = JSON.parse(await fileIo.readText(dir + '/' + name)) as BackupEnvelope;
      if (typeof envelope.payload !== 'string' || digest(envelope.payload) !== envelope.sha256) continue;
      const backup = JSON.parse(envelope.payload) as LibraryBackup;
      if (backup.version !== 1 || !Number.isSafeInteger(backup.sequence) || backup.sequence < 1 || backup.sequence !== Number(name.slice(8, -5))) continue;
      validateLibraryValues(backup.values);
      const rec = new LibraryBackupRecord();
      rec.fileName = name;
      rec.sequence = backup.sequence;
      rec.savedAt = typeof envelope.savedAt === 'number' && Number.isFinite(envelope.savedAt) ? envelope.savedAt : 0;
      rec.values = backup.values;
      out.push(rec);
    } catch (_) {}
  }
  return out;
}

export async function readLibraryBackup(dir: string): Promise<LibraryBackup | null> {
  let names: string[];
  try { names = await fileIo.listFile(dir); } catch (_) { return null; }
  const generations = names.filter((n: string): boolean => /^library_[0-9]+\.json$/.test(n)).sort((a: string, b: string): number => Number(b.slice(8, -5)) - Number(a.slice(8, -5)));
  for (const name of generations) {
    try {
      const envelope = JSON.parse(await fileIo.readText(dir + '/' + name)) as BackupEnvelope;
      if (typeof envelope.payload !== 'string' || digest(envelope.payload) !== envelope.sha256) continue;
      const backup = JSON.parse(envelope.payload) as LibraryBackup;
      if (backup.version !== 1 || !Number.isSafeInteger(backup.sequence) || backup.sequence < 1 || backup.sequence !== Number(name.slice(8, -5))) continue;
      validateLibraryValues(backup.values);
      return backup;
    } catch (_) {}
  }
  throw new Error('恢复备份无法校验，已停止写入');
}

function stratumBucket(createdAt: number, now: number): string {
  const ageMs = Math.max(0, now - createdAt);
  if (ageMs < 3600000) return '15m_' + Math.floor(createdAt / 900000);
  if (ageMs < 86400000) return '2h_' + Math.floor(createdAt / 7200000);
  return '1d_' + Math.floor(createdAt / 86400000);
}

async function writeQueuedCheckpoint(checkpointDir: string, backup: LibraryBackup): Promise<void> {
  try { await fileIo.mkdir(checkpointDir); } catch (_) {}
  const now = Date.now(), payload = JSON.stringify(backup.values);
  const env: CheckpointEnvelope = {
    version: 1,
    createdAt: now,
    bucket: '15m_' + Math.floor(now / 900000),
    sequence: backup.sequence,
    payload: payload,
    sha256: digest(payload)
  };
  const fileName = 'checkpoint_' + now + '_' + backup.sequence + '.json';
  const path = checkpointDir + '/' + fileName, temp = path + '.' + Math.floor(Math.random() * 1000000) + '.tmp';
  try {
    const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try { await fileIo.write(file.fd, JSON.stringify(env)); await fileIo.fsync(file.fd); } finally { await fileIo.close(file); }
    await fileIo.rename(temp, path);
  } catch (_) { try { await fileIo.unlink(temp); } catch (_) {} return; }
  // Bound checkpoints by time stratum, count (16) and byte budget (16 MB).
  let names: string[];
  try { names = await fileIo.listFile(checkpointDir); } catch (_) { return; }
  interface ParsedItem { name: string; createdAt: number; sequence: number; bytes: number; }
  const items: ParsedItem[] = [];
  for (const name of names) {
    if (!/^checkpoint_[0-9]+_[0-9]+\.json$/.test(name)) continue;
    try {
      const raw = await fileIo.readText(checkpointDir + '/' + name);
      const parsed = JSON.parse(raw) as CheckpointEnvelope;
      if (parsed.version !== 1 || digest(parsed.payload) !== parsed.sha256) continue;
      items.push({ name: name, createdAt: parsed.createdAt, sequence: parsed.sequence, bytes: new util.TextEncoder().encodeInto(raw).byteLength });
    } catch (_) {}
  }
  items.sort((a: ParsedItem, b: ParsedItem): number => b.createdAt - a.createdAt || b.sequence - a.sequence);
  const seen = new Set<string>(), kept = new Set<string>();
  let totalBytes = 0;
  for (const item of items) {
    const bucket = stratumBucket(item.createdAt, now);
    if (!seen.has(bucket) && (kept.size === 0 || (kept.size < 16 && totalBytes + item.bytes <= 16 * 1024 * 1024))) {
      seen.add(bucket); kept.add(item.name); totalBytes += item.bytes;
    }
  }
  for (const item of items) {
    if (!kept.has(item.name)) { try { await fileIo.unlink(checkpointDir + '/' + item.name); } catch (_) {} }
  }
}

interface PendingBackup { db: relationalStore.RdbStore; timer: number; started: number; running: boolean; again: boolean; }
const pending: Map<string, PendingBackup> = new Map<string, PendingBackup>();
/** Coalesce a gesture's commits; capture a consistent snapshot without delaying the save acknowledgement. */
export function queueLibraryBackup(db: relationalStore.RdbStore, dir: string): void {
  let work = pending.get(dir);
  if (!work) { work = { db: db, timer: -1, started: Date.now(), running: false, again: false }; pending.set(dir, work); }
  if (work.running) { work.again = true; return; }
  if (work.timer >= 0) clearTimeout(work.timer);
  work.timer = setTimeout(() => {
    work!.timer = -1; work!.running = true;
    captureLibraryBackup(work!.db, dir).catch((e: Error) => console.error('Library backup unavailable: ' + e.message)).finally(() => {
      const again = work!.again; pending.delete(dir); if (again) queueLibraryBackup(db, dir);
    });
  }, Math.max(0, Math.min(1000, 5000 - (Date.now() - work.started))));
}

async function captureLibraryBackup(db: relationalStore.RdbStore, dir: string): Promise<void> {
  const transaction = await db.createTransaction(); let backup: LibraryBackup;
  try {
    const records = await transaction.querySql('SELECT key,value FROM library_values'); const values: Record<string, string> = {}; let sequence = 0;
    try {
      while (records.goToNextRow()) {
        const key = records.getString(0), raw = records.getString(1);
        if (key === '__commit_sequence') sequence = JSON.parse(raw) as number;
        else if (artworkKey(key)) values[key] = JSON.parse(raw) as string;
      }
    } finally { records.close(); }
    // The legacy single-document alias duplicates an existing catalog document.
    if (values['fridge_canvases_json']) values['fridge_state_json'] = '';
    validateLibraryValues(values); backup = { version: 1, sequence: Math.max(1, sequence), values: values };
    await transaction.commit();
  } catch (e) { await transaction.rollback(); throw e as Error; }
  await writeLibraryBackup(dir, backup!);
  await writeQueuedCheckpoint(dir + '-checkpoints', backup!);
}
