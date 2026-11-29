import { FridgeCard, CapBlock, CanvasElement } from './CardSchema';
import { templateDefinition, copyCardTemplate, ADAPTIVE_ALBUM_IDS } from './CardTemplate';
import { compositionDefinition } from './CompositionCatalog';

/** The template is one editable card. Auxiliary sources belong to that card, never to the layer list. */
export function cardCapabilities(card:FridgeCard):CapBlock[]{return (card.capability?[card.capability]:[]).concat(card.template?.sources??[]);}
export function replaceCardCapability(card:FridgeCard,previous:CapBlock,next:CapBlock):boolean{
 if(card.capability===previous){card.capability=next;return true;}
 const sources=card.template?.sources,index=sources?.indexOf(previous)??-1;
 if(sources&&index>=0){sources[index]=next;return true;}return false;
}

function defaultCapFor(kind:string, targetId:string, now:number):CapBlock {
  const cap:CapBlock = { k: kind };
  if (kind === 'anniversary' || kind === 'countdown') {
    const offsetMs = targetId === 'anniversary-ritual' ? 11 * 86400000 : 0;
    const d = new Date(now - offsetMs);
    const date = d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2);
    cap.date = date;
    cap.seed = date;
    if (targetId === 'anniversary-ritual') {
      cap.title = '晨间手冲';
      cap.ritualDates = [];
    }
  }
  if (targetId === 'clock-bezel') {
    cap.bezelMinutes = 25;
    cap.bezelProgress = 0.64;
    cap.bezelRound = 2;
    cap.bezelLaps = [0.28];
  }
  if (kind === 'worldclock') cap.zone = 'Asia/Shanghai';
  return cap;
}

/** Migrate user capabilities, photos, and cutouts seamlessly across single templates & ensembles. */
export function migrateTemplateCard(source:FridgeCard, targetId:string, now:number=Date.now()):void {
  const def = templateDefinition(targetId);
  if (!def || !source.template) return;
  const oldId = source.template.id;
  const oldPool = cardCapabilities(source).map((c:CapBlock):CapBlock => JSON.parse(JSON.stringify(c)) as CapBlock);

  const pickOrInit = (kind:string):CapBlock => {
    const exact = oldPool.find((c:CapBlock):boolean => c.k === kind);
    if (exact) {
      if (oldId === 'anniversary-ritual' && targetId !== 'anniversary-ritual' && exact.title === '晨间手冲') exact.title = '';
      return exact;
    }
    if (kind === 'countdown' || kind === 'anniversary') {
      const sibling = oldPool.find((c:CapBlock):boolean => c.k === 'countdown' || c.k === 'anniversary');
      if (sibling) {
        const migrated = JSON.parse(JSON.stringify(sibling)) as CapBlock;
        migrated.k = kind;
        if (oldId === 'anniversary-ritual' && migrated.title === '晨间手冲') migrated.title = '';
        return migrated;
      }
    }
    return defaultCapFor(kind, targetId, now);
  };

  const nextTpl = copyCardTemplate(source.template, false)!;
  nextTpl.id = targetId;

  if (targetId === 'clock-solar' || ADAPTIVE_ALBUM_IDS.includes(targetId)) {
    nextTpl.palette = '';
  }

  const face = compositionDefinition(targetId);
  if (face) {
    source.capability = pickOrInit(face.slots[0].kind);
    nextTpl.sources = face.slots.slice(1).map((slot):CapBlock => pickOrInit(slot.kind));
  } else {
    source.capability = pickOrInit(def.kind);
    nextTpl.sources = undefined;
  }

  const hasPhoto = source.elements.some((e:CanvasElement):boolean => e.kind === 'image' && e.src.length > 0);
  if (['portrait', 'portrait-magazine', 'anniversary-photo', 'mix-portrait'].includes(targetId)) {
    nextTpl.photoMode = 'photo';
    nextTpl.photoFraming = 'cover';
  } else if (targetId === 'anniversary-zine' && hasPhoto) {
    const img = source.elements.find((e:CanvasElement):boolean => e.kind === 'image');
    nextTpl.photoMode = img?.depthForeground ? 'subject' : 'photo';
    nextTpl.photoFraming = nextTpl.photoMode === 'photo' ? 'cover' : 'fit';
  }

  source.template = nextTpl;
}
