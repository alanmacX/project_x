import { SecondaryMenu } from './SecondaryMenu';
import { PREVIEW_RENDER_FINGERPRINT } from '../model/PreviewDesignContract';
import { cardCapabilityRenderTick } from '../model/CapabilityClock';
import { sceneRect } from '../model/SceneLayout';
import { widgetFrameMetrics } from '../model/WidgetFrameGeometry';
import { widgetRectangles } from '../model/WidgetGeometry';
import { GalleryThumbnail, rememberedGalleryPreview, rememberedGalleryRects, cachedGalleryPreview, saveGalleryPreview, removeGalleryPreview } from '../model/GalleryPreviewCache';
import { HdsNavigation, HdsNavigationTitleMode, IconStyleMode, TextStyleMode } from '@kit.UIDesignKit';
import { AddFormMenuItem, curves, SymbolGlyphModifier } from '@kit.ArkUI';
import { formBindingData, formInfo } from '@kit.FormKit';
import { common, Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { navigationChrome } from '../model/NavigationChrome';
import { CREATION_DIMENSIONS } from '../model/CanvasSize';
import { image } from '@kit.ImageKit';
import { fileIo } from '@kit.CoreFileKit';
import { taskpool } from '@kit.ArkTS';
import lazy { prepareSceneRelief } from '../model/SceneRelief';
import { CanvasEntry } from '../model/CanvasLibrary';
import { FridgeState, FridgeCard, BOARD_W, BOARD_H } from '../model/CardSchema';
import { GalleryAnchor, GalleryController, GalleryItem, GalleryPlacement, galleryLayout, galleryPreviewSize } from '../model/CanvasGallery';
import { AppDesign } from '../model/AppDesign';
import { chromeMaterial, sheetBackground, menuBackground } from '../model/ChromeMaterial';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';
import { storageSnapshot } from '../model/StorageSnapshot';
import { depthRenderCards } from '../model/DepthComposition';
import { cardRenderSnapshot } from '../model/CardViewSnapshot';
import { primeRenderContours } from '../model/RenderContours';
import { CanvasBackdrop } from './CanvasBackdrop';
import { CanvasFrame } from './CanvasFrame';
import { CardFace } from './CardFace';

// Native offscreen capture default: measured reading backings need layout feedback before capture.
const GALLERY_MEASUREMENT_DELAY_MS:number=300;

@Component
export struct CanvasGallery {
  @Prop @Watch('syncTileModels') entries: CanvasEntry[] = [];
  @Prop @Watch('reload') revision: number = 0;
  @Prop @Watch('syncTileModels') appDark: boolean = false;
  @Prop @Watch('anchorViewportChanged') viewportWidth: number = 390;
  @Prop @Watch('anchorViewportChanged') viewportHeight:number=0;
  @Prop @Watch('anchorViewportChanged') safeTop: number = 0;
  @Prop @Watch('anchorViewportChanged') safeBottom: number = 0;
  @Prop @Watch('previewWorkChanged') busy: boolean = false;
  @Prop @Watch('previewWorkChanged') returnAnimating: boolean = false;
  @Prop warmAllowed:boolean=false;
  @Prop @Watch('syncTileModels') heroId: string = '';
  @Prop @Watch('pageVisibilityChanged') pageVisible: boolean = true;
  @Prop chromeVisible: boolean = true;
  @Prop @Watch('previewTimeChanged') previewMinute: number = 0;
  controller: GalleryController = new GalleryController();
  onLoad: (id: string) => Promise<FridgeState> = async () => new FridgeState();
  onPreviewReady: (id:string) => void = () => {};
  private decodedPreviews:Map<string,string>=new Map();
  private visibleAnchors:Map<string,GalleryAnchor>=new Map();
  onOpen: (id: string) => void = () => {};
  onCreate: (name: string, dimension: string) => void = () => {};
  onRename: (id: string, name: string) => void = () => {};
  onDuplicate: (id: string) => void = () => {};
  onShare: (id: string) => void = () => {};
  onPinForm: (canvasId: string, dimension: string, formId: string) => void = () => {};
  onDelete: (id: string) => void = () => {};
  onImport: () => void = () => {};
  onOpenMaterialLibrary: () => void = () => {};
  onRecovery: () => void = () => {};
  onTutorial: () => void = () => {};
  onExportBackup: () => void = () => {};
  onImportBackup: () => void = () => {};
  onSkill: (url: string) => void = () => {};
  @State @Watch('syncTileModels') items: GalleryItem[] = [];
  @State @Watch('syncTileModels') widgetRects:Record<string,number[]>={};
  @State toolsOpen: boolean = false;
  @State @Watch('anchorViewportChanged') filter: string = '';
  @State creating: boolean = false;
  @State sizeMenuOpen: boolean = false;
  @State sizeMenuX: number = 0;
  @State sizeMenuY: number = 0;
  @State splitOpen: boolean = false;
  @State createPressed: boolean = false;
  @State createLabelWidth:number=64;
  @State createIconWidth:number=22;
  @State draftName: string = '';
  @State draftDimension: string = '4*4';
  @State @Watch('syncTileModels') renameId: string = '';
  @State @Watch('syncTileModels') renameName: string = '';
  @State private tileModels: GalleryTileState[] = [];
  @State private tileExtent: number = 0;
  private tilePool: Map<string, GalleryTileState> = new Map();
  private scheduledTimers: Set<number> = new Set();
  private alive: boolean = false;
  private documents: Map<string, FridgeState> = new Map();
  private visibleIds: Set<string> = new Set();
  private pendingIds: Set<string> = new Set();
  private previewQueue: Promise<void> = Promise.resolve();
  private previewFileSequence:number=0;
  private generation: number = 0;
  private previewTick: number = Math.floor(Date.now()/60000)*60000;
  private rectsLoaded:boolean=false;
  private previewsPaused:boolean=false;
  private warmingIds:Set<string>=new Set();
  private warmRequests:Map<string,number>=new Map();
  private documentRequests:Map<string,number>=new Map();
  private sourceCache:WeakMap<FridgeState,string>=new WeakMap();
  private layoutItems:GalleryItem[]|undefined;
  private layoutRects:Record<string,number[]>|undefined;
  private layoutKey:string='';
  private layoutEntries:GalleryPlacement[]=[];
  private layoutExtent:number=0;
  private scroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.alive = true;
    this.widgetRects=rememberedGalleryRects(this.getUIContext().getHostContext()?.cacheDir??'',this.entries.map((entry:CanvasEntry)=>entry.id));
    this.controller.resumePreviews=()=>this.previewWorkChanged();
    this.controller.refreshVisible=()=>this.previewTimeChanged();
    this.controller.pausePreviews=()=>{this.previewsPaused=true;};
    this.controller.aspect=(dimension:string,fallback:number):number=>{const rect=this.widgetRects[dimension];return rect&&rect[0]>0&&rect[1]>0?rect[0]/rect[1]:fallback;};
    this.controller.dismiss=()=>{if(!this.splitOpen)return false;this.setSplitOpen(false);return true;};
    this.controller.cancelWarmPreviews=()=>this.warmingIds.clear();
    this.controller.warmPreview=(id:string):Promise<void>=>this.warmPreview(id).catch(()=>{});
    this.controller.prepare=async(id:string)=>{await this.prepareReturn(id);};
    this.controller.previewReady=(id:string):boolean=>this.isPreviewReady(id);
    this.controller.preview=(id:string):string=>this.items.find((item:GalleryItem)=>item.id===id)?.preview??'';
    this.controller.anchor=(id:string,requireFresh:boolean=true):GalleryAnchor|null=>{
      const item=this.items.find((entry:GalleryItem)=>entry.id===id),state=this.documents.get(id);if(!item||(requireFresh&&(!state||!item.preview||item.previewSource!==this.previewSource(state))))return null;
      if(!this.pageVisible){
        const previous=this.visibleAnchors.get(id);if(!previous)return null;
        const retained=new GalleryAnchor();retained.id=id;retained.preview=item.preview;retained.x=previous.x;retained.y=previous.y;retained.w=previous.w;retained.h=previous.h;return retained;
      }
      try{
        const rect=this.getUIContext().getComponentUtils().getRectangleById('canvasPreview_'+id),ui=this.getUIContext();
        const anchor=new GalleryAnchor();anchor.id=id;anchor.preview=item.preview;anchor.x=ui.px2vp(rect.windowOffset.x);anchor.y=ui.px2vp(rect.windowOffset.y);
        anchor.w=ui.px2vp(rect.size.width);anchor.h=ui.px2vp(rect.size.height);
        // The window owner validates visibility and rotation against its measured viewport.
        if(anchor.w<=0||anchor.h<=0)return null;this.visibleAnchors.set(id,anchor);return anchor;
      }catch(_){return null;}
    };
    this.loadItems();
  }
  private anchorViewportChanged():void {
    this.visibleAnchors.clear();
    this.syncTileModels();
  }
  private syncTileModels(): void {
    if (!this.tilePool) return;
    const entries = this.placements();
    const canDelete = this.entries.length > 1;
    const activeIds = new Set<string>();
    const nextModels: GalleryTileState[] = [];
    for (const entry of entries) {
      const item = entry.item;
      activeIds.add(item.id);
      let model = this.tilePool.get(item.id);
      if (!model) {
        model = new GalleryTileState(item.id);
        this.tilePool.set(item.id, model);
      }
      const tileH = this.previewHeight(item, false);
      const isEmpty = this.isTileEmpty(item);
      const heroHidden = this.heroId === item.id;
      const renaming = this.renameId === item.id;
      const renameText = renaming ? this.renameName : '';
      if (model.name !== item.name) model.name = item.name;
      if (model.dimension !== item.dimension) model.dimension = item.dimension;
      if (model.preview !== item.preview) model.preview = item.preview;
      if (model.loaded !== item.loaded) model.loaded = item.loaded;
      if (model.failed !== item.failed) model.failed = item.failed;
      if (model.empty !== isEmpty) model.empty = isEmpty;
      if (Math.abs(model.x - entry.x) > 0.01) model.x = entry.x;
      if (Math.abs(model.y - entry.y) > 0.01) model.y = entry.y;
      if (Math.abs(model.w - entry.w) > 0.01) model.w = entry.w;
      if (Math.abs(model.tileH - tileH) > 0.01) model.tileH = tileH;
      if (model.appDark !== this.appDark) model.appDark = this.appDark;
      if (model.heroHidden !== heroHidden) model.heroHidden = heroHidden;
      if (model.renaming !== renaming) model.renaming = renaming;
      if (model.renameText !== renameText) model.renameText = renameText;
      if (model.busy !== this.busy) model.busy = this.busy;
      if (model.canDelete !== canDelete) model.canDelete = canDelete;
      nextModels.push(model);
    }
    this.tilePool.forEach((_: GalleryTileState, id: string) => {
      if (!activeIds.has(id)) this.tilePool.delete(id);
    });
    if (Math.abs(this.tileExtent - this.layoutExtent) > 0.01) this.tileExtent = this.layoutExtent;
    let listChanged = nextModels.length !== this.tileModels.length;
    if (!listChanged) {
      for (let i = 0; i < nextModels.length; i++) {
        if (nextModels[i] !== this.tileModels[i]) { listChanged = true; break; }
      }
    }
    if (listChanged) this.tileModels = nextModels;
  }
  private isPreviewReady(id:string):boolean {
    const item=this.items.find((value:GalleryItem)=>value.id===id),state=this.documents.get(id);
    return !!item?.preview&&!!state&&this.decodedPreviews.get(id)===item.preview&&item.previewSource===this.previewSource(state);
  }
  private previewDecoded(id:string,path:string):void {
    if(this.items.find((item:GalleryItem)=>item.id===id)?.preview!==path)return;
    this.decodedPreviews.set(id,path);
    if(this.pageVisible&&!this.busy)this.controller.anchor(id,false);
    if(this.isPreviewReady(id))this.onPreviewReady(id);
  }
  aboutToDisappear(): void {
    this.alive = false;
    this.generation++;
    this.scheduledTimers.forEach((timerId: number) => clearTimeout(timerId));
    this.scheduledTimers.clear();
  }
  private pageVisibilityChanged():void{
    if(!this.pageVisible){
      if(this.scheduledTimers){this.scheduledTimers.forEach((timerId:number)=>clearTimeout(timerId));this.scheduledTimers.clear();}
      this.creating=false;this.sizeMenuOpen=false;this.splitOpen=false;this.renameId='';this.toolsOpen=false;
    }
    // Parent callbacks can run before @Prop updates arrive. Reconcile again when
    // visibility actually changes; the busy watcher handles either update order.
    else this.previewWorkChanged();
  }
  private async warmPreview(id:string):Promise<void> {
    if(!this.alive||this.busy||(this.pageVisible?this.previewsPaused:!this.warmAllowed))return;
    const request=(this.warmRequests.get(id)??0)+1;this.warmRequests.set(id,request);this.warmingIds.add(id);
    try {
      await this.prepareReturn(id);
      let pending=this.requestPreview(id,true);
      while(true){await pending;if(this.previewQueue===pending)break;pending=this.previewQueue;}
    }finally{if(this.warmRequests.get(id)===request)this.warmingIds.delete(id);}
  }
  private previewWorkAllowed(warmId:string=''):boolean {return this.alive&&!this.busy&&!this.returnAnimating&&((this.pageVisible&&!this.previewsPaused)||(!this.pageVisible&&this.warmAllowed&&this.warmingIds.has(warmId)));}
  private previewWorkChanged():void {
    if(this.tilePool){this.tilePool.forEach((m:GalleryTileState)=>{if(m.busy!==this.busy)m.busy=this.busy;});}
    if(this.pageVisible&&!this.busy&&!this.returnAnimating)this.previewsPaused=false;
    if(this.previewWorkAllowed())this.previewTimeChanged();
  }
  private previewTimeChanged():void{
    this.previewTick=Math.floor(Date.now()/60000)*60000;
    if(!this.previewWorkAllowed())return;
    let delay=0;
    this.visibleIds.forEach((id:string)=>{
      const wait=delay;delay+=64;
      const run=():void=>{
        if(!this.previewWorkAllowed()||!this.visibleIds.has(id))return;
        this.prepareReturn(id).then(()=>{if(this.previewWorkAllowed()&&this.visibleIds.has(id))this.requestPreview(id);}).catch(()=>{});
      };
      if(wait===0)run();
      else {
        const timerId=setTimeout(()=>{if(this.scheduledTimers)this.scheduledTimers.delete(timerId);run();},wait);
        if(this.scheduledTimers)this.scheduledTimers.add(timerId);
      }
    });
  }
  private reload(): void { if (this.alive) this.loadItems(); }
  private startCreating(dimension: string): void {
    if(this.busy || !CREATION_DIMENSIONS.includes(dimension))return;
    this.sizeMenuOpen=false;this.setSplitOpen(false);this.draftDimension=dimension;this.draftName='';this.creating=true;
  }
  private setSplitOpen(open: boolean): void {
    this.getUIContext().animateTo({duration:420,curve:curves.springMotion(.42,.78)},()=>this.splitOpen=open);
  }
  private openSizeMenu():void {
    if(this.busy)return;
    this.setSplitOpen(false);this.sizeMenuX=this.viewportWidth-96;this.sizeMenuY=this.safeTop+60;
    try{
      const ui=this.getUIContext(),rect=ui.getComponentUtils().getRectangleById('galleryAddCanvas');
      if(rect.size.width>0){this.sizeMenuX=ui.px2vp(rect.windowOffset.x+rect.size.width);this.sizeMenuY=ui.px2vp(rect.windowOffset.y+rect.size.height)+4;}
    }catch(_){}
    this.sizeMenuOpen=true;
  }
  private toolsChoices(): MenuElement[] {
    return [
      { value: '使用教程', action: () => { this.toolsOpen = false; this.onTutorial(); } },
      { value: '恢复作品', action: () => { this.toolsOpen = false; this.onRecovery(); } },
      { value: '导出备份', action: () => { this.toolsOpen = false; this.onExportBackup(); } },
      { value: '导入备份', action: () => { this.toolsOpen = false; this.onImportBackup(); } },
      { value: '创作 Skill · Gitee', action: () => { this.toolsOpen = false; this.onSkill('https://gitee.com/alanmac/fridge-signing-system'); } },
      { value: '创作 Skill · GitHub', action: () => { this.toolsOpen = false; this.onSkill('https://github.com/alanmacX/fridge-creating-skill'); } }
    ];
  }
  private sizeChoices(): MenuElement[] {
    return CREATION_DIMENSIONS.map((dimension:string):MenuElement=>({value:dimension.replace('*','×')+' 画布',action:()=>this.startCreating(dimension)}));
  }
  private createNamedCanvas(): void {
    if(this.busy || !this.draftName.trim())return;
    this.creating=false;
    this.onCreate(this.draftName.trim(), this.draftDimension);
  }
  private splitWidth(): number {return Math.min(344,this.viewportWidth-32);}
  private splitSizeWidth():number{return (this.splitWidth()-48-24)/3;}
  private splitOffset(index:number):number{return -this.splitWidth()/2+this.splitSizeWidth()/2+index*(this.splitSizeWidth()+8);}
  @Builder
  creationSheet() {
    Column({space:18}) {
      Row({space:8}) {
        Text('命名画布').fontSize(22).fontWeight(FontWeight.Bold).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
        Button('取消',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(44).padding({left:14,right:14})
          .backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).onClick(()=>this.creating=false)
        Button('创建',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.EMPHASIZED}).height(44).padding({left:20,right:20})
          .backgroundColor(AppDesign.selected(this.appDark)).fontColor(AppDesign.onSelected(this.appDark))
          .enabled(!this.busy&&!!this.draftName.trim()).onClick(()=>this.createNamedCanvas())
      }.width('100%')
      Text(this.draftDimension.replace('*','×')+' · 桌面小组件').fontSize(14).fontColor(AppDesign.muted(this.appDark)).width('100%')
      TextInput({text:this.draftName,placeholder:'输入画布名称'}).id('newCanvasName').height(52).maxLength(40)
        .backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).borderRadius(16)
        .defaultFocus(true).enterKeyType(EnterKeyType.Done).onChange((value:string)=>this.draftName=value).onSubmit(()=>this.createNamedCanvas())
    }.width('100%').padding({left:24,right:24,top:24,bottom:24}).backgroundColor(Color.Transparent)
  }
  @Builder
  splitCreationButton() {
    Stack() {
      // All four pieces share the original capsule's centre. Persistent nodes stretch apart and merge back.
      ForEach(CREATION_DIMENSIONS,(dimension:string,index:number)=>{
        Button(dimension.replace('*','×'),{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
          .width(this.splitSizeWidth()).height(48).fontSize(15).fontWeight(FontWeight.Medium)
          .backgroundColor(AppDesign.surface(this.appDark)).fontColor(AppDesign.text(this.appDark))
          .shadow({radius:18,color:this.appDark?'#4C000000':'#18000000',offsetY:6})
          .visualEffect(illuminatedPillLight(false))
          .scale({x:this.splitOpen?1:.35,y:this.splitOpen?1:.82}).opacity(this.splitOpen?1:0)
          .translate({x:this.splitOpen?this.splitOffset(index):0,y:this.splitOpen?0:6})
          .hitTestBehavior(this.splitOpen?HitTestMode.Default:HitTestMode.None).enabled(!this.busy&&this.splitOpen)
          .accessibilityLevel(this.splitOpen?'auto':'no-hide-descendants').accessibilityText('新建 '+dimension.replace('*','×')+' 画布')
          .onClick(()=>this.startCreating(dimension))
      },(dimension:string)=>dimension)
      Button({type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}) {
        Stack() {
          Text('新建画布').maxLines(1).fontSize(16).fontWeight(FontWeight.Medium).fontColor(AppDesign.onSelected(this.appDark))
            .translate({x:(this.createIconWidth+8)/2}).opacity(this.splitOpen?0:1)
            .onSizeChange((_:SizeOptions,size:SizeOptions)=>{const width=Number(size.width);if(width>0&&Math.abs(width-this.createLabelWidth)>.1)this.createLabelWidth=width;})
            .animation({duration:this.splitOpen?90:180,delay:this.splitOpen?0:140,curve:Curve.EaseOut})
          SymbolGlyph($r('sys.symbol.plus')).fontSize(22).fontColor([AppDesign.onSelected(this.appDark)])
            .translate({x:this.splitOpen?0:-(this.createLabelWidth+8)/2}).rotate({angle:this.splitOpen?45:0})
            .onSizeChange((_:SizeOptions,size:SizeOptions)=>{const width=Number(size.width);if(width>0&&Math.abs(width-this.createIconWidth)>.1)this.createIconWidth=width;})
        }.width('100%').height('100%').hitTestBehavior(HitTestMode.None)
      }.width(this.splitOpen?48:Math.min(this.splitWidth(),Math.max(144,this.createLabelWidth+this.createIconWidth+58))).height(48).padding(0).backgroundColor(AppDesign.selected(this.appDark))
        .shadow({radius:22,color:this.appDark?'#5E000000':'#22000000',offsetY:8})
        .visualEffect(ambientSourceLight(this.appDark,this.splitOpen||this.createPressed))
        .translate({x:this.splitOpen?(this.splitWidth()-48)/2:0})
        .accessibilityText(this.splitOpen?'收起新建画布':'新建画布，选择尺寸').enabled(!this.busy)
        .onTouch((e:TouchEvent)=>{if(e.type===TouchType.Down)this.createPressed=true;else if(e.type===TouchType.Up||e.type===TouchType.Cancel)this.createPressed=false;})
        .onClick(()=>this.setSplitOpen(!this.splitOpen))
    }.width(this.splitWidth()).height(56).margin({bottom:this.safeBottom+12})
      .opacity(this.pageVisible?1:0).hitTestBehavior(this.pageVisible?HitTestMode.Transparent:HitTestMode.None)
  }
  /** Returning only refreshes the active in-memory document. Preserve every
   * other row and avoid disk indexes / host IPC on the navigation path. */
  private async prepareReturn(id:string):Promise<void>{
    const previous=this.items.find((item:GalleryItem)=>item.id===id);
    if(!previous){await this.loadItems(id);return;}
    const generation=this.generation,request=(this.documentRequests.get(id)??0)+1;this.documentRequests.set(id,request);
    const state=await this.onLoad(id);
    if(!this.alive||generation!==this.generation||this.documentRequests.get(id)!==request)return;
    this.previewTick=Math.floor(Date.now()/60000)*60000;this.documents.set(id,state);
    const isEmpty=Array.isArray(state.cards)&&state.cards.every((card:FridgeCard):boolean=>card.hidden);
    if(previous.loaded&&!previous.failed&&previous.dimension===state.canvasDimension&&previous.aspect===state.canvasAspect&&(previous.empty===undefined||previous.empty===isEmpty))return;
    this.items=this.items.map((item:GalleryItem):GalleryItem=>{
      if(item.id!==id)return item;
      const next=new GalleryItem();next.id=item.id;next.name=item.name;next.dimension=state.canvasDimension;next.aspect=state.canvasAspect;
      next.loaded=true;next.empty=isEmpty;next.preview=item.preview;next.previewSource=item.previewSource;return next;
    });
  }
  private async loadItems(refreshId:string=''): Promise<void> {
    const generation = ++this.generation;this.previewTick=Math.floor(Date.now()/60000)*60000;
    const context=this.getUIContext().getHostContext();const cacheDir=context?.cacheDir??'';
    const previous=new Map<string,GalleryItem>();this.items.forEach((item:GalleryItem)=>previous.set(item.id,item));
    this.items=this.entries.map((entry:CanvasEntry):GalleryItem=>{
      const old=previous.get(entry.id),cached=rememberedGalleryPreview(cacheDir,entry.id),item=new GalleryItem();
      item.id=entry.id;item.name=entry.name;item.dimension=old?.dimension??cached?.dimension??'';item.aspect=old?.aspect??cached?.aspect??1;
      item.preview=old?.preview||cached?.path||'';item.previewSource=old?.previewSource||cached?.source||'';item.loaded=old?.loaded??false;item.empty=old?.empty??cached?.empty??false;return item;
    });
    const ids=new Set(this.entries.map((entry:CanvasEntry)=>entry.id));
    this.documents.forEach((_:FridgeState,id:string)=>{if(!ids.has(id))this.documents.delete(id);});
    // Batch disk preview metadata into a single state commit to avoid N-way gallery re-renders.
    const cachedList=await Promise.all(this.entries.map(async(entry:CanvasEntry):Promise<GalleryThumbnail|null>=>cachedGalleryPreview(cacheDir,entry.id)));
    if(!this.alive||generation!==this.generation)return;
    const cachedById=new Map<string,GalleryThumbnail>();
    for(let i=0;i<this.entries.length;i++){const c=cachedList[i];if(c)cachedById.set(this.entries[i].id,c);}
    let cacheChanged=false;
    const afterCache=this.items.map((item:GalleryItem):GalleryItem=>{
      const cached=cachedById.get(item.id);
      if(!cached||item.preview)return item;
      cacheChanged=true;
      const next=new GalleryItem();next.id=item.id;next.name=item.name;next.dimension=cached.dimension;next.aspect=cached.aspect;
      next.preview=cached.path;next.previewSource=cached.source;next.empty=cached.empty===true;next.loaded=item.loaded;return next;
    });
    if(cacheChanged)this.items=afterCache;
    if(!this.alive||generation!==this.generation)return;
    if(context&&!this.rectsLoaded){try{this.widgetRects=await widgetRectangles(context);this.rectsLoaded=true;}catch(_){}}
    if(!this.alive||generation!==this.generation)return;
    // Batch document loads into one state commit instead of triggering N sequential layout passes.
    const loadedStates=new Map<string,FridgeState>();
    const failedIds=new Set<string>();
    await Promise.all(this.entries.map(async(entry:CanvasEntry)=>{
      if(refreshId&&entry.id!==refreshId&&this.documents.has(entry.id))return;
      const request=(this.documentRequests.get(entry.id)??0)+1;this.documentRequests.set(entry.id,request);
      try {
        const state=await this.onLoad(entry.id);
        if(!this.alive||generation!==this.generation||this.documentRequests.get(entry.id)!==request)return;
        this.documents.set(entry.id,state);
        loadedStates.set(entry.id,state);
      }catch(_){
        if(!this.alive||generation!==this.generation||this.documentRequests.get(entry.id)!==request)return;
        failedIds.add(entry.id);
      }
    }));
    if(!this.alive||generation!==this.generation)return;
    let metaChanged=false;
    const afterLoad=this.items.map((old:GalleryItem):GalleryItem=>{
      const state=loadedStates.get(old.id);
      if(state){
        const isEmpty=Array.isArray(state.cards)&&state.cards.every((card:FridgeCard):boolean=>card.hidden);
        if(old.loaded&&!old.failed&&old.dimension===state.canvasDimension&&old.aspect===state.canvasAspect&&old.empty===isEmpty)return old;
        metaChanged=true;
        const item=new GalleryItem();item.id=old.id;item.name=old.name;item.dimension=state.canvasDimension;item.aspect=state.canvasAspect;
        item.loaded=true;item.empty=isEmpty;item.preview=old.preview;item.previewSource=old.previewSource;return item;
      }
      if(failedIds.has(old.id)){
        if(old.failed)return old;
        metaChanged=true;
        const failed=new GalleryItem();failed.id=old.id;failed.name=old.name;failed.dimension=old.dimension;failed.aspect=old.aspect;
        failed.preview=old.preview;failed.previewSource=old.previewSource;failed.empty=old.empty;failed.failed=true;return failed;
      }
      return old;
    });
    if(metaChanged)this.items=afterLoad;
    let stagger=0;
    for(const entry of this.entries){
      if(!loadedStates.has(entry.id)||!this.visibleIds.has(entry.id))continue;
      const current=this.items.find((item:GalleryItem)=>item.id===entry.id);
      const doc=this.documents.get(entry.id);
      if(current&&doc&&current.preview&&current.previewSource===this.previewSource(doc))continue;
      const wait=stagger;stagger+=140;
      if(wait===0)this.requestPreview(entry.id);
      else {
        const timerId=setTimeout(()=>{if(this.scheduledTimers)this.scheduledTimers.delete(timerId);if(this.alive&&generation===this.generation&&this.visibleIds.has(entry.id))this.requestPreview(entry.id);},wait);
        if(this.scheduledTimers)this.scheduledTimers.add(timerId);
      }
    }
  }
  private requestPreview(id: string, force:boolean=false): Promise<void> {
    const item=this.items.find((value:GalleryItem)=>value.id===id),state=this.documents.get(id);
    if(!this.previewWorkAllowed(force?id:'')||!item?.loaded||!state||(item.preview&&item.previewSource===this.previewSource(state)))return Promise.resolve();
    if(this.pendingIds.has(id))return this.previewQueue.then(()=>{if(this.alive)return this.requestPreview(id,force);return Promise.resolve();});
    this.pendingIds.add(id);
    const generation=this.generation;
    this.previewQueue=this.previewQueue.catch(()=>{}).then(async()=>{
      let retry=false;
      try {
        if(!this.previewWorkAllowed(force?id:'')||generation!==this.generation||(!force&&!this.visibleIds.has(id)))return;
        const state=this.documents.get(id);if(!state)return;
        const context=this.getUIContext().getHostContext();if(!context)return;
        const source=this.previewSource(state);
        const subjects=state.cards.filter((card:FridgeCard)=>card.shape==='subject'&&card.cutout.startsWith('file://'));
        const relief:Record<string,string>=subjects.length?JSON.parse(await taskpool.execute(new taskpool.Task(prepareSceneRelief,JSON.stringify(subjects))) as string) as Record<string,string>:{};
        state.cards.forEach((card:FridgeCard)=>{card.reliefSrc=relief[card.id]??card.reliefSrc;});
        await primeRenderContours(state.cards, storageSnapshot(state));
        if(!this.previewWorkAllowed(force?id:'')||generation!==this.generation)return;
        if(this.previewSource(this.documents.get(id)??state)!==source){retry=true;return;}
        // syncLoad only settles image decoding. Capability labels also measure text and their paper surface
        // through onSizeChange; forcing delay=0 snapshots the fallback height before those layout passes.
        const layoutDelay=state.cards.some((card:FridgeCard)=>!card.hidden&&!card.template&&card.capability!==null)?GALLERY_MEASUREMENT_DELAY_MS:0;
        let pixel:image.PixelMap;
        try{pixel=await this.getUIContext().getComponentSnapshot().createFromBuilder(()=>{this.artwork(state);},layoutDelay,true,
          {scale:1,waitUntilRenderFinished:true});}
        catch(_){
          // A missing photo must not suppress every other card in this canvas preview.
          pixel=await this.getUIContext().getComponentSnapshot().createFromBuilder(()=>{this.artwork(state);},layoutDelay,false,
            {scale:1,waitUntilRenderFinished:true});
        }
        const path=context.cacheDir+'/gallery_v2_'+id+'_'+Date.now()+'_'+(++this.previewFileSequence)+'.png';
        const packer=image.createImagePacker();let file:fileIo.File|null=null;
        try{file=await fileIo.open(path,fileIo.OpenMode.CREATE|fileIo.OpenMode.READ_WRITE);await packer.packToFile(pixel,file.fd,{format:'image/png',quality:100});}
        finally{try{if(file)fileIo.closeSync(file.fd);}finally{try{await packer.release();}finally{await pixel.release();}}}
        if(!this.previewWorkAllowed(force?id:'')||generation!==this.generation){fileIo.unlink(path).catch(()=>{});return;}
        if(this.previewSource(this.documents.get(id)??state)!==source){fileIo.unlink(path).catch(()=>{});retry=true;return;}
        const cached=new GalleryThumbnail();cached.source=source;cached.path='file://'+path;
        cached.dimension=state.canvasDimension;cached.aspect=state.canvasAspect;cached.empty=Array.isArray(state.cards)&&state.cards.every((card:FridgeCard):boolean=>card.hidden);cached.rects=this.widgetRects;
        await saveGalleryPreview(context.cacheDir,id,cached);
        if(!this.previewWorkAllowed(force?id:'')||generation!==this.generation)return;
        if(this.previewSource(this.documents.get(id)??state)!==source){retry=true;return;}
        this.items=this.items.map((value:GalleryItem):GalleryItem=>{
          if(value.id!==id)return value;
          const next=new GalleryItem();next.id=value.id;next.name=value.name;next.dimension=value.dimension;next.aspect=value.aspect;
          next.loaded=true;next.empty=cached.empty;next.preview=cached.path;next.previewSource=source;return next;
        });
      }catch(_){
        // Keep the last good image while an updated disposable preview is unavailable.
        if(this.alive&&generation===this.generation)this.items=this.items.map((value:GalleryItem):GalleryItem=>{
          if(value.id!==id||value.preview)return value;
          const failed=new GalleryItem();failed.id=value.id;failed.name=value.name;failed.dimension=value.dimension;failed.aspect=value.aspect;
          failed.loaded=true;failed.empty=value.empty;failed.failed=true;return failed;
        });
      }finally{this.pendingIds.delete(id);if(retry&&this.previewWorkAllowed(force?id:''))this.requestPreview(id,force);}
    });
    return this.previewQueue;
  }
  private previewUnavailable(id: string, expectedPath: string = ''): void {
    if (!this.alive || (expectedPath && this.items.find((item: GalleryItem) => item.id === id)?.preview !== expectedPath)) return;
    this.items = this.items.map((value: GalleryItem): GalleryItem => {
      if (value.id !== id) return value;
      const next = new GalleryItem(); next.id = value.id; next.name = value.name; next.dimension = value.dimension;
      next.aspect = value.aspect; next.loaded = value.loaded; next.empty = value.empty; next.failed = true; return next;
    });
    const dir=this.getUIContext().getHostContext()?.cacheDir??'';
    removeGalleryPreview(dir,id).catch(()=>{});
  }
  private previewFrameCorner(state:FridgeState):number{
    const rect=galleryPreviewSize(state.canvasDimension,state.canvasAspect,this.contentWidth(),this.widgetRects);return widgetFrameMetrics(rect[0],rect[1]).cornerPercent;
  }
  private previewAspect(state:FridgeState):number {
    const rect=galleryPreviewSize(state.canvasDimension,state.canvasAspect,this.contentWidth(),this.widgetRects);return rect[0]/rect[1];
  }
  private previewSource(state:FridgeState):string {
    let source=this.sourceCache.get(state);if(source===undefined){source=storageSnapshot(state)+':weather='+JSON.stringify(state.cards.map(card=>card.capability?.weatherSnapshot).filter(value=>!!value));this.sourceCache.set(state,source);}
    return 'v14-template-native-snapshot:'+PREVIEW_RENDER_FINGERPRINT+':'+source+':hostAspect='+this.previewAspect(state)+':corner='+this.previewFrameCorner(state) +':ticks='+state.cards.map((card:FridgeCard)=>cardCapabilityRenderTick(card,this.previewTick)).join(',');
  }
  private artworkCards(state: FridgeState): FridgeCard[] {
    return depthRenderCards(state.cards.filter((card: FridgeCard) => !card.hidden).map((card: FridgeCard) => cardRenderSnapshot(card)))
      .sort((a: FridgeCard, b: FridgeCard) => a.z - b.z);
  }
  @Builder
  artwork(state: FridgeState) {
    Stack({ alignContent: Alignment.TopStart }) {
      CanvasBackdrop({ snapshot:true, sceneBackground: state.background, showFrame: false }).width('100%').height('100%').zIndex(-1000000)
      ForEach(this.artworkCards(state), (card: FridgeCard) => {
        CardFace({ snapshot:true, offscreen:true, card: card, scaleFactor: 1, tick: cardCapabilityRenderTick(card,this.previewTick), widget: true })
          .width(card.w).height(card.h).position(sceneRect(card,BOARD_W,BOARD_W/this.previewAspect(state)))
          .rotate({ angle: card.rot, centerX: 0, centerY: '100%' }).zIndex(card.z)
      }, (card: FridgeCard) => card.id)
      if (state.background.frameStyle !== 'none') {
        CanvasFrame({ snapshot:true, material: state.background.frameMaterial, style: state.background.frameStyle, cornerPercent: this.previewFrameCorner(state) }).width('100%').height('100%').zIndex(100000)
      }
    }.width(BOARD_W).height(BOARD_W / this.previewAspect(state)).clip(true)
  }
  private placements():GalleryPlacement[]{
    const width=this.contentWidth(),key=width+':'+this.filter+':'+this.renameId;
    if(this.layoutItems!==this.items||this.layoutRects!==this.widgetRects||this.layoutKey!==key){
      this.layoutItems=this.items;this.layoutRects=this.widgetRects;this.layoutKey=key;
      this.layoutEntries=galleryLayout(this.items,this.filter,width,this.widgetRects,this.renameId);
      this.layoutExtent=0;
      for(const entry of this.layoutEntries)this.layoutExtent=Math.max(this.layoutExtent,entry.y+entry.h);
    }
    return this.layoutEntries;
  }
  private layoutHeight():number{this.placements();return this.layoutExtent;}
  private contentWidth(): number { return Math.min(1120, this.viewportWidth - (this.viewportWidth >= 720 ? 48 : 32)); }
  private tileWidth(item:GalleryItem):number {return galleryPreviewSize(item.dimension,item.aspect,this.contentWidth(),this.widgetRects)[0];}
  private previewHeight(item: GalleryItem, wide: boolean): number { return galleryPreviewSize(item.dimension,item.aspect,this.contentWidth(),this.widgetRects)[1]; }
  private saveName(item: GalleryItem): void {
    if (!this.renameName.trim() || this.busy) return;
    this.onRename(item.id, this.renameName.trim());
    this.items = this.items.map((value: GalleryItem): GalleryItem => {
      if (value.id !== item.id) return value;
      const next = new GalleryItem(); next.id = value.id; next.name = this.renameName.trim(); next.dimension = value.dimension;
      next.aspect = value.aspect; next.preview = value.preview; next.previewSource = value.previewSource; next.loaded = value.loaded; next.empty = value.empty; next.failed = value.failed; return next;
    });
    this.renameId = '';
  }
  private isTileEmpty(item: GalleryItem): boolean {
    const doc = this.documents.get(item.id);
    if (doc) return doc.cards.every((card: FridgeCard): boolean => card.hidden);
    return item.empty === true;
  }
  private handleTileVisibility(id: string, visible: boolean): void {
    if (visible) {
      this.visibleIds.add(id);
      if (this.previewWorkAllowed()) {
        this.prepareReturn(id).then(() => this.requestPreview(id)).catch(() => {});
      }
    } else {
      this.visibleIds.delete(id);
    }
  }
  @Builder
  private secondaryMenu(items: MenuElement[]) {
    SecondaryMenu(items, this.appDark)
  }

  build() {
    Stack({ alignContent: Alignment.Bottom }) {
      // Native background sampling must remain in window coordinates: never cache or transform this root.
      Column().width('100%').height('100%').backgroundColor(AppDesign.background(this.appDark))
        .opacity(this.pageVisible?1:0).hitTestBehavior(HitTestMode.None)
      // Keep scrolling artwork under the system safe area; only its initial content inset avoids the title.
      HdsNavigation() {
      Scroll(this.scroller) {
        Column({ space: 20 }) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(['', '4*4', '2*4', '2*2'], (dimension: string) => {
                Button(dimension ? dimension.replace('*', '×') : '全部', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(44).padding({ left: 18, right: 18 }).fontSize(14)
                  .backgroundColor(this.filter === dimension ? AppDesign.selected(this.appDark) : AppDesign.surface(this.appDark)).fontColor(AppDesign.choiceText(this.appDark, this.filter === dimension))
                  .onClick(() => {
                    if (this.filter === dimension) return;
                    this.getUIContext().animateTo({ duration: 240, curve: Curve.Friction }, () => { this.filter = dimension; });
                  })
              }, (dimension: string) => dimension || 'all')
            }
          }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
          Stack({alignContent:Alignment.TopStart}){
            ForEach(this.tileModels,(tile:GalleryTileState)=>{
              GalleryTile({
                tile: tile,
                onOpen: (id: string) => { if (!this.busy) { this.controller.anchor(id, false); this.onOpen(id); } },
                onDecoded: (id: string, path: string) => this.previewDecoded(id, path),
                onFailed: (id: string, path: string) => this.previewUnavailable(id, path),
                onVisibility: (id: string, visible: boolean) => this.handleTileVisibility(id, visible),
                onStartRename: (id: string, name: string) => { this.renameId = id; this.renameName = name; },
                onRenameInput: (value: string) => { this.renameName = value; },
                onSaveRename: (id: string) => {
                  const target = this.items.find((v: GalleryItem) => v.id === id);
                  if (target) this.saveName(target);
                },
                onCancelRename: () => { this.renameId = ''; },
                onDuplicate: (id: string) => this.onDuplicate(id),
                onShare: (id: string) => this.onShare(id),
                onPinForm: (id: string, dim: string, formId: string) => this.onPinForm(id, dim, formId),
                onDelete: (id: string) => this.onDelete(id)
              })
            },(tile:GalleryTileState)=>tile.id)
          }.width('100%').height(this.tileExtent)
          if (!this.tileModels.length) {
            Column({ space: 12 }) {
              Text(this.filter ? '快去创作吧！' : '从第一张画布开始').fontSize(18).fontColor(AppDesign.text(this.appDark))
              Text(this.filter ? '可以先查看全部作品' : '添加照片、文字或卡片').fontSize(14).fontColor(AppDesign.muted(this.appDark))
              if (this.filter !== '') {
                Button('查看全部', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(44).padding({ left: 20, right: 20 }).fontSize(14)
                  .fontColor(AppDesign.onSelected(this.appDark)).backgroundColor(AppDesign.selected(this.appDark))
                  .onClick(() => {
                    this.getUIContext().animateTo({ duration: 240, curve: Curve.Friction }, () => { this.filter = ''; });
                  })
              }
            }.width('100%').padding({ top: 64, bottom: 64 })
          }
        }.width(this.contentWidth()).padding({ top: 76 + this.safeTop, bottom: this.safeBottom + 166 }).alignItems(HorizontalAlign.Start)
      }.width('100%').height('100%')
        .onDidScroll(()=>{if(this.pageVisible)this.visibleAnchors.clear();})
        .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
        .opacity(this.pageVisible?1:0).align(Alignment.Top).clip(false).scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      }.titleMode(HdsNavigationTitleMode.MINI)
        .titleBar({ enableComponentSafeArea: true, avoidLayoutSafeArea: true, content: {
          title: { mainTitle: '我的画布', subTitle: this.entries.length + ' 张画布' },
          menu: { maxCount: 2, value: [
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.square_and_arrow_down')).fontSize(22).fontColor([AppDesign.text(this.appDark)]),
              label: '导入作品', type: IconStyleMode.NORMAL, isEnabled: !this.busy, action: () => this.onImport() } },
            { content: { label: '更多', type: TextStyleMode.NORMAL, isEnabled: !this.busy, action: () => this.toolsOpen = true } }
          ] }
        }, style: navigationChrome(this.appDark, true) })
        .bindToScrollable([this.scroller]).hideBackButton(true).hideToolBar(true).mode(NavigationMode.Stack)
        .width('100%').height('100%').align(Alignment.Top)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
        // Removing the native title changes the retained scroll viewport and
        // clamps its offset. Hidden keeps geometry without fading HDS material.
        .hideTitleBar(false).visibility(this.chromeVisible?Visibility.Visible:Visibility.Hidden)
        .hitTestBehavior(HitTestMode.Transparent).clip(false).backgroundColor(Color.Transparent)
      Column().width(1).height(1).position({ x: this.viewportWidth - 24, y: this.safeTop + 60 }).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        .bindMenu(this.toolsOpen, this.toolsChoices(),
          { onDisappear: () => this.toolsOpen = false })
      Column().width(1).height(1).position({x:this.sizeMenuX,y:this.sizeMenuY}).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        .bindMenu(this.sizeMenuOpen,this.sizeChoices(),{placement:Placement.BottomRight,onDisappear:()=>this.sizeMenuOpen=false})
      this.splitCreationButton()
    }.width('100%').height('100%').backgroundColor(Color.Transparent)
      .bindSheet($$this.creating,this.creationSheet,{height:SheetSize.FIT_CONTENT,preferType:this.viewportWidth>=600?SheetType.CENTER:SheetType.BOTTOM,
        width:Math.min(480,this.viewportWidth),keyboardAvoidMode:SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,showClose:false,dragBar:true,
        backgroundColor:sheetBackground(this.appDark),onDisappear:()=>this.creating=false})
  }
}

