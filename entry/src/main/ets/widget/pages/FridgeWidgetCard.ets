import { widgetFrameMetrics } from '../../model/WidgetFrameGeometry';
import { depthRenderCards } from '../../model/DepthComposition';
import { cardCapabilityRenderTick } from '../../model/CapabilityClock';
import { widgetProviderPeriod } from '../../model/WidgetProviderRefresh';
import { cardRenderSnapshot } from '../../model/CardViewSnapshot';
import { FridgeCard, CanvasBackground, normalizeBackground, BOARD_W } from '../../model/CardSchema';
import { scenePercent } from '../../model/SceneLayout';
import { templateActionZones, petTemplateActionZone, TemplateActionZone } from '../../model/TemplateActions';
import { CanvasFrame } from '../../views/CanvasFrame';
import { CardFace } from '../../views/CardFace';
import { CompanionPetView } from '../../views/CompanionPetView';
import { PetProfile, PetPlacement, PetAction, normalizePetProfile, normalizePetPlacement, resolvePetAction } from '../../model/PetProfile';

function initialFormBackground():CanvasBackground {const bg=new CanvasBackground();bg.mode='transparent';return bg;}
interface WidgetScenePacket {cards:string;background:string;canvasId:string;context:string;aspect?:number;rev:number;pet?:PetPlacement;}
interface WidgetSceneContext {ruleId:string;occurrence:string;baseId:string;focusId:string;}
@Entry
@Component
struct FridgeWidgetCard {
  @LocalStorageProp('scenePacket') @Watch('syncPacket') packetJson:string='';
  @LocalStorageProp('petProfile') @Watch('syncPetProfile') petProfileJson:string='';
  @State petProfile:PetProfile=new PetProfile();
  @State petPlacement:PetPlacement=new PetPlacement();
  @State petPhase:number=0;
  @State petTemplatePulse:number=0;
  @State petTemplateTarget:string='';
  private lastPetTemplateHop:number=0;
  @State private hasPetTemplate:boolean=false;
  @State petBurstUntil:number=0;
  @State authoredAspect:number=1;
  @State scenePhase:number=0;
  @State sceneReady:boolean=false;
  @State focusId:string='';
  private displayCanvasId:string='';
  private appliedPacket:string='';
  private appliedCards:string='';
  private appliedBackground:string='';
  private appliedContext:string='';
  private appliedPet:string='';
  private sceneAnimating:boolean=false;
  private sceneGeneration:number=0;
  private alive:boolean=false;
  private context:WidgetSceneContext|null=null;
  private hasArtwork:boolean=false;
  private lastProviderRequest:number=0;
  private providerTimer:TextTimerController=new TextTimerController();
  @State displayed:CanvasBackground=initialFormBackground();
  @State incoming:CanvasBackground|null=null;
  @State mix:number=0;
  private signature:string='';
  private generation:number=0;
  private blending:boolean=false;
  private refresh():void {
    if(!this.alive||!this.sceneReady)return;
    if(!this.hasArtwork){this.hasArtwork=true;this.displayed=this.canvasBackground;this.signature=JSON.stringify(this.canvasBackground);return;}
    const signature=JSON.stringify(this.canvasBackground);if(signature===this.signature)return;
    this.signature=signature;this.generation++;this.blending=false;
    if(this.incoming&&this.mix>.5)this.displayed=this.incoming;
    this.incoming=this.canvasBackground;this.mix=0;
    if(this.incoming.mode==='transparent'||!this.incoming.src||this.incoming.mode==='solid'||this.incoming.mode==='smart')this.imageReady(this.incoming.src);
  }
  private imageReady(src:string):void {
    if(!this.alive||!this.incoming||this.incoming.src!==src||this.blending)return;
    this.blending=true;const generation=this.generation;
    // Visibility commits in the animation update itself. Completion is cleanup only;
    // a suspended Form host may omit callbacks without hiding the newest artwork.
    animateTo({duration:240,curve:Curve.EaseInOut,onFinish:()=>{
      if(!this.alive||generation!==this.generation||!this.incoming)return;
      this.displayed=this.incoming;this.incoming=null;this.mix=0;this.blending=false;
    }},()=>this.mix=1);
  }
  private syncPacket():void {
    if(!this.alive||!this.packetJson||this.appliedPacket===this.packetJson)return;
    let packet:WidgetScenePacket;
    try{packet=JSON.parse(this.packetJson) as WidgetScenePacket;if(typeof packet.cards!=='string'||typeof packet.background!=='string')return;}catch(_){return;}
    const petSignature=JSON.stringify(packet.pet??null);
    // Visibility/time refreshes still update rev, but identical artwork needs no rebuild.
    if(!this.sceneAnimating && this.appliedPacket && this.displayCanvasId===packet.canvasId && this.appliedCards===packet.cards && this.appliedBackground===packet.background && this.appliedContext===packet.context && this.appliedPet===petSignature && this.authoredAspect===(packet.aspect??1)) {this.appliedPacket=this.packetJson;return;}
    const cards=depthRenderCards(this.parse(packet.cards)).sort((a,b)=>a.z-b.z);
    const backgroundChanged=this.appliedBackground!==packet.background;
    const first=this.appliedPacket.length===0,differentCanvas=!first&&this.displayCanvasId!==packet.canvasId;
    const generation=++this.sceneGeneration;
    this.appliedPacket=this.packetJson;
    const apply=():void=>{
      const aspect=packet.aspect??1;this.authoredAspect=Number.isFinite(aspect)&&aspect>=.3&&aspect<=3?aspect:1;
      this.displayCanvasId=packet.canvasId;this.appliedCards=packet.cards;this.appliedBackground=packet.background;this.appliedContext=packet.context;
      try{this.context=packet.context?JSON.parse(packet.context) as WidgetSceneContext:null;}catch(_){this.context=null;}
      this.focusId=this.context?.focusId??'';
      this.petPlacement=normalizePetPlacement(packet.pet);this.appliedPet=petSignature;
      const map:Record<string,FridgeCard>={};cards.forEach((c)=>map[c.id]=cardRenderSnapshot(c,true));this.cardMap=map;this.cardIds=cards.map(c=>c.id);this.hasPetTemplate=cards.some(c=>petTemplateActionZone(c)!==null);
      if(backgroundChanged)try{this.canvasBackground=normalizeBackground(JSON.parse(packet.background) as CanvasBackground);}catch(_){}
      this.sceneReady=true;this.refresh();
    };
    // Commit the complete latest scene now. A Form can be suspended before animation
    // completion; correctness must never depend on an onFinish callback.
    this.sceneAnimating=false;this.scenePhase=0;
    if(first)apply();
    else animateTo({duration:differentCanvas?300:180,curve:Curve.EaseOut},()=>apply());
  }

