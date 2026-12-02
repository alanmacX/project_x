import { PetFaceKind } from './PetFace';
import { PetReaction } from './PetPoseEngine';

/**
 * Unified XiaoTie behavior state machine (Single Source of Truth).
 * Every behavior maps cleanly to:
 *  - 3D continuous stage animation (`reaction`)
 *  - 2D / widget upright portrait (`portraitPose`, pitch/yaw/stretch/face)
 *  - Explicit FSM transition graph (`allowedNext`)
 */
export type PetBehaviorState =
  'rest' | 'peek' | 'cheer' | 'lookback' | 'sleep' |
  'lounge' | 'shelter' | 'shiver' | 'stretch' | 'groove' | 'wave' | 'cloudsun' | 'moon';

export interface PetStateSpec {
  state: PetBehaviorState;
  label: string;
  reaction: PetReaction;
  face: PetFaceKind;
  portraitPitch: number;
  portraitYaw: number;
  portraitRoll: number;
  portraitStretch: number;
  allowedNext: PetBehaviorState[];
}

export interface PetWeatherPerformance {
  state: PetBehaviorState;
  line: string;
  conditionTag: string;
}

const ALL_STATES: PetBehaviorState[] = [
  'rest', 'peek', 'cheer', 'lookback', 'sleep',
  'lounge', 'shelter', 'shiver', 'stretch', 'groove', 'wave', 'cloudsun', 'moon'
];

export const PET_STATE_SPECS: PetStateSpec[] = [
  {
    state: 'rest',
    label: '待机',
    reaction: 'bounce',
    face: 'calm',
    portraitPitch: 0,
    portraitYaw: 0,
    portraitRoll: 0,
    portraitStretch: 0,
    allowedNext: ALL_STATES
  },
  {
    state: 'peek',
    label: '探头好奇',
    reaction: 'peek',
    face: 'curious',
    portraitPitch: 0,
    portraitYaw: 0.09,
    portraitRoll: 0,
    portraitStretch: 0,
    allowedNext: ['rest', 'cheer', 'lookback', 'wave', 'shelter', 'stretch', 'groove', 'sleep']
  },
  {
    state: 'cheer',
    label: '开心庆祝',
    reaction: 'celebrate',
    face: 'joy',
    portraitPitch: -0.06,
    portraitYaw: 0,
    portraitRoll: 0,
    portraitStretch: 0.10,
    allowedNext: ['rest', 'wave', 'groove', 'lounge', 'lookback', 'peek']
  },
  {
    state: 'lookback',
    label: '温柔回望',
    reaction: 'shy',
    face: 'content',
    portraitPitch: 0,
    portraitYaw: -0.12,
    portraitRoll: 0,
    portraitStretch: 0,
    allowedNext: ['rest', 'peek', 'lounge', 'stretch', 'sleep', 'wave']
  },
  {
    state: 'sleep',
    label: '打盹休息',
    reaction: 'stretch',
    face: 'sleepy',
    portraitPitch: 0.04,
    portraitYaw: 0,
    portraitRoll: 0,
    portraitStretch: -0.03,
    allowedNext: ['rest', 'stretch', 'peek', 'shiver', 'shelter']
  },
  {
    state: 'lounge',
    label: '慵懒晒太阳',
    reaction: 'lounge',
    face: 'content',
    portraitPitch: -0.08,
    portraitYaw: 0.08,
    portraitRoll: 0,
    portraitStretch: 0.04,
    allowedNext: ['rest', 'wave', 'groove', 'sleep', 'cheer', 'peek']
  },
  {
    state: 'shelter',
    label: '缩肩避雨',
    reaction: 'shelter',
    face: 'curious',
    portraitPitch: 0.08,
    portraitYaw: -0.06,
    portraitRoll: 0,
    portraitStretch: -0.07,
    allowedNext: ['rest', 'peek', 'shiver', 'stretch', 'sleep']
  },
  {
    state: 'shiver',
    label: '怕冷取暖',
    reaction: 'shiver',
    face: 'sleepy',
    portraitPitch: 0.10,
    portraitYaw: 0.04,
    portraitRoll: 0,
    portraitStretch: -0.08,
    allowedNext: ['rest', 'sleep', 'shelter', 'stretch']
  },
  {
    state: 'stretch',
    label: '伸懒腰',
    reaction: 'stretch',
    face: 'sleepy',
    portraitPitch: -0.09,
    portraitYaw: 0,
    portraitRoll: 0,
    portraitStretch: 0.11,
    allowedNext: ['rest', 'wave', 'peek', 'lounge', 'groove', 'cheer']
  },
  {
    state: 'groove',
    label: '律动摇摆',
    reaction: 'groove',
    face: 'joy',
    portraitPitch: -0.03,
    portraitYaw: 0.10,
    portraitRoll: 0,
    portraitStretch: 0.06,
    allowedNext: ['rest', 'cheer', 'wave', 'lounge', 'stretch']
  },
  {
    state: 'wave',
    label: '挥手问候',
    reaction: 'wave',
    face: 'joy',
    portraitPitch: -0.04,
    portraitYaw: 0.06,
    portraitRoll: 0,
    portraitStretch: 0.07,
    allowedNext: ['rest', 'cheer', 'peek', 'lounge', 'groove', 'lookback']
  },
  {
    state: 'cloudsun',
    label: '云淡风轻',
    reaction: 'peek',
    face: 'content',
    portraitPitch: -0.03,
    portraitYaw: -0.08,
    portraitRoll: 0,
    portraitStretch: 0.02,
    allowedNext: ['rest', 'lounge', 'stretch', 'shelter', 'moon']
  },
  {
    state: 'moon',
    label: '晴夜好眠',
    reaction: 'stretch',
    face: 'sleepy',
    portraitPitch: 0.04,
    portraitYaw: 0.05,
    portraitRoll: 0,
    portraitStretch: -0.03,
    allowedNext: ['rest', 'sleep', 'lounge', 'cloudsun', 'shelter']
  }
];

