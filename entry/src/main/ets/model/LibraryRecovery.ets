import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { FridgeState, FridgeCard, CanvasElement, AlbumCover, normalizeState } from './CardSchema';
import { readCatalog, canvasKey, CanvasEntry } from './CanvasLibrary';
import { validateLibraryValues } from './LibraryValidation';
import { listLibraryBackups } from './LibraryBackup';
import { listConflictDrafts, inspectLibraryFault, recoverLibraryFromValues, ConflictDraftRecord } from './LibraryStorage';
import { listValidCheckpoints, listDeletedWorks, extractStateAssetPaths, extractValuesAssetPaths, sha256Text } from './LibraryRetention';

export class RecoveryWorkItem {
  itemId: string = '';
  sourceKind: string = 'fast_backup'; // 'trash' | 'draft' | 'fast_backup' | 'checkpoint'
  canvasId: string = '';
  name: string = '';
  dimension: string = '4*4';
  timestamp: number = 0;
  sequence: number = 0;
  draftId: number = 0;
  trashId: string = '';
  cardCount: number = 0;
  missingAssets: number = 0;
  stateJson: string = '';
  state: FridgeState = new FridgeState();
}

export class StartupRecoveryCandidate {
  candidateId: string = '';
  sourceKind: string = 'fast_backup'; // 'fast_backup' | 'checkpoint'
  sequence: number = 0;
  timestamp: number = 0;
  canvasCount: number = 0;
  cardCount: number = 0;
  totalAssets: number = 0;
  missingAssets: number = 0;
  values: Record<string, string> = {};
}

export class CopyRestoreReport {
  newCanvasId: string = '';
  newName: string = '';
  cardCount: number = 0;
  missingAssets: number = 0;
}

function fileExists(uriOrPath: string): boolean {
  const path = uriOrPath.startsWith('file://') ? uriOrPath.slice(7) : uriOrPath;
  if (!path) return true;
  try { return fileIo.accessSync(path); } catch (_) { return false; }
}

export function countMissingStateAssets(state: FridgeState): number {
  let missing = 0;
  for (const uri of extractStateAssetPaths(state)) {
    if (!fileExists(uri)) missing++;
  }
  return missing;
}

export interface PreparedRestoreState {
  state: FridgeState;
  missingAssets: number;
}

/** Sanitize missing media references on a detached copy so cards remain valid and editable even if a raw file was lost. */
export function prepareDetachedRestoreState(rawJson: string): PreparedRestoreState {
  const state = normalizeState(JSON.parse(rawJson) as FridgeState);
  let missing = 0;
  const check = (uri: string): string => {
    if (!uri) return '';
    if (fileExists(uri)) return uri;
    missing++;
    return '';
  };
  const checkedBgSrc = check(state.background.src);
  const checkedBgPhoto = check(state.background.photo);
  if (state.background.mode === 'photo' && !checkedBgSrc && !checkedBgPhoto) {
    state.background.mode = 'solid';
  }
  state.background.src = checkedBgSrc;
  state.background.photo = checkedBgPhoto;
  if (state.fillBackground) {
    const fSrc = check(state.fillBackground.src);
    const fPhoto = check(state.fillBackground.photo);
    if (state.fillBackground.mode === 'photo' && !fSrc && !fPhoto) state.fillBackground.mode = 'solid';
    state.fillBackground.src = fSrc;
    state.fillBackground.photo = fPhoto;
  }
  for (const card of state.cards) {
    card.reliefSrc = '';
    card.renderContourKey = '';
    if (card.cutout) {
      card.cutout = check(card.cutout);
      if (!card.cutout && card.shape === 'subject') {
        card.shape = 'rect';
        card.subjectDepth = false;
      }
    }
    for (const el of card.elements) {
      if (el.src) el.src = check(el.src);
      if (el.depthForeground) {
        el.depthForeground = check(el.depthForeground);
        if (!el.depthForeground) el.depthEnabled = false;
      }
    }
    if (card.capability) {
      if (card.capability.albumCover) card.capability.albumCover = check(card.capability.albumCover);
      if (card.capability.albumBackground) card.capability.albumBackground = check(card.capability.albumBackground);
      if (card.capability.albumItems) {
        const cleanAlbums: AlbumCover[] = [];
        for (const album of card.capability.albumItems) {
          const cover = check(album.cover);
          const bg = album.background ? check(album.background) : '';
          if (cover) cleanAlbums.push({ id: album.id, cover: cover, background: bg, title: album.title, artist: album.artist, tint: album.tint, edges: album.edges });
        }
        card.capability.albumItems = cleanAlbums;
      }
    }
  }
  const preparedOut: PreparedRestoreState = { state: state, missingAssets: missing };
  return preparedOut;
}

