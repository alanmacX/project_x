import { isGeneratedPetArtwork } from './PetTemplatePerformance';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { validateLibraryValues, validateCanvas } from './LibraryValidation';
import { readCatalog, canvasKey, CanvasCatalog, CanvasEntry } from './CanvasLibrary';
import { FridgeState, FridgeCard, CanvasElement, AlbumCover, normalizeState } from './CardSchema';
import { storageSnapshot } from './StorageSnapshot';
import { sha256Bytes, sha256Text } from './LibraryRetention';

export const PRIVATE_ARCHIVE_FORMAT: string = 'fridgememo-private-library';
export const PRIVATE_ARCHIVE_VERSION: number = 1;
const MAX_SINGLE_ASSET_BYTES: number = 32 * 1024 * 1024;
const MAX_TOTAL_ARCHIVE_BYTES: number = 256 * 1024 * 1024;

export interface ArchiveAssetEntry {
  id: string;
  sha256: string;
  extension: string;
  byteLength: number;
  data: string;
}

interface ArchiveAssetManifestItem {
  id: string;
  sha256: string;
  extension: string;
  byteLength: number;
}

export interface PrivateLibraryPayload {
  exportedAt: number;
  catalogJson: string;
  documents: Record<string, string>;
  savedTimetableJson: string;
  materialsJson: string;
  collectedObjectsJson: string;
}

export interface PrivateLibraryArchive {
  format: string;
  version: number;
  payload: PrivateLibraryPayload;
  assets: ArchiveAssetEntry[];
  manifestSha256: string;
}

export class PrivateArchiveImportResult {
  importedCanvases: number = 0;
  importedScenes: number = 0;
  preservedLocalCanvases: number = 0;
  restoredAssets: number = 0;
  mergedValueMap: Record<string, string> = {};
  materialsJson: string = '';
  collectedObjectsJson: string = '';
}

interface MaterialDiskItem {
  id: string;
  name: string;
  original: string;
  subject: string;
  aspect: number;
  photoSource?: boolean;
  albumCover: string;
  albumBackground: string;
  albumTitle: string;
  albumArtist: string;
  crop: Object;
  category: string;
  tones: string[];
}

interface CollectedDiskItem {
  id: string;
  name: string;
  card: FridgeCard;
}

interface DecodedArchiveAsset {
  entry: ArchiveAssetEntry;
  bytes: Uint8Array;
}

function readAllBytes(pathOrUri: string, maxBytes: number): Uint8Array {
  const openTarget = pathOrUri.startsWith('file:///') ? pathOrUri.slice(7) : pathOrUri;
  const file = fileIo.openSync(openTarget, fileIo.OpenMode.READ_ONLY);
  try {
    const size = fileIo.statSync(file.fd).size;
    if (size <= 0 || size > maxBytes) throw new Error('文件为空或超过大小限制');
    const out = new Uint8Array(size);
    let offset = 0;
    while (offset < size) {
      const chunkLen = Math.min(262144, size - offset);
      const chunk = new ArrayBuffer(chunkLen);
      const count = fileIo.readSync(file.fd, chunk, { offset: offset });
      if (count <= 0) throw new Error('文件读取中断');
      out.set(new Uint8Array(chunk, 0, count), offset);
      offset += count;
    }
    return out;
  } finally {
    fileIo.closeSync(file.fd);
  }
}

export function writeAllBytesAtomic(targetPath: string, bytes: Uint8Array): void {
  const temp = targetPath + '.' + Date.now() + '_' + Math.floor(Math.random() * 1000000) + '.tmp';
  try {
    const file = fileIo.openSync(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.byteLength) {
        const slice = bytes.slice(offset, Math.min(bytes.byteLength, offset + 262144));
        const count = fileIo.writeSync(file.fd, slice.buffer as ArrayBuffer, { offset: offset });
        if (count <= 0) throw new Error('磁盘空间不足或文件写入中断');
        offset += count;
      }
      fileIo.fsyncSync(file.fd);
    } finally {
      fileIo.closeSync(file.fd);
    }
    fileIo.renameSync(temp, targetPath);
  } catch (e) {
    try { if (fileIo.accessSync(temp)) fileIo.unlinkSync(temp); } catch (_) {}
    throw e as Error;
  }
}