/**
 * Observed per-tile model so ArkUI V1 ForEach keeps stable canvas ID keys (zero subtree
 * destruction/flicker) while @ObjectLink reactively updates coordinates, dimensions, and previews.
 */
@Observed
class GalleryTileState {
  id: string;
  name: string = '';
  dimension: string = '';
  preview: string = '';
  loaded: boolean = false;
  failed: boolean = false;
  empty: boolean = false;
  x: number = 0;
  y: number = 0;
  w: number = 160;
  tileH: number = 160;
  appDark: boolean = false;
  heroHidden: boolean = false;
  renaming: boolean = false;
  renameText: string = '';
  busy: boolean = false;
  canDelete: boolean = true;
  constructor(id: string) { this.id = id; }
}

/**
 * Isolated reactive gallery tile keyed by stable canvas ID.
 * Double-buffers preview swaps so background thumbnail refreshes never flash blank or destroy/recreate nodes.
 */
@Component
struct GalleryTile {
  @ObjectLink @Watch('syncPreview') tile: GalleryTileState;
  onOpen: (id: string) => void = () => {};
  onDecoded: (id: string, path: string) => void = () => {};
  onFailed: (id: string, path: string) => void = () => {};
  onVisibility: (id: string, visible: boolean) => void = () => {};
  onStartRename: (id: string, name: string) => void = () => {};
  onRenameInput: (value: string) => void = () => {};
  onSaveRename: (id: string) => void = () => {};
  onCancelRename: () => void = () => {};
  onDuplicate: (id: string) => void = () => {};
  onShare: (id: string) => void = () => {};
  onPinForm: (id: string, dim: string, formId: string) => void = () => {};
  onDelete: (id: string) => void = () => {};

