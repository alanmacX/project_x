import { taskpool } from '@kit.ArkTS';
import { hiTraceMeter } from '@kit.PerformanceAnalysisKit';
import { PetClockSpaceFiles } from './PetAppearanceProjection';
import { petStageSwatch } from './PetStagePalette';
import { PetPoseAsset, PetPortraitPose, petPortraitFileName } from './PetTemplatePerformance';
import { resourceManager } from '@kit.LocalizationKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { PetProfile, petClockRoomKey, petClockBackdropKey } from './PetProfile';
import { PetSoftware3D, PetSoftwareState } from './PetSoftware3D';
import { PetWorld, petWorldBackdrop } from './PetWorld';

// Portraits are immutable document assets (including in undo, backups, and Forms).
// The filename encodes the renderer revision as well as the appearance.
const pendingPortraits: Map<string, Promise<string>> = new Map();
const pendingClockPairs: Map<string, Promise<PetClockSpaceFiles>> = new Map();
const verifiedFiles: Set<string> = new Set();
let nextPetTraceId:number=1;

// Single serial background queue so all CPU 3D rasterization + PNG encoding runs 100% off the UI thread
// while reusing a single cached PetSoftware3D instance inside the worker isolate (no duplicate GLB parsing).
let petRenderRunner: taskpool.SequenceRunner | undefined;
function getPetRenderRunner(): taskpool.SequenceRunner {
  if (!petRenderRunner) {
    petRenderRunner = new taskpool.SequenceRunner('pet_software_3d', taskpool.Priority.LOW);
  }
  return petRenderRunner;
}

interface PetRawAssetPack {
  glb: ArrayBuffer;
  tex0: ArrayBuffer;
  tex1: ArrayBuffer;
  tex2: ArrayBuffer;
  norm0: ArrayBuffer;
  norm1: ArrayBuffer;
  norm2: ArrayBuffer;
}

let cachedAssetPack: Promise<PetRawAssetPack> | undefined;
let assetEvictTimer: number = -1;
const skyRawCache: Map<string, ArrayBuffer> = new Map();

function scheduleAssetPackEviction(): void {
  if (assetEvictTimer >= 0) clearTimeout(assetEvictTimer);
  // Release the ~8 MB raw GLB + JPEG buffers on the main thread once all pet render jobs settle.
  // Always reload cleanly on demand because TaskPool SequenceRunner may dispatch across multiple worker threads.
  assetEvictTimer = setTimeout((): void => {
    assetEvictTimer = -1;
    if (pendingPortraits.size === 0 && pendingClockPairs.size === 0) {
      cachedAssetPack = undefined;
      skyRawCache.clear();
    }
  }, 15000);
}

function toArrayBuffer(bytes: Uint8Array): ArrayBuffer {
  const copy = new Uint8Array(bytes.byteLength);
  copy.set(bytes);
  return copy.buffer as ArrayBuffer;
}

function loadAssetPack(resources: resourceManager.ResourceManager): Promise<PetRawAssetPack> {
  if (!cachedAssetPack) {
    cachedAssetPack = (async (): Promise<PetRawAssetPack> => {
      const results = await Promise.all([
        resources.getRawFileContent('pet3d/xiaotie_space.glb'),
        resources.getRawFileContent('pet3d/tex_clay.jpg'),
        resources.getRawFileContent('pet3d/tex_felt.jpg'),
        resources.getRawFileContent('pet3d/tex_ceramic.jpg'),
        resources.getRawFileContent('pet3d/norm_clay.jpg'),
        resources.getRawFileContent('pet3d/norm_felt.jpg'),
        resources.getRawFileContent('pet3d/norm_ceramic.jpg')
      ]);
      return {
        glb: toArrayBuffer(results[0]),
        tex0: toArrayBuffer(results[1]),
        tex1: toArrayBuffer(results[2]),
        tex2: toArrayBuffer(results[3]),
        norm0: toArrayBuffer(results[4]),
        norm1: toArrayBuffer(results[5]),
        norm2: toArrayBuffer(results[6])
      };
    })().catch((err: Error): PetRawAssetPack => {
      cachedAssetPack = undefined;
      throw err;
    });
  }
  return cachedAssetPack;
}

