import { PetClockSpaceFiles } from './PetAppearanceProjection';
import { petStageSwatch } from './PetStagePalette';
import { PetPoseAsset, PetPortraitPose, petPortraitFileName } from './PetTemplatePerformance';
import { resourceManager } from '@kit.LocalizationKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { PetProfile, petClockRoomKey } from './PetProfile';
import { PetSoftware3D, PetSoftwareState } from './PetSoftware3D';
import { PetWorld, petWorldBackdrop } from './PetWorld';

// Portraits are immutable document assets (including in undo, backups, and Forms).
// The filename encodes the renderer revision as well as the appearance.
const pendingPortraits: Map<string, Promise<string>> = new Map();
const verifiedFiles: Set<string> = new Set();

interface SkyBuffer {
  pixels: Uint8Array;
  stride: number;
}
const skyBufferCache: Map<string, SkyBuffer> = new Map();

function yieldFrame(): Promise<void> {
  return new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 16); });
}

function fileExistsCached(path: string): boolean {
  if (verifiedFiles.has(path)) return true;
  if (fileIo.accessSync(path)) {
    verifiedFiles.add(path);
    return true;
  }
  return false;
}

async function writePortrait(resources: resourceManager.ResourceManager, path: string, state: PetSoftwareState, pose: PetPortraitPose): Promise<string> {
  // Yield a frame before software 3D rasterization so UI animations stay responsive.
  await yieldFrame();
  // 1.5x supersampled render + HarmonyOS native ImageKit HIGH anti-aliasing downscale
  const targetSize: number = pose === 'rest' ? 320 : 256;
  const renderSize: number = Math.round(targetSize * 1.5);
  const portrait = await PetSoftware3D.renderFramedPortrait(resources, state, renderSize, pose);
  const packer = image.createImagePacker();
  const temp = path + '.tmp';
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
    verifiedFiles.add(path);
    return 'file://' + path;
  } finally {
    try { await fileIo.unlink(temp); } catch (_) {}
    try { await packer.release(); } catch (_) {}
    try { await portrait.pixelMap.release(); } catch (_) {}
  }
}

export async function ensurePetPortraitFile(resources: resourceManager.ResourceManager, filesDir: string,
  profile: PetProfile, pose: PetPortraitPose = 'rest'): Promise<string> {
  const key = [profile.species, profile.paletteId, profile.materialId, profile.hat, profile.eyewear].join('_');
  const path = filesDir + '/' + petPortraitFileName(key, pose);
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
  const key = [profile.species, profile.paletteId, profile.materialId, profile.hat, profile.eyewear].join('_');
  for (const pose of poses) {
    if (shouldAbort && shouldAbort()) break;
    const cached = fileExistsCached(filesDir + '/' + petPortraitFileName(key, pose));
    const src = await ensurePetPortraitFile(resources, filesDir, profile, pose).catch((): string => '');
    if (src) assets.push({ pose: pose, src: src });
    if (!cached) {
      await yieldFrame();
    }
  }
  return assets;
}

export function petRoomSystemDark(resources: resourceManager.ResourceManager, fallback: boolean): boolean {
  // SDK resourceManager.ColorMode: DARK = 0, LIGHT = 1.
  const darkModeValue = 0;
  try { return resources.getConfigurationSync().colorMode === darkModeValue; }
  catch (_) { return fallback; }
}

