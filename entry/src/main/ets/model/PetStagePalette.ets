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

/** Older portraits encode the same swatch in their filename; new documents also carry it across imports. */
export function petPortraitTint(src: string, stored: string = ''): string {
  if (/^#[0-9a-f]{6}$/i.test(stored)) return stored;
  const file = src.slice(src.lastIndexOf('/') + 1);
  if (!file.startsWith('pet_portrait_')) return '';
  return PET_STAGE_SWATCHES.find(swatch => file.includes('_' + swatch.id + '_'))?.color ?? '';
}
