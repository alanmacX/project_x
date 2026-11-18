import { fileIo } from '@kit.CoreFileKit';
import { cryptoFramework } from '@kit.CryptoArchitectureKit';
import { util } from '@kit.ArkTS';
import { validateLibraryValues, validateCanvas } from './LibraryValidation';
import { readCatalog, canvasKey } from './CanvasLibrary';
import { FridgeState, FridgeCard, CanvasElement, AlbumCover, normalizeState } from './CardSchema';

export const MAX_CHECKPOINTS: number = 16;
export const MAX_CHECKPOINT_BYTES: number = 16 * 1024 * 1024;
export const MAX_TRASH_ITEMS: number = 20;
export const MAX_TRASH_BYTES: number = 12 * 1024 * 1024;

export interface CheckpointSnapshotInput {
  version: number;
  sequence: number;
  values: Record<string, string>;
}

export class CheckpointRecord {
  fileName: string = '';
  createdAt: number = 0;
  bucket: string = '';
  sequence: number = 0;
  byteLength: number = 0;
  values: Record<string, string> = {};
}

interface StoredCheckpointEnvelope {
  version: number;
  createdAt: number;
  bucket: string;
  sequence: number;
  payload: string;
  sha256: string;
}

export class DeletedWorkRecord {
  version: number = 1;
  trashId: string = '';
  fileName: string = '';
  canvasId: string = '';
  name: string = '';
  kind: string = 'canvas';
  dimension: string = '4*4';
  deletedAt: number = 0;
  byteLength: number = 0;
  stateJson: string = '';
}

interface StoredTrashEnvelope {
  version: number;
  trashId: string;
  canvasId: string;
  name: string;
  kind: string;
  dimension: string;
  deletedAt: number;
  stateJson: string;
  sha256: string;
}

export class AssetReferenceScan {
  complete: boolean = false;
  paths: Set<string> = new Set<string>();
  errorMessage: string = '';
}

export function sha256Text(textValue: string): string {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: new util.TextEncoder().encodeInto(textValue) });
  return Array.from(md.digestSync().data).map((n: number): string => n.toString(16).padStart(2, '0')).join('');
}

export function sha256Bytes(bytes: Uint8Array): string {
  const md = cryptoFramework.createMd('SHA256');
  md.updateSync({ data: bytes });
  return Array.from(md.digestSync().data).map((n: number): string => n.toString(16).padStart(2, '0')).join('');
}

async function writeAtomicText(dir: string, fileName: string, content: string): Promise<void> {
  try { await fileIo.mkdir(dir); } catch (_) {}
  const target = dir + '/' + fileName;
  const temp = target + '.' + Date.now() + '_' + Math.floor(Math.random() * 1000000) + '.tmp';
  try {
    const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY | fileIo.OpenMode.TRUNC);
    try {
      await fileIo.write(file.fd, content);
      await fileIo.fsync(file.fd);
    } finally {
      await fileIo.close(file);
    }
    await fileIo.rename(temp, target);
  } catch (e) {
    try { await fileIo.unlink(temp); } catch (_) {}
    throw e as Error;
  }
}

/** Map checkpoint age to a retention stratum so rapid edits cannot evict older recovery points. */
export function checkpointBucket(createdAt: number, now: number): string {
  const ageMs = Math.max(0, now - createdAt);
  if (ageMs < 3600000) return '15m_' + Math.floor(createdAt / 900000);
  if (ageMs < 86400000) return '2h_' + Math.floor(createdAt / 7200000);
  return '1d_' + Math.floor(createdAt / 86400000);
}

export async function writeTimeCheckpoint(dir: string, snapshot: CheckpointSnapshotInput, now: number = Date.now()): Promise<void> {
  validateLibraryValues(snapshot.values);
  const payload = JSON.stringify(snapshot.values);
  const bucket = '15m_' + Math.floor(now / 900000);
  const envelope: StoredCheckpointEnvelope = {
    version: 1,
    createdAt: now,
    bucket: bucket,
    sequence: snapshot.sequence,
    payload: payload,
    sha256: sha256Text(payload)
  };
  const encoded = JSON.stringify(envelope);
  const fileName = 'checkpoint_' + now + '_' + snapshot.sequence + '.json';
  await writeAtomicText(dir, fileName, encoded);
  await pruneCheckpoints(dir, now);
}

