import { prepareTemplateDigits, preparePetCourseFont } from '../model/TemplateFont';
import { FridgeCard } from '../model/CardSchema';
import { TemplateScene, TemplateMark, cardTemplateScene } from '../model/TemplateScene';
import { paintTemplate } from '../model/TemplatePaint';
import { sceneImage } from '../model/SceneImageCache';
@Component
export struct TemplateFace {
  @Prop @Watch('sceneChanged') card:FridgeCard=new FridgeCard();
  @Prop @Watch('sceneChanged') tick:number=0;
  @Prop @Watch('redraw') scaleFactor:number=1;
  @Prop snapshot:boolean=false;
  // The picker provides the exact preview size and registers digits once for the sheet.
  @Prop fixedPreview:boolean=false;
  private base:CanvasRenderingContext2D=new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private ink:CanvasRenderingContext2D=new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private ready:boolean=false;
  private inkReady:boolean=false;
  @State private areaW:number=0;
  @State private areaH:number=0;
  @State paintGen:number=0;
  aboutToAppear():void {this.scene();if(!this.fixedPreview)prepareTemplateDigits(this.getUIContext());
    if(this.card.template?.id==='pet-timetable')preparePetCourseFont(this.getUIContext());}
  private cachedCard:FridgeCard|null=null;
  private cachedTick:number=-1;
  @State cachedScene:TemplateScene=new TemplateScene();
  private scene():TemplateScene{if(this.cachedCard!==this.card||this.cachedTick!==this.tick){this.cachedCard=this.card;this.cachedTick=this.tick;this.cachedScene=cardTemplateScene(this.card,this.tick);}return this.cachedScene;}
  private drawW():number{return this.areaW>0?this.areaW:this.card.w*this.scaleFactor;}
  private drawH():number{return this.areaH>0?this.areaH:this.card.h*this.scaleFactor;}
  private unit():number{return Math.min(this.drawW()/this.scene().width,this.drawH()/this.scene().height);}
  private indexedScene:TemplateScene|null=null;
  private layerImages:Map<number,TemplateMark[]>=new Map();
  private photos(layer:number):TemplateMark[]{
    const scene=this.scene();
    if(this.indexedScene!==scene){
      this.indexedScene=scene;this.layerImages.clear();
      for(const mark of scene.marks){
        if(mark.kind!=='image')continue;
        let marks=this.layerImages.get(mark.layer);
        if(!marks){marks=[];this.layerImages.set(mark.layer,marks);}
        marks.push(mark);
      }
    }
    return this.layerImages.get(layer)??[];
  }
  private hasBackdropImage():boolean{return this.photos(0).length>0;}
  private sceneChanged():void {this.cachedCard=null;this.scene();this.redraw();}
  private redraw():void {
    this.drawBase();
    this.drawInk();
  }
  private drawBase():void {
    const w=this.drawW(),h=this.drawH();
    if(this.ready&&w>0&&h>0)paintTemplate(this.base,this.scene(),w,h,0,this.card.template?.fill===true||this.hasBackdropImage());
  }
  private drawInk():void {
    const w=this.drawW(),h=this.drawH();
    if(this.inkReady&&w>0&&h>0)paintTemplate(this.ink,this.scene(),w,h,2,true);
  }
  private resized(area:Area):void {
    if(this.fixedPreview)return;
    const w=Number(area.width),h=Number(area.height);
    if(w<=0||h<=0||(this.areaW===w&&this.areaH===h))return;
    const hadArea=this.areaW>0&&this.areaH>0;
    this.areaW=w;this.areaH=h;
    if(hadArea||w!==this.card.w*this.scaleFactor||h!==this.card.h*this.scaleFactor)this.redraw();
  }
  private photoAt(layer:number,index:number):TemplateMark{return this.photos(layer)[index]??new TemplateMark();}
  @Builder
  images(layer:number){ForEach(this.photos(layer).map((_mark:TemplateMark,index:number)=>index),(index:number)=>{
    Image(sceneImage(this.photoAt(layer,index).src)).syncLoad(this.snapshot)
      .width(this.photoAt(layer,index).w*this.unit()).height(this.photoAt(layer,index).h*this.unit())
      .position({x:(this.drawW()-this.scene().width*this.unit())/2+this.photoAt(layer,index).x*this.unit(),y:(this.drawH()-this.scene().height*this.unit())/2+this.photoAt(layer,index).y*this.unit()})
      .rotate({angle:this.photoAt(layer,index).angle})
      .objectFit(this.photoAt(layer,index).fit==='contain'?ImageFit.Contain:ImageFit.Cover).borderRadius(this.photoAt(layer,index).r*this.unit()).clip(this.photoAt(layer,index).r>0).draggable(false)
      .opacity(this.photoAt(layer,index).opacity).hitTestBehavior(HitTestMode.None)
  },(index:number)=>String(index))}

  build(){
    Stack({alignContent:Alignment.TopStart}){
      if(this.hasBackdropImage()){
        if(this.scene().surface&&!this.card.template?.fill){
          Column().width('100%').height('100%').backgroundColor(this.scene().background)
        }
        this.images(0)
      }
      Canvas(this.base).width('100%').height('100%').opacity(this.paintGen%2===0?1:.999)
        .onReady(()=>{this.ready=true;this.drawBase();Promise.resolve().then(()=>{if(this.ready)this.paintGen++;});})
        .onAreaChange((_old:Area,area:Area)=>this.resized(area))
        .onDisAppear(()=>{this.ready=false;})
      if(/(paper|ledger|slips|sleeve|receipt)/.test(this.card.template?.id??'')){Image($rawfile('template-paper.webp')).width('100%').height('100%').objectFit(ImageFit.Cover).opacity(.09).hitTestBehavior(HitTestMode.None)}
      this.images(1)
      if(this.scene().marks.some((m)=>m.layer===2&&m.kind!=='image')){Canvas(this.ink).width('100%').height('100%').onReady(()=>{this.inkReady=true;this.drawInk();}).onDisAppear(()=>{this.inkReady=false;})}
      this.images(2)
      this.images(3)
    }.width('100%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
  }
}
