import { FridgeCard, bounded } from './CardSchema';
import { applyTemplateAction } from './TemplateActions';

const SUPPORTED_OPERATIONS: string[] = ['previousMonth', 'nextMonth', 'currentMonth', 'bezelLap', 'bezelPreset', 'ritualStamp'];

export interface CapabilityAction { cardId: string; operation: string; }
export function parseCapabilityAction(event: string): CapabilityAction | null {
  try {
    const value = JSON.parse(event) as CapabilityAction;
    if (typeof value.cardId !== 'string' || !SUPPORTED_OPERATIONS.includes(value.operation)) return null;
    return { cardId: value.cardId, operation: value.operation };
  } catch (_) { return null; }
}
export function applyCalendarAction(card: FridgeCard, operation: string): boolean {
  if (card.capability?.k !== 'calendar' || !['previousMonth', 'nextMonth', 'currentMonth'].includes(operation)) return false;
  const offset = card.capability.calendarOffset ?? 0;
  card.capability.calendarOffset = operation === 'currentMonth' ? 0 : bounded(offset + (operation === 'previousMonth' ? -1 : 1), -120, 120, 0);
  return true;
}
export function applyCardWidgetAction(card: FridgeCard, operation: string, now: number = Date.now()): boolean {
  if (applyCalendarAction(card, operation)) return true;
  return applyTemplateAction(card, operation, now);
}
