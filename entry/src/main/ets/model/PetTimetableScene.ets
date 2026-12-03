import { AgendaItem, CapBlock, FridgeCard } from './CardSchema';
import { coursesOnDay, timeText } from './CapabilityData';
import { minuteOf } from './TimetableLayout';
import { TemplateMark, TemplateScene } from './TemplateSceneTypes';
import { petPoseSource } from './PetTemplatePerformance';

interface CourseColors {
  background: string; ink: string; accent: string; soft: string; rule: string; future: string; elapsed: string; fill: string;
}

export const PET_COURSE_PALETTE_NAMES: string[] = ['松墨', '暖纸', '暮蓝', '深梅'];
const PINE: CourseColors = { background: '#1D2A23', ink: '#F6F0DF', accent: '#F1AB6E', soft: '#BCCBBC',
  rule: '#617669', future: '#9EA980', elapsed: '#64826C', fill: '#FFD39A' };
const PAPER: CourseColors = { background: '#F2E8D3', ink: '#302A21', accent: '#9E411E', soft: '#575044',
  rule: '#A2977B', future: '#8B9361', elapsed: '#AAA181', fill: '#CA7145' };
const BLUE: CourseColors = { background: '#1F3047', ink: '#FCF1DE', accent: '#F1BD7C', soft: '#C5D4E5',
  rule: '#687D96', future: '#7DA0BD', elapsed: '#5F7D95', fill: '#FFDB9E' };
const PLUM: CourseColors = { background: '#332438', ink: '#FFF0E3', accent: '#F4ABA1', soft: '#DFCBDB',
  rule: '#896B89', future: '#AA8FA6', elapsed: '#816680', fill: '#FED4BC' };

function courseColors(palette: string): CourseColors {
  return palette === 'cream' ? PAPER : palette === 'cobalt' ? BLUE : palette === 'ink' ? PLUM : PINE;
}
export function petTimetableColors(palette: string): string[] {
  const colors = courseColors(palette);
  return [colors.background, colors.ink, colors.accent];
}

export class PetLessonPosition {
  phase: string = '';
  kind: string = '';
  lesson: AgendaItem | undefined = undefined;
  next: AgendaItem | undefined = undefined;
  lessons: AgendaItem[] = [];
  note: string = '';
  railX: number = 0;
  railY: number = 0;
  railWidth: number = 0;
  first: number = 0;
  last: number = 1;
  pointerX: number = 0;
  pointerY: number = 0;
  pointerSize: number = 0;
  track(minute: number): number {
    return this.railX+Math.max(0,Math.min(1,(minute-this.first)/(this.last-this.first)))*this.railWidth;
  }
}

export function petLessonPosition(cap: CapBlock, tick: number, wide: boolean): PetLessonPosition {
  const p = new PetLessonPosition();
  const lessons = coursesOnDay(cap, tick);
  p.lessons = lessons;
  p.railX = wide ? 177 : 29; p.railY = wide ? 105 : 252; p.railWidth = wide ? 99 : 242;
  const active = lessons.find(item => item.start <= tick && tick < item.end);
  const next = lessons.find(item => item.start > tick);
  if (active) {
    p.kind = 'class'; p.phase = '正在上课'; p.lesson = active; p.next = next;
    p.note = '剩余 ' + String(Math.ceil((active.end - tick) / 60000)) + ' 分钟';
  } else if (next) {
    p.kind = lessons.some(item => item.end <= tick) ? 'break' : 'before';
    p.phase = p.kind === 'break' ? '课间' : '上课前'; p.lesson = next;
    p.note = String(Math.ceil((next.start - tick) / 60000)) + ' 分钟后上课';
  } else if (lessons.length) {
    p.kind = 'done'; p.phase = '今天的课上完了';
    const tomorrow = new Date(tick); tomorrow.setDate(tomorrow.getDate()+1);
    p.next = coursesOnDay(cap, tomorrow.getTime())[0];
  } else {
    p.kind = (cap.courses ?? []).length ? 'empty' : 'setup';
  }
  if (lessons.length) {
    p.first = Math.max(0, Math.floor((minuteOf(lessons[0].start) - 25)/30)*30);
    p.last = Math.max(p.first+30,Math.min(1440,Math.ceil((lessons.reduce((v,e)=>Math.max(v,minuteOf(e.end)), p.first)+20)/30)*30));
    p.pointerSize = wide ? 36 : 54;
    p.pointerX = p.track(minuteOf(tick)) - p.pointerSize/2;
    p.pointerY = p.railY - p.pointerSize - (wide ? 3 : 5);
  } else {
    p.pointerSize = wide ? 79 : 104;
    p.pointerX = wide ? 184 : 157;
    p.pointerY = wide ? 46 : 149;
  }
  return p;
}

