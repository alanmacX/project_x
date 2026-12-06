import { FridgeCard, BOARD_W, BOARD_H } from './CardSchema';
import { TemplateFreePlacement } from './CardTemplate';
import { compositionDefinition } from './CompositionCatalog';

/** Relinquish only full-canvas placement; artwork, grouping and layer order remain intact. */
export function releaseTemplateFill(card:FridgeCard,aspect:number):void {
  const t=card.template;if(!t?.fill)return;t.fill=false;
  const p=t.freePlacement;
  if(p){card.x=p.x;card.y=p.y;card.w=p.w;card.h=p.h;card.rot=p.rot;}
  else{card.w=Math.min(260,BOARD_W/Math.max(.3,aspect)-24);card.h=compositionDefinition(t.id)&&aspect>=1.5?card.w/2:card.w;card.x=(BOARD_W-card.w)/2;card.y=12;card.rot=0;}
}
/** The first template may fill the canvas. Subsequent ones start as collage layers. */
export function placeAddedTemplate(card:FridgeCard,existing:FridgeCard[],aspect:number):void {
  if(!existing.length||!card.template)return;
  releaseTemplateFill(card,aspect);
  const height=BOARD_W/Math.max(.3,aspect);
  const ratio=aspect>=1.5?2:1;
  card.w=Math.min(BOARD_W*.55,(height-24)*ratio);
  card.h=card.w/ratio;
  const peers=existing.filter(c=>!c.hidden&&!c.template?.fill);
  let best=Infinity;
  // Prefer the lower right over the full-canvas artwork; avoid existing free layers.
  for(const v of [1,0,.5])for(const u of [1,0,.5]){
    const x=12+(BOARD_W-24-card.w)*u,y=12+(height-24-card.h)*v;
    let area=0;
    for(const other of peers){
      const top=other.y*height/BOARD_H;
      area+=Math.max(0,Math.min(x+card.w,other.x+other.w)-Math.max(x,other.x))*
        Math.max(0,Math.min(y+card.h,top+other.h)-Math.max(y,top));
    }
    if(area<best){best=area;card.x=x;card.y=y*BOARD_H/height;}
  }
}

/** Explicit replacement selects the owner; legacy duplicates retain the topmost owner. */
export function enforceSingleTemplateFill(cards:FridgeCard[],aspect:number,preferredId:string=''):string[] {
  const full=cards.filter(card=>card.template?.fill);if(full.length<2)return [];
  const owner=full.find(card=>card.id===preferredId)??full.reduce((a,b)=>b.z>a.z?b:a);
  const released:string[]=[];
  for(const card of full)if(card!==owner){releaseTemplateFill(card,aspect);released.push(card.id);}
  return released;
}
export class TemplateFillPlacement {
  id:string='';fill:boolean=false;x:number=0;y:number=0;w:number=0;h:number=0;rot:number=0;
  freePlacement?:TemplateFreePlacement;
}
export function templateFillState(cards:FridgeCard[]):TemplateFillPlacement[]{
  return cards.filter(card=>card.template!==undefined).map((card:FridgeCard):TemplateFillPlacement=>({id:card.id,fill:card.template!.fill,x:card.x,y:card.y,w:card.w,h:card.h,rot:card.rot,freePlacement:card.template!.freePlacement?JSON.parse(JSON.stringify(card.template!.freePlacement)) as TemplateFreePlacement:undefined}));
}
/** Undo the paired placement change without replacing peers' content or live capability data. */
export function restoreTemplateFillState(entries:TemplateFillPlacement[],cards:FridgeCard[],aspect:number):void {
  for(const entry of entries){const card=cards.find(c=>c.id===entry.id);if(!card?.template)continue;
    card.x=entry.x;card.y=entry.y;card.w=entry.w;card.h=entry.h;card.rot=entry.rot;card.template.fill=entry.fill;
    card.template.freePlacement=entry.freePlacement?JSON.parse(JSON.stringify(entry.freePlacement)) as TemplateFreePlacement:undefined;
  }
  enforceSingleTemplateFill(cards,aspect);
}
