import { FridgeCard, CanvasElement, ElementBox } from './CardSchema';
import { CardTemplate, newCardTemplate } from './CardTemplate';
import { templatePhotoBox, templateSubjectBox } from './TemplatePhotoGeometry';
export const PHOTO_CLOCK_POSITIONS:string[]=['top-left','top','top-right','bottom-left','bottom','bottom-right'];
export function isDepthClockTemplate(id:string):boolean{return id==='portrait'||id==='portrait-magazine';}
export function isPortraitEnsemble(id:string):boolean{return id==='mix-portrait'||id==='face-portrait-clock';}
export function isDepthSubjectTemplate(id:string):boolean{
 return id==='portrait'||id==='portrait-magazine'||id==='anniversary-zine'||id==='anniversary-photo'||id==='mix-portrait'||id==='mix-memory'||id==='face-portrait-clock'||id==='face-memory-photo';
}
export class PhotoClockLayout {x:number=0;y:number=0;w:number=0;h:number=0;size:number=0;stacked:boolean=false;}
export function photoClockLayout(width:number,height:number,position:string='top',templateId:string='portrait'):PhotoClockLayout{
 const out=new PhotoClockLayout(),side=position.endsWith('-left')||position.endsWith('-right');out.stacked=side;
 if(templateId==='anniversary-zine'){
  out.size=height<180?68:106;out.w=width*.88;out.h=out.size*1.12;out.x=(width-out.w)/2;out.y=height<180?10:14;out.stacked=false;return out;
 }
 if(templateId==='portrait-magazine'){
  out.size=side?Math.min(70,width*.24,height*.26):Math.min(76,width*.255,height*.30);
  out.w=side?width*.42:width*.90;out.h=out.size*(side?2.2:1.16);out.x=side?(position.endsWith('-right')?width-out.w-width*.04:width*.04):(width-out.w)/2;
  const inset=Math.min(12,height*.04),header=!side&&!position.startsWith('bottom')&&height>=140?14:0;
  out.y=position.startsWith('bottom')?Math.max(0,height-out.h-inset):Math.min(Math.max(0,height-out.h),inset+header);return out;
 }
 out.size=side?Math.min(70,width*.24,height*.27):Math.min(82,width*.274,height*.32);
 out.w=side?width*.42:width*.94;out.h=out.size*(side?2.24:1.2);out.x=side?(position.endsWith('-right')?width-out.w-width*.04:width*.04):(width-out.w)/2;
 const inset=Math.min(18,height*.065);out.y=position.startsWith('bottom')?height-out.h-inset:inset;return out;
}
export function photoControlRegion(card:FridgeCard):ElementBox{
 const box=new ElementBox(),wide=card.w/card.h>=1.5,id=card.template?.id??'';box.x=0;box.y=0;box.w=300;box.h=300*card.h/card.w;
 if(id==='portrait'){
  if(card.template!.photoFraming!=='cover'){box.y=box.h<180?44:74;box.h=Math.max(1,box.h-box.y);}
 }else if(id==='portrait-magazine'){
  if(card.template!.photoFraming!=='cover'){box.y=box.h<180?48:82;box.h=Math.max(1,box.h-box.y);}
 }else if(id==='anniversary-zine'){
  box.h=wide?150:300;
  if(card.template!.photoFraming!=='cover'){box.y=wide?20:46;box.h=Math.max(1,box.h-box.y);}
 }else if(id==='anniversary-photo'){
  box.x=0;box.y=0;box.w=wide?156:300;box.h=wide?150:212;
 }else if(isPortraitEnsemble(id)){
  box.h=wide?150:300;
 }else{box.x=wide?148:138;box.y=wide?16:58;box.w=wide?134:140;box.h=wide?118:169;}
 return box;
}
export function portraitPhotoFrame(card:FridgeCard,photo:CanvasElement):ElementBox{
 const region=photoControlRegion(card),t=card.template!,subject=photo.depthEnabled&&!!photo.depthForeground&&t.photoMode!=='photo';
 const box=templatePhotoBox(photo,t,region.w,region.h,t.photoFraming==='cover'&&!subject,subject);box.x+=region.x;box.y+=region.y;return box;
}
export class PhotoSamples {width:number=0;height:number=0;rgba:number[]=[];}
/** Encode a 16x16 quantized silhouette alpha grid (256 hex chars) so pure scene rendering knows real empty space around ears/head. */
export function encodeDepthGrid(subject:PhotoSamples):string {
 if(!subject.width||!subject.height||subject.rgba.length<subject.width*subject.height*4)return '';
 let out='';
 for(let r=0;r<16;r++)for(let c=0;c<16;c++){
  let sum=0,count=0;
  for(let sy=0;sy<2;sy++)for(let sx=0;sx<2;sx++){
   const px=Math.min(subject.width-1,Math.floor((c+(sx+.5)/2)/16*subject.width));
   const py=Math.min(subject.height-1,Math.floor((r+(sy+.5)/2)/16*subject.height));
   sum+=(subject.rgba[(py*subject.width+px)*4+3]??0)/255;count++;
  }
  const nibble=Math.max(0,Math.min(15,Math.round(sum/count*15)));
  out+=nibble.toString(16);
 }
 return out;
}
function sampleDepthGrid(grid:string,u:number,v:number):number {
 if(u<0||u>=1||v<0||v>=1)return 0;
 const col=Math.min(15,Math.floor(u*16)),row=Math.min(15,Math.floor(v*16));
 return parseInt(grid.charAt(row*16+col),16)/15;
}
function clockAlphaOverlap(card:FridgeCard):number[] {
 const photo=card.elements.find(e=>e.kind==='image'&&!!e.src),t=card.template;
 if(!photo||!t||!t.depth||!photo.depthEnabled||!photo.depthForeground)return [1,1];
 const id=t.id,wide=card.w/card.h>=1.5,sceneH=isDepthClockTemplate(id)?300*card.h/card.w:wide?150:300;
 const frame=portraitPhotoFrame(card,photo),front=t.photoMode!=='photo'?frame:templateSubjectBox(photo,frame);
 const clock=isPortraitEnsemble(id)?portraitEnsembleClockBox(wide):photoClockLayout(300,sceneH,t.clockPosition??'top',id);
 const rows=clock.stacked?2:1,columns=clock.stacked?2:5;
 const grid=t.depthGrid&&t.depthGrid.length===256?t.depthGrid:'';
 if(grid.length===256){
  let totalAlpha=0,maxCell=0;
  for(let row=0;row<rows;row++)for(let col=0;col<columns;col++){
   const x=clock.x+col*clock.w/columns,y=clock.y+row*clock.size*1.04,w=clock.w/columns,h=clock.size;
   let cellAlpha=0;
   for(let sy=0;sy<4;sy++)for(let sx=0;sx<4;sx++){
    const px=x+(sx+.5)/4*w,py=y+(sy+.5)/4*h;
    cellAlpha+=sampleDepthGrid(grid,(px-front.x)/Math.max(1,front.w),(py-front.y)/Math.max(1,front.h));
   }
   const ratio=cellAlpha/16;
   if(ratio>maxCell)maxCell=ratio;
   totalAlpha+=ratio;
  }
  return [maxCell,totalAlpha/(rows*columns)];
 }
 let totalBox=0,maxBox=0;
 for(let row=0;row<rows;row++)for(let col=0;col<columns;col++){
  const x=clock.x+col*clock.w/columns,y=clock.y+row*clock.size*1.04,w=clock.w/columns,h=clock.size;
  const overlapW=Math.max(0,Math.min(x+w,front.x+front.w)-Math.max(x,front.x));
  const overlapH=Math.max(0,Math.min(y+h,front.y+front.h)-Math.max(y,front.y));
  const ratio=overlapW*overlapH/(w*h);
  if(ratio>maxBox)maxBox=ratio;
  totalBox+=ratio;
 }
 return [maxBox,totalBox/(rows*columns)];
}
/** Pixel-silhouette safety when depthGrid is present; conservative bounding-box fallback for legacy saved cards. */
export function photoClockDepthAllowed(card:FridgeCard):boolean {
 const photo=card.elements.find(e=>e.kind==='image'&&!!e.src),t=card.template;
 if(!photo||!t||!t.depth||!photo.depthEnabled||!photo.depthForeground)return false;
 if(t.id==='anniversary-zine'||t.id==='anniversary-photo'||t.id==='mix-memory'||t.id==='face-memory-photo')return true;
 const metrics=clockAlphaOverlap(card),hasGrid=!!(t.depthGrid&&t.depthGrid.length===256);
 if(hasGrid)return metrics[0]<=.76&&metrics[1]<=.58;
 return metrics[0]<=.46&&metrics[1]<=.38;
}
function portraitEnsembleClockBox(wide:boolean):PhotoClockLayout{
 const out=new PhotoClockLayout();out.x=wide?18:20;out.y=wide?40:44;out.w=wide?146:260;out.size=wide?56:78;out.h=out.size*1.16;out.stacked=false;return out;
}
export class PhotoCompositionViewport {unit:number=1;offsetX:number=0;offsetY:number=0;}
/** Match the renderer's centered scene, including letterboxing on a filled canvas. */
export function photoCompositionViewport(card:FridgeCard,scale:number):PhotoCompositionViewport {
 const id=card.template?.id??'',out=new PhotoCompositionViewport(),height=isDepthClockTemplate(id)?300*card.h/card.w:card.w/card.h>=1.5?150:300;
 out.unit=Math.min(card.w/300,card.h/height)*scale;
 out.offsetX=(card.w*scale-300*out.unit)/2;out.offsetY=(card.h*scale-height*out.unit)/2;return out;
}
export class PhotoGesturePoint {id:number=0;x:number=0;y:number=0;}
export class PhotoCameraPose {zoom:number=1;offsetX:number=0;offsetY:number=0;}
/** Pointer coordinates and camera dimensions use the same local scene units. */
export class PhotoCameraGesture {
 private ids:string='';private centerX:number=0;private centerY:number=0;private distance:number=1;private initial:PhotoCameraPose=new PhotoCameraPose();
 reset():void{this.ids='';}
 update(points:PhotoGesturePoint[],config:CardTemplate,region:ElementBox):PhotoCameraPose{
  const result=new PhotoCameraPose();result.zoom=config.zoom;result.offsetX=config.offsetX;result.offsetY=config.offsetY;
  if(!points.length){this.reset();return result;}
  const selected=points.slice(0,2).sort((a,b)=>a.id-b.id),ids=selected.map(p=>p.id).join(':'),cx=selected.reduce((n,p)=>n+p.x,0)/selected.length,cy=selected.reduce((n,p)=>n+p.y,0)/selected.length;
  const distance=selected.length>1?Math.max(1,Math.hypot(selected[1].x-selected[0].x,selected[1].y-selected[0].y)):1;
  if(ids!==this.ids){this.ids=ids;this.centerX=cx;this.centerY=cy;this.distance=distance;this.initial=result;return result;}
  result.zoom=Math.max(.25,Math.min(4,this.initial.zoom*distance/this.distance));const ratio=result.zoom/this.initial.zoom;
  const originX=region.x+region.w/2+this.initial.offsetX*region.w,originY=region.y+region.h/2+this.initial.offsetY*region.h;
  result.offsetX=Math.max(-1,Math.min(1,(cx+(originX-this.centerX)*ratio-region.x-region.w/2)/region.w));
  result.offsetY=Math.max(-1,Math.min(1,(cy+(originY-this.centerY)*ratio-region.y-region.h/2)/region.h));return result;
 }
}
export class PhotoClockRecommendation {position:string='top';ink:string='';}
function sample(image:PhotoSamples,u:number,v:number):number[]{if(!image.width||u<0||v<0||u>=1||v>=1)return [0,0,0,0];const i=(Math.floor(v*image.height)*image.width+Math.floor(u*image.width))*4;return image.rgba.slice(i,i+4);}
function luma(rgb:number[]):number{return (rgb[0]*.2126+rgb[1]*.7152+rgb[2]*.0722)/255;}
/** Scores real alpha coverage (especially the upper subject) and visual texture in each time region. */
export function recommendPhotoClock(card:FridgeCard,subject:PhotoSamples,original:PhotoSamples,background:string):PhotoClockRecommendation{
 const result=new PhotoClockRecommendation(),photo=card.elements.find(e=>e.kind==='image'&&!!e.src);if(!photo)return result;
 const id=card.template?.id??'portrait',frame=portraitPhotoFrame(card,photo),subjectMode=photo.depthEnabled&&!!photo.depthForeground&&card.template?.photoMode!=='photo',front=subjectMode?frame:templateSubjectBox(photo,frame),height=300*card.h/card.w;
 const bg=[parseInt(background.slice(1,3),16),parseInt(background.slice(3,5),16),parseInt(background.slice(5,7),16)];let best=Infinity;
 PHOTO_CLOCK_POSITIONS.forEach((position,index)=>{
  const box=photoClockLayout(300,height,position,id);let occupied=0,bright=0,squared=0,n=0;
  for(let row=0;row<12;row++)for(let col=0;col<16;col++){
   const x=box.x+(col+.5)/16*box.w,y=box.y+(row+.5)/12*box.h,uvY=(y-front.y)/front.h,mask=sample(subject,(x-front.x)/front.w,uvY),alpha=(mask[3]??0)/255;
   occupied+=alpha*(uvY<.42?1.7:1);const raw=subjectMode?[...bg,255]:sample(original,(x-frame.x)/frame.w,(y-frame.y)/frame.h),a=(raw[3]??0)/255;
   const value=luma(raw)*a+luma(bg)*(1-a);bright+=value;squared+=value*value;n++;
  }
  const mean=bright/n,variance=Math.max(0,squared/n-mean*mean),score=occupied/n*5+Math.sqrt(variance)*1.3+index*.006;
  if(score<best){best=score;result.position=position;result.ink=mean>.56?'#202222':'#FFFFFF';}
 });return result;
}
/** Jointly optimizes zoom, offsetX, and offsetY so the subject silhouette gently overlaps typography (8%..34%) right on import. */
export function autoFramePhotoDepth(card:FridgeCard):boolean{
 const photo=card.elements.find(e=>e.kind==='image'&&!!e.src),t=card.template;
 if(!photo||!t||!photo.depthEnabled||!photo.depthForeground||t.photoMode!=='photo')return false;
 const region=photoControlRegion(card);
 const prevPos=t.clockPosition,prevZoom=t.zoom,prevX=t.offsetX,prevY=t.offsetY;
 let bestScore=-999,bestPos=prevPos??'top',bestZ=Math.max(1,prevZoom),bestX=0,bestY=0,found=false;
 const zooms:number[]=[1,1.12,1.24];
 const positions:string[]=isDepthClockTemplate(t.id)?['top','top-left','top-right','bottom']:['top'];
 for(const pos of positions){
  t.clockPosition=pos;
  for(const z of zooms){
   t.zoom=z;
   const origin=newCardTemplate(t.id);origin.zoom=z;
   const base=templatePhotoBox(photo,origin,region.w,region.h,true);
   const mx=Math.max(0,(base.w-region.w)/2/region.w),my=Math.max(0,(base.h-region.h)/2/region.h);
   const xs:number[]=mx>.04?[0,-mx*.5,mx*.5]:[0];
   for(const ox of xs){
    t.offsetX=ox;
    for(let step=12;step>=0;step--){
     t.offsetY=-my+2*my*(step/12);
     if(!photoClockDepthAllowed(card))continue;
     const ov=clockAlphaOverlap(card)[1];
     // Sweet spot: 8%..32% overlap creates vivid iOS-style depth without obscuring digits!
     const sweet=ov>=.06&&ov<=.34?2.5-Math.abs(ov-.18)*4:(ov<.06?ov*8:1-ov);
     const posBonus=pos==='top'?.4:0,zoomPenalty=(z-1)*.35;
     const score=sweet+posBonus-zoomPenalty;
     if(score>bestScore){bestScore=score;bestPos=pos;bestZ=z;bestX=ox;bestY=t.offsetY;found=true;}
    }
   }
  }
 }
 if(found){t.clockPosition=bestPos;t.zoom=bestZ;t.offsetX=bestX;t.offsetY=bestY;return true;}
 t.clockPosition=prevPos;t.zoom=prevZoom;t.offsetX=prevX;t.offsetY=prevY;
 return photoClockDepthAllowed(card);
}
