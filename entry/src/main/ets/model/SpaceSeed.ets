import { fileIo } from '@kit.CoreFileKit';
import { FridgeState, FridgeCard, CanvasElement } from './CardSchema';
import { makeTemplateCards } from './TemplateFactory';
import { MaterialAssets, MaterialAsset } from './MaterialAssets';

function addText(card:FridgeCard,id:string,textValue:string,x:number,y:number,w:number,h:number,fontSize:number,color:string,bold:boolean=false):void {
  const el=new CanvasElement();el.id=id;el.text=textValue;el.x=x;el.y=y;el.w=w;el.h=h;el.fs=fontSize;el.color=color;el.bold=bold;card.elements.push(el);
}
async function seedResource(context:Context,name:string):Promise<string>{
  const path=context.filesDir+'/'+name;
  if(!fileIo.accessSync(path)){
    const bytes=await context.resourceManager.getRawFileContent(name),file=fileIo.openSync(path,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE);
    try{fileIo.writeSync(file.fd,bytes.buffer);}finally{fileIo.closeSync(file);}
  }
  return 'file://'+path;
}
/** Example objects use the existing card, template and material pipelines. */
export async function makeSpaceSeed(context:Context,makeId:()=>string):Promise<FridgeState>{
  const state=new FridgeState();state.fridge='space';state.canvasDimension='4*4';state.canvasAspect=1;
  state.background.mode='photo';state.background.color='#DCE4E1';state.background.src=await seedResource(context,'sample-enamel.svg');state.background.photo=state.background.src;
  const assets=new MaterialAssets();await assets.init(context);const photo=assets.items.find((item:MaterialAsset):boolean=>item.photoSource);
  const print=new FridgeCard();print.id=makeId();print.x=26;print.y=48;print.w=141;print.h=179;print.rot=-6;print.paper='#FAFAF5';print.material='custom';
  const image=new CanvasElement();image.id=makeId();image.kind='image';image.src=photo?.original??'';image.x=.06;image.y=.05;image.w=.88;image.h=.78;print.elements=[image];
  addText(print,makeId(),'窗边的下午',.08,.86,.84,.10,12,'#575951');print.memento='示例照片\n\n照片的背面可以留一句话。换成自己的照片后，写下那天的小事。';
  const note=new FridgeCard();note.id=makeId();note.x=194;note.y=55;note.w=119;note.h=109;note.rot=5;note.paper='#F3DA7E';note.material='custom';
  addText(note,makeId(),'周末去海边',.10,.16,.82,.29,18,'#403D2D',true);addText(note,makeId(),'带相机\n慢一点回来',.10,.51,.80,.36,13,'#686044');note.memento='示例便笺\n\n可以继续用原来的自由编辑器改文字、配色和排版。';
  const ticket=new FridgeCard();ticket.id=makeId();ticket.x=164;ticket.y=264;ticket.w=157;ticket.h=84;ticket.rot=7;ticket.paper='#DFEAF0';ticket.material='custom';
  addText(ticket,makeId(),'海边的夜晚',.09,.13,.84,.28,19,'#254C61',true);addText(ticket,makeId(),'LIVE  /  11.08',.09,.48,.84,.16,10,'#426A7A');addText(ticket,makeId(),'入场留念 · 示例票根',.09,.75,.84,.13,9,'#426A7A');ticket.memento='示例票根\n\n把票根、照片和当天听的唱片放在一起。真正值得留下的，是它们之间的故事。';
  const album=makeTemplateCards('album-record',1,makeId)[0];album.x=33;album.y=308;album.w=110;album.h=110;album.rot=-4;
  album.capability={k:'album',title:'潮汐',artist:'示例唱片',albumCover:await seedResource(context,'sample-tide.svg'),albumSource:'manual'};
  album.memento='示例唱片 · 原创演示封面\n\n编辑时可以从素材库换成自己的专辑封面。';
  state.cards=[print,note,ticket,album];state.cards.forEach((card:FridgeCard,index:number):void=>{card.z=index+1;});state.maxZ=4;return state;
}
