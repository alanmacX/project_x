import { FridgeCard, CanvasElement } from './CardSchema';
import { newCardTemplate } from './CardTemplate';
import { photoControlRegion } from './TemplatePhotoComposition';
import { templatePhotoBox } from './TemplatePhotoGeometry';

/** Keep original-photo editing 100% edge-to-edge without any artificial solid-color ceiling. */
export function constrainTemplatePhotoCover(card:FridgeCard):void {
  const config=card.template,photo=card.elements.find((e:CanvasElement):boolean=>e.kind==='image');
  if(!config||!photo||config.photoMode!=='photo')return;
  config.photoFraming='cover';config.zoom=Math.max(1,Math.min(4,config.zoom));
  const region=photoControlRegion(card),origin=newCardTemplate(config.id);origin.zoom=config.zoom;
  const frame=templatePhotoBox(photo,origin,region.w,region.h,true);
  const mx=Math.max(0,(frame.w-region.w)/2/region.w),my=Math.max(0,(frame.h-region.h)/2/region.h);
  config.offsetX=Math.max(-mx,Math.min(mx,config.offsetX));
  config.offsetY=Math.max(-my,Math.min(my,config.offsetY));
}
