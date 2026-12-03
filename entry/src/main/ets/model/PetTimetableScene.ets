import { AgendaItem, CapBlock, FridgeCard } from './CardSchema';
import { coursesOnDay, teachingDayLabel, timeText } from './CapabilityData';
import { TemplateMark, TemplateScene } from './TemplateSceneTypes';
import { PetPortraitPose, petPoseSource } from './PetTemplatePerformance';

interface CourseColors {
  background: string;
  ink: string;
  stock: string;
  rear: string;
}

export const PET_COURSE_PALETTE_NAMES: string[] = ['随课程', '暖纸', '暮蓝', '深梅'];
const CLASS: CourseColors = { background: '#DCE6CB', ink: '#252E25', stock: '#F7F2E0', rear: '#BFCF96' };
const NEXT: CourseColors = { background: '#EDD7B5', ink: '#34291F', stock: '#F9EFDC', rear: '#DEC098' };
const OFF: CourseColors = { background: '#303C53', ink: '#292636', stock: '#DDD9E4', rear: '#A6A6BF' };
const BLUE: CourseColors = { background: '#3B5073', ink: '#26334C', stock: '#E3E8F0', rear: '#AFBFD8' };
const PLUM: CourseColors = { background: '#564357', ink: '#36263A', stock: '#F0E6EF', rear: '#D0B8CA' };

function courseColors(palette: string, phase: string): CourseColors {
  if (palette === 'cream') return NEXT;
  if (palette === 'cobalt') return BLUE;
  if (palette === 'ink') return PLUM;
  return phase === 'class' ? CLASS : phase === 'next' ? NEXT : OFF;
}
export function petTimetableColors(palette: string, phase: string = 'class'): string[] {
  const colors = courseColors(palette, phase);
  return [colors.background, colors.ink, colors.stock];
}

export class PetLessonPosition {
  phase: string = 'off';
  kind: string = '';
  lesson: AgendaItem | undefined = undefined;
  next: AgendaItem | undefined = undefined;
  caption: string = '';
  emptyTitle: string = '';
  pose: PetPortraitPose = 'sleep';
  pointerX: number = 0;
  pointerY: number = 0;
  pointerSize: number = 0;
}

export function petLessonPosition(cap: CapBlock, tick: number, wide: boolean): PetLessonPosition {
  const p = new PetLessonPosition();
  const today = coursesOnDay(cap, tick);
  const active = today.find(item => item.start <= tick && tick < item.end);
  const upcoming = today.find(item => item.start > tick);
  if (active) {
    p.kind = 'class'; p.phase = 'class'; p.caption = '本节';
    p.lesson = active; p.next = upcoming; p.pose = 'rest';
  } else if (upcoming) {
    p.kind = 'next'; p.phase = 'next'; p.caption = '下一节';
    p.lesson = upcoming; p.next = today.find(item => item.start > upcoming.start); p.pose = 'cheer';
  } else if (!(cap.courses ?? []).length) {
    p.kind = 'setup'; p.emptyTitle = '还没导入课表';
  } else {
    const tomorrow = new Date(tick);
    tomorrow.setDate(tomorrow.getDate() + 1);
    p.lesson = coursesOnDay(cap, tomorrow.getTime())[0];
    if (p.lesson) p.caption = '明日第一节';
    p.kind = today.length ? 'done' : 'empty';
    p.emptyTitle = today.length ? '今日下课' : teachingDayLabel(cap, tick) || '今天无课';
  }
  p.pointerSize = wide ? 76 : 103;
  p.pointerX = wide ? 204 : 179;
  p.pointerY = wide ? 6 : 5;
  return p;
}

export function petTimetableScene(card: FridgeCard, tick: number, wide: boolean): TemplateScene {
  const scene = new TemplateScene();
  const cap: CapBlock = card.capability ?? { k: 'timetable' };
  const p = petLessonPosition(cap, tick, wide);
  const c = courseColors(card.template?.palette ?? '', p.phase);
  const paperOverride = /^#[0-9A-Fa-f]{6}$/.test(card.paper);
  const inkOverride = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
  scene.height = wide ? 150 : 300;
  scene.background = paperOverride ? card.paper : c.background;
  // The readout is printed on the fixed light ticket stock, not on the custom board color.
  scene.ink = inkOverride ? card.ink : c.ink;
  scene.accent = c.stock;
  const add = (kind: string, x: number, y: number, w: number, h: number, color: string): TemplateMark => {
    const m = new TemplateMark();
    m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color;
    scene.marks.push(m);
    return m;
  };
  if (card.template?.background !== 'smart') {
    const board = add('rect', 0, 0, 300, scene.height, scene.background);
    board.end = paperOverride ? '' : c.rear;
  }
  const text = (value: string, x: number, y: number, w: number, h: number, size: number, weight: number): void => {
    const m = add('text', x, y, w, h, scene.ink);
    m.text = value; m.size = size; m.weight = weight;
  };
  const ticket = (x: number, y: number, w: number, h: number, fill: string, angle: number): void => {
    const m = add('rect', x, y, w, h, fill);
    m.r = wide ? 10 : 14; m.angle = angle;
    m.shadowBlur = wide ? 5 : 7; m.shadowY = 3; m.shadowColor = '#00000055';
  };
  if (p.next) {
    ticket(wide ? 49 : 34, wide ? 49 : 138, wide ? 228 : 247, wide ? 87 : 136, c.rear, wide ? 4 : 5);
    text(timeText(p.next.start), wide ? 71 : 60, wide ? 117 : 248, wide ? 42 : 54, wide ? 17 : 20, wide ? 12 : 15, 740);
    text(p.next.title, wide ? 122 : 124, wide ? 118 : 249, wide ? 140 : 138, wide ? 17 : 20, wide ? 11 : 14, 640);
  }
  const left = wide ? 36 : 44;
  const width = wide ? 163 : 212;
  ticket(wide ? 20 : 22, wide ? 21 : 74, wide ? 226 : 256,
    wide ? (p.next ? 92 : 105) : (p.next ? 160 : 181), c.stock, 0);
  if (p.caption) text(p.caption, left, wide ? 32 : 99, width, wide ? 15 : 20, wide ? 11 : 15, 690);
  text(p.lesson?.title ?? p.emptyTitle, left, wide ? (p.caption ? 49 : 61) : (p.caption ? 126 : 141),
    width, wide ? 29 : 42, wide ? 22 : 31, 710);
  if (p.lesson) {
    text(timeText(p.lesson.start) + '–' + timeText(p.lesson.end), left, wide ? 82 : 176,
      wide ? 86 : 104, wide ? 17 : 23, wide ? 13 : 17, 690);
    if (p.lesson.location) text(p.lesson.location, wide ? 126 : 154, wide ? 83 : 178,
      wide ? 101 : 101, wide ? 16 : 20, wide ? 11 : 14, 610);
  }
  const main = card.elements.find(element => element.kind === 'image' && element.src.length > 0);
  const src = petPoseSource(card.elements, p.pose) || (main?.src ?? '');
  if (src) {
    const m = add('image', p.pointerX, p.pointerY, p.pointerSize, p.pointerSize, scene.ink);
    m.src = src; m.layer = 3; m.fit = 'contain'; m.angle = p.phase === 'off' ? 21 : p.phase === 'next' ? 16 : 10;
  }
  return scene;
}