  @State private settledPreview: string = '';

  aboutToAppear(): void {
    this.settledPreview = this.tile.preview;
  }

  private syncPreview(): void {
    if (!this.tile.preview) {
      if (this.settledPreview) this.settledPreview = '';
    } else if (!this.settledPreview) {
      this.settledPreview = this.tile.preview;
    }
  }

  private formWant(): Want {
    const ctx = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    const bundleName = ctx?.abilityInfo?.bundleName ?? 'com.fridgewidget.app';
    const dim = this.tile.dimension === '2*2'
      ? formInfo.FormDimension.Dimension_2_2
      : this.tile.dimension === '2*4'
        ? formInfo.FormDimension.Dimension_2_4
        : formInfo.FormDimension.Dimension_4_4;
    return {
      bundleName: bundleName,
      abilityName: 'FridgeFormAbility',
      parameters: {
        'ohos.extra.param.key.form_dimension': dim,
        'ohos.extra.param.key.form_name': 'FridgeForm',
        'ohos.extra.param.key.module_name': 'entry',
        'canvasId': this.tile.id
      }
    };
  }

  @Builder
  private tileMenu() {
    Menu() {
      AddFormMenuItem(this.formWant(), 'canvasPreview_' + this.tile.id, {
        formBindingData: formBindingData.createFormBindingData({}),
        style: { options: { content: '添加到桌面' } },
        callback: (err: BusinessError, formId: string) => {
          if (err && err.code !== 0) {
            hilog.error(0x0000, 'AddFormMenu', 'gallery add failed canvas=%{public}s code=%{public}d msg=%{public}s', this.tile.id, err.code, err.message ?? '');
            const msg = err.code === 16501017 ? '桌面空间不足，请清理桌面后重试' : '添加失败，请在桌面双指捏合添加';
            this.getUIContext().getPromptAction().showToast({ message: msg });
            return;
          }
          if (formId) this.onPinForm(this.tile.id, this.tile.dimension, formId);
        }
      })
      MenuItem({ content: '重命名' }).onClick(() => this.onStartRename(this.tile.id, this.tile.name))
      MenuItem({ content: '复制画布' }).onClick(() => this.onDuplicate(this.tile.id))
      MenuItem({ content: '分享画布' }).onClick(() => this.onShare(this.tile.id))
      MenuItem({ content: '删除画布' }).enabled(this.tile.canDelete).onClick(() => this.onDelete(this.tile.id))
    }
  }

