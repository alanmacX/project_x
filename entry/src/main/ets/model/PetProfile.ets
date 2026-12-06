import { PetWorld, PET_WORLD_ALL, normalizePetWorldDecor, PET_BEACH_DEFAULT, normalizeBeachPlay } from './PetWorld';
import { LibraryPreferences } from './LibraryStorage';

export const PET_STORAGE_KEY: string = 'fridge_pet_profile_v1';

export type PetRoomLighting = 'system' | 'day' | 'night';
export type PetSpecies = 'mochi-cat' | 'cloud-bunny' | 'matcha-frog' | 'star-puff';
export type PetAction = 'idle' | 'happy' | 'sleep' | 'eat' | 'wave' | 'vibe' | 'peek';
export type PetHat = 'none' | 'sprout' | 'beret' | 'headphones' | 'crown' | 'ribbon' | 'halo' | 'bunny';
export type PetEyewear = 'none' | 'round-glasses' | 'shades' | 'blush-star';
export type PetHeld = 'none' | 'coffee' | 'vinyl' | 'fish' | 'book' | 'sparkle';

export interface PetPalette {
  id: string;
  label: string;
  body: string;
  accent: string;
  cheek: string;
  ink: string;
}

export interface PetPoseFrame {
  scaleX: number;
  scaleY: number;
  translateY: number;
  rotateDeg: number;
  eyeState: 'open' | 'blink' | 'happy' | 'sleep';
  mouthState: 'smile' | 'open' | 'o' | 'sleep';
  particle: string;
  durationMs: number;
}

export type PetBondEvent = 'canvas_create' | 'canvas_customize' | 'pet_embed' | 'widget_tap' | 'daily_visit';

export class PetProfile {
  id: string = 'companion_xiaotie';
  name: string = '小贴';
  species: PetSpecies = 'mochi-cat';
  paletteId: string = 'cream-apricot';
  materialId: string = 'clay';
  hat: PetHat = 'none';
  eyewear: PetEyewear = 'none';
  held: PetHeld = 'none';
  action: PetAction = 'idle';
  lampVisible: boolean = true;
  plantVisible: boolean = true;
  vinylVisible: boolean = true;
  roomDetailsVisible: boolean = true;
  lampOn: boolean = false;
  lampConfigured: boolean = false;
  world: PetWorld = 'room';
  beachDecor: number = PET_WORLD_ALL;
  beachPlay: number = PET_BEACH_DEFAULT;
  glasshouseDecor: number = PET_WORLD_ALL;
  roomLighting: PetRoomLighting = 'system';
  framePhotoId: string = '';
  framePhotoIds: string[] = [];
  frameShuffle: boolean = false;
  affection: number = 28;
  xp: number = 120;
  level: number = 2;
  craftedCanvases: number = 1;
  streakDays: number = 1;
  recentMemory: string = '刚贴到你的冰箱门上，期待一起布置第一张画布';
  lastFedAt: number = 0;
  lastPettedAt: number = 0;
  createdAt: number = 0;
}

export class PetPlacement {
  enabled: boolean = false;
  /** Normalized position [0..1] on the canvas */
  x: number = 0.78;
  y: number = 0.78;
  scale: number = 1.0;
  /** Optional dock anchor: free | bottom-right | bottom-left | top-peek */
  anchor: string = 'bottom-right';
  /** Action override; empty = context-aware auto action */
  actionOverride: string = '';
}

export const PET_SPECIES_LIST: PetSpecies[] = ['mochi-cat', 'cloud-bunny', 'matcha-frog', 'star-puff'];

export const PET_PALETTES: PetPalette[] = [
  { id: 'cream-apricot', label: '陶瓷白', body: '#F4F1EA', accent: '#D8D2C5', cheek: '#E8B8A8', ink: '#1B1C1E' },
  { id: 'taro-milk', label: '克莱因蓝', body: '#3B66F5', accent: '#7CA0FF', cheek: '#8FB2FF', ink: '#FFFFFF' },
  { id: 'matcha-oat', label: '鼠尾草', body: '#669478', accent: '#9AC5AA', cheek: '#A6CFB5', ink: '#FFFFFF' },
  { id: 'sesame-latte', label: '曜石黑', body: '#232529', accent: '#525760', cheek: '#636873', ink: '#F7F8FA' },
  { id: 'cocoa-toast', label: '暖陶橘', body: '#E4684B', accent: '#F49A82', cheek: '#F5A58E', ink: '#FFFFFF' }
];

export function petPaletteById(id: string): PetPalette {
  const found = PET_PALETTES.find((item: PetPalette): boolean => item.id === id);
  return found ?? PET_PALETTES[0];
}

