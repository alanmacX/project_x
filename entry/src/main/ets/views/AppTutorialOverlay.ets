import { HdsNavigation, HdsNavigationTitleMode, IconStyleMode, TextStyleMode } from '@kit.UIDesignKit';
import { curves, SymbolGlyphModifier } from '@kit.ArkUI';
import { fileIo } from '@kit.CoreFileKit';
import { AppDesign } from '../model/AppDesign';
import { BOARD_W, CapBlock, CanvasElement, ElementBox, FridgeCard, ShapePoint } from '../model/CardSchema';
import { CanvasEntry } from '../model/CanvasLibrary';
import { CanvasRotation } from '../model/CanvasRotation';
import { SceneRule } from '../model/SceneScheduleSchema';
import { makeTemplateCards, applyPetTemplatePortrait } from '../model/TemplateFactory';
import { PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
import { widgetFrameMetrics } from '../model/WidgetFrameGeometry';
import { immersiveChrome, menuBackground, sheetBackground } from '../model/ChromeMaterial';
import { navigationChrome } from '../model/NavigationChrome';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';
import { editorReadingPlacement } from '../model/EditorVisualChoices';
import { MET_SOURCE, WEATHER_KIND, WeatherSnapshot } from '../model/WeatherData';
import { CardFace } from './CardFace';
import { CardTemplatePicker } from './CardTemplatePicker';
import { EditorVisualChoices } from './EditorVisualChoices';
import { SceneSchedulePanel } from './SceneSchedulePanel';
import { SettingsSegmented } from './SettingsSegmented';

interface TutorialStepSpec {
  id: string;
  title: string;
  body: string;
}

const TUTORIAL_STEPS: TutorialStepSpec[] = [
  {
    id: 'scratch',
    title: '从 0 做出一张专属卡片',
    body: '用「主体抠图」做出异形贴纸，再叠加「天气」等动态能力，自由拼出你的卡片。'
  },
  {
    id: 'templates',
    title: '精致模版等你来探索',
    body: '小贴空间、景深照片、台历日程与一体表盘，挑一张套用，再按自己喜好微调。'
  },
  {
    id: 'schedule',
    title: '到点自动切场景',
    body: '在底部「定时」里设好时段规则，桌面小组件会按时间自动切换。'
  },
  {
    id: 'pin',
    title: '点「更多」直接贴上桌面',
    body: '点右上角「更多 → 添加到桌面」，按当前画布尺寸直接贴上并绑定。'
  },
  {
    id: 'pet',
    title: '小贴换装，卡片跟着变',
    body: '在「小贴空间」换装扮、换布置或挂照片，小贴景深等模板都会实时同步。'
  },
  {
    id: 'ai',
    title: '用 AI 生成专属自定义画布',
    body: '装好 fridge-create Skill，在 Antigravity 里直接生成自由拼贴的 .fridge 画布，导入就能继续编辑。'
  }
];

const REAL_W: number = 390;
const REAL_H: number = 560;

// Normalized outer silhouette polygon of resources/rawfile/tutorial-mascot-cutout.png
const MASCOT_OUTLINE: ShapePoint[] = [
  { x: 0.484, y: 0.059 }, { x: 0.525, y: 0.064 }, { x: 0.561, y: 0.086 }, { x: 0.591, y: 0.120 },
  { x: 0.614, y: 0.160 }, { x: 0.633, y: 0.201 }, { x: 0.652, y: 0.242 }, { x: 0.672, y: 0.283 },
  { x: 0.687, y: 0.324 }, { x: 0.696, y: 0.365 }, { x: 0.703, y: 0.406 }, { x: 0.710, y: 0.447 },
  { x: 0.715, y: 0.488 }, { x: 0.715, y: 0.529 }, { x: 0.708, y: 0.570 }, { x: 0.693, y: 0.611 },
  { x: 0.678, y: 0.652 }, { x: 0.668, y: 0.693 }, { x: 0.662, y: 0.734 }, { x: 0.658, y: 0.775 },
  { x: 0.655, y: 0.816 }, { x: 0.654, y: 0.857 }, { x: 0.647, y: 0.895 }, { x: 0.624, y: 0.924 },
  { x: 0.588, y: 0.940 }, { x: 0.550, y: 0.939 }, { x: 0.527, y: 0.924 }, { x: 0.531, y: 0.899 },
  { x: 0.550, y: 0.869 }, { x: 0.561, y: 0.837 }, { x: 0.555, y: 0.800 }, { x: 0.539, y: 0.765 },
  { x: 0.525, y: 0.748 }, { x: 0.517, y: 0.762 }, { x: 0.513, y: 0.797 }, { x: 0.513, y: 0.837 },
  { x: 0.506, y: 0.871 }, { x: 0.483, y: 0.894 }, { x: 0.447, y: 0.902 }, { x: 0.406, y: 0.901 },
  { x: 0.369, y: 0.893 }, { x: 0.349, y: 0.876 }, { x: 0.357, y: 0.854 }, { x: 0.385, y: 0.835 },
  { x: 0.410, y: 0.816 }, { x: 0.415, y: 0.788 }, { x: 0.403, y: 0.751 }, { x: 0.387, y: 0.711 },
  { x: 0.374, y: 0.670 }, { x: 0.359, y: 0.629 }, { x: 0.339, y: 0.588 }, { x: 0.317, y: 0.547 },
  { x: 0.298, y: 0.506 }, { x: 0.289, y: 0.465 }, { x: 0.297, y: 0.424 }, { x: 0.320, y: 0.383 },
  { x: 0.349, y: 0.342 }, { x: 0.380, y: 0.301 }, { x: 0.402, y: 0.261 }, { x: 0.407, y: 0.221 },
  { x: 0.401, y: 0.180 }, { x: 0.398, y: 0.139 }, { x: 0.413, y: 0.101 }, { x: 0.444, y: 0.072 }
];

@Component
export struct AppTutorialOverlay {
  @Prop appDark: boolean = false;
  @Prop screenWidth: number = 390;
  @Prop screenHeight: number = 844;
  @Prop safeTop: number = 36;
  @Prop safeBottom: number = 24;
  loadPetPortrait: () => Promise<string> = async (): Promise<string> => '';
  loadPetRoomBackdrop: (wide: boolean) => Promise<PetClockSpaceFiles> = async (): Promise<PetClockSpaceFiles> => ({ backdrop: '', foreground: '' });
  onOpenSkill: (url: string) => void = () => {};
  onClose: () => void = () => {};

  @State private activeStep: number = 0;
  @State private demoPhase: number = 0;
  @State private tick: number = Math.floor(Date.now() / 60000) * 60000;
  @State private mascotCutoutUri: string = '';

  // Page 1: From-scratch card evolution (Blank -> Subject Cutout -> Cutout + Weather Capability)
  @State private demoBlankCard: FridgeCard = new FridgeCard();
  @State private demoCutoutCard: FridgeCard = new FridgeCard();
  @State private demoCutoutWeatherCard: FridgeCard = new FridgeCard();

  // Page 3-5: Schedule, Pin, Pet Space
  @State private demoDayCard: FridgeCard = new FridgeCard();
  @State private demoNightCard: FridgeCard = new FridgeCard();
  @State private demoPinCard: FridgeCard = new FridgeCard();
  @State private demoPetCard: FridgeCard = new FridgeCard();
  @State private demoRules: SceneRule[] = [];
  @State private demoScenes: CanvasEntry[] = [];
  @State private demoCanvases: CanvasEntry[] = [];
  private demoRotation: CanvasRotation = new CanvasRotation();

  // Page 6: Custom freeform canvas layers generated by AI Skill (NOT built-in templates!)
  @State private demoAiNoteCard: FridgeCard = new FridgeCard();
  @State private demoAiWeatherCard: FridgeCard = new FridgeCard();

  private swiperController: SwiperController = new SwiperController();
  private demoTimer: number = -1;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.buildDemoCards();
    this.buildDemoSchedules();
    this.hydrateMascotCutout();
    this.hydratePetDemo();
    this.schedulePhaseAdvance();
  }

  aboutToDisappear(): void {
    this.alive = false;
    if (this.demoTimer >= 0) {
      clearTimeout(this.demoTimer);
      this.demoTimer = -1;
    }
  }

  private makeDemoWeatherSnapshot(): WeatherSnapshot {
    const snap = new WeatherSnapshot();
    snap.source = MET_SOURCE;
    snap.city = '北京';
    snap.celsius = 22;
    snap.condition = '晴';
    snap.observedAt = this.tick;
    snap.fetchedAt = this.tick;
    snap.expiresAt = this.tick + 86400000;
    return snap;
  }

  private makeDemoCard(templateId: string, palette: string, fill: boolean): FridgeCard {
    const built = makeTemplateCards(templateId, 1, () => 'tut_' + templateId, this.tick);
    const card = built.length > 0 ? built[0] : new FridgeCard();
    card.w = BOARD_W;
    card.h = BOARD_W;
    if (card.template) {
      card.template.palette = palette;
      card.template.fill = fill;
    }
    return card;
  }

  private buildScratchCards(cutoutUri: string): void {
    const blank = new FridgeCard();
    blank.id = 'tut_blank';
    blank.w = 216;
    blank.h = 216;
    blank.shape = 'rect';
    blank.material = 'cream';
    this.demoBlankCard = blank;

    const cut = new FridgeCard();
    cut.id = 'tut_cutout';
    cut.w = 216;
    cut.h = 216;
    cut.shape = cutoutUri.length > 0 ? 'subject' : 'rect';
    cut.material = 'cream';
    cut.subjectPhoto = cutoutUri.length > 0;
    cut.subjectBorder = true;
    cut.cutout = cutoutUri;
    cut.outline = [MASCOT_OUTLINE];
    cut.subjectInk = '#1C2434';
    this.demoCutoutCard = cut;

    const cw = new FridgeCard();
    cw.id = 'tut_cutout_weather';
    cw.w = 216;
    cw.h = 216;
    cw.shape = cutoutUri.length > 0 ? 'subject' : 'rect';
    cw.material = 'cream';
    cw.subjectPhoto = cutoutUri.length > 0;
    cw.subjectBorder = true;
    cw.cutout = cutoutUri;
    cw.outline = [MASCOT_OUTLINE];
    cw.subjectInk = '#1C2434';
    const wCap: CapBlock = {
      k: WEATHER_KIND,
      readingBlend: 'cloud',
      readingStyle: 'surface',
      readingMaterial: 'paper',
      readingOpacity: 0.96,
      weatherSnapshot: this.makeDemoWeatherSnapshot()
    };
    cw.capability = wCap;
    cw.capFree = true;
    const placed = editorReadingPlacement(cw, 'cloud');
    placed.x = 0.44;
    placed.y = 0.56;
    placed.w = 0.54;
    placed.h = 0.36;
    cw.capBox = placed;
    this.demoCutoutWeatherCard = cw;
  }

  private buildAiCustomCanvasCards(): void {
    // Custom freeform note card (NOT a built-in template — pure custom CanvasElements!)
    const note = new FridgeCard();
    note.id = 'tut_ai_note';
    note.w = 180;
    note.h = 160;
    note.shape = 'rect';
    note.material = 'cream';
    note.paper = '#FFF9E8';
    note.ink = '#2B2620';

    const dot = new CanvasElement();
    dot.id = 'ai_el_dot';
    dot.kind = 'shape';
    dot.primitive = 'circle';
    dot.x = 0.10; dot.y = 0.12; dot.w = 0.10; dot.h = 0.11;
    dot.color = '#D96B43';

    const title = new CanvasElement();
    title.id = 'ai_el_title';
    title.kind = 'text';
    title.text = '周末小清单';
    title.fs = 20;
    title.bold = true;
    title.color = '#2B2620';
    title.x = 0.24; title.y = 0.10; title.w = 0.68; title.h = 0.18;

    const line1 = new CanvasElement();
    line1.id = 'ai_el_l1';
    line1.kind = 'text';
    line1.text = '· 公园晒太阳';
    line1.fs = 15;
    line1.color = '#5C5347';
    line1.x = 0.12; line1.y = 0.38; line1.w = 0.78; line1.h = 0.16;

    const line2 = new CanvasElement();
    line2.id = 'ai_el_l2';
    line2.kind = 'text';
    line2.text = '· 冰美式 & 拍照';
    line2.fs = 15;
    line2.color = '#5C5347';
    line2.x = 0.12; line2.y = 0.58; line2.w = 0.78; line2.h = 0.16;

    const line3 = new CanvasElement();
    line3.id = 'ai_el_l3';
    line3.kind = 'text';
    line3.text = '· 带小怪兽出门';
    line3.fs = 15;
    line3.color = '#5C5347';
    line3.x = 0.12; line3.y = 0.78; line3.w = 0.78; line3.h = 0.16;

    note.elements = [dot, title, line1, line2, line3];
    this.demoAiNoteCard = note;

    // Custom freeform weather sticker card
    const wCard = new FridgeCard();
    wCard.id = 'tut_ai_weather';
    wCard.w = 160;
    wCard.h = 128;
    wCard.shape = 'rect';
    wCard.material = 'blue';
    wCard.paper = '#E6F1FB';
    wCard.ink = '#1E3A5F';
    wCard.capability = {
      k: WEATHER_KIND,
      readingBlend: 'bare',
      weatherSnapshot: this.makeDemoWeatherSnapshot()
    };
    const box = new ElementBox();
    box.x = 0.06; box.y = 0.08; box.w = 0.88; box.h = 0.84;
    wCard.capBox = box;
    this.demoAiWeatherCard = wCard;
  }

  private buildDemoCards(): void {
    this.buildScratchCards(this.mascotCutoutUri);
    this.buildAiCustomCanvasCards();
    this.demoDayCard = this.makeDemoCard('calendar-month', 'cream', false);
    this.demoNightCard = this.makeDemoCard('mix-nightstand', 'ink', false);
    this.demoPinCard = this.makeDemoCard('clock-bezel', 'cobalt', false);
    this.demoPetCard = this.makeDemoCard('pet-depth-clock', '', true);
    if (this.demoPetCard.template) {
      this.demoPetCard.template.petBackdrop = 'space';
      this.demoPetCard.template.petForeground = true;
    }

  }

  private buildDemoSchedules(): void {
    const r1 = new SceneRule();
    r1.id = 'demo_r1';
    r1.name = '床头夜光';
    r1.targetId = 'demo_s2';
    r1.enabled = true;
    r1.repeat = 'daily';
    r1.weekdays = [0, 1, 2, 3, 4, 5, 6];
    r1.start = 1320;
    r1.timeoutMinutes = 180;

    this.demoRules = [r1];
    const e1 = new CanvasEntry(); e1.id = 'demo_s1'; e1.name = '日间月历';
    const e2 = new CanvasEntry(); e2.id = 'demo_s2'; e2.name = '床头夜光';
    this.demoScenes = [e1, e2];
    const c1 = new CanvasEntry(); c1.id = 'demo_c1'; c1.name = '我的画布';
    this.demoCanvases = [c1];
  }

  private async hydrateMascotCutout(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    const name = 'tutorial-mascot-cutout.png';
    const path = context.filesDir + '/' + name;
    try {
      if (!fileIo.accessSync(path)) {
        const bytes = await context.resourceManager.getRawFileContent(name);
        const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
        try { await fileIo.write(file.fd, bytes.buffer); } finally { await fileIo.close(file); }
      }
      if (!this.alive) return;
      const uri = 'file://' + path;
      this.mascotCutoutUri = uri;
      this.buildScratchCards(uri);
    } catch (_) {}
  }

  private async hydratePetDemo(): Promise<void> {
    try {
      const portrait = await this.loadPetPortrait();
      if (!this.alive) return;
      if (portrait) {
        applyPetTemplatePortrait(this.demoPetCard, portrait, () => 'tut_pet_p1');
      }
      const pair = await this.loadPetRoomBackdrop(false);
      if (!this.alive) return;
      if (pair.backdrop && pair.foreground) {
        setPetClockRoomAssets(this.demoPetCard, pair);
      }
    } catch (_) {}
  }

  private schedulePhaseAdvance(): void {
    if (this.demoTimer >= 0) clearTimeout(this.demoTimer);
    if (!this.alive || this.demoPhase >= 2) return;
    this.demoTimer = setTimeout((): void => {
      this.demoTimer = -1;
      if (!this.alive) return;
      this.getUIContext().animateTo({ duration: 480, curve: curves.springMotion(0.45, 0.85) }, (): void => {
        this.demoPhase++;
      });
      this.schedulePhaseAdvance();
    }, 2400);
  }

  private selectStep(index: number): void {
    const clamped = Math.max(0, Math.min(TUTORIAL_STEPS.length - 1, index));
    if (clamped === this.activeStep) return;
    this.activeStep = clamped;
    this.replayDemo();
  }

  private goStep(index: number): void {
    const clamped = Math.max(0, Math.min(TUTORIAL_STEPS.length - 1, index));
    if(clamped===this.activeStep)return;
    if(clamped===this.activeStep+1)this.swiperController.showNext();
    else if(clamped===this.activeStep-1)this.swiperController.showPrevious();
    else this.swiperController.changeIndex(clamped,true);
  }

  private replayDemo(): void {
    this.demoPhase = 0;
    this.schedulePhaseAdvance();
  }

  private stepHasDemo(stepId: string): boolean {
    return stepId !== 'templates';
  }

  private isWideLayout(): boolean {
    return this.screenWidth >= 680 || (this.screenWidth > this.screenHeight && this.screenWidth >= 560);
  }

  private stageScale(): number {
    if (this.isWideLayout()) {
      const maxW = this.screenWidth * 0.46 - 32;
      const maxH = this.screenHeight - this.safeTop - this.safeBottom - 148;
      return Math.max(0.56, Math.min(0.92, maxW / REAL_W, maxH / REAL_H));
    }
    const maxW = this.screenWidth - 32;
    const maxH = this.screenHeight - this.safeTop - this.safeBottom - 302;
    return Math.max(0.54, Math.min(0.92, maxW / REAL_W, maxH / REAL_H));
  }

  private stageDisplayW(): number {
    return Math.round(REAL_W * this.stageScale());
  }

  private stageDisplayH(): number {
    return Math.round(REAL_H * this.stageScale());
  }

  private boardRadius(): number {
    return widgetFrameMetrics(BOARD_W, BOARD_W).radius;
  }

  @Builder
  private touchRing(xPos: number, yPos: number, targetPhase: number) {
    Row({space:4}) {
      Text('↖').fontSize(13).fontWeight(FontWeight.Bold).fontColor('#FFFBEB')
      Text('轻点').fontSize(11).fontWeight(FontWeight.Medium).fontColor('#FFFBEB')
    }.height(24).padding({left:7,right:7}).borderRadius(9).backgroundColor('#38302A')
      .shadow({radius:8,color:'#40000000',offsetY:3})
      .position({x:Math.min(REAL_W-58,xPos+8),y:Math.min(REAL_H-29,yPos+11)})
      .translate({y:this.demoPhase===targetPhase?0:6})
      .opacity(this.demoPhase===targetPhase?1:0)
      .hitTestBehavior(HitTestMode.None)
  }

  /** Verbatim Index.ets canvasNavigation() HdsNavigation titleBar */
  @Builder
  private realWorkspaceNav() {
    HdsNavigation() {
    }
    .titleMode(HdsNavigationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: false,
      content: {
        title: { mainTitle: '我的画布', subTitle: '4×4' },
        backIcon: {
          icon: new SymbolGlyphModifier($r('sys.symbol.chevron_left')).fontSize(20).fontColor([AppDesign.text(this.appDark)]),
          label: '返回作品库',
          type: IconStyleMode.NORMAL,
          isEnabled: true,
          action: () => {}
        },
        menu: {
          maxCount: 4,
          value: [
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')).fontColor([AppDesign.text(this.appDark)]), label: '撤销', type: IconStyleMode.NORMAL, isEnabled: false, action: () => {} } },
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.arrow_clockwise')).fontColor([AppDesign.text(this.appDark)]), label: '重做', type: IconStyleMode.NORMAL, isEnabled: false, action: () => {} } },
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.picture_on_square')).fontSize(20).fontColor([AppDesign.text(this.appDark)]), label: '素材库', type: IconStyleMode.NORMAL, isEnabled: true, action: () => {} } },
            { content: { label: '更多', type: TextStyleMode.NORMAL, isEnabled: true, action: () => {} } }
          ]
        }
      },
      style: navigationChrome(this.appDark, true)
    })
    .hideBackButton(false)
    .hideToolBar(true)
    .mode(NavigationMode.Stack)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .height(64)
    .hitTestBehavior(HitTestMode.None)
  }

  /** Verbatim Index.ets editor() HdsNavigation titleBar */
  @Builder
  private realEditorNav() {
    HdsNavigation() {
    }
    .titleMode(HdsNavigationTitleMode.MINI)
    .titleBar({
      enableComponentSafeArea: false,
      avoidLayoutSafeArea: false,
      content: {
        backIcon: {
          icon: new SymbolGlyphModifier($r('sys.symbol.arrow_left')).fontSize(20).fontColor([AppDesign.text(this.appDark)]),
          label: '返回画布',
          type: IconStyleMode.NORMAL,
          isEnabled: true,
          action: () => {}
        },
        menu: {
          maxCount: 4,
          value: [
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontColor([AppDesign.text(this.appDark)]), label: '分享卡片', type: IconStyleMode.NORMAL, isEnabled: true, action: () => {} } },
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')).fontColor([AppDesign.text(this.appDark)]), label: '撤销', type: IconStyleMode.NORMAL, isEnabled: false, action: () => {} } },
            { content: { icon: new SymbolGlyphModifier($r('sys.symbol.arrow_clockwise')).fontColor([AppDesign.text(this.appDark)]), label: '重做', type: IconStyleMode.NORMAL, isEnabled: false, action: () => {} } },
            { content: { label: '完成', type: TextStyleMode.NORMAL, isEnabled: true, action: () => {} } }
          ]
        }
      },
      style: navigationChrome(this.appDark, true)
    })
    .hideBackButton(false)
    .hideToolBar(true)
    .mode(NavigationMode.Stack)
    .backgroundColor(Color.Transparent)
    .width('100%')
    .height(64)
    .hitTestBehavior(HitTestMode.None)
  }

  /** Verbatim Index.ets homeDock() */
  @Builder
  private realHomeDock(scheduleMaxPhase: number, pulsePhase: number) {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(19).fontColor([AppDesign.text(this.appDark)])
          Text('图层')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.text(this.appDark))
            .maxLines(1)
            .textOverflow({ overflow: TextOverflow.Ellipsis })
            .layoutWeight(1)
          SymbolGlyph($r('sys.symbol.chevron_up')).fontSize(12).fontColor([AppDesign.muted(this.appDark)])
        }.width('100%').hitTestBehavior(HitTestMode.None)
      }
      .height(48)
      .layoutWeight(1)
      .padding({ left: 14, right: 14 })
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)
      .visualEffect(illuminatedPillLight(false))

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.timer'))
            .fontSize(18)
            .fontColor([this.demoPhase <= scheduleMaxPhase ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
          Text('定时')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.demoPhase <= scheduleMaxPhase ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
        }.hitTestBehavior(HitTestMode.None)
      }
      .height(48)
      .constraintSize({ minWidth: 44 })
      .padding({ left: 14, right: 14 })
      .attributeModifier(this.demoPhase <= scheduleMaxPhase ? undefined : immersiveChrome(this.appDark, false))
      .backgroundColor(this.demoPhase <= scheduleMaxPhase ? AppDesign.selected(this.appDark) : Color.Transparent)
      .visualEffect(illuminatedPillLight(false))

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.paintpalette')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
          Text('背景').fontSize(13).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
        }.hitTestBehavior(HitTestMode.None)
      }
      .height(48)
      .constraintSize({ minWidth: 44 })
      .padding({ left: 14, right: 14 })
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)
      .visualEffect(illuminatedPillLight(false))

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(22).fontColor([AppDesign.onSelected(this.appDark)]).hitTestBehavior(HitTestMode.None)
      }
      .width(48)
      .height(48)
      .backgroundColor(AppDesign.selected(this.appDark))
      .shadow({ radius: 20, color: this.appDark ? '#58000000' : '#20000000', offsetY: 7 })
      .visualEffect(ambientSourceLight(this.appDark, this.demoPhase === pulsePhase))
      .scale({ x: this.demoPhase === pulsePhase ? 1.08 : 1, y: this.demoPhase === pulsePhase ? 1.08 : 1 })
    }
    .width(358)
    .position({ x: (REAL_W - 358) / 2, y: REAL_H - 64 })
    .hitTestBehavior(HitTestMode.None)
  }

  /** Page 1: Verbatim Index.ets editor() building a real subject-cutout + weatherLocal FridgeCard from scratch */
  @Builder
  private stageScratchCard() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.realEditorNav()

      // Verbatim editorStage(): Left live CardFace + Right editorLayers() strip
      Row({ space: 10 }) {
        // Live CardFace preview pane
        Stack({ alignContent: Alignment.Center }) {
          // Phase 0: blank cream card
          CardFace({
            card: this.demoBlankCard,
            scaleFactor: 1,
            tick: this.tick,
            widget: true,
            snapshot: true
          })
            .width(216)
            .height(216)
            .opacity(this.demoPhase === 0 ? 1 : 0)
            .scale({ x: this.demoPhase === 0 ? 1 : 0.88, y: this.demoPhase === 0 ? 1 : 0.88 })

          // Phase 1: Subject Cutout card (user's mascot cutout PNG + die-cut contour)
          CardFace({
            card: this.demoCutoutCard,
            scaleFactor: 1,
            tick: this.tick,
            widget: true,
            snapshot: true
          })
            .width(216)
            .height(216)
            .opacity(this.demoPhase === 1 ? 1 : 0)
            .scale({ x: this.demoPhase === 1 ? 1 : 0.92, y: this.demoPhase === 1 ? 1 : 0.92 })

          // Phase 2: Subject Cutout + Real WeatherLocal capability badge
          CardFace({
            card: this.demoCutoutWeatherCard,
            scaleFactor: 1,
            tick: this.tick,
            widget: true,
            snapshot: true
          })
            .width(216)
            .height(216)
            .opacity(this.demoPhase === 2 ? 1 : 0)
            .scale({ x: this.demoPhase === 2 ? 1 : 0.94, y: this.demoPhase === 2 ? 1 : 0.94 })
        }
        .layoutWeight(1)
        .height(238)

        // Verbatim Index.ets editorLayers() vertical layer cards (width 84, height 76/80, borderRadius 18)
        Column({ space: 8 }) {
          // Base layer card
          Column({ space: 5 }) {
            Stack() {
              if (this.demoPhase === 0) {
                Column()
                  .width(34)
                  .height(34)
                  .borderRadius(8)
                  .backgroundColor('#F6F0DF')
                  .border({ width: 0.6, color: AppDesign.border(this.appDark) })
              } else if (this.mascotCutoutUri.length > 0) {
                Image(this.mascotCutoutUri)
                  .width(42)
                  .height(42)
                  .objectFit(ImageFit.Contain)
                  .draggable(false)
              }
            }
            .width(64)
            .height(42)
            .alignContent(Alignment.Center)
            Text('卡片底板')
              .fontSize(11)
              .fontColor(AppDesign.text(this.appDark))
              .maxLines(1)
          }
          .width(82)
          .height(74)
          .justifyContent(FlexAlign.Center)
          .borderRadius(18)
          .backgroundColor(AppDesign.surface(this.appDark))
          .border({
            width: this.demoPhase < 2 ? 2 : 0,
            color: this.appDark ? '#E6D3A2' : '#B29A64'
          })

          // Weather capability layer (appears in Phase 2, selected with exact gold border)
          if (this.demoPhase === 2) {
            Column({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.sun_max'))
                .fontSize(22)
                .fontColor([AppDesign.text(this.appDark)])
              Text('天气')
                .fontSize(11)
                .fontColor(AppDesign.text(this.appDark))
                .maxLines(1)
            }
            .width(82)
            .height(74)
            .justifyContent(FlexAlign.Center)
            .borderRadius(18)
            .backgroundColor(AppDesign.surface(this.appDark))
            .border({ width: 2, color: this.appDark ? '#E6D3A2' : '#B29A64' })
          }

          // Verbatim Index.ets:4210 "+ 添加图层" button
          Column({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.plus'))
              .fontSize(20)
              .fontColor([AppDesign.text(this.appDark)])
            Text('添加图层')
              .fontSize(11)
              .fontColor(AppDesign.text(this.appDark))
              .maxLines(1)
          }
          .width(82)
          .height(72)
          .justifyContent(FlexAlign.Center)
          .borderRadius(18)
          .backgroundColor(AppDesign.surface(this.appDark))
        }
        .width(86)
        .alignItems(HorizontalAlign.Center)
      }
      .width('100%')
      .padding({ left: 14, right: 12 })
      .position({ x: 0, y: 66 })
      .alignItems(VerticalAlign.Top)

      // Verbatim Index.ets editorSectionSheet() bottom sheet (SettingsSegmented + EditorVisualChoices)
      Column({ space: 8 }) {
        // Sheet grabber bar
        Column()
          .width(36)
          .height(4)
          .borderRadius(2)
          .backgroundColor(this.appDark ? '#3AFFFFFF' : '#22000000')

        // Real SettingsSegmented inspector tabs
        if (this.demoPhase < 2) {
          SettingsSegmented({
            labels: ['形状', '底色'],
            selectedIndex: 0,
            appDark: this.appDark
          })
            .width('100%')
            .height(42)
        } else {
          SettingsSegmented({
            labels: ['样式', '位置', '颜色', '数据'],
            selectedIndex: 0,
            appDark: this.appDark
          })
            .width('100%')
            .height(42)
        }

        // Real EditorVisualChoices visual gallery
        if (this.demoPhase < 2) {
          EditorVisualChoices({
            card: this.demoPhase === 1 ? this.demoCutoutCard : this.demoBlankCard,
            mode: 'shape',
            selected: this.demoPhase === 1 ? 'subject' : 'rect',
            appDark: this.appDark
          })
        } else {
          EditorVisualChoices({
            card: this.demoCutoutWeatherCard,
            mode: 'reading',
            selected: 'cloud',
            appDark: this.appDark
          })
        }
      }
      .width('100%')
      .height(232)
      .padding({ left: 12, right: 12, top: 8, bottom: 8 })
      .borderRadius({ topLeft: 24, topRight: 24 })
      .backgroundColor(sheetBackground(this.appDark))
      .shadow({ radius: 22, color: this.appDark ? '#58000000' : '#1A000000', offsetY: -4 })
      .position({ x: 0, y: REAL_H - 232 })
      .hitTestBehavior(HitTestMode.None)

      // Subtle step focus ring: Phase 1 highlights "+ 添加图层" to add Weather capability
      this.touchRing(REAL_W - 55, 184, 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Page 2: Verbatim production CardTemplatePicker ("精致模版等你来探索") */
  @Builder
  private stageTemplates() {
    Column() {
      CardTemplatePicker({
        appDark: this.appDark,
        canvasAspect: 1,
        initialGridWidth: REAL_W - 40,
        loadPetPortrait: this.loadPetPortrait,
        loadPetRoomBackdrop: this.loadPetRoomBackdrop
      })
    }
    .width(REAL_W)
    .height(REAL_H)
    .backgroundColor(sheetBackground(this.appDark))
    .hitTestBehavior(HitTestMode.None)
  }

  /** Page 3: Verbatim Index.ets workspace + REAL SceneSchedulePanel component */
  @Builder
  private stageSchedule() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.realWorkspaceNav()

      Stack({ alignContent: Alignment.Center }) {
        CardFace({
          card: this.demoDayCard,
          scaleFactor: 1,
          tick: this.tick,
          snapshot: true
        })
          .width(BOARD_W)
          .height(BOARD_W)
          .opacity(this.demoPhase === 2 ? 0 : 1)
          .scale({ x: this.demoPhase === 2 ? 0.95 : 1, y: this.demoPhase === 2 ? 0.95 : 1 })

        CardFace({
          card: this.demoNightCard,
          scaleFactor: 1,
          tick: this.tick,
          snapshot: true
        })
          .width(BOARD_W)
          .height(BOARD_W)
          .opacity(this.demoPhase === 2 ? 1 : 0)
          .scale({ x: this.demoPhase === 2 ? 1 : 1.04, y: this.demoPhase === 2 ? 1 : 1.04 })
      }
      .width(BOARD_W)
      .height(BOARD_W)
      .position({ x: (REAL_W - BOARD_W) / 2, y: 98 })
      .borderRadius(this.boardRadius())
      .clip(true)
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
      .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })

      // Actual production SceneSchedulePanel inside exact phoneTimingTools popup box
      Column() {
        SceneSchedulePanel({
          rules: this.demoRules,
          scenes: this.demoScenes,
          canvases: this.demoCanvases,
          rotation: this.demoRotation,
          appDark: this.appDark,
          initialTab: 0
        })
      }
      .width(REAL_W - 32)
      .height(216)
      .padding(14)
      .borderRadius(24)
      .backgroundColor(menuBackground(this.appDark))
      .shadow({ radius: 26, color: this.appDark ? '#66000000' : '#24000000', offsetY: 10 })
      .clip(true)
      .position({ x: 16, y: REAL_H - 64 - 226 })
      .opacity(this.demoPhase === 1 ? 1 : 0)
      .scale({ x: this.demoPhase === 1 ? 1 : 0.92, y: this.demoPhase === 1 ? 1 : 0.92 })
      .hitTestBehavior(HitTestMode.None)

      this.realHomeDock(1, -1)
      this.touchRing(195, REAL_H - 40, 0)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Page 4: Verbatim Index.ets workspace + real ArkUI Menu() { MenuItem(...) } */
  @Builder
  private stagePinDesktop() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.realWorkspaceNav()

      Stack({ alignContent: Alignment.Center }) {
        CardFace({
          card: this.demoPinCard,
          scaleFactor: 1,
          tick: this.tick,
          snapshot: true
        })
          .width(BOARD_W)
          .height(BOARD_W)
      }
      .width(BOARD_W)
      .height(BOARD_W)
      .position({ x: (REAL_W - BOARD_W) / 2, y: 98 })
      .borderRadius(this.boardRadius())
      .clip(true)
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
      .shadow({ radius: this.demoPhase === 2 ? 28 : 20, color: '#28000000', offsetY: this.demoPhase === 2 ? 12 : 8 })
      .scale({ x: this.demoPhase === 2 ? 0.9 : 1, y: this.demoPhase === 2 ? 0.9 : 1 })

      // Real native ArkUI Menu + MenuItem (matches Index.ets workspaceMoreMenu verbatim)
      Menu() {
        MenuItem({ content: '添加到桌面' })
          .selected(this.demoPhase === 1)
        MenuItem({ content: '分享画布' })
        MenuItem({ content: '复制画布' })
        MenuItem({ content: '导入作品' })
      }
      .backgroundColor(menuBackground(this.appDark))
      .radius(20)
      .shadow({ radius: 26, color: this.appDark ? '#66000000' : '#24000000', offsetY: 10 })
      .position({ x: REAL_W - 196, y: 58 })
      .opacity(this.demoPhase === 1 ? 1 : 0)
      .scale({ x: this.demoPhase === 1 ? 1 : 0.9, y: this.demoPhase === 1 ? 1 : 0.9 })
      .hitTestBehavior(HitTestMode.None)

      // Native HarmonyOS toast
      Row({ space: 8 }) {
        SymbolGlyph($r('sys.symbol.checkmark')).fontSize(15).fontColor(['#FFFFFF'])
        Text('已将「我的画布」添加到桌面').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
      }
      .height(42)
      .padding({ left: 18, right: 18 })
      .borderRadius(21)
      .backgroundColor('#E61C1C1E')
      .shadow({ radius: 18, color: '#38000000', offsetY: 8 })
      .position({ x: (REAL_W - 246) / 2, y: 406 })
      .opacity(this.demoPhase === 2 ? 1 : 0)
      .scale({ x: this.demoPhase === 2 ? 1 : 0.92, y: this.demoPhase === 2 ? 1 : 0.92 })

      this.realHomeDock(-1, -1)
      this.touchRing(REAL_W - 44, 34, 0)
      this.touchRing(REAL_W - 108, 86, 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Page 5: Verbatim PetSpaceOverlay HdsNavigation + real pet-depth-clock + real PetLightButton dock */
  @Builder
  private stagePetSpace() {
    Stack({ alignContent: Alignment.TopStart }) {
      HdsNavigation() {
      }
      .titleMode(HdsNavigationTitleMode.MINI)
      .titleBar({
        enableComponentSafeArea: false,
        avoidLayoutSafeArea: false,
        content: {
          title: { mainTitle: '小贴空间' },
          backIcon: {
            icon: new SymbolGlyphModifier($r('sys.symbol.xmark')).fontSize(20).fontColor([AppDesign.text(this.appDark)]),
            label: '关闭小贴空间',
            type: IconStyleMode.NORMAL,
            isEnabled: true,
            action: () => {}
          },
          menu: {
            maxCount: 1,
            value: [{
              content: {
                icon: new SymbolGlyphModifier($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontColor([AppDesign.text(this.appDark)]),
                label: '分享小贴空间',
                type: IconStyleMode.NORMAL,
                isEnabled: true,
                action: () => {}
              }
            }]
          }
        },
        style: navigationChrome(this.appDark, true)
      })
      .hideBackButton(false)
      .hideToolBar(true)
      .mode(NavigationMode.Stack)
      .backgroundColor(Color.Transparent)
      .width('100%')
      .height(64)
      .hitTestBehavior(HitTestMode.None)

      Stack({ alignContent: Alignment.Center }) {
        CardFace({
          card: this.demoPetCard,
          scaleFactor: 1,
          tick: this.tick,
          snapshot: true
        })
          .width(BOARD_W)
          .height(BOARD_W)
      }
      .width(BOARD_W)
      .height(BOARD_W)
      .position({ x: (REAL_W - BOARD_W) / 2, y: 98 })
      .borderRadius(this.boardRadius())
      .clip(true)
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
      .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })

      Row({ space: 10 }) {
        Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 0 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.paintpalette')).fontSize(16).fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 0)])
            Text('装扮').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 0))
          }.height(44).padding({ left: 14, right: 14 })
        }
        .height(44)
        .padding(0)
        .backgroundColor(this.demoPhase === 0 ? AppDesign.selected(this.appDark) : (this.appDark ? '#14FFFFFF' : '#0C000000'))

        Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 1 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(16).fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 1)])
            Text('布置').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 1))
          }.height(44).padding({ left: 14, right: 14 })
        }
        .height(44)
        .padding(0)
        .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : (this.appDark ? '#14FFFFFF' : '#0C000000'))

        Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 2 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.picture_on_square')).fontSize(16).fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 2)])
            Text('挂画').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 2))
          }.height(44).padding({ left: 14, right: 14 })
        }
        .height(44)
        .padding(0)
        .backgroundColor(this.demoPhase === 2 ? AppDesign.selected(this.appDark) : (this.appDark ? '#14FFFFFF' : '#0C000000'))
      }
      .width('100%')
      .justifyContent(FlexAlign.Center)
      .position({ x: 0, y: REAL_H - 64 })
      .hitTestBehavior(HitTestMode.None)

      this.touchRing(REAL_W * 0.5, REAL_H - 42, 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Page 6: Faithful Antigravity Agent Panel UI generating a CUSTOM FREEFORM CANVAS (.fridge) — NOT a built-in template */
  @Builder
  private stageAntigravityAgent() {
    Column() {
      // Antigravity top conversation bar (clean light/adaptive IDE header)
      Row({ space: 8 }) {
        Text('自定义画布创作')
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .fontColor(this.appDark ? '#ECEEF2' : '#1F2328')
          .maxLines(1)
          .layoutWeight(1)
        SymbolGlyph($r('sys.symbol.plus'))
          .fontSize(15)
          .fontColor([this.appDark ? '#8B909B' : '#656D76'])
        SymbolGlyph($r('sys.symbol.ellipsis_circle'))
          .fontSize(15)
          .fontColor([this.appDark ? '#8B909B' : '#656D76'])
      }
      .width('100%')
      .height(44)
      .padding({ left: 16, right: 16 })

      Divider().color(this.appDark ? '#2C2E34' : '#EAEDF1')

      // Antigravity Agent thread
      Column({ space: 10 }) {
        // User message bubble (Antigravity clean neutral card)
        Column() {
          Text('用这只小怪兽抠图和北京天气，帮我做一张 4×4 自由拼贴画布，右边配一张周末手写清单卡片。')
            .fontSize(12.5)
            .lineHeight(18)
            .fontColor(this.appDark ? '#ECEEF2' : '#1F2328')
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 9, bottom: 9 })
        .borderRadius(12)
        .backgroundColor(this.appDark ? '#282A30' : '#F3F4F6')
        .alignItems(HorizontalAlign.Start)

        // Antigravity Thought disclosure + collapsed tool steps
        Column({ space: 5 }) {
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.chevron_down'))
              .fontSize(10)
              .fontColor([this.appDark ? '#8B909B' : '#6B7280'])
            Text(this.demoPhase >= 2 ? 'Thought for 3s' : 'Thinking…')
              .fontSize(11.5)
              .fontColor(this.appDark ? '#8B909B' : '#6B7280')
          }

          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.checkmark'))
              .fontSize(11)
              .fontColor([this.appDark ? '#9CA3AF' : '#6B7280'])
            Text('Analyzed fridge-create canvas spec')
              .fontSize(11)
              .fontColor(this.appDark ? '#9CA3AF' : '#6B7280')
              .maxLines(1)
          }

          Row({ space: 6 }) {
            SymbolGlyph(this.demoPhase >= 1 ? $r('sys.symbol.checkmark') : $r('sys.symbol.circle'))
              .fontSize(11)
              .fontColor([this.appDark ? '#9CA3AF' : '#6B7280'])
            Text(this.demoPhase >= 1 ? 'Composed 3 custom layers → custom_collage.fridge' : 'Composing custom canvas layers…')
              .fontSize(11)
              .fontColor(this.appDark ? '#9CA3AF' : '#6B7280')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }
          .opacity(this.demoPhase >= 1 ? 1 : 0.65)
        }
        .width('100%')
        .padding({ left: 4, right: 4 })
        .alignItems(HorizontalAlign.Start)

        // Antigravity concise assistant reply
        Text('已生成 4×4 自由拼贴画布，包含异形抠图、自定义手写清单与天气卡片，导入后可逐层拖拽编辑。')
          .fontSize(12)
          .lineHeight(18)
          .fontColor(this.appDark ? '#D5D8DF' : '#374151')
          .width('100%')
          .padding({ left: 2, right: 2 })
          .opacity(this.demoPhase >= 1 ? 1 : 0.3)

        // Antigravity Artifact Card: LIVE CUSTOM FREEFORM CANVAS (3 custom non-template FridgeCards!)
        Column({ space: 0 }) {
          // Artifact header strip
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.doc_plaintext'))
              .fontSize(13)
              .fontColor([this.appDark ? '#A1A6B2' : '#57606A'])
            Text('custom_collage.fridge')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.appDark ? '#ECEEF2' : '#1F2328')
              .layoutWeight(1)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('自定义画布')
              .fontSize(10.5)
              .fontColor(this.appDark ? '#9CA3AF' : '#57606A')
              .padding({ left: 7, right: 7, top: 2, bottom: 2 })
              .borderRadius(6)
              .backgroundColor(this.appDark ? '#2E3038' : '#EEF0F3')
          }
          .width('100%')
          .padding({ left: 11, right: 11, top: 8, bottom: 8 })

          Divider().color(this.appDark ? '#2C2E34' : '#ECEFF3')

          // Artifact body: live 4x4 freeform custom canvas preview + Import button
          Row({ space: 12 }) {
            // Live bespoke custom Canvas board (warm paper backdrop + 3 real custom CardFace cards!)
            Stack({ alignContent: Alignment.TopStart }) {
              Column()
                .width('100%')
                .height('100%')
                .backgroundColor('#F4EFE6')

              // Custom Layer 1: Handwritten-style note FridgeCard (top-right, tilted +4°)
              CardFace({
                card: this.demoAiNoteCard,
                scaleFactor: 0.50,
                tick: this.tick,
                widget: true,
                snapshot: true
              })
                .width(90)
                .height(80)
                .position({ x: 74, y: 10 })
                .rotate({ angle: 4 })

              // Custom Layer 2: Weather FridgeCard (bottom-right, tilted -2°)
              CardFace({
                card: this.demoAiWeatherCard,
                scaleFactor: 0.48,
                tick: this.tick,
                widget: true,
                snapshot: true
              })
                .width(77)
                .height(61)
                .position({ x: 84, y: 94 })
                .rotate({ angle: -2 })

              // Custom Layer 3: Die-cut mascot cutout FridgeCard (left foreground, tilted -5°)
              CardFace({
                card: this.demoCutoutCard,
                scaleFactor: 0.54,
                tick: this.tick,
                widget: true,
                snapshot: true
              })
                .width(116)
                .height(116)
                .position({ x: -12, y: 34 })
                .rotate({ angle: -5 })
            }
            .width(166)
            .height(166)
            .borderRadius(16)
            .clip(true)
            .border({ width: 0.6, color: this.appDark ? '#353842' : '#E2DDD2' })
            .shadow({ radius: 10, color: '#18000000', offsetY: 4 })

            Column({ space: 8 }) {
              Text('4×4 自由拼贴')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.appDark ? '#ECEEF2' : '#1F2328')
              Text('3 个独立自定义图层\n抠图贴纸 · 清单 · 天气')
                .fontSize(11.5)
                .lineHeight(17)
                .fontColor(this.appDark ? '#9CA3AF' : '#656D76')
              Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED }) {
                Row({ space: 5 }) {
                  SymbolGlyph($r('sys.symbol.square_and_arrow_down'))
                    .fontSize(12)
                    .fontColor([this.appDark ? '#181A1F' : '#FFFFFF'])
                  Text('导入画布')
                    .fontSize(12)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(this.appDark ? '#181A1F' : '#FFFFFF')
                }.padding({ left: 12, right: 12 })
              }
              .height(32)
              .padding(0)
              .backgroundColor(this.appDark ? '#ECEEF2' : '#1F2328')
              .onClick((): void => this.onOpenSkill('https://gitee.com/alanmac/fridge-signing-system'))
            }
            .alignItems(HorizontalAlign.Start)
            .justifyContent(FlexAlign.Center)
            .layoutWeight(1)
          }
          .width('100%')
          .padding(11)
        }
        .width('100%')
        .borderRadius(14)
        .backgroundColor(this.appDark ? '#23252B' : '#FAFAFB')
        .border({ width: 0.75, color: this.appDark ? '#343741' : '#E3E6EB' })
        .opacity(this.demoPhase >= 2 ? 1 : (this.demoPhase === 1 ? 0.55 : 0.2))
        .scale({ x: this.demoPhase >= 2 ? 1 : 0.97, y: this.demoPhase >= 2 ? 1 : 0.97 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 14, right: 14, top: 10, bottom: 8 })

      // Antigravity bottom Composer card
      Column({ space: 8 }) {
        Text('描述想生成的自定义画布…')
          .fontSize(12)
          .fontColor(this.appDark ? '#787E8B' : '#9CA3AF')
          .width('100%')
          .maxLines(1)

        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(14)
            .fontColor([this.appDark ? '#9CA3AF' : '#6B7280'])
          Text('/fridge-create')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.appDark ? '#D1D5DB' : '#374151')
            .padding({ left: 8, right: 8, top: 3, bottom: 3 })
            .borderRadius(7)
            .backgroundColor(this.appDark ? '#2E313A' : '#F3F4F6')
          Text('Planning')
            .fontSize(11)
            .fontColor(this.appDark ? '#9CA3AF' : '#6B7280')
            .padding({ left: 7, right: 7, top: 3, bottom: 3 })
            .borderRadius(7)
            .backgroundColor(this.appDark ? '#272930' : '#F8F9FA')
          Blank()
          Stack() {
            SymbolGlyph($r('sys.symbol.arrow_up'))
              .fontSize(13)
              .fontColor([this.appDark ? '#181A1F' : '#FFFFFF'])
          }
          .width(26)
          .height(26)
          .borderRadius(13)
          .backgroundColor(this.appDark ? '#ECEEF2' : '#1F2328')
        }
        .width('100%')
      }
      .width(REAL_W - 28)
      .padding({ left: 12, right: 10, top: 9, bottom: 8 })
      .margin({ bottom: 12 })
      .borderRadius(15)
      .backgroundColor(this.appDark ? '#24262C' : '#FFFFFF')
      .border({ width: 0.8, color: this.appDark ? '#353842' : '#DFE3E8' })
      .shadow({ radius: 10, color: this.appDark ? '#26000000' : '#0E000000', offsetY: 3 })
    }
    .width(REAL_W)
    .height(REAL_H)
    .backgroundColor(this.appDark ? '#1B1C20' : '#FFFFFF')
  }

  /** Renders exact 1:1 REAL_W x REAL_H native screen cleanly scaled to fit viewport */
  @Builder
  private stageFrame(stepId: string) {
    Stack({ alignContent: Alignment.Center }) {
      Stack() {
        if (stepId === 'scratch') {
          this.stageScratchCard()
        } else if (stepId === 'templates') {
          this.stageTemplates()
        } else if (stepId === 'schedule') {
          this.stageSchedule()
        } else if (stepId === 'pin') {
          this.stagePinDesktop()
        } else if (stepId === 'pet') {
          this.stagePetSpace()
        } else {
          this.stageAntigravityAgent()
        }
      }
      .width(REAL_W)
      .height(REAL_H)
      .scale({ x: this.stageScale(), y: this.stageScale() })
    }
    .width(this.stageDisplayW())
    .height(this.stageDisplayH())
    .borderRadius(28)
    .backgroundColor(stepId === 'ai' ? (this.appDark ? '#1B1C20' : '#FFFFFF') : AppDesign.background(this.appDark))
    .border({ width: 0.8, color: this.appDark ? '#28FFFFFF' : '#16000000' })
    .shadow({ radius: 28, color: this.appDark ? '#5C000000' : '#1A000000', offsetY: 12 })
    .clip(true)
  }

  @Builder
  private stageSection(stepId: string) {
    Column({ space: 10 }) {
      this.stageFrame(stepId)
      if (this.stepHasDemo(stepId)) {
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.arrow_clockwise'))
              .fontSize(14)
              .fontColor([AppDesign.text(this.appDark)])
            Text('重播演示')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.appDark))
          }.hitTestBehavior(HitTestMode.None)
        }
        .id('tutorialReplay_' + stepId)
        .height(34)
        .padding({ left: 14, right: 16 })
        .backgroundColor(AppDesign.surface(this.appDark))
        .border({ width: 0.6, color: this.appDark ? '#28FFFFFF' : '#16000000' })
        .opacity(this.demoPhase >= 2 ? 1 : 0.78)
        .onClick((): void => this.replayDemo())
      }
    }
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  private stepTextBlock(step: TutorialStepSpec) {
    Column({ space: 8 }) {
      Text(step.title)
        .fontSize(this.isWideLayout() ? 24 : 21)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppDesign.text(this.appDark))
        .textAlign(this.isWideLayout() ? TextAlign.Start : TextAlign.Center)
        .maxLines(2)

      Text(step.body)
        .fontSize(14)
        .lineHeight(21)
        .fontColor(AppDesign.muted(this.appDark))
        .textAlign(this.isWideLayout() ? TextAlign.Start : TextAlign.Center)
        .maxLines(3)
    }
    .width('100%')
    .alignItems(this.isWideLayout() ? HorizontalAlign.Start : HorizontalAlign.Center)
    .padding({ left: 10, right: 10 })
  }

  @Builder
  private footerControls() {
    Column({ space: 14 }) {
      Row({ space: 6 }) {
        ForEach(TUTORIAL_STEPS, (step: TutorialStepSpec, idx: number) => {
          Column()
            .width(idx === this.activeStep ? 22 : 7)
            .height(7)
            .borderRadius(4)
            .backgroundColor(idx === this.activeStep ? AppDesign.selected(this.appDark) : (this.appDark ? '#3DFFFFFF' : '#28000000'))
            .onClick((): void => this.goStep(idx))
        }, (step: TutorialStepSpec): string => step.id)
      }
      .justifyContent(FlexAlign.Center)

      Row({ space: 10 }) {
        if (this.activeStep > 0) {
          Button('上一步', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(48)
            .padding({ left: 22, right: 22 })
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.text(this.appDark))
            .backgroundColor(this.appDark ? '#24FFFFFF' : '#12000000')
            .onClick((): void => this.goStep(this.activeStep - 1))
        }
        Button(this.activeStep === TUTORIAL_STEPS.length - 1 ? '开始使用' : '下一步',
          { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
          .height(48)
          .layoutWeight(1)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.onSelected(this.appDark))
          .backgroundColor(AppDesign.selected(this.appDark))
          .onClick((): void => {
            if (this.activeStep >= TUTORIAL_STEPS.length - 1) this.onClose();
            else this.goStep(this.activeStep + 1);
          })
      }
      .width('100%')
      .constraintSize({ maxWidth: 420 })
    }
    .width('100%')
    .alignItems(HorizontalAlign.Center)
    .padding({ left: 24, right: 24, bottom: this.safeBottom + 16, top: 6 })
  }

  build() {
    Column() {
      // Clean top bar: NO left-top label, only top-right Skip pill
      Row() {
        Blank()
        Button('跳过', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .height(36)
          .padding({ left: 16, right: 16 })
          .fontSize(14)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.text(this.appDark))
          .backgroundColor(this.appDark ? '#24FFFFFF' : '#12000000')
          .onClick((): void => this.onClose())
      }
      .width('100%')
      .padding({ left: 24, right: 20, top: this.safeTop + 10, bottom: 4 })

      Swiper(this.swiperController) {
        ForEach(TUTORIAL_STEPS, (step: TutorialStepSpec) => {
          if (this.isWideLayout()) {
            Row({ space: 36 }) {
              this.stageSection(step.id)
              Column({ space: 20 }) {
                this.stepTextBlock(step)
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .height('100%')
            .padding({ left: 32, right: 32 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          } else {
            Column({ space: 14 }) {
              this.stageSection(step.id)
              this.stepTextBlock(step)
            }
            .width('100%')
            .height('100%')
            .padding({ left: 16, right: 16 })
            .justifyContent(FlexAlign.Center)
            .alignItems(HorizontalAlign.Center)
          }
        }, (step: TutorialStepSpec): string => step.id)
      }
      .width('100%')
      .layoutWeight(1)
      .indicator(false)
      .loop(false)
      .onChange((index: number): void => this.selectStep(index))

      this.footerControls()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(AppDesign.background(this.appDark))
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
