import { compositionDefinition, compositionLayout } from './CompositionCatalog';
import { FridgeCard, BOARD_W } from './CardSchema';
import { templateDefinition, newCardTemplate } from './CardTemplate';

function templateCard(id: string, kind: string, makeId: () => string, now: number): FridgeCard {
    const card = new FridgeCard();
    card.id = makeId();
    card.template = newCardTemplate(id);
    card.capability = { k: kind };
    card.shape = 'rect';
    card.frame = false;
    card.rot = 0;
    card.z = 0;
    if (kind === 'anniversary' || kind === 'countdown') {
        const offsetMs = id === 'anniversary-ritual' ? 11 * 86400000 : 0;
        const day = new Date(now - offsetMs);
        const date = day.getFullYear() + '-' + ('0' + (day.getMonth() + 1)).slice(-2) + '-' + ('0' + day.getDate()).slice(-2);
        card.capability.date = date;
        card.capability.seed = date;
        if (id === 'anniversary-ritual') {
            card.capability.title = '晨间手冲';
            card.capability.ritualDates = [];
        }
    }
    if (id === 'clock-bezel') {
        card.capability.bezelMinutes = 25;
        card.capability.bezelProgress = 0.64;
        card.capability.bezelRound = 2;
        card.capability.bezelLaps = [0.28];
    }
    if (kind === 'worldclock') card.capability.zone = 'Asia/Shanghai';
    return card;
}

export function makeTemplateCards(id: string, aspect: number, makeId: () => string, now: number = Date.now()): FridgeCard[] {
    const definition = templateDefinition(id);
    if (!definition) return [];
    const height = BOARD_W / Math.max(.3, aspect);
    const face = compositionDefinition(id);
    if (face) {
        const card = templateCard(id, face.slots[0].kind, makeId, now);
        card.template!.sources = face.slots.slice(1).map(slot => templateCard(slot.id, slot.kind, makeId, now).capability!);
        card.template!.fill = true;
        card.x = 0;
        card.y = 0;
        card.w = BOARD_W;
        card.h = height;
        return [card];
    }
    // An ensemble must have an authored face. Never fall back to a miniature widget grid.
    if (definition.kind === 'ensemble') return [];
    const card = templateCard(id, definition.kind, makeId, now);
    card.template!.fill = true;
    card.x = 0;
    card.y = 0;
    card.w = BOARD_W;
    card.h = height;
    return [card];
}
