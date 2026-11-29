import { FridgeCard, bounded } from './CardSchema';
import { validDay } from './HolidayCalendar';

export interface TemplateActionZone {
  key: string;
  operation: string;
  xPct: number;
  yPct: number;
  wPct: number;
  hPct: number;
  label: string;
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