export const PET_SHOWCASE_ACTIONS: PetBehaviorState[] = [
  'wave', 'cheer', 'lounge', 'groove', 'stretch', 'shelter', 'shiver', 'sleep'
];

export function petStateSpec(state: string): PetStateSpec {
  const found = PET_STATE_SPECS.find((item: PetStateSpec): boolean => item.state === state);
  return found ?? PET_STATE_SPECS[0];
}

export function canTransitionPetState(from: PetBehaviorState, to: PetBehaviorState): boolean {
  if (from === to) return true;
  return petStateSpec(from).allowedNext.includes(to);
}

export function transitionPetState(from: PetBehaviorState, to: PetBehaviorState): PetBehaviorState {
  if (canTransitionPetState(from, to)) return to;
  return 'rest';
}

export function resolveWeatherPetState(condition: string, celsius: number, hour: number, hasSnapshot: boolean): PetWeatherPerformance {
  if (!hasSnapshot || !Number.isFinite(celsius)) {
    return { state: 'cloudsun', line: '还没连上天气', conditionTag: '待获取' };
  }
  const cond = condition.trim();
  const night = hour >= 20 || hour < 6;
  if (cond.includes('雷')) {
    return { state: 'shelter', line: '打雷啦躲一躲', conditionTag: cond || '雷雨' };
  }
  if (cond.includes('雨夹雪') || cond.includes('雪')) {
    return { state: 'shiver', line: '下雪啦注意保暖', conditionTag: cond || '雪' };
  }
  if (cond.includes('雨')) {
    return { state: 'shelter', line: cond.includes('大') ? '大雨记得带伞' : '听雨发发呆', conditionTag: cond };
  }
  if (celsius <= 5) {
    return { state: 'shiver', line: '天冷缩成一团', conditionTag: cond || '低温' };
  }
  if (cond.includes('晴')) {
    if (night) return { state: 'moon', line: '晴朗夜空晚安', conditionTag: '晴夜' };
    return { state: 'lounge', line: celsius >= 28 ? '晒晒太阳防暑' : '阳光正好晒一晒', conditionTag: '晴' };
  }
  if (cond.includes('多云')) {
    return { state: night ? 'moon' : 'cloudsun', line: night ? '晚风很柔和' : '云淡风轻正好', conditionTag: '多云' };
  }
  if (cond.includes('雾') || cond.includes('阴')) {
    return { state: 'stretch', line: cond.includes('雾') ? '雾气朦胧慢点走' : '阴天伸个懒腰', conditionTag: cond || '阴' };
  }
  return { state: night ? 'moon' : 'lounge', line: night ? '夜深了早点休' : '今天也要开心', conditionTag: cond || '天气' };
}