export function normalizePetProfile(raw: Partial<PetProfile> | null | undefined, now: number = Date.now()): PetProfile {
  const profile = new PetProfile();
  if (!raw) {
    profile.createdAt = now;
    return profile;
  }
  if (typeof raw.id === 'string' && raw.id.length > 0) profile.id = raw.id;
  if (typeof raw.name === 'string' && raw.name.trim().length > 0) profile.name = raw.name.trim().slice(0, 12);
  if (raw.species === 'mochi-cat' || raw.species === 'cloud-bunny' || raw.species === 'matcha-frog' || raw.species === 'star-puff') {
    profile.species = raw.species;
  }
  if (typeof raw.paletteId === 'string' && PET_PALETTES.some((p: PetPalette): boolean => p.id === raw.paletteId)) {
    profile.paletteId = raw.paletteId;
  }
  if (raw.materialId === 'clay' || raw.materialId === 'felt' || raw.materialId === 'ceramic') {
    profile.materialId = raw.materialId;
  }
  if (raw.hat === 'none' || raw.hat === 'sprout' || raw.hat === 'beret' || raw.hat === 'headphones' || raw.hat === 'crown' || raw.hat === 'ribbon' || raw.hat === 'halo' || raw.hat === 'bunny') {
    profile.hat = raw.hat;
  }
  if (raw.eyewear === 'none' || raw.eyewear === 'round-glasses' || raw.eyewear === 'shades' || raw.eyewear === 'blush-star') {
    profile.eyewear = raw.eyewear;
  }
  if (raw.held === 'none' || raw.held === 'coffee' || raw.held === 'vinyl' || raw.held === 'fish' || raw.held === 'book' || raw.held === 'sparkle') {
    profile.held = raw.held;
  }
  if (raw.action === 'idle' || raw.action === 'happy' || raw.action === 'sleep' || raw.action === 'eat' || raw.action === 'wave' || raw.action === 'vibe' || raw.action === 'peek') {
    profile.action = raw.action;
  }
  profile.lampVisible = raw.lampVisible !== false;
  profile.plantVisible = raw.plantVisible !== false;
  profile.vinylVisible = raw.vinylVisible !== false;
  profile.roomDetailsVisible = raw.roomDetailsVisible !== false;
  profile.lampOn = raw.lampOn === true;
  profile.lampConfigured = raw.lampConfigured === true || profile.lampOn;
  if (raw.world === 'beach' || raw.world === 'glasshouse') profile.world=raw.world;
  profile.beachDecor=normalizePetWorldDecor(raw.beachDecor);
  profile.beachPlay=normalizeBeachPlay(raw.beachPlay);
  profile.glasshouseDecor=normalizePetWorldDecor(raw.glasshouseDecor);
  if (raw.roomLighting === 'day' || raw.roomLighting === 'night') profile.roomLighting = raw.roomLighting;
  profile.framePhotoId = typeof raw.framePhotoId === 'string' && /^\d{13}-\d{6}$/.test(raw.framePhotoId)
    ? raw.framePhotoId : '';
  const photos: string[] = [];
  if (profile.framePhotoId) photos.push(profile.framePhotoId);
  if (Array.isArray(raw.framePhotoIds)) {
    for (const id of raw.framePhotoIds.slice(0, 18)) {
      if (typeof id === 'string' && /^\d{13}-\d{6}$/.test(id) && !photos.includes(id) && photos.length < 12) photos.push(id);
    }
  }
  profile.framePhotoIds = photos;
  profile.framePhotoId = photos[0] ?? '';
  profile.frameShuffle = photos.length > 1 && raw.frameShuffle === true;
  profile.affection = typeof raw.affection === 'number' && Number.isFinite(raw.affection) ? Math.max(0, Math.min(999, Math.round(raw.affection))) : 28;
  profile.xp = typeof raw.xp === 'number' && Number.isFinite(raw.xp) ? Math.max(0, Math.round(raw.xp)) : 120;
  profile.level = Math.max(1, Math.min(10, Math.floor(profile.xp / 100) + 1));
  profile.craftedCanvases = typeof raw.craftedCanvases === 'number' && Number.isFinite(raw.craftedCanvases) ? Math.max(0, Math.round(raw.craftedCanvases)) : 1;
  profile.streakDays = typeof raw.streakDays === 'number' && Number.isFinite(raw.streakDays) ? Math.max(1, Math.round(raw.streakDays)) : 1;
  profile.recentMemory = typeof raw.recentMemory === 'string' && raw.recentMemory.length > 0 ? raw.recentMemory.slice(0, 64) : '刚贴到你的冰箱门上，期待一起布置新画布';
  profile.lastFedAt = typeof raw.lastFedAt === 'number' && Number.isFinite(raw.lastFedAt) ? raw.lastFedAt : 0;
  profile.lastPettedAt = typeof raw.lastPettedAt === 'number' && Number.isFinite(raw.lastPettedAt) ? raw.lastPettedAt : 0;
  profile.createdAt = typeof raw.createdAt === 'number' && raw.createdAt > 0 ? raw.createdAt : now;
  return profile;
}

