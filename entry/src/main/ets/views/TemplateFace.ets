import { FridgeCard } from '../model/CardSchema';
import { TemplateScene, TemplateMark, cardTemplateScene } from '../model/TemplateScene';
import { paintTemplate } from '../model/TemplatePaint';
import { sceneImage } from '../model/SceneImageCache';
@Component
export struct TemplateFace {
  @Prop @Watch('sceneChanged') card:FridgeCard=new FridgeCard();
  @Prop @Watch('sceneChanged') tick:number=0;
  @Prop @Watch('sceneChanged') scaleFactor:number=1;
  @Prop snapshot:boolean=false;
  private base:CanvasRenderingContext2D=new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private ink:CanvasRenderingContext2D=new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private ready:boolean=false;
  private inkReady:boolean=false;
  private areaW:number=0;
  private areaH:number=0;
  @State paintGen:number=0;
  aboutToAppear():void {this.scene();try{this.getUIContext().getFont().registerFont({familyName:'TemplateDigits',familySrc:$rawfile('template-digits.ttf')});}catch(_){}}
  private cachedCard:FridgeCard|null=null;
  private cachedTick:number=-1;
  @State cachedScene:TemplateScene=new TemplateScene();
  private scene():TemplateScene{if(this.cachedCard!==this.card||this.cachedTick!==this.tick){this.cachedCard=this.card;this.cachedTick=this.tick;this.cachedScene=cardTemplateScene(this.card,this.tick);}return this.cachedScene;}
  private drawW():number{return this.areaW>0?this.areaW:this.card.w*this.scaleFactor;}
  private drawH():number{return this.areaH>0?this.areaH:this.card.h*this.scaleFactor;}
  private unit():number{return Math.min(this.drawW()/this.scene().width,this.drawH()/this.scene().height);}
  private photos(layer:number):TemplateMark[]{return this.scene().marks.filter((m)=>m.kind==='image'&&m.layer===layer);}
  private sceneChanged():void {this.cachedCard=null;this.scene();this.redraw();}
  private redraw():void {
    if(!this.ready&&!this.inkReady)return;
    const scene=this.scene(),w=this.drawW(),h=this.drawH();
    if(w<=0||h<=0)return;
    if(this.ready)paintTemplate(this.base,scene,w,h,0,this.card.template?.fill===true);
    if(this.inkReady&&scene.marks.some((m)=>m.layer===2&&m.kind!=='image'))paintTemplate(this.ink,scene,w,h,2,true);
  }
  private photoAt(layer:number,index:number):TemplateMark{return this.photos(layer)[index]??new TemplateMark();}
  @Builder
  images(layer:number){ForEach(this.photos(layer).map((_mark:TemplateMark,index:number)=>index),(index:number)=>{
    Image(sceneImage(this.photoAt(layer,index).src)).syncLoad(this.snapshot)
      .width(this.photoAt(layer,index).w*this.unit()).height(this.photoAt(layer,index).h*this.unit())
      .position({x:(this.card.w*this.scaleFactor-this.scene().width*this.unit())/2+this.photoAt(layer,index).x*this.unit(),y:(this.card.h*this.scaleFactor-this.scene().height*this.unit())/2+this.photoAt(layer,index).y*this.unit()})
      .rotate({angle:this.photoAt(layer,index).angle})
      .objectFit(this.photoAt(layer,index).fit==='contain'?ImageFit.Contain:ImageFit.Cover).borderRadius(this.photoAt(layer,index).r*this.unit()).clip(this.photoAt(layer,index).r>0).draggable(false).hitTestBehavior(HitTestMode.None)
  },(index:number)=>String(index))}

  build(){
    Stack({alignContent:Alignment.TopStart}){
      Canvas(this.base).width('100%').height('100%').opacity(this.paintGen%2===0?1:.999)
        .onReady(()=>{this.ready=true;this.redraw();Promise.resolve().then(()=>{if(this.ready)this.paintGen++;});})
        .onAreaChange((_old:Area,area:Area)=>{this.areaW=Number(area.width);this.areaH=Number(area.height);this.redraw();Promise.resolve().then(()=>{if(this.ready)this.paintGen++;});})
        .onDisAppear(()=>{this.ready=false;})
      if(/(paper|ledger|slips|sleeve|receipt)/.test(this.card.template?.id??'')){Image($rawfile('template-paper.webp')).width('100%').height('100%').objectFit(ImageFit.Cover).opacity(.09).hitTestBehavior(HitTestMode.None)}
      this.images(1)
      if(this.scene().marks.some((m)=>m.layer===2&&m.kind!=='image')){Canvas(this.ink).width('100%').height('100%').onReady(()=>{this.inkReady=true;this.redraw();Promise.resolve().then(()=>{if(this.inkReady)this.paintGen++;});}).onAreaChange(()=>this.redraw()).onDisAppear(()=>{this.inkReady=false;})}
      this.images(3)
    }.width('100%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
  }
}