  private sceneOffset(id:string,horizontal:boolean):number {
    return 0;
  }
  @LocalStorageProp('background') @Watch('syncBackground') backgroundJson: string = '{"mode":"transparent"}';
  @State canvasBackground: CanvasBackground = initialFormBackground();
  private syncBackground(): void { if(this.packetJson)return;try { this.canvasBackground = normalizeBackground(JSON.parse(this.backgroundJson) as CanvasBackground); } catch (_) { this.canvasBackground = new CanvasBackground(); } this.displayed=this.canvasBackground;this.signature=JSON.stringify(this.canvasBackground); }
  @LocalStorageProp('cards') @Watch('syncCards') cardsJson: string = '';
  @State cardIds: string[] = [];
  @State cardMap: Record<string, FridgeCard> = {};
  @LocalStorageProp('faceCards') @Watch('syncLegacyCards') faceCardsJson: string = '[]';
  @LocalStorageProp('doorCards') @Watch('syncLegacyCards') doorCardsJson: string = '[]';
  @LocalStorageProp('rev') @Watch('syncRenderClock') rev: number = 0;
  @State renderTick:number=Math.floor(Date.now()/60000)*60000;
  private syncRenderClock():void {
    // The packet timestamp is not a clock: a restored packet can be hours old.
    const tick=Math.floor(Date.now()/60000)*60000;
    if(tick!==this.renderTick){
      this.renderTick=tick;
      if(this.hasPetTemplate)this.hopPetTemplate('');
    }
  }
  private hasLocalClock():boolean {
    return this.hasPetTemplate||this.providerPeriod()>0||this.cardIds.some((id:string)=>cardCapabilityRenderTick(this.cardMap[id],this.renderTick)>0);
  }
  private providerPeriod():number {return widgetProviderPeriod(this.cardIds.map((id:string)=>this.cardMap[id]));}
  private syncPetProfile():void {
    if (!this.petProfileJson) return;
    try {
      this.petProfile = normalizePetProfile(JSON.parse(this.petProfileJson) as Partial<PetProfile>);
    } catch (_) {}
  }
  private petHostCapability():string {
    for (const id of this.cardIds) {
      const k = this.cardMap[id]?.capability?.k ?? '';
      if (k) return k;
    }
    return '';
  }
  private petLiveAction():PetAction {
    const now = Date.now();
    if (this.petBurstUntil > now) return 'happy';
    return resolvePetAction(this.petProfile, this.petHostCapability(), now, this.petPlacement.actionOverride);
  }
  private tapPet():void {
    this.lastZoneTap = Date.now();
    this.petBurstUntil = this.lastZoneTap + 4500;
    this.petPhase++;
    postCardAction(this, { action: 'message', params: { operation: 'petInteract', kind: 'pet' } });
  }
  private lastPetTick:number=0;
  private onWidgetClock():void {
    this.syncRenderClock();
    const now=Date.now();
    if (this.petPlacement?.enabled && (this.lastPetTick===0 || now-this.lastPetTick>=4000)) {
      this.lastPetTick=now;
      this.petPhase++;
    }
    if(!this.alive||!this.sceneReady||!(this.displayCanvasId||this.canvasId))return;
    const period=this.providerPeriod();
    if(period<=0||this.lastProviderRequest>0&&Math.floor(now/period)===Math.floor(this.lastProviderRequest/period))return;
    this.lastProviderRequest=now;
    postCardAction(this,{action:'message',params:{operation:'refreshProvider'}});
  }
  @LocalStorageProp('canvasId') canvasId: string = '';
  @LocalStorageProp('formId') formId:string='';
  @LocalStorageProp('dim') dim: string = '4*4';
  @LocalStorageProp('canvasWidth') canvasWidth: number = 344;
  @LocalStorageProp('canvasHeight') canvasHeight: number = 344;
  @State measuredWidth: number = 0;
  @State measuredHeight: number = 0;
  private widthValue(): number { return this.measuredWidth > 0 ? this.measuredWidth : this.canvasWidth; }
  private heightValue(): number { return this.measuredHeight > 0 ? this.measuredHeight : this.canvasHeight; }
  private hostAspect():number {return this.widthValue()/this.heightValue();}
  private parse(json: string): FridgeCard[] {
    try { return JSON.parse(json) as FridgeCard[]; } catch (_) { return []; }
  }
  aboutToAppear(): void {this.alive=true;this.syncRenderClock(); this.syncPetProfile(); this.syncPacket();this.syncBackground(); this.syncCards();this.onWidgetClock();if(this.hasPetTemplate)this.hopPetTemplate(''); }
  aboutToDisappear():void {this.petTemplatePulse=0;this.alive=false;this.sceneGeneration++;this.sceneAnimating=false;this.appliedPacket='';this.scenePhase=0;this.generation++;this.blending=false;this.incoming=null;this.mix=0;this.hasArtwork=false;}
  private syncLegacyCards(): void { if (this.cardsJson.length === 0) this.syncCards(); }
  private syncCards(): void {
    if(this.packetJson)return;
    const cards = depthRenderCards(this.cardsJson.length > 0 ? this.parse(this.cardsJson) : this.parse(this.faceCardsJson).concat(this.parse(this.doorCardsJson)))
      .sort((a: FridgeCard, b: FridgeCard) => a.z - b.z);
    const map: Record<string, FridgeCard> = {};
    cards.forEach((card: FridgeCard) => { map[card.id] = cardRenderSnapshot(card); });
    this.cardMap = map; this.cardIds = cards.map((card: FridgeCard) => card.id);this.hasPetTemplate=cards.some(c=>petTemplateActionZone(c)!==null);
  }
  private lastZoneTap: number = 0;
  private hopPetTemplate(id: string): void {
    const now=Date.now();
    if(!this.alive||now-this.lastPetTemplateHop<410)return;
    this.lastPetTemplateHop=now;
    this.petTemplateTarget=id;this.petTemplatePulse++;
  }
  private actionZones(card:FridgeCard):TemplateActionZone[]{
    const pet=petTemplateActionZone(card,this.renderTick);
    return pet?[pet]:templateActionZones(card);
  }
  private triggerZone(cardId: string, operation: string): void {
    if (!(this.displayCanvasId || this.canvasId)) return;
    this.lastZoneTap = Date.now();
    if(operation==='petTemplateHop'){this.hopPetTemplate(cardId);return;}
    postCardAction(this, { action: 'message', params: { cardId: cardId, operation: operation } });
  }
  private open(): void {
    if (Date.now() - (this.lastZoneTap ?? 0) < 450) return;
    if(!(this.displayCanvasId||this.canvasId)){postCardAction(this,{action:'message',params:{operation:'configure'}});return;}
    postCardAction(this, { action: 'router', abilityName: 'EntryAbility',
      params: { canvasId: this.displayCanvasId||this.canvasId, viewCardId: '', canvasDimension: this.dim, canvasAspect: String(this.hostAspect()) } });
  }
  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if(this.providerPeriod()>0 || this.petPlacement.enabled){
        // Form TextClock is minute-only. Native TextTimer supports seconds and pauses
        // when its host is backgrounded/locked; one timer serves the whole widget.
        TextTimer({isCountDown:false,controller:this.providerTimer}).format('ss')
          .fontSize(1).fontColor(Color.Transparent).width(1).height(1)
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          .onTimer(()=>this.onWidgetClock())
          .onAppear(()=>this.providerTimer.start()).onDisAppear(()=>this.providerTimer.pause())
      }else if(this.hasLocalClock()){
        TextClock().format('HH:mm').fontSize(1).fontColor(Color.Transparent).width(1).height(1)
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no').onDateChange(()=>this.syncRenderClock())
      }
      // Restore the original full-host layout: normalized centres adapt to the
      // launcher rectangle; each card retains its width/height proportion.
      Stack() {
        if(this.displayed.mode!=='transparent'){
        Stack(){
        Column().width('100%').height('100%').backgroundColor(this.displayed.color)
        if(this.displayed.src&&this.displayed.mode!=='solid'&&this.displayed.mode!=='smart') {
          Image(this.displayed.src).width('100%').height('100%').objectFit(ImageFit.Cover)
        }
        }.width('100%').height('100%').opacity(this.incoming?1-this.mix:1)
        }
        if(this.incoming) {
          Stack() {
            if(this.incoming.mode!=='transparent'){
            Column().width('100%').height('100%').backgroundColor(this.incoming.color)
            if(this.incoming.src&&this.incoming.mode!=='solid'&&this.incoming.mode!=='smart') {
              ForEach([this.incoming.src],(src:string)=>{
                Image(src).width('100%').height('100%').objectFit(ImageFit.Cover)
                  .onComplete(()=>this.imageReady(src))
                  .onError(()=>this.imageReady(src))
              },(src:string)=>src)
            }
            }
          }.width('100%').height('100%').opacity(this.mix)
        }
      }.width('100%').height('100%').zIndex(-200000).hitTestBehavior(HitTestMode.None)
      if(!(this.displayCanvasId||this.canvasId)){
        Column({space:8}){
          Stack(){
            SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(this.widthValue()<240||this.heightValue()<220?26:36).fontColor(['#69604F'])
          }.width(this.widthValue()<240||this.heightValue()<220?48:64).height(this.widthValue()<240||this.heightValue()<220?48:64).borderRadius(16).backgroundColor('#E9E3D7')
          Text('选择画布').fontSize(this.widthValue()<240||this.heightValue()<220?16:22).fontWeight(FontWeight.Medium).fontColor('#302D23').maxLines(1)
          Text('点按选择要显示的画布').fontSize(this.widthValue()<240||this.heightValue()<220?11:14).fontColor('#77705F').maxLines(1)
          Row({space:4}){Text('选择画布').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#514A3F');SymbolGlyph($r('sys.symbol.chevron_right')).fontSize(11).fontColor(['#514A3F'])}
            .padding({left:14,right:14,top:7,bottom:7}).borderRadius(18).backgroundColor('#E9E3D7')
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).padding(12).backgroundColor('#F8F5EE').hitTestBehavior(HitTestMode.None)
      }else if(this.cardIds.length===0){
        Column({space:8}){Text('画布里还没有卡片').fontSize(16).fontWeight(FontWeight.Medium).fontColor('#302D23');Text('点按打开 App 添加卡片').fontSize(12).fontColor('#696459')}
          .width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor('#F2FAF8EF').hitTestBehavior(HitTestMode.None)
      }
      ForEach(this.cardIds.filter((id:string)=>!this.cardMap[id].hidden), (id: string) => {
        Stack({alignContent:Alignment.TopStart}) {
          CardFace({card:this.cardMap[id],scaleFactor:this.widthValue()/BOARD_W,tick:cardCapabilityRenderTick(this.cardMap[id],this.renderTick),widget:true,petHop:(!this.petTemplateTarget||this.petTemplateTarget===id)?this.petTemplatePulse:0})
            .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
        }.width(scenePercent(this.cardMap[id],this.hostAspect()).w+'%')
          .height(scenePercent(this.cardMap[id],this.hostAspect()).h+'%')
          .position({x:scenePercent(this.cardMap[id],this.hostAspect()).x+'%',y:scenePercent(this.cardMap[id],this.hostAspect()).y+'%'})
          .rotate({angle:this.cardMap[id].rot,centerX:0,centerY:'100%'})
          .zIndex(this.cardMap[id].z).hitTestBehavior(HitTestMode.None)
      }, (id: string) => id)
      ForEach(this.cardIds.filter((id: string): boolean => !this.cardMap[id].hidden && this.actionZones(this.cardMap[id]).length > 0), (id: string) => {
        Stack({ alignContent: Alignment.TopStart }) {
          ForEach(this.actionZones(this.cardMap[id]), (zone: TemplateActionZone) => {
            Column()
              .width(zone.wPct + '%')
              .height(zone.hPct + '%')
              .position({ x: zone.xPct + '%', y: zone.yPct + '%' })
              .backgroundColor('#00000000')
              .accessibilityText(zone.label)
              .onClick(() => this.triggerZone(id, zone.operation))
          }, (zone: TemplateActionZone): string => zone.key)
        }
        .width(scenePercent(this.cardMap[id], this.hostAspect()).w + '%')
        .height(scenePercent(this.cardMap[id], this.hostAspect()).h + '%')
        .position({ x: scenePercent(this.cardMap[id], this.hostAspect()).x + '%', y: scenePercent(this.cardMap[id], this.hostAspect()).y + '%' })
        .rotate({ angle: this.cardMap[id].rot, centerX: 0, centerY: '100%' })
        .zIndex(Math.max(1000, this.cardMap[id].z + 1000))
        .hitTestBehavior(HitTestMode.Transparent)
      }, (id: string): string => id + '_zones')
      if(this.petPlacement.enabled && (this.displayCanvasId||this.canvasId)){
        CompanionPetView({
          profile: this.petProfile,
          action: this.petLiveAction(),
          phase: this.petPhase,
          sizeVp: Math.max(36, Math.min(84, Math.min(this.widthValue(), this.heightValue()) * 0.28 * this.petPlacement.scale)),
          interactive: true,
          onTapPet: () => this.tapPet()
        })
          .position({
            x: (this.petPlacement.x * 100 - 14) + '%',
            y: (this.petPlacement.y * 100 - 14) + '%'
          })
          .zIndex(95000)
      }
      if((this.displayCanvasId||this.canvasId)&&this.canvasBackground.frameStyle!=='none'){CanvasFrame({material:this.canvasBackground.frameMaterial,style:this.canvasBackground.frameStyle,cornerPercent:widgetFrameMetrics(this.widthValue(),this.heightValue()).cornerPercent}).width('100%').height('100%').zIndex(100000).hitTestBehavior(HitTestMode.None)}
    }.width('100%').height('100%').backgroundColor(this.canvasBackground.mode==='transparent'?Color.Transparent:this.canvasBackground.color).borderRadius(!(this.displayCanvasId||this.canvasId)||this.canvasBackground.frameStyle==='none'?24:widgetFrameMetrics(this.widthValue(),this.heightValue()).radius).clip(true)
      // Cache the complete clipped form, including shadow fringes, while its
      // host scales it during launch/return. Crossfades and live pet motion render live.
      .renderGroup(this.incoming===null&&!this.hasPetTemplate&&!this.petPlacement.enabled)
      .onSizeChange((_: SizeOptions, size: SizeOptions) => {
        const width = Number(size.width), height = Number(size.height);
        if (width > 0 && height > 0 && (Math.abs(width - this.measuredWidth) > .1 || Math.abs(height - this.measuredHeight) > .1)) {
          this.measuredWidth = width; this.measuredHeight = height;
        }
      })
      .accessibilityText('打开冰箱贴桌面小组件画布')
      .onClick(() => this.open())
  }
}