async function loadSkyBuffer(resources: resourceManager.ResourceManager, world: PetWorld, dark: boolean,
  w: number, h: number): Promise<SkyBuffer | undefined> {
  if (world === 'room') return undefined;
  const cacheKey = world + '_' + (dark ? 'n' : 'd') + '_' + String(w) + 'x' + String(h);
  const existing = skyBufferCache.get(cacheKey);
  if (existing) return existing;
  let sky: image.PixelMap | null = null;
  let source: image.ImageSource | null = null;
  try {
    const asset = 'pet3d/sky_' + world + '_' + (dark ? 'night' : 'day') + '.jpg';
    const bytes = await resources.getRawFileContent(asset);
    source = image.createImageSource(bytes.slice().buffer as ArrayBuffer);
    sky = await source.createPixelMap({ desiredSize: { width: w, height: h }, desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
    const skySize = (await sky.getImageInfo()).size;
    if (skySize.width === w && skySize.height === h) {
      const stride = sky.getBytesNumberPerRow();
      const raw = new ArrayBuffer(stride * h);
      await sky.readPixelsToBuffer(raw);
      const result: SkyBuffer = { pixels: new Uint8Array(raw), stride: stride };
      if (skyBufferCache.size >= 8) {
        let oldest: string = '';
        skyBufferCache.forEach((_v: SkyBuffer, k: string): void => { if (!oldest) oldest = k; });
        if (oldest) skyBufferCache.delete(oldest);
      }
      skyBufferCache.set(cacheKey, result);
      return result;
    }
  } catch (_) { /* A missing sky asset still has the Pet Space environment color. */ }
  finally {
    if (sky) await sky.release().catch(() => {});
    if (source) await source.release().catch(() => {});
  }
  return undefined;
}

const pendingClockPairs: Map<string, Promise<PetClockSpaceFiles>> = new Map();

export async function ensurePetClockSpaceFiles(resources: resourceManager.ResourceManager, filesDir: string,
  profile: PetProfile, darkMode: boolean, wide: boolean): Promise<PetClockSpaceFiles> {
  const effectiveDark = profile.roomLighting === 'night' ? true : profile.roomLighting === 'day' ? false : darkMode;
  const effectiveLamp = profile.lampConfigured ? profile.lampOn : effectiveDark;
  const key = petClockRoomKey(profile, darkMode) + (wide ? '_w' : '_s');
  const bgPath = filesDir + '/pet_clock_bg_v7_' + key + '.png';
  const fgPath = filesDir + '/pet_clock_fg_v7_' + key + '.png';
  const pending = pendingClockPairs.get(key);
  if (pending) return pending;
  if (fileExistsCached(bgPath) && fileExistsCached(fgPath)) {
    return { backdrop: 'file://' + bgPath, foreground: 'file://' + fgPath };
  }
  const state: PetSoftwareState = {
    species: profile.species,
    materialId: profile.materialId,
    color: petStageSwatch(profile.paletteId).color,
    hat: profile.hat,
    eyewear: profile.eyewear,
    showLamp: profile.lampVisible,
    showPlant: profile.plantVisible,
    showVinyl: profile.vinylVisible,
    showRoomDetails: profile.roomDetailsVisible,
    lampOn: effectiveLamp,
    darkMode: effectiveDark,
    world: profile.world,
    worldDecor: profile.world === 'beach' ? profile.beachDecor : profile.glasshouseDecor,
    beachPlay: profile.beachPlay
  };
  const writeMap = async (pixel: image.PixelMap, dest: string): Promise<void> => {
    const packer = image.createImagePacker();
    const temp = dest + '.tmp';
    try {
      const file = await fileIo.open(temp, fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
      try {
        await packer.packToFile(pixel, file.fd, { format: 'image/png', quality: 100 });
      } finally {
        await fileIo.close(file);
      }
      await fileIo.rename(temp, dest);
      verifiedFiles.add(dest);
    } finally {
      try { await fileIo.unlink(temp); } catch (_) {}
      try { await packer.release(); } catch (_) {}
    }
  };
  const job = (async (): Promise<PetClockSpaceFiles> => {
    // 384x384 (square) / 640x320 (wide) is >2x widget density while cutting raster & encode work by ~50%.
    const w = wide ? 640 : 384;
    const h = wide ? 320 : 384;
    const color = petWorldBackdrop(profile.world, effectiveDark);
    const fallbackRgb = [parseInt(color.slice(1, 3), 16), parseInt(color.slice(3, 5), 16), parseInt(color.slice(5, 7), 16)];
    const sky = await loadSkyBuffer(resources, profile.world, effectiveDark, w, h);
    await yieldFrame();
    const pair = await PetSoftware3D.renderClockSpacePair(resources, state, w, h, fallbackRgb, sky?.pixels, sky?.stride ?? 0);
    try {
      await writeMap(pair.backdrop, bgPath);
      await yieldFrame();
      await writeMap(pair.foreground, fgPath);
      return { backdrop: 'file://' + bgPath, foreground: 'file://' + fgPath };
    } finally {
      try { await pair.backdrop.release(); } catch (_) {}
      try { await pair.foreground.release(); } catch (_) {}
    }
  })();
  pendingClockPairs.set(key, job);
  try { return await job; } finally { pendingClockPairs.delete(key); }
}
