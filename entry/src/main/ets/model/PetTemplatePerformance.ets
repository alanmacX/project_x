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

/** Generated projections are never user-owned library entries. */
export function isGeneratedPetArtwork(src:string):boolean {
  if(!src)return false;
  const file=src.slice(src.lastIndexOf('/')+1);
  return isLocalPetPortrait(src)||(src.startsWith('file://')&&/^pet_clock_(?:bg|fg)_v[0-9]+_[a-z0-9_-]+\.png$/.test(file));
}

export const PET_COUNTDOWN_POSES: PetPortraitPose[] = ['peek', 'cheer', 'lookback'];
export const PET_WEATHER_POSES: PetPortraitPose[] = ['lounge', 'cloudsun', 'stretch', 'shelter', 'shiver', 'moon'];
export const PET_WIDGET_POSES: PetPortraitPose[] = ['peek', 'cheer', 'lookback', 'sleep', 'stretch', 'wave'];
const PET_COURSE_POSES: PetPortraitPose[] = ['cheer', 'sleep'];
const PET_BATTERY_POSES: PetPortraitPose[] = ['cheer', 'lookback', 'sleep', 'stretch'];
const PET_CLOCK_POSES: PetPortraitPose[] = ['sleep', 'stretch', 'wave'];
export function petTemplatePoses(id: string): PetPortraitPose[] {
  return id === 'pet-countdown' ? PET_COUNTDOWN_POSES : id === 'pet-timetable' ? PET_COURSE_POSES :
    id === 'pet-battery' ? PET_BATTERY_POSES : id === 'pet-depth-clock' ? PET_CLOCK_POSES :
    id === 'pet-weather' ? ['cheer'] : [];
}

export function petWeatherPerformance(condition: string, celsius: number, hour: number, hasSnapshot: boolean): PetPerformance {
  const resolved = resolveWeatherPetState(condition, celsius, hour, hasSnapshot);
  const reading = hasSnapshot && Number.isFinite(celsius) ? String(Math.round(celsius)) + '°' : '—';
  return { pose: resolved.state, line: resolved.line, readout: reading };
}

export function petBatteryFace(level: number, charging: boolean, full: boolean, stale: boolean): PetPortraitPose {
  return stale || level < 0 ? 'rest' : full ? 'lookback' : charging ? 'cheer' : level <= 20 ? 'sleep' : level >= 80 ? 'stretch' : 'rest';
}

export function petClockFace(hour:number):PetPortraitPose {
  if(hour<6||hour>=22)return 'sleep';
  if(hour<10)return 'wave';
  if(hour>=12&&hour<15)return 'stretch';
  return 'rest';
}

export class PetDesktopFrame {
  readonly ms:number;
  readonly y:number;
  readonly x:number;
  readonly tilt:number;
  readonly stretch:number;
  constructor(ms:number,y:number,x:number,tilt:number,stretch:number){
    this.ms=ms;this.y=y;this.x=x;this.tilt=tilt;this.stretch=stretch;
  }
}

const PET_TAP_CLIPS:PetDesktopFrame[][]=[
  [new PetDesktopFrame(110,-.04,-.045,-12,1.04),new PetDesktopFrame(140,-.05,.045,12,1.04),new PetDesktopFrame(120,-.04,-.035,-8,1.03)],
  [new PetDesktopFrame(100,.035,0,0,.84),new PetDesktopFrame(150,-.14,0,7,1.12)],
  [new PetDesktopFrame(160,-.05,.065,13,1.04),new PetDesktopFrame(150,-.03,-.025,-5,1.02)],
  [new PetDesktopFrame(140,-.15,-.03,-13,1.10),new PetDesktopFrame(130,-.11,.03,13,1.07)],
  [new PetDesktopFrame(135,-.13,0,8,1.08),new PetDesktopFrame(145,.015,0,2,.93),new PetDesktopFrame(110,-.065,0,-6,1.05)],
  [new PetDesktopFrame(160,.01,0,0,.92),new PetDesktopFrame(230,-.07,0,-2,1.19)],
  [new PetDesktopFrame(125,-.06,.062,7,1.0),new PetDesktopFrame(120,-.11,0,0,1.04),new PetDesktopFrame(125,-.06,-.062,-7,1.0)],
  [new PetDesktopFrame(150,0,-.055,-8,.98),new PetDesktopFrame(110,-.07,.023,5,1.11),new PetDesktopFrame(160,0,.06,8,.99)]
];

export function petDesktopClip(pulse:number):PetDesktopFrame[]{
  const index=(Math.max(1,Math.floor(pulse))-1)%PET_TAP_CLIPS.length;
  return PET_TAP_CLIPS[index];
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