export async function listValidCheckpoints(dir: string): Promise<CheckpointRecord[]> {
  let names: string[];
  try { names = await fileIo.listFile(dir); } catch (_) { return []; }
  const valid: CheckpointRecord[] = [];
  for (const name of names) {
    if (!/^checkpoint_[0-9]+_[0-9]+\.json$/.test(name)) continue;
    try {
      const raw = await fileIo.readText(dir + '/' + name);
      const env = JSON.parse(raw) as StoredCheckpointEnvelope;
      if (!env || env.version !== 1 || typeof env.payload !== 'string' || sha256Text(env.payload) !== env.sha256) continue;
      if (!Number.isSafeInteger(env.sequence) || env.sequence < 1 || !Number.isFinite(env.createdAt)) continue;
      const values = JSON.parse(env.payload) as Record<string, string>;
      validateLibraryValues(values);
      const record = new CheckpointRecord();
      record.fileName = name;
      record.createdAt = env.createdAt;
      record.bucket = env.bucket || '';
      record.sequence = env.sequence;
      record.byteLength = new util.TextEncoder().encodeInto(raw).byteLength;
      record.values = values;
      valid.push(record);
    } catch (_) {}
  }
  valid.sort((a: CheckpointRecord, b: CheckpointRecord): number => b.createdAt - a.createdAt || b.sequence - a.sequence);
  return valid;
}

async function pruneCheckpoints(dir: string, now: number): Promise<void> {
  const all = await listValidCheckpoints(dir);
  if (all.length === 0) return;
  const seenBuckets = new Set<string>();
  const kept: CheckpointRecord[] = [];
  const candidatesToDrop: CheckpointRecord[] = [];
  for (const item of all) {
    const dynamicBucket = checkpointBucket(item.createdAt, now);
    if (!seenBuckets.has(dynamicBucket)) {
      seenBuckets.add(dynamicBucket);
      kept.push(item);
    } else {
      candidatesToDrop.push(item);
    }
  }
  kept.sort((a: CheckpointRecord, b: CheckpointRecord): number => b.createdAt - a.createdAt || b.sequence - a.sequence);
  let totalBytes = 0;
  const finalKept = new Set<string>();
  for (const item of kept) {
    if (finalKept.size === 0 || (finalKept.size < MAX_CHECKPOINTS && totalBytes + item.byteLength <= MAX_CHECKPOINT_BYTES)) {
      finalKept.add(item.fileName);
      totalBytes += item.byteLength;
    } else {
      candidatesToDrop.push(item);
    }
  }
  for (const drop of candidatesToDrop) {
    if (!finalKept.has(drop.fileName)) {
      try { await fileIo.unlink(dir + '/' + drop.fileName); } catch (_) {}
    }
  }
}

/** Record an explicit user canvas/scene deletion before removing it from active storage. */
export async function recordDeletedWork(dir: string, canvasId: string, name: string, kind: string, stateJson: string, now: number = Date.now()): Promise<DeletedWorkRecord> {
  validateCanvas(stateJson, canvasId);
  const parsed = JSON.parse(stateJson) as FridgeState;
  const dimension = ['2*2', '2*4', '4*4', '6*4'].includes(parsed.canvasDimension) ? parsed.canvasDimension : '4*4';
  const safeId = canvasId.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 48);
  const trashId = 'trash_' + now + '_' + safeId;
  const fileName = trashId + '.json';
  const envelope: StoredTrashEnvelope = {
    version: 1,
    trashId: trashId,
    canvasId: canvasId,
    name: (name.trim() || '未命名画布').slice(0, 40),
    kind: kind === 'scene' ? 'scene' : 'canvas',
    dimension: dimension,
    deletedAt: now,
    stateJson: stateJson,
    sha256: sha256Text(stateJson)
  };
  const encoded = JSON.stringify(envelope);
  await writeAtomicText(dir, fileName, encoded);
  await pruneDeletedWorks(dir);
  const out = new DeletedWorkRecord();
  out.trashId = trashId;
  out.fileName = fileName;
  out.canvasId = canvasId;
  out.name = envelope.name;
  out.kind = envelope.kind;
  out.dimension = dimension;
  out.deletedAt = now;
  out.byteLength = new util.TextEncoder().encodeInto(encoded).byteLength;
  out.stateJson = stateJson;
  return out;
}