export function normalizePetPlacement(raw: Partial<PetPlacement> | null | undefined): PetPlacement {
  const placement = new PetPlacement();
  if (!raw) return placement;
  placement.enabled = raw.enabled === true;
  if (typeof raw.x === 'number' && Number.isFinite(raw.x)) placement.x = Math.max(0.08, Math.min(0.92, raw.x));
  if (typeof raw.y === 'number' && Number.isFinite(raw.y)) placement.y = Math.max(0.08, Math.min(0.92, raw.y));
  if (typeof raw.scale === 'number' && Number.isFinite(raw.scale)) placement.scale = Math.max(0.6, Math.min(1.6, raw.scale));
  if (typeof raw.anchor === 'string' && raw.anchor.length > 0) placement.anchor = raw.anchor;
  if (typeof raw.actionOverride === 'string') placement.actionOverride = raw.actionOverride;
  return placement;
}

/** Resolve context-aware pet action based on time of day, recent interaction, and host capability. */
export function resolvePetAction(profile: PetProfile, hostCapability: string, now: number = Date.now(), override: string = ''): PetAction {
  if (override === 'idle' || override === 'happy' || override === 'sleep' || override === 'eat' || override === 'wave' || override === 'vibe' || override === 'peek') {
    return override;
  }
  if (profile.lastPettedAt > 0 && now - profile.lastPettedAt < 8000) return 'happy';
  if (profile.lastFedAt > 0 && now - profile.lastFedAt < 10000) return 'eat';
  const hour = new Date(now).getHours();
  if (hour >= 23 || hour < 6) return 'sleep';
  if (hostCapability === 'album') return 'vibe';
  if (hour >= 7 && hour <= 9) return 'wave';
  return profile.action;
}

/**
 * Deterministic 2-phase pose frame engineered for HarmonyOS ArkTS FormCard:
 * every transition uses durationMs <= 1200ms (within API 26 2000ms cap) and iterations = 1,
 * driven either by TextTimer 1s pulse or instant onClick tap.
 */
export function petPoseFrame(action: PetAction, phase: number): PetPoseFrame {
  const odd = (phase % 2) === 1;
  if (action === 'happy') {
    return odd
      ? { scaleX: 0.92, scaleY: 1.12, translateY: -8, rotateDeg: 4, eyeState: 'happy', mouthState: 'open', particle: '♥', durationMs: 360 }
      : { scaleX: 1.06, scaleY: 0.94, translateY: 1, rotateDeg: -3, eyeState: 'happy', mouthState: 'smile', particle: '✦', durationMs: 360 };
  }
  if (action === 'sleep') {
    return odd
      ? { scaleX: 1.04, scaleY: 0.95, translateY: 2, rotateDeg: -2, eyeState: 'sleep', mouthState: 'sleep', particle: 'zZ', durationMs: 900 }
      : { scaleX: 0.98, scaleY: 1.02, translateY: 0, rotateDeg: 0, eyeState: 'sleep', mouthState: 'sleep', particle: 'z', durationMs: 900 };
  }
  if (action === 'eat') {
    return odd
      ? { scaleX: 1.08, scaleY: 0.92, translateY: 1, rotateDeg: 2, eyeState: 'happy', mouthState: 'open', particle: '✧', durationMs: 420 }
      : { scaleX: 0.96, scaleY: 1.04, translateY: -2, rotateDeg: -2, eyeState: 'open', mouthState: 'o', particle: '·', durationMs: 420 };
  }
  if (action === 'wave') {
    return odd
      ? { scaleX: 1.0, scaleY: 1.03, translateY: -3, rotateDeg: 7, eyeState: 'happy', mouthState: 'smile', particle: '✦', durationMs: 480 }
      : { scaleX: 1.0, scaleY: 0.98, translateY: 0, rotateDeg: -5, eyeState: 'open', mouthState: 'smile', particle: '', durationMs: 480 };
  }
  if (action === 'vibe') {
    return odd
      ? { scaleX: 1.05, scaleY: 0.95, translateY: -4, rotateDeg: 6, eyeState: 'happy', mouthState: 'smile', particle: '♪', durationMs: 450 }
      : { scaleX: 0.97, scaleY: 1.04, translateY: 0, rotateDeg: -6, eyeState: 'open', mouthState: 'o', particle: '♫', durationMs: 450 };
  }
  if (action === 'peek') {
    return odd
      ? { scaleX: 1.0, scaleY: 1.04, translateY: -5, rotateDeg: 2, eyeState: 'open', mouthState: 'smile', particle: '', durationMs: 640 }
      : { scaleX: 1.02, scaleY: 0.97, translateY: 3, rotateDeg: -1, eyeState: 'blink', mouthState: 'smile', particle: '', durationMs: 640 };
  }
  return odd
    ? { scaleX: 1.03, scaleY: 0.97, translateY: 1, rotateDeg: 0, eyeState: phase % 6 === 5 ? 'blink' : 'open', mouthState: 'smile', particle: '', durationMs: 760 }
    : { scaleX: 0.99, scaleY: 1.02, translateY: -1, rotateDeg: 0, eyeState: 'open', mouthState: 'smile', particle: '', durationMs: 760 };
}