async function loadSkyRawBytes(resources: resourceManager.ResourceManager, world: PetWorld, dark: boolean): Promise<ArrayBuffer> {
  if (world === 'room') return new ArrayBuffer(0);
  const key = world + '_' + (dark ? 'n' : 'd');
  const existing = skyRawCache.get(key);
  if (existing) return existing;
  try {
    const bytes = await resources.getRawFileContent('pet3d/sky_' + world + '_' + (dark ? 'night' : 'day') + '.jpg');
    const buf = toArrayBuffer(bytes);
    skyRawCache.set(key, buf);
    return buf;
  } catch (_) {
    return new ArrayBuffer(0);
  }
}

function fileExistsCached(path: string): boolean {
  if (verifiedFiles.has(path)) return true;
  if (fileIo.accessSync(path)) {
    verifiedFiles.add(path);
    return true;
  }
  return false;
}

@Concurrent
async function renderPortraitWorker(
  glbBuf: ArrayBuffer,
  tex0: ArrayBuffer,
  tex1: ArrayBuffer,
  tex2: ArrayBuffer,
  norm0: ArrayBuffer,
  norm1: ArrayBuffer,
  norm2: ArrayBuffer,
  stateJson: string,
  path: string,
  pose: string
): Promise<string> {
  const state = JSON.parse(stateJson) as PetSoftwareState;
  const poseId = pose as PetPortraitPose;
  const targetSize: number = poseId === 'rest' ? 320 : 256;
  const renderSize: number = Math.round(targetSize * 1.5);
  const portrait = await PetSoftware3D.renderFramedPortraitFromBuffers(
    glbBuf, [tex0, tex1, tex2], [norm0, norm1, norm2], state, renderSize, poseId
  );
  const packer = image.createImagePacker();
  const temp = path + '.' + Date.now() + '_' + Math.random().toString(36).slice(2) + '.tmp';
  try {
    const ratio: number = targetSize / renderSize;
    await portrait.pixelMap.scale(ratio, ratio, image.AntiAliasingLevel.HIGH);
    const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
    try {
      await packer.packToFile(portrait.pixelMap, file.fd, { format: 'image/png', quality: 100 });
    } finally {
      await fileIo.close(file);
    }
    await fileIo.rename(temp, path);
    return 'file://' + path;
  } finally {
    try { await fileIo.unlink(temp); } catch (_) {}
    try { await packer.release(); } catch (_) {}
    try { await portrait.pixelMap.release(); } catch (_) {}
  }
}