export async function listDeletedWorks(dir: string): Promise<DeletedWorkRecord[]> {
  let names: string[];
  try { names = await fileIo.listFile(dir); } catch (_) { return []; }
  const out: DeletedWorkRecord[] = [];
  for (const name of names) {
    if (!/^trash_[0-9]+_[A-Za-z0-9_-]+\.json$/.test(name)) continue;
    try {
      const raw = await fileIo.readText(dir + '/' + name);
      const env = JSON.parse(raw) as StoredTrashEnvelope;
      if (!env || env.version !== 1 || typeof env.stateJson !== 'string' || sha256Text(env.stateJson) !== env.sha256) continue;
      validateCanvas(env.stateJson, env.canvasId);
      const item = new DeletedWorkRecord();
      item.trashId = env.trashId || name.slice(0, -5);
      item.fileName = name;
      item.canvasId = env.canvasId;
      item.name = env.name || '已删除画布';
      item.kind = env.kind === 'scene' ? 'scene' : 'canvas';
      item.dimension = env.dimension || '4*4';
      item.deletedAt = env.deletedAt;
      item.byteLength = new util.TextEncoder().encodeInto(raw).byteLength;
      item.stateJson = env.stateJson;
      out.push(item);
    } catch (_) {}
  }
  out.sort((a: DeletedWorkRecord, b: DeletedWorkRecord): number => b.deletedAt - a.deletedAt);
  return out;
}

export async function removeDeletedWork(dir: string, trashId: string): Promise<void> {
  const items = await listDeletedWorks(dir);
  const target = items.find((item: DeletedWorkRecord): boolean => item.trashId === trashId);
  if (target) {
    try { await fileIo.unlink(dir + '/' + target.fileName); } catch (_) {}
  }
}

async function pruneDeletedWorks(dir: string): Promise<void> {
  const all = await listDeletedWorks(dir);
  let totalBytes = 0;
  let keptCount = 0;
  for (const item of all) {
    if (keptCount === 0 || (keptCount < MAX_TRASH_ITEMS && totalBytes + item.byteLength <= MAX_TRASH_BYTES)) {
      keptCount++;
      totalBytes += item.byteLength;
    } else {
      try { await fileIo.unlink(dir + '/' + item.fileName); } catch (_) {}
    }
  }
}

/** Collect every local file:// asset URI referenced by a FridgeState. */
export function extractStateAssetPaths(state: FridgeState): string[] {
  const raw: string[] = [
    state.background.src,
    state.background.photo,
    state.fillBackground?.src ?? '',
    state.fillBackground?.photo ?? ''
  ];
  for (const card of state.cards) {
    raw.push(card.cutout, card.reliefSrc);
    for (const el of card.elements) {
      raw.push(el.src, el.depthForeground);
    }
    if (card.capability) {
      raw.push(card.capability.albumCover ?? '', card.capability.albumBackground ?? '');
      for (const album of (card.capability.albumItems ?? [])) {
        raw.push(album.cover, album.background);
      }
    }
  }
  return Array.from(new Set<string>(raw.filter((p: string): boolean => typeof p === 'string' && p.startsWith('file://'))));
}

export function extractValuesAssetPaths(values: Record<string, string>): string[] {
  const found = new Set<string>();
  const catalogJson = values['fridge_canvases_json'] ?? '';
  if (catalogJson) {
    const catalog = readCatalog(catalogJson);
    for (const entry of catalog.canvases.concat(catalog.scenes)) {
      const json = values[canvasKey(entry.id)];
      if (json) {
        const state = normalizeState(JSON.parse(json) as FridgeState);
        for (const p of extractStateAssetPaths(state)) found.add(p);
      }
    }
  } else if (values['fridge_state_json']) {
    const state = normalizeState(JSON.parse(values['fridge_state_json']) as FridgeState);
    for (const p of extractStateAssetPaths(state)) found.add(p);
  }
  return Array.from(found);
}

interface MaterialJsonEntry {
  original?: string;
  subject?: string;
  albumCover?: string;
  albumBackground?: string;
  tones?: string[];
}

interface CollectedJsonEntry {
  card?: FridgeCard;
}

/** Scan active values, fast backups, stratified checkpoints, trash, drafts, materials and live editor cards.
 * Any unexpected read error marks complete=false so callers NEVER delete original media files. */