function appendValuesItems(
  target: RecoveryWorkItem[],
  seenFingerprints: Set<string>,
  values: Record<string, string>,
  sourceKind: string,
  timestamp: number,
  sequence: number,
  prefix: string
): void {
  const catalogJson = values['fridge_canvases_json'] ?? '';
  if (catalogJson) {
    const catalog = readCatalog(catalogJson);
    const allEntries: CanvasEntry[] = catalog.canvases.concat(catalog.scenes);
    for (const entry of allEntries) {
      const json = values[canvasKey(entry.id)];
      if (!json) continue;
      try {
        const state = normalizeState(JSON.parse(json) as FridgeState);
        const fp = entry.id + ':' + sha256Text(json);
        if (seenFingerprints.has(fp)) continue;
        seenFingerprints.add(fp);
        const item = new RecoveryWorkItem();
        item.itemId = prefix + '_' + entry.id;
        item.sourceKind = sourceKind;
        item.canvasId = entry.id;
        item.name = entry.name || '画布';
        item.dimension = state.canvasDimension;
        item.timestamp = timestamp;
        item.sequence = sequence;
        item.cardCount = state.cards.length;
        item.missingAssets = countMissingStateAssets(state);
        item.stateJson = json;
        item.state = state;
        target.push(item);
      } catch (_) {}
    }
  } else if (values['fridge_state_json']) {
    const json = values['fridge_state_json'];
    try {
      const state = normalizeState(JSON.parse(json) as FridgeState);
      const fp = state.canvasId + ':' + sha256Text(json);
      if (seenFingerprints.has(fp)) return;
      seenFingerprints.add(fp);
      const item = new RecoveryWorkItem();
      item.itemId = prefix + '_' + state.canvasId;
      item.sourceKind = sourceKind;
      item.canvasId = state.canvasId;
      item.name = '主画布';
      item.dimension = state.canvasDimension;
      item.timestamp = timestamp;
      item.sequence = sequence;
      item.cardCount = state.cards.length;
      item.missingAssets = countMissingStateAssets(state);
      item.stateJson = json;
      item.state = state;
      target.push(item);
    } catch (_) {}
  }
}