@Concurrent
async function renderClockSpaceWorker(
  glbBuf: ArrayBuffer,
  tex0: ArrayBuffer,
  tex1: ArrayBuffer,
  tex2: ArrayBuffer,
  norm0: ArrayBuffer,
  norm1: ArrayBuffer,
  norm2: ArrayBuffer,
  stateJson: string,
  bgPath: string,
  fgPath: string,
  vw: number,
  vh: number,
  fallbackR: number,
  fallbackG: number,
  fallbackB: number,
  skyJpgBuf: ArrayBuffer,
  backdropKey:string,
  includeBackdrop:boolean
): Promise<boolean> {
  const state = JSON.parse(stateJson) as PetSoftwareState;
  let skyPixels: Uint8Array | undefined = undefined;
  let skyStride: number = 0;
  if (skyJpgBuf.byteLength > 0) {
    let source: image.ImageSource | null = null;
    let sky: image.PixelMap | null = null;
    try {
      source = image.createImageSource(skyJpgBuf);
      sky = await source.createPixelMap({ desiredSize: { width: vw, height: vh }, desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
      const skySize = (await sky.getImageInfo()).size;
      if (skySize.width === vw && skySize.height === vh) {
        skyStride = sky.getBytesNumberPerRow();
        const raw = new ArrayBuffer(skyStride * vh);
        await sky.readPixelsToBuffer(raw);
        skyPixels = new Uint8Array(raw);
      }
    } catch (_) {}
    finally {
      if (sky) await sky.release().catch(() => {});
      if (source) await source.release().catch(() => {});
    }
  }
  const pair = await PetSoftware3D.renderClockSpacePairFromBuffers(
    glbBuf, [tex0, tex1, tex2], [norm0, norm1, norm2], state, vw, vh, [fallbackR, fallbackG, fallbackB], skyPixels, skyStride,backdropKey,includeBackdrop
  );
  const writeMap = async (pixel: image.PixelMap, dest: string): Promise<void> => {
    const packer = image.createImagePacker();
    const temp = dest + '.' + Date.now() + '_' + Math.random().toString(36).slice(2) + '.tmp';
    try {
      const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
      try {
        await packer.packToFile(pixel, file.fd, { format: 'image/png', quality: 100 });
        await fileIo.fsync(file.fd);
      } finally {
        await fileIo.close(file);
      }
      await fileIo.rename(temp, dest);
    } finally {
      try { await fileIo.unlink(temp); } catch (_) {}
      try { await packer.release(); } catch (_) {}
    }
  };
  try {
    if(pair.backdrop)await writeMap(pair.backdrop, bgPath);
    await writeMap(pair.foreground, fgPath);
    return true;
  } finally {
    try { await pair.backdrop?.release(); } catch (_) {}
    try { await pair.foreground.release(); } catch (_) {}
  }
}

async function writePortrait(resources: resourceManager.ResourceManager, path: string, state: PetSoftwareState, pose: PetPortraitPose): Promise<string> {
  const pack = await loadAssetPack(resources);
  const task = new taskpool.Task(
    renderPortraitWorker,
    pack.glb, pack.tex0, pack.tex1, pack.tex2, pack.norm0, pack.norm1, pack.norm2,
    JSON.stringify(state), path, pose
  );
  task.setTransferList([]);
  const uri = await getPetRenderRunner().execute(task) as string;
  verifiedFiles.add(path);
  scheduleAssetPackEviction();
  return uri;
}

export async function ensurePetPortraitFile(resources: resourceManager.ResourceManager, filesDir: string,
  profile: PetProfile, pose: PetPortraitPose = 'rest'): Promise<string> {
  const key = [profile.species, profile.paletteId, profile.materialId, profile.hat, profile.eyewear].join('_');
  const path = filesDir + '/' + petPortraitFileName(profile.eyewear==='shades'?key+'_rev2':key, pose);
  const pending = pendingPortraits.get(path);
  if (pending) return pending;
  if (fileExistsCached(path)) return 'file://' + path;
  const state: PetSoftwareState = {
    species: profile.species, materialId: profile.materialId, color: petStageSwatch(profile.paletteId).color,
    hat: profile.hat, eyewear: profile.eyewear, showLamp: false, showPlant: false, showVinyl: false, lampOn: false, darkMode: false
  };
  const job = writePortrait(resources, path, state, pose);
  pendingPortraits.set(path, job);
  try { return await job; } finally { pendingPortraits.delete(path); }
}

export async function ensurePetPoseAssets(resources: resourceManager.ResourceManager, filesDir: string,
  profile: PetProfile, poses: PetPortraitPose[], shouldAbort?: () => boolean): Promise<PetPoseAsset[]> {
  const assets: PetPoseAsset[] = [];
  for (const pose of poses) {
    if (shouldAbort && shouldAbort()) break;
    const src = await ensurePetPortraitFile(resources, filesDir, profile, pose).catch((): string => '');
    if (src) assets.push({ pose: pose, src: src });
  }
  return assets;
}

export function petRoomSystemDark(resources: resourceManager.ResourceManager, fallback: boolean): boolean {
  // SDK resourceManager.ColorMode: DARK = 0, LIGHT = 1.
  const darkModeValue = 0;
  try { return resources.getConfigurationSync().colorMode === darkModeValue; }
  catch (_) { return fallback; }
}

export async function ensurePetClockSpaceFiles(resources: resourceManager.ResourceManager, filesDir: string,
  profile: PetProfile, darkMode: boolean, wide: boolean): Promise<PetClockSpaceFiles> {
  const effectiveDark = profile.roomLighting === 'night' ? true : profile.roomLighting === 'day' ? false : darkMode;
  const effectiveLamp = profile.lampConfigured ? profile.lampOn : effectiveDark;
  const shape=wide?'_w':'_s';
  const backdropKey=petClockBackdropKey(profile,darkMode)+shape;
  const key=petClockRoomKey(profile,darkMode)+shape;
  const bgPath=filesDir+'/pet_clock_bg_v8_'+backdropKey+'.png';
  const fgPath=filesDir+'/pet_clock_fg_v8_'+key+'.png';
  const pending=pendingClockPairs.get(fgPath);
  if(pending)return pending;
  if(fileExistsCached(bgPath)&&fileExistsCached(fgPath)){
    return {backdrop:'file://'+bgPath,foreground:'file://'+fgPath};
  }
  const state: PetSoftwareState = {
    species: profile.species,
    materialId: profile.materialId,
    color: petStageSwatch(profile.paletteId).color,
    hat: profile.hat,
    eyewear: profile.eyewear,
    showLamp: profile.world==='room'&&profile.lampVisible,
    showPlant: profile.world==='room'&&profile.plantVisible,
    showVinyl: profile.world==='room'&&profile.vinylVisible,
    showRoomDetails: profile.world!=='room'||profile.roomDetailsVisible,
    lampOn: effectiveLamp,
    darkMode: effectiveDark,
    world: profile.world,
    worldDecor: profile.world === 'beach' ? profile.beachDecor : profile.glasshouseDecor,
    beachPlay: profile.beachPlay
  };
  const job = (async (): Promise<PetClockSpaceFiles> => {
    const w = wide ? 640 : 384;
    const h = wide ? 320 : 384;
    const color = petWorldBackdrop(profile.world, effectiveDark);
    const fr = parseInt(color.slice(1, 3), 16);
    const fg = parseInt(color.slice(3, 5), 16);
    const fb = parseInt(color.slice(5, 7), 16);
    const pack = await loadAssetPack(resources);
    const includeBackdrop=!fileExistsCached(bgPath);
    const skyJpg=includeBackdrop?await loadSkyRawBytes(resources,profile.world,effectiveDark):new ArrayBuffer(0);
    const task = new taskpool.Task(
      renderClockSpaceWorker,
      pack.glb, pack.tex0, pack.tex1, pack.tex2, pack.norm0, pack.norm1, pack.norm2,
      JSON.stringify(state), bgPath, fgPath, w, h, fr, fg, fb, skyJpg,backdropKey,includeBackdrop
    );
    task.setTransferList([]);
    const traceName=includeBackdrop?'Fridge.PetClock.RoomAndActor':'Fridge.PetClock.Actor';
    const traceId=nextPetTraceId++;
    hiTraceMeter.startTrace(traceName,traceId);
    try{await getPetRenderRunner().execute(task);}
    finally{hiTraceMeter.finishTrace(traceName,traceId);scheduleAssetPackEviction();}
    verifiedFiles.add(bgPath);
    verifiedFiles.add(fgPath);
    return { backdrop: 'file://' + bgPath, foreground: 'file://' + fgPath };
  })();
  pendingClockPairs.set(fgPath, job);
  try { return await job; } finally { pendingClockPairs.delete(fgPath); }
}

/** Only abandoned staging files are unconditionally disposable. Final PNGs
 * can still be referenced by a saved card, undo or a previous Form delivery. */
export async function prunePetRenderTemps(filesDir:string,now:number=Date.now()):Promise<void>{
  const names=await fileIo.listFile(filesDir);
  for(const name of names){
    if(!/^pet_(portrait_|clock_(bg|fg)_v)[a-z0-9_-]+\.png(?:\.[a-z0-9_]+)?\.tmp$/.test(name))continue;
    const path=filesDir+'/'+name;
    try{
      const stat=await fileIo.stat(path);
      if(stat.isFile()&&now-stat.mtime*1000>86400000)await fileIo.unlink(path);
    }catch(_){}
  }
}
