import { HdsNavigation, HdsNavigationTitleMode, IconStyleMode, TextStyleMode } from '@kit.UIDesignKit';
import { curves, SymbolGlyphModifier } from '@kit.ArkUI';
import { AppDesign } from '../model/AppDesign';
import { BOARD_W, FridgeCard } from '../model/CardSchema';
import { CanvasEntry } from '../model/CanvasLibrary';
import { CanvasRotation } from '../model/CanvasRotation';
import { SceneRule } from '../model/SceneScheduleSchema';
import { makeTemplateCards, applyPetTemplatePortrait } from '../model/TemplateFactory';
import { PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
import { widgetFrameMetrics } from '../model/WidgetFrameGeometry';
import { immersiveChrome, menuBackground } from '../model/ChromeMaterial';
import { navigationChrome } from '../model/NavigationChrome';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';
import { CardFace } from './CardFace';
import { SceneSchedulePanel } from './SceneSchedulePanel';

interface TutorialStepSpec {
  id: string;
  title: string;
  body: string;
}

const TUTORIAL_STEPS: TutorialStepSpec[] = [
  {
    id: 'canvas',
    title: '自由贴放，也能直接铺满',
    body: '点右下角「+」加卡片，选中后可编辑，或点「铺满」占满整张画布。'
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
    title: '让 AI 直接帮你做画布',
    body: '装好官方 Skill，跟 Coding Agent 说出想要的风格，导出 .fridge 就能直接导入微调。'
  }
];

const REAL_W: number = 390;
const REAL_H: number = 560;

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
  @State private demoDayCard: FridgeCard = new FridgeCard();
  @State private demoSideCard: FridgeCard = new FridgeCard();
  @State private demoNightCard: FridgeCard = new FridgeCard();
  @State private demoPinCard: FridgeCard = new FridgeCard();
  @State private demoPetCard: FridgeCard = new FridgeCard();
  @State private demoPetFrontCard: FridgeCard = new FridgeCard();
  @State private demoAiCard: FridgeCard = new FridgeCard();
  @State private demoRules: SceneRule[] = [];
  @State private demoScenes: CanvasEntry[] = [];
  @State private demoCanvases: CanvasEntry[] = [];
  private demoRotation: CanvasRotation = new CanvasRotation();

  private swiperController: SwiperController = new SwiperController();
  private demoTimer: number = -1;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.buildDemoCards();
    this.buildDemoSchedules();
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

  private buildDemoCards(): void {
    this.demoDayCard = this.makeDemoCard('calendar-month', 'cream', false);
    this.demoSideCard = this.makeDemoCard('agenda-receipt', 'cream', false);
    this.demoNightCard = this.makeDemoCard('mix-nightstand', 'ink', false);
    this.demoPinCard = this.makeDemoCard('clock-bezel', 'cobalt', false);
    this.demoPetCard = this.makeDemoCard('pet-depth-clock', '', true);
    if (this.demoPetCard.template) {
      this.demoPetCard.template.petBackdrop = 'space';
      this.demoPetCard.template.petForeground = true;
    }
    this.demoPetFrontCard = this.makeDemoCard('pet-depth-clock', '', true);
    if (this.demoPetFrontCard.template) {
      this.demoPetFrontCard.template.petBackdrop = 'space';
      this.demoPetFrontCard.template.petForeground = false;
    }
    this.demoAiCard = this.makeDemoCard('mix-duo', 'cream', false);
    const future = new Date(this.tick + 3 * 86400000);
    const futureStr = future.getFullYear() + '-' + ('0' + (future.getMonth() + 1)).slice(-2) + '-' + ('0' + future.getDate()).slice(-2);
    if (this.demoAiCard.template && this.demoAiCard.template.sources) {
      for (let i = 0; i < this.demoAiCard.template.sources.length; i++) {
        const src = this.demoAiCard.template.sources[i];
        if (src.k === 'countdown') {
          src.title = '周末露营';
          src.date = futureStr;
        }
      }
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

  private async hydratePetDemo(): Promise<void> {
    try {
      const portrait = await this.loadPetPortrait();
      if (!this.alive) return;
      if (portrait) {
        applyPetTemplatePortrait(this.demoPetCard, portrait, () => 'tut_pet_p1');
        applyPetTemplatePortrait(this.demoPetFrontCard, portrait, () => 'tut_pet_p2');
      }
      const pair = await this.loadPetRoomBackdrop(false);
      if (!this.alive) return;
      if (pair.backdrop && pair.foreground) {
        setPetClockRoomAssets(this.demoPetCard, pair);
        setPetClockRoomAssets(this.demoPetFrontCard, pair);
      }
    } catch (_) {}
  }

  private schedulePhaseAdvance(): void {
    if (this.demoTimer >= 0) clearTimeout(this.demoTimer);
    if (!this.alive) return;
    this.demoTimer = setTimeout((): void => {
      this.demoTimer = -1;
      if (!this.alive) return;
      this.getUIContext().animateTo({ duration: 480, curve: curves.springMotion(0.45, 0.85) }, (): void => {
        this.demoPhase = (this.demoPhase + 1) % 3;
      });
      this.schedulePhaseAdvance();
    }, 2200);
  }

  private selectStep(index: number): void {
    const clamped = Math.max(0, Math.min(TUTORIAL_STEPS.length - 1, index));
    if (clamped === this.activeStep) return;
    this.activeStep = clamped;
    this.demoPhase = 0;
    this.schedulePhaseAdvance();
  }

  private goStep(index: number): void {
    const clamped = Math.max(0, Math.min(TUTORIAL_STEPS.length - 1, index));
    this.swiperController.changeIndex(clamped, true);
    this.selectStep(clamped);
  }

  private isWideLayout(): boolean {
    return this.screenWidth >= 680 || (this.screenWidth > this.screenHeight && this.screenWidth >= 560);
  }

  private stageScale(): number {
    if (this.isWideLayout()) {
      const maxW = this.screenWidth * 0.46 - 32;
      const maxH = this.screenHeight - this.safeTop - this.safeBottom - 104;
      return Math.max(0.58, Math.min(0.92, maxW / REAL_W, maxH / REAL_H));
    }
    const maxW = this.screenWidth - 32;
    const maxH = this.screenHeight - this.safeTop - this.safeBottom - 262;
    return Math.max(0.58, Math.min(0.94, maxW / REAL_W, maxH / REAL_H));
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
    Stack() {
      Circle()
        .width(56)
        .height(56)
        .fill(Color.Transparent)
        .stroke(this.appDark ? '#88FFFFFF' : '#661A1814')
        .strokeWidth(2)
        .scale({ x: this.demoPhase === targetPhase ? 1.1 : 0.72, y: this.demoPhase === targetPhase ? 1.1 : 0.72 })
    }
    .width(56)
    .height(56)
    .position({ x: xPos - 28, y: yPos - 28 })
    .opacity(this.demoPhase === targetPhase ? 1 : 0)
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

  /** Verbatim Index.ets cardActions() */
  @Builder
  private realCardActions(isFilled: boolean) {
    Row() {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.ERROR }) {
        SymbolGlyph($r('sys.symbol.trash')).fontSize(22).fontColor(['#D3423C']).hitTestBehavior(HitTestMode.None)
      }.width(48).height(44).backgroundColor(Color.Transparent)
      Divider().vertical(true).width(1).height(24).color(AppDesign.border(this.appDark)).margin({ left: 6, right: 6 })
      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 5 }) {
          SymbolGlyph(isFilled ? $r('sys.symbol.square_and_square') : $r('sys.symbol.fullscreen'))
            .fontSize(19).fontColor([AppDesign.text(this.appDark)]).hitTestBehavior(HitTestMode.None)
          Text(isFilled ? '缩回' : '铺满').fontSize(14).fontColor(AppDesign.text(this.appDark)).hitTestBehavior(HitTestMode.None)
        }
      }.width(84).height(44).padding(0).backgroundColor(Color.Transparent)
      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_and_pencil')).fontSize(22).fontColor([AppDesign.text(this.appDark)]).hitTestBehavior(HitTestMode.None)
          Text('编辑').fontSize(16).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).hitTestBehavior(HitTestMode.None)
        }
      }.width(107).height(44).padding(0).backgroundColor(Color.Transparent)
    }
    .width(260)
    .height(52)
    .padding(4)
    .borderRadius(26)
    .backgroundColor(menuBackground(this.appDark))
    .shadow({ radius: 22, color: this.appDark ? '#58000000' : '#24000000', offsetY: 8 })
  }

  /** Chapter 1: Verbatim Index.ets workspace (HdsNavigation + 344x344 Board + CardFace + cardActions + homeDock) */
  @Builder
  private stageCanvas() {
    Stack({ alignContent: Alignment.TopStart }) {
      this.realWorkspaceNav()

      Stack({ alignContent: Alignment.Center }) {
        Column().width('100%').height('100%').backgroundColor(this.appDark ? '#201F1C' : '#F3EFE6')

        // Second real CardFace card on the board (replaces any hand-drawn placeholder)
        Stack() {
          CardFace({
            card: this.demoSideCard,
            scaleFactor: 1,
            tick: this.tick,
            snapshot: true
          })
            .width(BOARD_W)
            .height(BOARD_W)
        }
        .width(BOARD_W)
        .height(BOARD_W)
        .borderRadius(28)
        .clip(true)
        .shadow({ radius: 16, color: '#20000000', offsetY: 6 })
        .scale({ x: 0.48, y: 0.48 })
        .translate({ x: -72, y: 66 })
        .rotate({ angle: -5 })
        .opacity(this.demoPhase === 2 ? 0 : 1)

        Stack() {
          CardFace({
            card: this.demoDayCard,
            scaleFactor: 1,
            tick: this.tick,
            snapshot: true
          })
            .width(BOARD_W)
            .height(BOARD_W)
        }
        .width(BOARD_W)
        .height(BOARD_W)
        .borderRadius(this.demoPhase === 2 ? 0 : 28)
        .clip(true)
        .shadow({ radius: this.demoPhase === 2 ? 0 : 20, color: '#26000000', offsetY: 8 })
        .scale({
          x: this.demoPhase === 0 ? 0.54 : (this.demoPhase === 1 ? 0.62 : 1),
          y: this.demoPhase === 0 ? 0.54 : (this.demoPhase === 1 ? 0.62 : 1)
        })
        .translate({
          x: this.demoPhase === 0 ? 44 : (this.demoPhase === 1 ? 26 : 0),
          y: this.demoPhase === 0 ? 34 : (this.demoPhase === 1 ? -18 : 0)
        })
        .rotate({ angle: this.demoPhase === 1 ? 3 : 0 })

        Stack() {
          this.realCardActions(false)
        }
        .translate({ y: 122 })
        .opacity(this.demoPhase === 1 ? 1 : 0)
        .scale({ x: this.demoPhase === 1 ? 1 : 0.9, y: this.demoPhase === 1 ? 1 : 0.9 })
      }
      .width(BOARD_W)
      .height(BOARD_W)
      .position({ x: (REAL_W - BOARD_W) / 2, y: 98 })
      .borderRadius(this.boardRadius())
      .clip(true)
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
      .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })

      this.realHomeDock(-1, 0)

      this.touchRing(REAL_W - 40, REAL_H - 40, 0)
      this.touchRing(REAL_W * 0.45, 392, 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Chapter 2: Verbatim Index.ets workspace + REAL SceneSchedulePanel component */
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

  /** Chapter 3: Verbatim Index.ets workspace + real ArkUI Menu() { MenuItem(...) } */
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

  /** Chapter 4: Verbatim PetSpaceOverlay HdsNavigation + real pet-depth-clock + real PetLightButton dock */
  @Builder
  private stagePetSpace() {
    Stack({ alignContent: Alignment.TopStart }) {
      // Exact PetSpaceOverlay HdsNavigation titleBar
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
          card: this.demoPhase === 2 ? this.demoPetFrontCard : this.demoPetCard,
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

      // Exact PetSpaceOverlay 3-button dock (PetLightButton metrics: height 44, inline)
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

  /** Chapter 5: Authentic Coding Agent UI (Cursor / Claude Code / Codex aesthetic) */
  @Builder
  private stageCodingAgent() {
    Column() {
      // Minimal dark coding-agent session header
      Row({ space: 8 }) {
        Circle().width(8).height(8).fill('#34D399')
        Text('fridge-create')
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontFamily('monospace')
          .fontColor('#A1A1AA')
        Blank()
        Text('Skill')
          .fontSize(11)
          .fontFamily('monospace')
          .fontColor('#71717A')
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(6)
          .backgroundColor('#23252C')
          .onClick((): void => this.onOpenSkill('https://gitee.com/alanmac/fridge-signing-system'))
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 14, bottom: 10 })

      Divider().color('#22242B')

      // Agent thread body
      Column({ space: 12 }) {
        // User prompt block (Coding Agent style, left-aligned with > prefix)
        Row({ space: 8 }) {
          Text('>')
            .fontSize(13)
            .fontWeight(FontWeight.Bold)
            .fontFamily('monospace')
            .fontColor('#60A5FA')
          Text('帮我做一张 4×4 复古周末看板，带时钟和倒数日')
            .fontSize(13)
            .lineHeight(19)
            .fontColor('#F4F4F5')
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(12)
        .backgroundColor('#1D1F26')
        .border({ width: 0.5, color: '#2B2E38' })
        .alignItems(VerticalAlign.Top)

        // Live tool-call execution trace
        Column({ space: 7 }) {
          Row({ space: 8 }) {
            Text(this.demoPhase >= 0 ? '✓' : '·')
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor('#34D399')
            Text('Read')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontFamily('monospace')
              .fontColor('#93C5FD')
            Text('skills/fridge-create/SKILL.md')
              .fontSize(11)
              .fontFamily('monospace')
              .fontColor('#A1A1AA')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)
          }.width('100%')

          Row({ space: 8 }) {
            Text(this.demoPhase >= 1 ? '✓' : '▸')
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor(this.demoPhase >= 1 ? '#34D399' : '#FBBF24')
            Text('Write')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontFamily('monospace')
              .fontColor('#C4B5FD')
            Text('weekend_board.fridge (4×4)')
              .fontSize(11)
              .fontFamily('monospace')
              .fontColor(this.demoPhase >= 1 ? '#D4D4D8' : '#71717A')
              .maxLines(1)
              .layoutWeight(1)
          }
          .width('100%')
          .opacity(this.demoPhase >= 0 ? 1 : 0.4)

          Row({ space: 8 }) {
            Text(this.demoPhase >= 2 ? '✓' : (this.demoPhase === 1 ? '▸' : '·'))
              .fontSize(12)
              .fontFamily('monospace')
              .fontColor(this.demoPhase >= 2 ? '#34D399' : (this.demoPhase === 1 ? '#FBBF24' : '#71717A'))
            Text('Check')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontFamily('monospace')
              .fontColor('#6EE7B7')
            Text(this.demoPhase >= 2 ? 'design-contract PASS' : 'validating layout…')
              .fontSize(11)
              .fontFamily('monospace')
              .fontColor(this.demoPhase >= 2 ? '#34D399' : '#71717A')
              .maxLines(1)
              .layoutWeight(1)
          }
          .width('100%')
          .opacity(this.demoPhase >= 1 ? 1 : 0.35)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(12)
        .backgroundColor('#181A20')
        .border({ width: 0.5, color: '#242730' })

        // Agent summary line (authentic Claude Code / Codex response style)
        Text(this.demoPhase >= 2
          ? '已按 4×4 规范生成周末看板，包含时钟、月历与周末露营倒数日，校验通过。'
          : '正在按 fridge-create 规范排版并校验元素边界…')
          .fontSize(12)
          .lineHeight(18)
          .fontColor(this.demoPhase >= 2 ? '#D4D4D8' : '#71717A')
          .width('100%')
          .padding({ left: 2, right: 2 })

        // Agent artifact output card: live real CardFace preview rendered right inside agent output
        Row({ space: 14 }) {
          Stack() {
            CardFace({
              card: this.demoAiCard,
              scaleFactor: 158 / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(158)
              .height(158)
          }
          .width(158)
          .height(158)
          .borderRadius(18)
          .clip(true)
          .border({ width: 0.5, color: '#323642' })
          .shadow({ radius: 16, color: '#55000000', offsetY: 6 })

          Column({ space: 8 }) {
            Text('weekend_board.fridge')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontFamily('monospace')
              .fontColor('#F4F4F5')
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            Text('4×4 · 双栏看板\n可直接导入冰箱贴微调')
              .fontSize(12)
              .lineHeight(18)
              .fontColor('#A1A1AA')
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.square_and_arrow_down')).fontSize(12).fontColor(['#141518'])
              Text('导入作品').fontSize(12).fontWeight(FontWeight.Medium).fontColor('#141518')
            }
            .height(30)
            .padding({ left: 11, right: 11 })
            .borderRadius(15)
            .backgroundColor('#F4F4F5')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
        }
        .width('100%')
        .padding(12)
        .borderRadius(16)
        .backgroundColor('#1B1D24')
        .border({ width: 0.6, color: '#2D313C' })
        .opacity(this.demoPhase >= 2 ? 1 : (this.demoPhase === 1 ? 0.55 : 0.2))
        .scale({ x: this.demoPhase >= 2 ? 1 : 0.97, y: this.demoPhase >= 2 ? 1 : 0.97 })
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 16, right: 16, top: 14, bottom: 10 })

      // Coding Agent bottom prompt composer
      Row({ space: 8 }) {
        Text('@fridge-create')
          .fontSize(11)
          .fontFamily('monospace')
          .fontColor('#93C5FD')
          .padding({ left: 8, right: 8, top: 4, bottom: 4 })
          .borderRadius(8)
          .backgroundColor('#1E293B')
        Text('描述想要的画布…')
          .fontSize(12)
          .fontColor('#71717A')
          .layoutWeight(1)
          .maxLines(1)
        Stack() {
          SymbolGlyph($r('sys.symbol.chevron_up')).fontSize(13).fontColor(['#141518'])
        }
        .width(28)
        .height(28)
        .borderRadius(14)
        .backgroundColor('#F4F4F5')
      }
      .width(REAL_W - 32)
      .height(44)
      .padding({ left: 10, right: 8 })
      .margin({ bottom: 16 })
      .borderRadius(14)
      .backgroundColor('#1C1E25')
      .border({ width: 0.6, color: '#2D303A' })
    }
    .width(REAL_W)
    .height(REAL_H)
    .backgroundColor('#131418')
  }

  /** Renders exact 1:1 REAL_W x REAL_H native screen cleanly scaled to fit viewport */
  @Builder
  private stageFrame(stepId: string) {
    Stack({ alignContent: Alignment.Center }) {
      Stack() {
        if (stepId === 'canvas') {
          this.stageCanvas()
        } else if (stepId === 'schedule') {
          this.stageSchedule()
        } else if (stepId === 'pin') {
          this.stagePinDesktop()
        } else if (stepId === 'pet') {
          this.stagePetSpace()
        } else {
          this.stageCodingAgent()
        }
      }
      .width(REAL_W)
      .height(REAL_H)
      .scale({ x: this.stageScale(), y: this.stageScale() })
    }
    .width(this.stageDisplayW())
    .height(this.stageDisplayH())
    .borderRadius(28)
    .backgroundColor(stepId === 'ai' ? '#131418' : AppDesign.background(this.appDark))
    .border({ width: 0.8, color: stepId === 'ai' ? '#2A2D36' : (this.appDark ? '#28FFFFFF' : '#16000000') })
    .shadow({ radius: 28, color: this.appDark ? '#5C000000' : '#1A000000', offsetY: 12 })
    .clip(true)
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
              this.stageFrame(step.id)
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
            Column({ space: 16 }) {
              this.stageFrame(step.id)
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
      .index(this.activeStep)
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
