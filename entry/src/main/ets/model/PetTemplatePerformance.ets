import { CanvasElement } from './CardSchema';
import { PetBehaviorState, resolveWeatherPetState } from './PetStateMachine';

export type PetPortraitPose = PetBehaviorState;

export function petPortraitFileName(key: string, pose: PetPortraitPose): string {
  return 'pet_portrait_v9_' + (pose === 'rest' ? '' : pose + '_') + key + '.png';
}

export function isLocalPetPortrait(src: string): boolean {
  const file = src.slice(src.lastIndexOf('/') + 1);
  return src.startsWith('file://') && /^pet_portrait_(?:v2_|v4_|v5_|v6_|v7_|v8_|v9_)?[a-z0-9_-]+\.png$/.test(file);
}

export const PET_COUNTDOWN_POSES: PetPortraitPose[] = ['peek', 'cheer', 'lookback'];
export const PET_WEATHER_POSES: PetPortraitPose[] = ['lounge', 'cloudsun', 'stretch', 'shelter', 'shiver', 'moon'];
export const PET_WIDGET_POSES: PetPortraitPose[] = ['peek', 'cheer', 'lookback', 'sleep', 'lounge', 'cloudsun', 'stretch', 'shelter', 'shiver', 'moon'];
const PET_COURSE_POSES: PetPortraitPose[] = ['peek', 'cheer'];
const PET_BATTERY_POSES: PetPortraitPose[] = ['cheer', 'lookback', 'sleep'];
const PET_CLOCK_POSES: PetPortraitPose[] = ['sleep'];
export function petTemplatePoses(id: string): PetPortraitPose[] {
  return id === 'pet-countdown' ? PET_COUNTDOWN_POSES : id === 'pet-timetable' ? PET_COURSE_POSES :
    id === 'pet-battery' ? PET_BATTERY_POSES : id === 'pet-depth-clock' ? PET_CLOCK_POSES :
    id === 'pet-weather' ? PET_WEATHER_POSES : [];
}

export function petWeatherPerformance(condition: string, celsius: number, hour: number, hasSnapshot: boolean): PetPerformance {
  const resolved = resolveWeatherPetState(condition, celsius, hour, hasSnapshot);
  const reading = hasSnapshot && Number.isFinite(celsius) ? String(Math.round(celsius)) + '°' : '—';
  return { pose: resolved.state, line: resolved.line, readout: reading };
}

export function petBatteryFace(level: number, charging: boolean, full: boolean, stale: boolean): PetPortraitPose {
  return stale || level < 0 ? 'rest' : full ? 'lookback' : charging ? 'cheer' : level <= 20 ? 'sleep' : 'rest';
}

export interface PetPerformance {
  pose: PetPortraitPose;
  line: string;
  readout: string;
}

export interface PetPoseAsset {
  pose: PetPortraitPose;
  src: string;
}

export function petPosePrefix(pose: PetPortraitPose): string { return 'pet-pose-' + pose + ':'; }

export function petPoseSource(elements: CanvasElement[], pose: PetPortraitPose): string {
  if (pose === 'rest') return '';
  return elements.find(el => el.kind === 'image' && el.text === petPosePrefix(pose))?.src ?? '';
}

export function petCountdownPerformance(days: number | null): PetPerformance {
  if (days === null) return { pose: 'peek', line: '还没设日期', readout: '—' };
  const reading = String(Math.abs(days));
  if (days === 0) return { pose: 'cheer', line: '就是今天', readout: reading };
  if (days === 1) return { pose: 'peek', line: '明天就到', readout: reading };
  if (days === -1) return { pose: 'lookback', line: '就是昨天', readout: reading };
  if (days < 0) return { pose: 'lookback', line: '天前', readout: reading };
  return { pose: 'peek', line: '天后', readout: reading };
}


// The short readout frees one or two glyph widths; move the whole lockup, not just the number.
export function petDuetOffset(id: string, wide: boolean, reading: string): number {
  if (id === 'pet-countdown') {
    if (reading.length === 1) return wide ? 29 : 35;
    if (reading.length === 2) return wide ? 11 : 13;
  }
  return 0;
}