export function petTimetableScene(card: FridgeCard, tick: number, wide: boolean): TemplateScene {
  const scene = new TemplateScene(), base = courseColors(card.template?.palette ?? '');
  const hasPaper = /^#[0-9A-Fa-f]{6}$/.test(card.paper);
  const hasInk = /^#[0-9A-Fa-f]{6}$/.test(card.ink);
  const bg = hasPaper ? card.paper : base.background;
  const bgLight = parseInt(bg.slice(1, 3), 16) * 0.2126 + parseInt(bg.slice(3, 5), 16) * 0.7152 + parseInt(bg.slice(5, 7), 16) * 0.0722 > 155;
  const baseInkLight = parseInt(base.ink.slice(1, 3), 16) * 0.2126 + parseInt(base.ink.slice(3, 5), 16) * 0.7152 + parseInt(base.ink.slice(5, 7), 16) * 0.0722 > 155;
  const ink = hasInk ? card.ink : (hasPaper && bgLight === baseInkLight ? (bgLight ? '#26312A' : '#F6F0DF') : base.ink);
  const adaptInk = hasInk || (hasPaper && bgLight === baseInkLight);
  const c: CourseColors = {
    background: bg,
    ink,
    accent: base.accent,
    soft: adaptInk ? ink + 'AA' : base.soft,
    rule: adaptInk ? ink + '26' : base.rule,
    future: base.future,
    elapsed: base.elapsed,
    fill: base.fill
  };
  scene.height = wide ? 150 : 300; scene.background = c.background; scene.ink = c.ink; scene.accent = c.accent;
  const cap: CapBlock = card.capability ?? { k: 'timetable' };
  const p = petLessonPosition(cap, tick, wide);
  const add = (kind: string, x: number, y: number, w: number, h: number, color: string): TemplateMark => {
    const mark = new TemplateMark(); mark.kind = kind; mark.x=x; mark.y=y; mark.w=w; mark.h=h; mark.color=color;
    scene.marks.push(mark); return mark;
  };
  const text = (word: string, x: number, y: number, w: number, size: number, color: string,
    font: string = 'sans-serif', align: string = 'left', weight: number = 500): TemplateMark => {
    const mark = add('text',x,y,w,Math.min(size*1.27,scene.height-y),color);
    mark.text=word; mark.size=size; mark.font=font; mark.align=align; mark.weight=weight; return mark;
  };
  const line = (x: number,y: number,toX: number,toY: number,color: string,stroke: number): void => {
    add('line',x,y,toX,toY,color).stroke=stroke;
  };
  const block = (x: number,y: number,w: number,h: number,color: string): void => {
    if(w>0) add('rect',x,y,w,h,color).r=h/2;
  };
  const d = new Date(tick), label = ['周日','周一','周二','周三','周四','周五','周六'][d.getDay()]+' · '+String(d.getMonth()+1)+'月'+String(d.getDate())+'日';
  const headerY=wide?12:17, left=wide?15:21, mainWidth=wide?138:258;
  text(label,left,headerY,120,wide?9.5:12,c.soft);
  text(timeText(tick),216,headerY-2,300-left-216,wide?13:17,c.ink,'PetCourseNumbers','right',550);
  line(left,wide?31:41,300-left,wide?31:41,c.rule,.8);
  if(p.phase) text(p.phase,left,wide?46:60,wide?120:152,wide?10:14,c.accent,'sans-serif','left',650);
  const title = p.lesson?.title ?? (p.kind==='done'?'放学啦':p.kind==='setup'?'导入课表':'今天无课');
  const name = text(title,left,wide?(p.phase?64:54):(p.phase?83:74),mainWidth,wide?26:39,c.ink,'serif','left',650);
  if(p.lesson) { name.lines=2; name.h=wide?47:68; }
  if(p.lesson) {
    text(timeText(p.lesson.start)+'–'+timeText(p.lesson.end),left,wide?113:154,wide?95:126,wide?9.5:13,c.ink,'PetCourseNumbers');
    if(p.lesson.location) text(p.lesson.location,left,wide?127:174,mainWidth,wide?9.5:13,c.soft);
    text(p.note,wide?177:left+69,wide?49:62,wide?107:183,wide?9:11.5,c.soft);
  }else if(p.kind==='done'&&p.next){
    text('明日 '+timeText(p.next.start)+' · '+p.next.title,left,wide?106:146,mainWidth,wide?10:13,c.soft);
  }else if(p.kind==='setup'){
    text('从内容细节添加课程',left,wide?93:140,mainWidth,wide?10:13,c.soft);
  }
  if(p.lessons.length) {
    if(wide) line(162,43,162,139,c.rule,.8);
    line(p.railX,p.railY,p.railX+p.railWidth,p.railY,c.rule,1);
    for(const item of p.lessons){
      const a=p.track(minuteOf(item.start)), b=p.track(minuteOf(item.end));
      const isLive=item===p.lesson&&p.kind==='class';
      block(a,p.railY-(wide?2.5:4),b-a,wide?5:8,item.end<=tick?c.elapsed:isLive?c.accent:c.future);
      if(isLive) block(a,p.railY-(wide?2.5:4),p.track(minuteOf(tick))-a,wide?5:8,c.fill);
    }
    const steps=wide?3:5;
    let previousX=-100;
    for(let i=0;i<steps;i++){
      const raw=p.first+(p.last-p.first)*i/(steps-1), minute=Math.round(raw/30)*30;
      const x=p.track(minute);
      if(x-previousX<(wide?23:35))continue;
      previousX=x;
      const label=String(Math.floor(minute/60))+':'+('0'+String(minute%60)).slice(-2);
      line(x,p.railY+(wide?5:8),x,p.railY+(wide?8:12),c.rule,.9);
      text(label,x-(wide?9:15),p.railY+(wide?11:17),wide?18:30,wide?6.8:10,c.soft,'PetCourseNumbers','center',500);
    }
    const pin=p.pointerX+p.pointerSize/2;
    line(pin,p.railY-(wide?7:12),pin,p.railY+(wide?3:5),c.ink,1.5);
    if(p.kind!=='done'&&p.next)text('下一节 '+timeText(p.next.start)+(wide?'':'  '+p.next.title),
      wide?177:left,wide?134:283,wide?106:245,wide?9.4:12,c.soft);
    else if(wide)text(p.kind==='done'?'今日课程已结束':'今日 '+String(p.lessons.length)+' 节课',177,134,106,9.4,c.soft);
  }
  const main=card.elements.find(element=>element.kind==='image'&&element.src.length>0);
  const src=petPoseSource(card.elements,p.kind==='done'?'cheer':p.kind==='class'?'peek':'rest')||(main?.src??'');
  if(src){
    const mark=add('image',p.pointerX,p.pointerY,p.pointerSize,p.pointerSize,c.ink);
    mark.src=src;mark.layer=1;mark.fit='contain';
  }else if(p.lessons.length){
    block(p.pointerX+p.pointerSize/2-4,p.railY-8,8,8,c.accent);
  }
  return scene;
}
