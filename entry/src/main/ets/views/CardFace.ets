import { CanvasBackdrop } from './CanvasBackdrop';
import { CanvasFrame } from './CanvasFrame';
import { CanvasBackground } from '../model/CardSchema';
import { compositionSlot } from '../model/CompositionCatalog';
import { TemplateSnapshot } from './TemplateSnapshot';
import { TemplateFace } from './TemplateFace';
import { sceneImage } from '../model/SceneImageCache';
import { EditorLayerMotion } from '../model/EditorLayerMotion';
import { contourPath } from '../model/ContourPath';
import { cardOutline } from '../model/RenderContours';
import { FridgeCard, materialColors, cardCornerRadius } from '../model/CardSchema';
import { CardCanvas } from './CardCanvas';
import { subjectSurfaceFactor } from '../model/CanvasLayout';
import { cardDepthScale, cardEdgeColor, contourReliefBands, ReliefBand, CARD_SIDE, CARD_CAST_RADIUS, CARD_CAST_Y, CARD_CAST_COLOR, CARD_CONTACT_RADIUS, CARD_CONTACT_Y, CARD_CONTACT_COLOR } from '../model/CardDepth';
/** The same surface, optional frame and depth are used in app, editor, hero and widget. */
@Component
export struct CardFace {
  @Prop templateBackground:CanvasBackground|undefined=undefined;
  @Prop card: FridgeCard = new FridgeCard();
  @Prop scaleFactor: number = 1;
  @Prop tick: number = 0;
  @Prop lifted: boolean = false;
  @Prop widget: boolean = false;
  @Prop petHop: number = 0;
  @Prop snapshot: boolean = false;
  @Prop offscreen: boolean = false;
  @Prop hideContent: boolean = false;
  @Prop animateContent: boolean = false;
  @State layerMotion: EditorLayerMotion = new EditorLayerMotion();
  @Prop movingLayerId: string = '';
  @Prop moveX: number = 0;
  @Prop moveY: number = 0;
  private pathKey: string = '';
  private outlineRef: Object | null = null;
  private pathCommands: string = '';
  private commands(): string {
    if (this.card.shape !== 'subject' || cardOutline(this.card).length === 0) return '';
    const key = this.card.w + ':' + this.card.h + ':' + this.scaleFactor + ':' + this.card.subjectBorder + ':' + this.card.cutout + ':' + this.card.subjectVersion;
    if (key === this.pathKey && (this.card.cutout.length > 0 || this.outlineRef === cardOutline(this.card))) return this.pathCommands;
    const factor = subjectSurfaceFactor(this.card);
    const width = vp2px(this.card.w * this.scaleFactor), height = vp2px(this.card.h * this.scaleFactor);
    this.pathKey = key; this.outlineRef = cardOutline(this.card); this.pathCommands = contourPath(cardOutline(this.card), width, height, factor);
    return this.pathCommands;
  }
  private depthScale(): number { return cardDepthScale(this.scaleFactor); }
  private paper(): string { return materialColors(this.card.material,this.card.paper,this.card.ink)[0]; }
  private edge(): string { return cardEdgeColor(this.paper(),this.card.shape==='subject'&&this.card.subjectPhoto); }
  private elliptical(): boolean { return this.card.shape === 'round' && this.card.capability?.k !== 'album'; }
  @Builder
  backing(color: string, offset: number, radius: number, shadowColor: string, shadowY: number) {
    if (this.elliptical()) {
      if(radius>0){
        // Concentric silhouettes keep the shadow centered at thumbnail scale;
        // foreground blur on an Ellipse can leave an asymmetric clipped wedge.
        ForEach(contourReliefBands(radius),(band:ReliefBand)=>{
          Ellipse().width(this.card.w*this.scaleFactor+band.extra).height(this.card.h*this.scaleFactor+band.extra)
            .fill(shadowColor).strokeWidth(0).opacity(band.opacity)
            .translate({y:offset+shadowY}).hitTestBehavior(HitTestMode.None)
        },(_band:ReliefBand,index:number):string=>String(index))
      }
      Ellipse().width('100%').height('100%').fill(color).strokeWidth(0)
        .translate({y:offset}).hitTestBehavior(HitTestMode.None)
    } else {
    Column().width('100%').height('100%').backgroundColor(color).borderRadius(cardCornerRadius(this.card,this.scaleFactor))
      .translate({y:offset}).shadow({radius:vp2px(radius),color:shadowColor,offsetY:vp2px(shadowY)}).hitTestBehavior(HitTestMode.None)
    }
  }

