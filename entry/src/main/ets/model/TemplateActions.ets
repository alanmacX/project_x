import { petLessonPosition } from './PetTimetableScene';
import { FridgeCard, bounded } from './CardSchema';
import { isPetTemplate } from './CardTemplate';
import { validDay } from './HolidayCalendar';
import { daysLeftOf } from './CapabilityCalendar';
import { batteryLevel, batteryRingPoint } from './BatteryPresentation';
import { petCountdownPerformance, petDuetOffset } from './PetTemplatePerformance';

export interface TemplateActionZone {
  key: string;
  operation: string;
  xPct: number;
  yPct: number;
  wPct: number;
  hPct: number;
  label: string;
}

export class PetPortraitBox {
  x: number = 0;
  y: number = 0;
  size: number = 0;
}

export function petTemplatePortraitBox(id: string, wide: boolean, offset: number = 0): PetPortraitBox {
  const box = new PetPortraitBox();
  if (id === 'pet-depth-clock') {
    box.x = wide ? 150 : 48; box.y = wide ? 53 : 86; box.size = wide ? 96 : 204;
  } else if (id === 'pet-weather') {
    box.x = wide ? 141 : 47; box.y = wide ? 5 : 82; box.size = wide ? 144 : 211;
  } else {
    box.x = wide ? 14 : 14; box.y = wide ? 9 : 66; box.size = wide ? 141 : 153;
  }
  box.x += offset;
  return box;
}

export class PetBatteryDial {
  cx: number = 150;
  cy: number = 0;
  radius: number = 0;
  stroke: number = 0;
  valueY: number = 0;
  valueSize: number = 0;
  valueWidth: number = 0;
  pointer: PetPortraitBox = new PetPortraitBox();
}

export function petBatteryDial(wide: boolean, level: number): PetBatteryDial {
  const dial = new PetBatteryDial();
  dial.cx = wide ? 220 : 150;
  dial.cy = wide ? 72 : 147;
  dial.radius = wide ? 50 : 111;
  dial.stroke = wide ? 9 : 17;
  dial.valueY = wide ? 111 : 219;
  dial.valueSize = wide ? 25 : 39;
  dial.valueWidth = wide ? 52 : 82;
  if (level >= 0) {
    const point = batteryRingPoint(dial.cx, dial.cy, dial.radius, level);
    dial.pointer.size = wide ? 40 : 66;
    dial.pointer.x = point.x - dial.pointer.size / 2;
    dial.pointer.y = point.y - dial.pointer.size / 2;
  }
  return dial;
}

/** Desktop-only interactive region, fitted with exactly the same letterbox as the portrait. */
export function petTemplateActionZone(card: FridgeCard, tick: number = Date.now()): TemplateActionZone | null {
  const id=card.template?.id??'';
  if(card.hidden||!isPetTemplate(id)||card.w<=0||card.h<=0||!card.elements.some(e=>e.kind==='image'&&e.src.length>0))return null;
  const wide=card.w/card.h>=1.5, sceneH=wide?150:300;
  let reading = '';

  if (id === 'pet-countdown') {
    const date = card.capability?.date ?? '';
    reading = petCountdownPerformance(validDay(date) ? daysLeftOf(date, tick) : null).readout;
  }
  const box=id==='pet-battery'
    ? petBatteryDial(wide,card.capability ? batteryLevel(card.capability) : -1).pointer
    : petTemplatePortraitBox(id,wide,petDuetOffset(id,wide,reading));
  if(id==='pet-timetable' && card.capability){
    const course=petLessonPosition(card.capability,tick,wide);
    box.x=course.pointerX;box.y=course.pointerY;box.size=course.pointerSize;
  }
  if (box.size <= 0) return null;
  const unit=Math.min(card.w/300,card.h/sceneH);
  const x=(card.w-300*unit)/2+box.x*unit,y=(card.h-sceneH*unit)/2+box.y*unit;
  // The top of the portrait box includes transparent pixels and clock digits.
  const left = Math.max(0, x + box.size * unit * .08), right = Math.min(card.w, x + box.size * unit * .92);
  const top = Math.max(0, y + box.size * unit * .26), bottom = Math.min(card.h, y + box.size * unit * .96);
  return {key:card.id+'_pet_hop',operation:'petTemplateHop',xPct:left/card.w*100,
    yPct:top/card.h*100,wPct:(right-left)/card.w*100,hPct:(bottom-top)/card.h*100,label:'逗小贴跳一下'};
}

