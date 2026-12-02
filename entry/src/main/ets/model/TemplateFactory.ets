import { petPortraitTint } from './PetStagePalette';
import { PetPoseAsset, petPosePrefix, petTemplatePoses } from './PetTemplatePerformance';
import { compositionDefinition, compositionLayout } from './CompositionCatalog';
import { FridgeCard, CanvasElement, BOARD_W } from './CardSchema';
import { templateDefinition, newCardTemplate, isPetTemplate } from './CardTemplate';

function templateCard(id: string, kind: string, makeId: () => string, now: number): FridgeCard {
    const card = new FridgeCard();
    card.id = makeId();
    card.template = newCardTemplate(id);
    card.capability = { k: kind };
    card.shape = 'rect';
    card.frame = false;
    card.rot = 0;
    card.z = 0;
    if (kind === 'anniversary' || (kind === 'countdown' && id !== 'pet-countdown')) {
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

/** Only the host resolves a portrait; the exported recipe carries a normal image asset. */
export function applyPetTemplatePortrait(card: FridgeCard, src: string, makeId: () => string): void {
    if (!src || !isPetTemplate(card.template?.id ?? '')) return;
    const el = new CanvasElement();
    el.id = makeId();
    el.kind = 'image';
    el.src = src;
    if (card.template?.id === 'pet-battery') el.color = petPortraitTint(src);
    el.w = 1;
    el.h = 1;
    card.elements = [el];
}

export function applyPetPoseAssets(card: FridgeCard, assets: PetPoseAsset[], makeId: () => string): void {
    const id = card.template?.id ?? '';
    const poses = petTemplatePoses(id);
    if (!poses.length) return;
    const images = card.elements.filter(el => !el.text.startsWith('pet-pose-'));
    if (!images.length) return;
    for (const asset of assets) {
        if (!asset.src || !poses.includes(asset.pose)) continue;
        const el = new CanvasElement();
        el.id = makeId();
        el.text = petPosePrefix(asset.pose);
        el.kind = 'image';
        el.src = asset.src;
        el.w = 1;
        el.h = 1;
        images.push(el);
    }
    card.elements = images;
}