  build() {
    Column({ space: 4 }) {
      Button({ type: ButtonType.ROUNDED_RECTANGLE, buttonStyle: ButtonStyleMode.NORMAL }) {
        Stack() {
          if (this.settledPreview) {
            Image(this.settledPreview)
              .syncLoad(this.settledPreview === this.tile.preview)
              .width('100%').height('100%').objectFit(ImageFit.Contain).draggable(false)
              .onComplete(() => {
                if (this.settledPreview === this.tile.preview) this.onDecoded(this.tile.id, this.settledPreview);
              })
              .onError(() => {
                if (this.settledPreview === this.tile.preview) {
                  this.settledPreview = '';
                  this.onFailed(this.tile.id, this.tile.preview);
                }
              })
          }
          if (this.tile.preview && this.tile.preview !== this.settledPreview) {
            Image(this.tile.preview)
              .syncLoad(false)
              .width('100%').height('100%').objectFit(ImageFit.Contain).draggable(false)
              .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
              .onComplete(() => {
                this.settledPreview = this.tile.preview;
                this.onDecoded(this.tile.id, this.tile.preview);
              })
              .onError(() => this.onFailed(this.tile.id, this.tile.preview))
          }
          if (!this.settledPreview && !this.tile.preview) {
            Column({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(28).fontColor([AppDesign.muted(this.tile.appDark)])
              if (this.tile.failed) { Text('预览暂不可用').fontSize(12).fontColor(AppDesign.muted(this.tile.appDark)) }
            }
          }
          if (this.tile.empty && (this.tile.preview || this.tile.loaded)) {
            Column({ space: 6 }) {
              Row({ space: 4 }) {
                SymbolGlyph($r('sys.symbol.plus')).fontSize(13).fontColor([AppDesign.muted(this.tile.appDark)])
                Text('空画布').fontSize(12).fontWeight(FontWeight.Medium).fontColor(AppDesign.muted(this.tile.appDark))
              }
              .padding({ left: 12, right: 12, top: 6, bottom: 6 })
              .borderRadius(16)
              .backgroundColor(this.tile.appDark ? '#B825231F' : '#CCF6F2E9')
              .border({ width: 0.5, color: AppDesign.border(this.tile.appDark) })
            }.hitTestBehavior(HitTestMode.None)
          }
        }.width('100%').height(this.tile.tileH).backgroundColor(Color.Transparent).clip(true)
          .opacity(this.tile.heroHidden ? .001 : 1)
      }.id('canvasPreview_' + this.tile.id).width('100%').height(this.tile.tileH).padding(0)
        .borderRadius(widgetFrameMetrics(this.tile.w, this.tile.tileH).radius).clip(true)
        .border({ width: this.tile.appDark ? 0.5 : 1, color: this.tile.appDark ? '#24FFFFFF' : AppDesign.border(false) })
        .shadow({ radius: 18, color: this.tile.appDark ? '#36000000' : '#12000000', offsetY: 6 })
        .backgroundColor(AppDesign.surface(this.tile.appDark))
        .bindContextMenu(this.tileMenu(), ResponseType.LongPress)
        .accessibilityText('打开画布 ' + this.tile.name)
        .onClick(() => this.onOpen(this.tile.id))
        .onVisibleAreaChange([0], (visible: boolean) => this.onVisibility(this.tile.id, visible))
      if (this.tile.renaming) {
        Column({ space: 4 }) {
          TextInput({ text: this.tile.renameText, placeholder: '画布名称' }).height(44).width('100%').maxLength(40)
            .fontColor(AppDesign.text(this.tile.appDark)).backgroundColor(AppDesign.surface(this.tile.appDark)).borderRadius(12)
            .onChange((value: string) => this.onRenameInput(value)).onSubmit(() => this.onSaveRename(this.tile.id))
          Row({ space: 4 }) {
            Button('保存', { type: ButtonType.Capsule }).height(44).layoutWeight(1)
              .backgroundColor(AppDesign.selected(this.tile.appDark)).fontColor(AppDesign.onSelected(this.tile.appDark))
              .enabled(!!this.tile.renameText.trim() && !this.tile.busy).onClick(() => this.onSaveRename(this.tile.id))
            Button('取消', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }).height(44).layoutWeight(1)
              .backgroundColor(AppDesign.surface(this.tile.appDark)).fontColor(AppDesign.text(this.tile.appDark))
              .onClick(() => this.onCancelRename())
          }.width('100%')
        }.width('100%')
      } else {
        Row({ space: 4 }) {
          Column({ space: 3 }) {
            Text(this.tile.name).fontSize(15).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.tile.appDark))
              .maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
            Text(this.tile.dimension.replace('*', '×')).fontSize(12).fontColor(AppDesign.muted(this.tile.appDark)).width('100%')
          }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            SymbolGlyph($r('sys.symbol.ellipsis_circle')).fontSize(20).fontColor([AppDesign.muted(this.tile.appDark)]).hitTestBehavior(HitTestMode.None)
          }.id('shareCanvas_' + this.tile.id).width(44).height(44).backgroundColor(Color.Transparent)
            .enabled(!this.tile.busy).accessibilityText(this.tile.name + '的更多操作')
            .bindMenu(this.tileMenu())
        }.width('100%').constraintSize({ minHeight: 48 }).padding({ left: 2, right: 2, top: 4 })
      }
    }.width(this.tile.w).position({ x: this.tile.x, y: this.tile.y }).alignItems(HorizontalAlign.Start)
  }
}
