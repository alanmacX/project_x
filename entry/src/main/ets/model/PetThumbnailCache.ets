import { resourceManager } from '@kit.LocalizationKit';
import { PetProfile } from './PetProfile';
import { PetRenderedPortrait, PetSoftware3D, PetSoftwareState } from './PetSoftware3D';

export interface PetStageSwatch {
  id: string;
  label: string;
  color: string;
}

export const PET_STAGE_SWATCHES: PetStageSwatch[] = [
  { id: 'cream-apricot', label: '奶油杏', color: '#EEEADF' },
  { id: 'taro-milk', label: '芋奶蓝', color: '#9AA8BC' },
  { id: 'matcha-oat', label: '抹茶燕麦', color: '#A5AD93' },
  { id: 'sesame-latte', label: '芝麻拿铁', color: '#777477' },
  { id: 'cocoa-toast', label: '可可吐司', color: '#C58D77' }
];

export function petStageSwatch(id: string): PetStageSwatch {
  return PET_STAGE_SWATCHES.find((swatch: PetStageSwatch): boolean => swatch.id === id) ?? PET_STAGE_SWATCHES[0];
}

export class PetThumbnailCache {
  private static portraits: Map<string, PetRenderedPortrait> = new Map();
  private static pending: Map<string, Promise<PetRenderedPortrait>> = new Map();

  static signature(profile: PetProfile): string {
    return [profile.species, profile.paletteId, profile.materialId, profile.hat, profile.eyewear].join(':');
  }

  static peek(profile: PetProfile): PetRenderedPortrait | undefined {
    const key = PetThumbnailCache.signature(profile);
    const portrait = PetThumbnailCache.portraits.get(key);
    if (portrait) {
      PetThumbnailCache.portraits.delete(key);
      PetThumbnailCache.portraits.set(key, portrait);
    }
    return portrait;
  }

  static async get(resources: resourceManager.ResourceManager, profile: PetProfile): Promise<PetRenderedPortrait> {
    const key = PetThumbnailCache.signature(profile);
    const cached = PetThumbnailCache.peek(profile);
    if (cached) return cached;
    const pending = PetThumbnailCache.pending.get(key);
    if (pending) return pending;
    const state: PetSoftwareState = {
      species: profile.species, materialId: profile.materialId, color: petStageSwatch(profile.paletteId).color,
      hat: profile.hat, eyewear: profile.eyewear, showLamp: false, showPlant: false, showVinyl: false, lampOn: false, darkMode: false
    };
    const job = PetSoftware3D.renderFramedPortrait(resources, state, 320);
    PetThumbnailCache.pending.set(key, job);
    try {
      const portrait = await job;
      const entries = PetThumbnailCache.portraits;
      entries.set(key, portrait);
      if (entries.size > 16) {
        // An Image may still hold an evicted PixelMap; don't release it out from under the view.
        const oldest = entries.keys().next();
        if (!oldest.done) entries.delete(oldest.value);
      }
      AppStorage.setOrCreate('pet3dThumbVersion', (AppStorage.get<number>('pet3dThumbVersion') ?? 0) + 1);
      return portrait;
    } finally {
      PetThumbnailCache.pending.delete(key);
    }
  }
}