export function civilDateKey(ms: number): string {
  const d = new Date(Number.isFinite(ms) && ms > 0 ? ms : Date.now());
  return d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2);
}

/** Surface=false hit regions (percentage of card box) shared by FormKit and Customizer. */
export function templateActionZones(card: FridgeCard): TemplateActionZone[] {
  const id = card.template?.id ?? '';
  if (id === 'clock-bezel') {
    return [
      {
        key: card.id + '_bezel_lap',
        operation: 'bezelLap',
        xPct: 10,
        yPct: 10,
        wPct: 80,
        hPct: 80,
        label: '记圈推进表圈'
      }
    ];
  }
  if (id === 'anniversary-ritual') {
    return [
      {
        key: card.id + '_ritual_stamp',
        operation: 'ritualStamp',
        xPct: 6,
        yPct: 24,
        wPct: 88,
        hPct: 72,
        label: '印记今日习惯点阵'
      }
    ];
  }
  if (id === 'agenda-receipt') {
    return [
      {
        key: card.id + '_receipt_page',
        operation: 'receiptPage',
        xPct: 8,
        yPct: 10,
        wPct: 84,
        hPct: 85,
        label: '吐纸翻看下一组日程小票'
      }
    ];
  }
  return [];
}

export function applyTemplateAction(card: FridgeCard, operation: string, now: number = Date.now()): boolean {
  const id = card.template?.id ?? '';
  if (card.capability === null) return false;
  const cap = card.capability;

  if (id === 'clock-bezel' && operation === 'bezelLap') {
    const cur = bounded(cap.bezelProgress ?? 0.64, 0, 1, 0.64);
    const round = Math.round(bounded(cap.bezelRound ?? 2, 1, 99, 2));
    const existing: number[] = Array.isArray(cap.bezelLaps)
      ? cap.bezelLaps.filter((v: number): boolean => Number.isFinite(v) && v > 0 && v < 1)
      : [0.28];
    if (cur >= 0.88) {
      cap.bezelProgress = 0.2;
      cap.bezelLaps = [];
      cap.bezelRound = round >= 99 ? 1 : round + 1;
    } else {
      const nextLaps = existing.concat([Math.round(cur * 100) / 100]).slice(-3);
      cap.bezelLaps = nextLaps;
      cap.bezelProgress = Math.min(0.94, Math.round((cur + 0.18) * 100) / 100);
      cap.bezelRound = round >= 99 ? 1 : round + 1;
    }
    return true;
  }

  if (id === 'clock-bezel' && operation === 'bezelPreset') {
    const curMins = cap.bezelMinutes ?? 25;
    cap.bezelMinutes = curMins === 15 ? 25 : curMins === 25 ? 45 : 15;
    return true;
  }

  if (id === 'anniversary-ritual' && operation === 'ritualStamp') {
    const today = civilDateKey(now);
    const d = new Date(Number.isFinite(now) && now > 0 ? now : Date.now());
    const hhmm = ('0' + d.getHours()).slice(-2) + ':' + ('0' + d.getMinutes()).slice(-2);
    const list: string[] = Array.isArray(cap.ritualDates)
      ? cap.ritualDates.filter((item: string): boolean => validDay(item))
      : [];
    if (list.includes(today)) {
      cap.ritualDates = list.filter((item: string): boolean => item !== today);
      cap.ritualStampedAt = '';
    } else {
      if (!cap.date || !validDay(cap.date)) {
        cap.date = today;
        cap.seed = today;
      }
      cap.ritualDates = list.concat([today]).slice(-64);
      cap.ritualStampedAt = hhmm;
    }
    return true;
  }

  if (id === 'agenda-receipt' && operation === 'receiptPage') {
    const cur = Math.max(0, Math.round(cap.calendarOffset ?? 0));
    cap.calendarOffset = (cur + 1) % 4;
    return true;
  }

  return false;
}