export async function loadRecoveryCatalog(context: Context): Promise<RecoveryWorkItem[]> {
  const items: RecoveryWorkItem[] = [];
  const filesDir = context.filesDir;

  // 1. Deleted works (S04 trash)
  const deleted = await listDeletedWorks(filesDir + '/library-trash');
  for (const d of deleted) {
    try {
      const state = normalizeState(JSON.parse(d.stateJson) as FridgeState);
      const item = new RecoveryWorkItem();
      item.itemId = 'trash_' + d.trashId;
      item.sourceKind = 'trash';
      item.trashId = d.trashId;
      item.canvasId = d.canvasId;
      item.name = d.name;
      item.dimension = state.canvasDimension;
      item.timestamp = d.deletedAt;
      item.cardCount = state.cards.length;
      item.missingAssets = countMissingStateAssets(state);
      item.stateJson = d.stateJson;
      item.state = state;
      items.push(item);
    } catch (_) {}
  }

  // 2. Conflict drafts (S01 library_drafts)
  try {
    const drafts: ConflictDraftRecord[] = await listConflictDrafts(context);
    for (const draft of drafts) {
      try {
        const batch = JSON.parse(draft.payload) as Record<string, string | null>;
        let catalogNames = new Map<string, string>();
        if (typeof batch['fridge_canvases_json'] === 'string' && batch['fridge_canvases_json']!.length > 0) {
          const parsedCatalogJson = JSON.parse(batch['fridge_canvases_json']!) as string;
          const cat = readCatalog(parsedCatalogJson);
          for (const e of cat.canvases.concat(cat.scenes)) catalogNames.set(e.id, e.name);
        }
        for (const key of Object.keys(batch)) {
          const encodedVal = batch[key];
          if (encodedVal === null || encodedVal === undefined) continue;
          if (key.startsWith('fridge_canvas_') && key !== 'fridge_canvas_specs_json') {
            const stateJson = JSON.parse(encodedVal) as string;
            const state = normalizeState(JSON.parse(stateJson) as FridgeState);
            const cid = key.slice('fridge_canvas_'.length);
            const item = new RecoveryWorkItem();
            item.itemId = 'draft_' + draft.id + '_' + cid;
            item.sourceKind = 'draft';
            item.draftId = draft.id;
            item.canvasId = cid;
            item.name = catalogNames.get(cid) ?? '未命名画布';
            item.dimension = state.canvasDimension;
            item.timestamp = draft.createdAt;
            item.cardCount = state.cards.length;
            item.missingAssets = countMissingStateAssets(state);
            item.stateJson = stateJson;
            item.state = state;
            items.push(item);
          } else if (key === 'fridge_state_json' && !Object.keys(batch).some((k: string): boolean => k.startsWith('fridge_canvas_') && k !== 'fridge_canvas_specs_json')) {
            const stateJson = JSON.parse(encodedVal) as string;
            const state = normalizeState(JSON.parse(stateJson) as FridgeState);
            const item = new RecoveryWorkItem();
            item.itemId = 'draft_' + draft.id + '_state';
            item.sourceKind = 'draft';
            item.draftId = draft.id;
            item.canvasId = state.canvasId;
            item.name = '未命名画布';
            item.dimension = state.canvasDimension;
            item.timestamp = draft.createdAt;
            item.cardCount = state.cards.length;
            item.missingAssets = countMissingStateAssets(state);
            item.stateJson = stateJson;
            item.state = state;
            items.push(item);
          }
        }
      } catch (_) {}
    }
  } catch (_) {}

  // 3. Fast snapshots + Time-stratified checkpoints (deduplicated by exact canvas content hash)
  const seenBackupHashes = new Set<string>();
  const fastBackups = await listLibraryBackups(filesDir + '/library-recovery');
  for (const fb of fastBackups) {
    let ts = fb.savedAt;
    if (!ts) {
      try { ts = fileIo.statSync(filesDir + '/library-recovery/' + fb.fileName).mtime * 1000; } catch (_) { ts = 0; }
    }
    appendValuesItems(items, seenBackupHashes, fb.values, 'fast_backup', ts, fb.sequence, 'fast_' + fb.sequence);
  }
  const checkpoints = await listValidCheckpoints(filesDir + '/library-recovery-checkpoints');
  for (const cp of checkpoints) {
    appendValuesItems(items, seenBackupHashes, cp.values, 'checkpoint', cp.createdAt, cp.sequence, 'cp_' + cp.createdAt + '_' + cp.sequence);
  }

  return items;
}