export async function scanReferencedAssets(
  filesDir: string,
  activeValues: Record<string, string>,
  draftPayloads: string[],
  liveStates: FridgeState[] = []
): Promise<AssetReferenceScan> {
  const result = new AssetReferenceScan();
  try {
    for (const p of extractValuesAssetPaths(activeValues)) result.paths.add(p);
    for (const live of liveStates) {
      for (const p of extractStateAssetPaths(live)) result.paths.add(p);
    }
    for (const payload of draftPayloads) {
      const parsed = JSON.parse(payload) as Record<string, string | null>;
      for (const key of Object.keys(parsed)) {
        const val = parsed[key];
        if ((key === 'fridge_state_json' || (key.startsWith('fridge_canvas_') && key !== 'fridge_canvas_specs_json')) && typeof val === 'string' && val.length > 0) {
          const stateJson = val.trim().startsWith('{') ? val : JSON.parse(val) as string;
          if (stateJson) {
            const state = normalizeState(JSON.parse(stateJson) as FridgeState);
            for (const p of extractStateAssetPaths(state)) result.paths.add(p);
          }
        }
      }
    }
    const recoveryDir = filesDir + '/library-recovery';
    if (fileIo.accessSync(recoveryDir)) {
      const names = await fileIo.listFile(recoveryDir);
      for (const name of names) {
        if (!/^library_[0-9]+\.json$/.test(name)) continue;
        const env = JSON.parse(await fileIo.readText(recoveryDir + '/' + name)) as Record<string, string>;
        const backup = JSON.parse(env['payload']) as CheckpointSnapshotInput;
        for (const p of extractValuesAssetPaths(backup.values)) result.paths.add(p);
      }
    }
    const checkpointDir = filesDir + '/library-recovery-checkpoints';
    if (fileIo.accessSync(checkpointDir)) {
      const cpNames = await fileIo.listFile(checkpointDir);
      for (const cpName of cpNames) {
        if (!/^checkpoint_[0-9]+_[0-9]+\.json$/.test(cpName)) continue;
        const raw = await fileIo.readText(checkpointDir + '/' + cpName);
        try {
          const env = JSON.parse(raw) as StoredCheckpointEnvelope;
          if (env && env.version === 1 && typeof env.payload === 'string' && sha256Text(env.payload) === env.sha256) {
            const values = JSON.parse(env.payload) as Record<string, string>;
            for (const p of extractValuesAssetPaths(values)) result.paths.add(p);
          }
        } catch (_) {}
      }
    }
    const trashDir = filesDir + '/library-trash';
    if (fileIo.accessSync(trashDir)) {
      const trashNames = await fileIo.listFile(trashDir);
      for (const tName of trashNames) {
        if (!/^trash_[0-9]+_[A-Za-z0-9_-]+\.json$/.test(tName)) continue;
        const raw = await fileIo.readText(trashDir + '/' + tName);
        try {
          const env = JSON.parse(raw) as StoredTrashEnvelope;
          if (env && env.version === 1 && typeof env.stateJson === 'string' && sha256Text(env.stateJson) === env.sha256) {
            const state = normalizeState(JSON.parse(env.stateJson) as FridgeState);
            for (const p of extractStateAssetPaths(state)) result.paths.add(p);
          }
        } catch (_) {}
      }
    }
    const materialPath = filesDir + '/material-library.json';
    if (fileIo.accessSync(materialPath)) {
      const items = JSON.parse(await fileIo.readText(materialPath)) as MaterialJsonEntry[];
      for (const m of items) {
        for (const candidate of [m.original ?? '', m.subject ?? '', m.albumCover ?? '', m.albumBackground ?? '', ...(m.tones ?? [])]) {
          if (candidate.startsWith('file://')) result.paths.add(candidate);
        }
      }
    }
    const collectedPath = filesDir + '/collected-objects.json';
    if (fileIo.accessSync(collectedPath)) {
      const collected = JSON.parse(await fileIo.readText(collectedPath)) as CollectedJsonEntry[];
      for (const c of collected) {
        if (c.card) {
          const state = new FridgeState();
          state.cards = [c.card];
          for (const p of extractStateAssetPaths(normalizeState(state))) result.paths.add(p);
        }
      }
    }
    result.complete = true;
  } catch (e) {
    result.complete = false;
    result.errorMessage = (e as Error).message;
  }
  return result;
}
