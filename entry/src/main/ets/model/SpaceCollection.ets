import { HtmlCardTemplate } from './HtmlCardTemplate';
import { fileIo } from '@kit.CoreFileKit';
import { FridgeCard, FridgeState, CanvasElement, normalizeState } from './CardSchema';
import { cardViewSnapshot } from './CardViewSnapshot';
import { toggleTemplateCanvasFill } from './TemplateCanvasPlacement';
import { writeMaterialFile } from './MaterialAssets';

export class CollectedObject {
  id:string=''; name:string=''; card:FridgeCard=new FridgeCard();
}
/** A detached, normal-sized object. Reuse never aliases or replaces its source. */
export function collectableCard(source:FridgeCard,aspect:number):FridgeCard {
  const card=cardViewSnapshot(source);card.subjectBorder=source.subjectBorder;
  if(source.html)card.html=JSON.parse(JSON.stringify(source.html)) as HtmlCardTemplate;
  if(card.template?.fill)toggleTemplateCanvasFill(card,aspect);
  card.groupId='';card.hidden=false;card.depthGroup=false;card.reliefSrc='';
  return card;
}
export class SpaceCollection {
  items:CollectedObject[]=[];
  private path:string='';
  init(context:Context):void {
    this.path=context.filesDir+'/collected-objects.json';
    if(!fileIo.accessSync(this.path))return;
    const raw=JSON.parse(fileIo.readTextSync(this.path)) as CollectedObject[];
    if(!Array.isArray(raw))throw new Error('收藏文件无法读取');
    this.items=raw.filter((item:CollectedObject):boolean=>typeof item.id==='string'&&!!item.card).map((item:CollectedObject):CollectedObject=>{
      const state=new FridgeState();state.cards=[item.card];
      const copy=new CollectedObject();copy.id=item.id;copy.name=String(item.name).slice(0,80);copy.card=normalizeState(state).cards[0];return copy;
    }).filter((item:CollectedObject):boolean=>!!item.card);
  }
  save(source:FridgeCard,name:string,aspect:number):boolean {
    const card=collectableCard(source,aspect);
    // Geometry does not create another copy of the same keepsake.
    const content=(value:FridgeCard):string=>{const copy=collectableCard(value,aspect);copy.id='';copy.x=0;copy.y=0;copy.rot=0;copy.z=0;copy.elements.forEach((el:CanvasElement,index:number):void=>{const old=el.id;el.id='element_'+index;if(copy.html?.previewElementId===old)copy.html.previewElementId=el.id;});return JSON.stringify(copy);};
    if(this.items.some((item:CollectedObject):boolean=>content(item.card)===content(card)))return false;
    const item=new CollectedObject();item.id='object_'+Date.now()+'_'+this.items.length;item.name=name;item.card=card;
    const next=[item].concat(this.items);
    writeMaterialFile(this.path,JSON.stringify(next));this.items=next;return true;
  }
  remove(id:string):void {
    const next=this.items.filter((item:CollectedObject):boolean=>item.id!==id);writeMaterialFile(this.path,JSON.stringify(next));this.items=next;
  }
}