/** Discover whole-library snapshots suitable for S02 startup fault recovery. */
export async function listStartupRecoveryCandidates(context: Context): Promise<StartupRecoveryCandidate[]> {
  const out: StartupRecoveryCandidate[] = [];
  const seenSeq = new Set<string>();
  const filesDir = context.filesDir;

  const inspectCandidate = (values: Record<string, string>, sourceKind: string, seq: number, ts: number, id: string): void => {
    try {
      validateLibraryValues(values);
      const sig = sha256Text(JSON.stringify(values));
      if (seenSeq.has(sig)) return;
      seenSeq.add(sig);
      let canvasCount = 0, cardCount = 0;
      const catalogJson = values['fridge_canvases_json'] ?? '';
      if (catalogJson) {
        const cat = readCatalog(catalogJson);
        const entries = cat.canvases.concat(cat.scenes);
        canvasCount = entries.length;
        for (const e of entries) {
          const json = values[canvasKey(e.id)];
          if (json) cardCount += normalizeState(JSON.parse(json) as FridgeState).cards.length;
        }
      } else if (values['fridge_state_json']) {
        canvasCount = 1;
        cardCount = normalizeState(JSON.parse(values['fridge_state_json']) as FridgeState).cards.length;
      }
      if (canvasCount === 0) return;
      const assetPaths = extractValuesAssetPaths(values);
      let missing = 0;
      for (const p of assetPaths) if (!fileExists(p)) missing++;
      const c = new StartupRecoveryCandidate();
      c.candidateId = id;
      c.sourceKind = sourceKind;
      c.sequence = seq;
      c.timestamp = ts;
      c.canvasCount = canvasCount;
      c.cardCount = cardCount;
      c.totalAssets = assetPaths.length;
      c.missingAssets = missing;
      c.values = values;
      out.push(c);
    } catch (_) {}
  };

  const fast = await listLibraryBackups(filesDir + '/library-recovery');
  for (const fb of fast) {
    let ts = fb.savedAt;
    if (!ts) {
      try { ts = fileIo.statSync(filesDir + '/library-recovery/' + fb.fileName).mtime * 1000; } catch (_) { ts = 0; }
    }
    inspectCandidate(fb.values, 'fast_backup', fb.sequence, ts, 'fast_' + fb.sequence);
  }
  const cps = await listValidCheckpoints(filesDir + '/library-recovery-checkpoints');
  for (const cp of cps) {
    inspectCandidate(cp.values, 'checkpoint', cp.sequence, cp.createdAt, 'cp_' + cp.createdAt + '_' + cp.sequence);
  }
  out.sort((a: StartupRecoveryCandidate, b: StartupRecoveryCandidate): number => b.sequence - a.sequence || b.timestamp - a.timestamp);
  return out;
}

export async function executeStartupRecovery(context: Context, candidate: StartupRecoveryCandidate): Promise<number> {
  return await recoverLibraryFromValues(context, candidate.values);
}

/** Package raw snapshots, drafts and fault metadata into a local diagnostic file without mutating the database. */
export async function stageRecoveryDiagnosticsFile(context: Context, errorMessage: string): Promise<string> {
  const fault = inspectLibraryFault(context);
  const fastFiles: Record<string, string> = {};
  const checkpointFiles: Record<string, string> = {};
  const trashFiles: Record<string, string> = {};
  try {
    const dir = context.filesDir + '/library-recovery';
    if (fileIo.accessSync(dir)) {
      for (const name of await fileIo.listFile(dir)) {
        if (name.endsWith('.json')) fastFiles[name] = await fileIo.readText(dir + '/' + name);
      }
    }
  } catch (_) {}
  try {
    const dir = context.filesDir + '/library-recovery-checkpoints';
    if (fileIo.accessSync(dir)) {
      for (const name of await fileIo.listFile(dir)) {
        if (name.endsWith('.json')) checkpointFiles[name] = await fileIo.readText(dir + '/' + name);
      }
    }
  } catch (_) {}
  try {
    const dir = context.filesDir + '/library-trash';
    if (fileIo.accessSync(dir)) {
      for (const name of await fileIo.listFile(dir)) {
        if (name.endsWith('.json')) trashFiles[name] = await fileIo.readText(dir + '/' + name);
      }
    }
  } catch (_) {}
  let drafts: ConflictDraftRecord[] = [];
  try { drafts = await listConflictDrafts(context); } catch (_) {}
  const bundle = JSON.stringify({
    format: 'fridgememo-recovery-diagnostics',
    version: 1,
    exportedAt: Date.now(),
    errorMessage: errorMessage,
    fault: fault,
    fastBackups: fastFiles,
    checkpoints: checkpointFiles,
    deletedTrash: trashFiles,
    conflictDrafts: drafts
  }, null, 2);
  const outPath = context.cacheDir + '/fridge_recovery_evidence_' + Date.now() + '.json';
  const bytes = new util.TextEncoder().encodeInto(bundle);
  const file = fileIo.openSync(outPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
  try {
    fileIo.writeSync(file.fd, bytes.buffer as ArrayBuffer);
    fileIo.fsyncSync(file.fd);
  } finally {
    fileIo.closeSync(file);
  }
  return outPath;
}