export function copyBytesToPickerUri(uri: string, bytes: Uint8Array): void {
  const file = fileIo.openSync(uri, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
  try {
    let offset = 0;
    while (offset < bytes.byteLength) {
      const slice = bytes.slice(offset, Math.min(bytes.byteLength, offset + 262144));
      const count = fileIo.writeSync(file.fd, slice.buffer as ArrayBuffer, { offset: offset });
      if (count <= 0) throw new Error('备份文件导出中断，请检查剩余存储空间');
      offset += count;
    }
    fileIo.fsyncSync(file.fd);
  } finally {
    fileIo.closeSync(file.fd);
  }
}

function assetExtension(src: string): string {
  const clean = src.split('?')[0].toLowerCase();
  const match = clean.match(/\.(png|jpg|jpeg|gif|webp|svg)$/);
  return match ? match[0] : '.png';
}

function rewriteCardAssets(card: FridgeCard, mapUri: (src: string) => string): void {
  if (card.cutout) card.cutout = mapUri(card.cutout);
  card.reliefSrc = '';
  card.renderContourKey = '';
  for (const el of card.elements) {
    if (el.src) el.src = mapUri(el.src);
    if (el.depthForeground) el.depthForeground = mapUri(el.depthForeground);
  }
  if (card.capability) {
    if (card.capability.albumCover) card.capability.albumCover = mapUri(card.capability.albumCover);
    if (card.capability.albumBackground) card.capability.albumBackground = mapUri(card.capability.albumBackground);
    if (card.capability.albumItems) {
      card.capability.albumItems = card.capability.albumItems.map((a: AlbumCover): AlbumCover => ({
        id: a.id,
        cover: a.cover ? mapUri(a.cover) : '',
        background: a.background ? mapUri(a.background) : '',
        title: a.title,
        artist: a.artist
      }));
    }
  }
}

function rewriteStateAssets(state: FridgeState, mapUri: (src: string) => string): void {
  if (state.background.src) state.background.src = mapUri(state.background.src);
  if (state.background.photo) state.background.photo = mapUri(state.background.photo);
  state.background.signature = '';
  if (state.fillBackground) {
    if (state.fillBackground.src) state.fillBackground.src = mapUri(state.fillBackground.src);
    if (state.fillBackground.photo) state.fillBackground.photo = mapUri(state.fillBackground.photo);
    state.fillBackground.signature = '';
  }
  for (const card of state.cards) rewriteCardAssets(card, mapUri);
}

function computeManifestDigest(payload: PrivateLibraryPayload, assets: ArchiveAssetEntry[]): string {
  const manifest: ArchiveAssetManifestItem[] = assets.map((a: ArchiveAssetEntry): ArchiveAssetManifestItem => ({
    id: a.id,
    sha256: a.sha256,
    extension: a.extension,
    byteLength: a.byteLength
  }));
  return sha256Text(JSON.stringify({
    format: PRIVATE_ARCHIVE_FORMAT,
    version: PRIVATE_ARCHIVE_VERSION,
    payload: payload,
    assetManifest: manifest
  }));
}

/** Assemble a complete private library archive WITHOUT public share redaction and WITHOUT device formIds. */
export function buildPrivateLibraryArchive(
  values: Record<string, string>,
  filesDir: string,
  materialsRawJson: string = '',
  collectedRawJson: string = '',
  now: number = Date.now()
): string {
  validateLibraryValues(values);
  const codec = new util.Base64Helper();
  const assetsByHash = new Map<string, ArchiveAssetEntry>();
  const pathCache = new Map<string, string>();
  let totalBytes = 0;

  const registerAsset = (src: string): string => {
    if (!src || !src.startsWith('file://')) return src;
    const cached = pathCache.get(src);
    if (cached !== undefined) return cached;
    const diskPath = src.slice(7);
    if (!fileIo.accessSync(diskPath)) throw new Error('备份所需原素材缺失：' + diskPath.split('/').pop());
    const bytes = readAllBytes(diskPath, MAX_SINGLE_ASSET_BYTES);
    const hash = sha256Bytes(bytes);
    const assetId = 'asset://' + hash;
    if (!assetsByHash.has(hash)) {
      totalBytes += bytes.byteLength;
      if (totalBytes > MAX_TOTAL_ARCHIVE_BYTES) throw new Error('整库素材超过 256MB 单包上限');
      assetsByHash.set(hash, {
        id: assetId,
        sha256: hash,
        extension: assetExtension(diskPath),
        byteLength: bytes.byteLength,
        data: codec.encodeToStringSync(bytes)
      });
    }
    pathCache.set(src, assetId);
    return assetId;
  };

  const catalog = readCatalog(values['fridge_canvases_json'] ?? '');
  const documents: Record<string, string> = {};
  const allEntries: CanvasEntry[] = catalog.canvases.concat(catalog.scenes);
  for (const entry of allEntries) {
    let rawJson = values[canvasKey(entry.id)] ?? '';
    if (!rawJson && !values['fridge_canvases_json']) rawJson = values['fridge_state_json'] ?? '';
    if (!rawJson) throw new Error('画布记录缺失：' + entry.id);
    const state = normalizeState(JSON.parse(rawJson) as FridgeState);
    state.canvasId = entry.id;
    rewriteStateAssets(state, registerAsset);
    documents[entry.id] = storageSnapshot(state);
  }

  let materialsJson = '';
  const matSource = materialsRawJson || (fileIo.accessSync(filesDir + '/material-library.json') ? fileIo.readTextSync(filesDir + '/material-library.json') : '');
  if (matSource) {
    const parsedMat = JSON.parse(matSource) as MaterialDiskItem[];
    if (Array.isArray(parsedMat)) {
      const removedPath=filesDir+'/material-library-removed.json';
      const removed=fileIo.accessSync(removedPath)?JSON.parse(fileIo.readTextSync(removedPath)) as string[]:[];
      const exportedMat = parsedMat.filter((m: MaterialDiskItem): boolean =>
        m.id!=='sample-tabby'&&!isGeneratedPetArtwork(m.original??'')&&!removed.includes(m.original??'')).map((m: MaterialDiskItem): MaterialDiskItem => {
        const copy = JSON.parse(JSON.stringify(m)) as MaterialDiskItem;
        if (copy.original) copy.original = registerAsset(copy.original);
        if (copy.subject) copy.subject = registerAsset(copy.subject);
        if (copy.albumCover) copy.albumCover = registerAsset(copy.albumCover);
        if (copy.albumBackground) copy.albumBackground = registerAsset(copy.albumBackground);
        copy.tones = (copy.tones ?? []).map((t: string): string => t ? registerAsset(t) : '');
        return copy;
      });
      materialsJson = JSON.stringify(exportedMat);
    }
  }

  let collectedJson = '';
  const colSource = collectedRawJson || (fileIo.accessSync(filesDir + '/collected-objects.json') ? fileIo.readTextSync(filesDir + '/collected-objects.json') : '');
  if (colSource) {
    const parsedCol = JSON.parse(colSource) as CollectedDiskItem[];
    if (Array.isArray(parsedCol)) {
      const exportedCol = parsedCol.map((item: CollectedDiskItem): CollectedDiskItem => {
        const wrapper = new FridgeState();
        wrapper.cards = [item.card];
        const cleanCard = normalizeState(wrapper).cards[0];
        rewriteCardAssets(cleanCard, registerAsset);
        return { id: item.id, name: item.name, card: cleanCard };
      });
      collectedJson = JSON.stringify(exportedCol);
    }
  }

  const assets = Array.from(assetsByHash.values()).sort((a: ArchiveAssetEntry, b: ArchiveAssetEntry): number => a.sha256.localeCompare(b.sha256));
  const payload: PrivateLibraryPayload = {
    exportedAt: now,
    catalogJson: JSON.stringify(catalog),
    documents: documents,
    savedTimetableJson: values['fridge_saved_timetable_v1'] ?? '',
    materialsJson: materialsJson,
    collectedObjectsJson: collectedJson
  };
  const archive: PrivateLibraryArchive = {
    format: PRIVATE_ARCHIVE_FORMAT,
    version: PRIVATE_ARCHIVE_VERSION,
    payload: payload,
    assets: assets,
    manifestSha256: computeManifestDigest(payload, assets)
  };
  return JSON.stringify(archive);
}

/** Verify, materialize assets with rollback on failure, rebuild local sandbox paths, and merge without wiping local works or widget bindings. */
export function verifyAndStagePrivateArchive(
  archiveJson: string,
  filesDir: string,
  existingValues: Record<string, string>
): PrivateArchiveImportResult {
  let archive: PrivateLibraryArchive;
  try {
    archive = JSON.parse(archiveJson) as PrivateLibraryArchive;
  } catch (_) {
    throw new Error('备份文件不是有效的 JSON 格式');
  }
  if (!archive || archive.format !== PRIVATE_ARCHIVE_FORMAT || archive.version !== PRIVATE_ARCHIVE_VERSION || !archive.payload || !Array.isArray(archive.assets)) {
    throw new Error('不支持的私人备份格式或版本');
  }
  const expectedManifest = computeManifestDigest(archive.payload, archive.assets);
  if (expectedManifest !== archive.manifestSha256) {
    throw new Error('备份清单哈希校验失败，文件可能已损坏或未导出完整');
  }

  const codec = new util.Base64Helper();
  const decodedAssets: DecodedArchiveAsset[] = [];
  let totalBytes = 0;
  for (const entry of archive.assets) {
    if (!entry || typeof entry.sha256 !== 'string' || !/^[0-9a-f]{64}$/.test(entry.sha256) || entry.id !== 'asset://' + entry.sha256) {
      throw new Error('备份素材标识无效');
    }
    if (!/^\.(png|jpg|jpeg|gif|webp|svg)$/.test(entry.extension)) {
      throw new Error('不支持的备份素材后缀：' + entry.extension);
    }
    const bytes = codec.decodeSync(entry.data);
    if (bytes.byteLength !== entry.byteLength || sha256Bytes(bytes) !== entry.sha256) {
      throw new Error('备份素材哈希校验失败，已停止导入');
    }
    totalBytes += bytes.byteLength;
    if (totalBytes > MAX_TOTAL_ARCHIVE_BYTES) throw new Error('备份素材总大小超过限制');
    const decodedItem: DecodedArchiveAsset = { entry: entry, bytes: bytes };
    decodedAssets.push(decodedItem);
  }

  const incomingCatalog: CanvasCatalog = readCatalog(archive.payload.catalogJson);
  const incomingEntries = incomingCatalog.canvases.concat(incomingCatalog.scenes);
  for (const entry of incomingEntries) {
    const docJson = archive.payload.documents[entry.id];
    if (!docJson) throw new Error('备份缺少画布内容：' + entry.id);
    validateCanvas(docJson, entry.id);
  }

  // Stage assets atomically; roll back newly created files if disk runs out mid-way.
  try { fileIo.mkdirSync(filesDir); } catch (_) {}
  const createdFiles: string[] = [];
  const assetUriMap = new Map<string, string>();
  try {
    for (const item of decodedAssets) {
      const fileName = 'private_asset_' + item.entry.sha256.slice(0, 24) + item.entry.extension;
      const destPath = filesDir + '/' + fileName;
      let reuse = false;
      if (fileIo.accessSync(destPath)) {
        try {
          const existingBytes = readAllBytes(destPath, MAX_SINGLE_ASSET_BYTES);
          if (sha256Bytes(existingBytes) === item.entry.sha256) reuse = true;
        } catch (_) { reuse = false; }
      }
      if (!reuse) {
        writeAllBytesAtomic(destPath, item.bytes);
        createdFiles.push(destPath);
      }
      assetUriMap.set(item.entry.id, 'file://' + destPath);
    }

    const resolveUri = (src: string): string => {
      if (!src || !src.startsWith('asset://')) return src;
      const mapped = assetUriMap.get(src);
      if (!mapped) throw new Error('备份缺少引用的素材条目：' + src);
      return mapped;
    };

    // Determine whether existing local library is just an untouched default canvas or has real user works.
    const existingCatalogJson = existingValues['fridge_canvases_json'] ?? '';
    const existingCatalog = existingCatalogJson ? readCatalog(existingCatalogJson) : null;
    const isFreshDefaultOnly = !existingCatalog || (
      existingCatalog.canvases.length === 1 &&
      existingCatalog.scenes.length === 0 &&
      existingCatalog.canvases[0].id === 'canvas_main' &&
      normalizeState(JSON.parse(existingValues[canvasKey('canvas_main')] || existingValues['fridge_state_json'] || '{"cards":[]}') as FridgeState).cards.length === 0
    );

    const mergedCatalog = isFreshDefaultOnly ? readCatalog(JSON.stringify(incomingCatalog)) : readCatalog(existingCatalogJson);
    const mergedDocs: Record<string, string> = {};
    if (!isFreshDefaultOnly && existingCatalog) {
      for (const localEntry of existingCatalog.canvases.concat(existingCatalog.scenes)) {
        const localJson = existingValues[canvasKey(localEntry.id)];
        if (localJson) mergedDocs[localEntry.id] = localJson;
      }
    }

    let importedCanvases = 0;
    let importedScenes = 0;
    let suffixSeq = 0;

    for (const inc of incomingCatalog.canvases) {
      const rawDoc = archive.payload.documents[inc.id];
      const rawParsed = JSON.parse(rawDoc) as FridgeState;
      rewriteStateAssets(rawParsed, resolveUri);
      const hydrated = normalizeState(rawParsed);
      let targetId = inc.id;
      let targetName = inc.name;
      if (!isFreshDefaultOnly && mergedDocs[targetId]) {
        const existingNorm = storageSnapshot(normalizeState(JSON.parse(mergedDocs[targetId]) as FridgeState));
        hydrated.canvasId = targetId;
        const incomingNorm = storageSnapshot(hydrated);
        if (existingNorm === incomingNorm) {
          continue;
        }
        // Same ID exists locally with different content: keep existing canvas & widget binding intact, import backup as a safe sibling copy!
        targetId = 'canvas_restored_' + Date.now() + '_' + (++suffixSeq);
        targetName = (inc.name + '（备份）').slice(0, 40);
      }
      hydrated.canvasId = targetId;
      mergedDocs[targetId] = storageSnapshot(hydrated);
      const found = mergedCatalog.canvases.find((c: CanvasEntry): boolean => c.id === targetId);
      if (found) found.name = targetName;
      else mergedCatalog.canvases.push({ id: targetId, name: targetName });
      importedCanvases++;
    }

    for (const incScene of incomingCatalog.scenes) {
      if (mergedCatalog.scenes.length >= 12 && !mergedCatalog.scenes.some((s: CanvasEntry): boolean => s.id === incScene.id)) continue;
      const rawDoc = archive.payload.documents[incScene.id];
      const rawScene = JSON.parse(rawDoc) as FridgeState;
      rewriteStateAssets(rawScene, resolveUri);
      const hydrated = normalizeState(rawScene);
      let targetId = incScene.id;
      let targetName = incScene.name;
      if (!isFreshDefaultOnly && mergedDocs[targetId]) {
        hydrated.canvasId = targetId;
        if (storageSnapshot(normalizeState(JSON.parse(mergedDocs[targetId]) as FridgeState)) === storageSnapshot(hydrated)) continue;
        if (mergedCatalog.scenes.length >= 12) continue;
        targetId = 'scene_restored_' + Date.now() + '_' + (++suffixSeq);
        targetName = (incScene.name + '（备份）').slice(0, 30);
      }
      hydrated.canvasId = targetId;
      mergedDocs[targetId] = storageSnapshot(hydrated);
      const found = mergedCatalog.scenes.find((s: CanvasEntry): boolean => s.id === targetId);
      if (found) found.name = targetName;
      else mergedCatalog.scenes.push({ id: targetId, name: targetName });
      importedScenes++;
    }

    if (isFreshDefaultOnly) {
      mergedCatalog.activeId = incomingCatalog.activeId;
      mergedCatalog.rotation = incomingCatalog.rotation;
      mergedCatalog.sceneRules = incomingCatalog.sceneRules;
      mergedCatalog.scenePolicyVersion = incomingCatalog.scenePolicyVersion;
    } else if (!mergedCatalog.canvases.some((c: CanvasEntry): boolean => c.id === mergedCatalog.activeId) && mergedCatalog.canvases.length > 0) {
      mergedCatalog.activeId = mergedCatalog.canvases[0].id;
    }

    const cleanCatalog = readCatalog(JSON.stringify(mergedCatalog));
    const mergedValues: Record<string, string> = {
      'fridge_canvases_json': JSON.stringify(cleanCatalog),
      'fridge_state_json': mergedDocs[cleanCatalog.activeId] ?? ''
    };
    for (const docId of Object.keys(mergedDocs)) {
      mergedValues[canvasKey(docId)] = mergedDocs[docId];
    }
    const existingTimetable = existingValues['fridge_saved_timetable_v1'] ?? '';
    const incomingTimetable = archive.payload.savedTimetableJson ?? '';
    if (incomingTimetable || existingTimetable) {
      mergedValues['fridge_saved_timetable_v1'] = existingTimetable && !isFreshDefaultOnly ? existingTimetable : (incomingTimetable || existingTimetable);
    }

    validateLibraryValues(mergedValues);

    // Merge reusable materials & collected objects
    let mergedMaterialsJson = '';
    if (archive.payload.materialsJson) {
      const incMat = JSON.parse(archive.payload.materialsJson) as MaterialDiskItem[];
      const existingMat: MaterialDiskItem[] = fileIo.accessSync(filesDir + '/material-library.json')
        ? JSON.parse(fileIo.readTextSync(filesDir + '/material-library.json')) as MaterialDiskItem[]
        : [];
      const seenOriginals = new Set<string>(existingMat.map((m: MaterialDiskItem): string => m.original));
      for (const m of incMat) {
        if (m.original) m.original = resolveUri(m.original);
        if (m.subject) m.subject = resolveUri(m.subject);
        if (m.albumCover) m.albumCover = resolveUri(m.albumCover);
        if (m.albumBackground) m.albumBackground = resolveUri(m.albumBackground);
        m.tones = (m.tones ?? []).map((t: string): string => t ? resolveUri(t) : '');
        if (!seenOriginals.has(m.original)) {
          seenOriginals.add(m.original);
          existingMat.push(m);
        }
      }
      mergedMaterialsJson = JSON.stringify(existingMat);
    }

    let mergedCollectedJson = '';
    if (archive.payload.collectedObjectsJson) {
      const incCol = JSON.parse(archive.payload.collectedObjectsJson) as CollectedDiskItem[];
      const existingCol: CollectedDiskItem[] = fileIo.accessSync(filesDir + '/collected-objects.json')
        ? JSON.parse(fileIo.readTextSync(filesDir + '/collected-objects.json')) as CollectedDiskItem[]
        : [];
      const seenColIds = new Set<string>(existingCol.map((c: CollectedDiskItem): string => c.id));
      for (const c of incCol) {
        rewriteCardAssets(c.card, resolveUri);
        const wrapper = new FridgeState();
        wrapper.cards = [c.card];
        const card = normalizeState(wrapper).cards[0];
        if (!seenColIds.has(c.id)) {
          seenColIds.add(c.id);
          existingCol.push({ id: c.id, name: c.name, card: card });
        }
      }
      mergedCollectedJson = JSON.stringify(existingCol);
    }

    const out = new PrivateArchiveImportResult();
    out.importedCanvases = importedCanvases;
    out.importedScenes = importedScenes;
    out.preservedLocalCanvases = isFreshDefaultOnly ? 0 : (existingCatalog ? existingCatalog.canvases.length : 0);
    out.restoredAssets = decodedAssets.length;
    out.mergedValueMap = mergedValues;
    out.materialsJson = mergedMaterialsJson;
    out.collectedObjectsJson = mergedCollectedJson;
    return out;
  } catch (e) {
    for (const created of createdFiles) {
      try { if (fileIo.accessSync(created)) fileIo.unlinkSync(created); } catch (_) {}
    }
    throw e as Error;
  }
}

export function readArchiveTextFromUri(uri: string): string {
  const bytes = readAllBytes(uri, MAX_TOTAL_ARCHIVE_BYTES + 16 * 1024 * 1024);
  return new util.TextDecoder('utf-8').decodeWithStream(bytes);
}