export function petBondStage(affection: number): string {
  if (affection >= 300) return '灵魂搭档';
  if (affection >= 160) return '贴心伙伴';
  if (affection >= 80) return '默契拍档';
  if (affection >= 35) return '熟悉同桌';
  return '初识邻居';
}

export function recordPetBondEvent(profile: PetProfile, event: PetBondEvent, now: number = Date.now()): PetProfile {
  const next = normalizePetProfile(profile, now);
  if (event === 'canvas_create') {
    next.affection = Math.min(999, next.affection + 5);
    next.xp += 18;
    next.craftedCanvases += 1;
    next.action = 'happy';
    next.recentMemory = '一起开辟了新画布，小贴开心得跳了起来';
  } else if (event === 'canvas_customize') {
    next.affection = Math.min(999, next.affection + 3);
    next.xp += 12;
    next.craftedCanvases += 1;
    next.action = 'vibe';
    next.recentMemory = '刚刚一起调整了画布模版与配色';
  } else if (event === 'pet_embed') {
    next.affection = Math.min(999, next.affection + 4);
    next.xp += 15;
    next.action = 'wave';
    next.recentMemory = '小贴成功贴上了你的桌面小组件';
  } else if (event === 'widget_tap') {
    next.affection = Math.min(999, next.affection + 2);
    next.xp += 8;
    next.lastPettedAt = now;
    next.action = 'happy';
    next.recentMemory = '在桌面上轻轻戳了戳小贴';
  } else {
    next.affection = Math.min(999, next.affection + 2);
    next.xp += 8;
    next.action = 'wave';
    next.recentMemory = '今天也准时来冰箱门前打招呼啦';
  }
  next.level = Math.max(1, Math.min(10, Math.floor(next.xp / 100) + 1));
  return next;
}

export function interactWithPet(profile: PetProfile, interaction: 'pet' | 'feed', now: number = Date.now()): PetProfile {
  return recordPetBondEvent(profile, interaction === 'feed' ? 'canvas_customize' : 'widget_tap', now);
}

export function petAppearanceKey(profile: PetProfile): string {
  return [profile.species, profile.paletteId, profile.materialId, profile.hat, profile.eyewear].join(':');
}

/** Only visible inputs affect the room, not the small actor in front of it. */
export function petClockBackdropKey(profile: PetProfile, darkMode: boolean): string {
  const dark=profile.roomLighting==='night'||(profile.roomLighting==='system'&&darkMode);
  const mode=dark?'n':'d';
  if(profile.world==='beach')return ['beach',mode,String(profile.beachDecor),String(profile.beachPlay)].join('_');
  if(profile.world==='glasshouse')return ['glasshouse',mode,String(profile.glasshouseDecor)].join('_');
  const lamp=profile.lampConfigured?profile.lampOn:dark;
  return ['room',mode,profile.lampVisible?(lamp?'l1':'l0'):'lx',
    profile.plantVisible?'p1':'p0',profile.vinylVisible?'v1':'v0',profile.roomDetailsVisible?'r1':'r0'].join('_');
}

export function petClockRoomKey(profile: PetProfile, darkMode: boolean): string {
  return petAppearanceKey(profile).replace(/:/g,'_')+'_'+petClockBackdropKey(profile,darkMode);
}

export async function loadPetProfile(prefs: LibraryPreferences): Promise<PetProfile> {
  const raw = await prefs.get(PET_STORAGE_KEY, '') as string;
  if (!raw) return normalizePetProfile(null);
  try {
    return normalizePetProfile(JSON.parse(raw) as Partial<PetProfile>);
  } catch (_) {
    return normalizePetProfile(null);
  }
}

export async function savePetProfile(prefs: LibraryPreferences, profile: PetProfile): Promise<void> {
  await prefs.put(PET_STORAGE_KEY, JSON.stringify(normalizePetProfile(profile)));
  await prefs.flush();
}

export function petBodyMesh(species: PetSpecies): string {
  if (species === 'star-puff') return 'Body_Star';
  return species === 'mochi-cat' ? 'Body_Orb' : 'Body_Pebble';
}