  build() {
    Stack() {
      if(this.card.template){
        if(this.card.template.fill&&this.templateBackground&&!(this.card.template.id==='pet-depth-clock'&&this.card.template.petBackdrop==='space'&&this.card.elements.some((e)=>e.kind==='image'&&e.text==='pet-room-backdrop'&&e.src.length>0))){CanvasBackdrop({sceneBackground:this.templateBackground,showFrame:false,snapshot:this.snapshot}).width('100%').height('100%')}
        if(this.offscreen){TemplateSnapshot({card:this.card,tick:this.tick,scaleFactor:this.scaleFactor}).width('100%').height('100%').borderRadius(this.card.template.fill||compositionSlot(this.card.template.id)?.primary===false?0:cardCornerRadius(this.card,this.scaleFactor)).clip(true)}else if(this.widget){TemplateSnapshot({card:this.card,tick:this.tick,scaleFactor:this.scaleFactor,petHop:this.petHop}).width('100%').height('100%').borderRadius(this.card.template.fill||compositionSlot(this.card.template.id)?.primary===false?0:cardCornerRadius(this.card,this.scaleFactor)).clip(true)}else{
        TemplateFace({card:this.card,tick:this.tick,scaleFactor:this.scaleFactor,snapshot:this.snapshot}).width('100%').height('100%').borderRadius(this.card.template.fill||compositionSlot(this.card.template.id)?.primary===false?0:cardCornerRadius(this.card,this.scaleFactor)).clip(true)
        }
        if(this.card.template.fill&&this.templateBackground&&this.templateBackground.frameStyle!=='none'){CanvasFrame({material:this.templateBackground.frameMaterial,style:this.templateBackground.frameStyle}).width('100%').height('100%').hitTestBehavior(HitTestMode.None)}
      }else if(this.card.depthPass==='foreground'){
        CardCanvas({snapshot:this.snapshot,card:this.card,layerMotion:this.layerMotion,scaleFactor:this.scaleFactor,tick:this.tick,widget:this.widget,hideContent:this.hideContent}).width(subjectSurfaceFactor(this.card)*100+'%').height(subjectSurfaceFactor(this.card)*100+'%')
      }else {
      // Soft cast shadow + tight contact shadow + a solid, slightly warm sidewall.
      // The cached face owns these layers; pan/rotation only transform its texture.
      if(this.card.shape==='subject'&&(this.card.reliefSrc.length>0||this.commands().length>0)){
        if(this.card.reliefSrc){
          Image(sceneImage(this.card.reliefSrc)).syncLoad(this.snapshot).width((this.card.w+48)*this.scaleFactor).height((this.card.h+48)*this.scaleFactor)
            .position({x:-24*this.scaleFactor,y:-24*this.scaleFactor}).objectFit(ImageFit.Fill).draggable(false).hitTestBehavior(HitTestMode.None)
        }else{
          // Visible fallback while an off-thread cache is prepared: no shadow nodes.
          Path().commands(this.commands()).fill(this.card.subjectPhoto?'#FFFFFF':this.paper()).stroke(this.card.subjectPhoto?'#FFFFFF':this.paper())
            .strokeWidth(this.card.subjectBorder?6*this.scaleFactor:0).strokeLineJoin(LineJoinStyle.Round).antiAlias(true).width('100%').height('100%').hitTestBehavior(HitTestMode.None)
        }
      }else{
      Stack() {
        this.backing(this.edge(),CARD_SIDE*this.depthScale(),(this.lifted?13:CARD_CAST_RADIUS)*this.depthScale(),CARD_CAST_COLOR,(this.lifted?8:CARD_CAST_Y)*this.depthScale())
        this.backing(this.edge(),CARD_SIDE*this.depthScale(),CARD_CONTACT_RADIUS*this.depthScale(),CARD_CONTACT_COLOR,CARD_CONTACT_Y*this.depthScale())
        this.backing(this.edge(),CARD_SIDE*this.depthScale(),0,'#00000000',0)
        this.backing(this.card.shape==='subject'&&this.card.subjectPhoto?'#FFFFFF':this.paper(),0,0,'#00000000',0)
      }.width('100%').height('100%')
      }
      CardCanvas({ snapshot:this.snapshot, layerMotion:this.layerMotion, card: this.card, scaleFactor: this.scaleFactor, tick: this.tick, widget: this.widget, hideContent: this.hideContent, animateContent:this.animateContent,
        movingLayerId: this.movingLayerId, moveX: this.moveX, moveY: this.moveY })
        .width((subjectSurfaceFactor(this.card) * 100) + '%').height((subjectSurfaceFactor(this.card) * 100) + '%')
        .borderRadius(this.elliptical() ? 0 : cardCornerRadius(this.card,this.scaleFactor)).border({ width: this.card.frame && this.card.shape !== 'subject' && !this.elliptical() ? 3 * this.scaleFactor : 0, color: '#FFFFFF' })
      if (this.elliptical()) {
        Ellipse().width('100%').height('100%').fill(Color.Transparent)
          .stroke(this.card.frame ? '#FFFFFF' : '#48FFFFFF').strokeWidth(this.card.frame ? 3*this.scaleFactor : .6)
          .hitTestBehavior(HitTestMode.None)
      } else if(this.card.shape!=='subject') {
        Column().width('100%').height('100%').borderRadius(cardCornerRadius(this.card,this.scaleFactor))
          .border({width:.6,color:{top:'#88FFFFFF',left:'#48FFFFFF',right:'#14000000',bottom:'#20000000'}})
          .hitTestBehavior(HitTestMode.None)
      }
      }
    // BoardCard caches the face together with its shadow fringe. A cache at
    // the face's own bounds truncates the native shadow at rounded corners.
    }.width('100%').height('100%')
  }
}
