import { petStageSwatch } from './PetStagePalette';
import { PetPoseAsset, PetPortraitPose, petPortraitFileName } from './PetTemplatePerformance';
import { resourceManager } from '@kit.LocalizationKit';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { PetProfile } from './PetProfile';
import { PetSoftware3D, PetSoftwareState } from './PetSoftware3D';

// Portraits are immutable document assets (including in undo, backups, and Forms).
// The filename encodes the renderer revision as well as the appearance.
const pendingPortraits: Map<string, Promise<string>> = new Map();

async function writePortrait(resources: resourceManager.ResourceManager, path: string, state: PetSoftwareState, pose: PetPortraitPose): Promise<string> {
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
  if (fileIo.accessSync(path)) return 'file://' + path;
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
    const cached = fileIo.accessSync(filesDir + '/' + petPortraitFileName(key, pose));
    const src = await ensurePetPortraitFile(resources, filesDir, profile, pose).catch((): string => '');
    if (src) assets.push({ pose: pose, src: src });
    if (!cached) {
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 16); });
    }
  }
  return assets;
}
