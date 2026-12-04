import { curves } from '@kit.ArkUI';
import { AppDesign } from '../model/AppDesign';
import { BOARD_W, FridgeCard } from '../model/CardSchema';
import { makeTemplateCards, applyPetTemplatePortrait } from '../model/TemplateFactory';
import { PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
import { widgetFrameMetrics } from '../model/WidgetFrameGeometry';
import { immersiveChrome, menuBackground } from '../model/ChromeMaterial';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';
import { CardFace } from './CardFace';

interface TutorialStepSpec {
  id: string;
  tag: string;
  title: string;
  body: string;
}

const TUTORIAL_STEPS: TutorialStepSpec[] = [
  {
    id: 'canvas',
    tag: '画布与卡片',
    title: '自由贴放，也能直接铺满',
    body: '点右下角「+」加卡片，选中后可编辑，或点「铺满」占满整张画布。'
  },
  {
    id: 'schedule',
    tag: '定时场景',
    title: '到点自动切场景',
    body: '在底部「定时」里设好时段规则，桌面小组件会按时间自动切换。'
  },
  {
    id: 'pin',
    tag: '添加到桌面',
    title: '点「更多」直接贴上桌面',
    body: '点右上角「更多 → 添加到桌面」，按当前画布尺寸直接贴上并绑定。'
  },
  {
    id: 'pet',
    tag: '小贴空间',
    title: '小贴换装，卡片跟着变',
    body: '在「小贴空间」换装扮、换布置或挂照片，小贴景深等模板都会实时同步。'
  },
  {
    id: 'ai',
    tag: 'AI Skill',
    title: '让 AI 直接帮你做画布',
    body: '装好官方 Skill，跟 AI 说出想要的风格，导出 .fridge 就能直接导入微调。'
  }
];

const REAL_W: number = 390;
const REAL_H: number = 548;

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
  @State private demoNightCard: FridgeCard = new FridgeCard();
  @State private demoPinCard: FridgeCard = new FridgeCard();
  @State private demoPetCard: FridgeCard = new FridgeCard();
  @State private demoPetFrontCard: FridgeCard = new FridgeCard();
  @State private demoAiCard: FridgeCard = new FridgeCard();

  private swiperController: SwiperController = new SwiperController();
  private demoTimer: number = -1;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.buildDemoCards();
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
    const maxH = this.screenHeight - this.safeTop - this.safeBottom - 268;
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
  private touchRing(xPos: number, yPos: number, active: boolean) {
    Stack() {
      Circle()
        .width(42)
        .height(42)
        .fill(this.appDark ? '#38FFFFFF' : '#221A1814')
        .scale({ x: active ? 1.15 : 0.6, y: active ? 1.15 : 0.6 })
      Circle()
        .width(20)
        .height(20)
        .fill(this.appDark ? '#CCFFFFFF' : '#C81A1814')
        .stroke(this.appDark ? '#FF141414' : '#FFFFFFFF')
        .strokeWidth(2.2)
    }
    .width(42)
    .height(42)
    .position({ x: xPos - 21, y: yPos - 21 })
    .opacity(active ? 1 : 0)
    .hitTestBehavior(HitTestMode.None)
  }

  /** 1:1 exact replica of Index.ets canvasNavigation() MINI titleBar */
  @Builder
  private realWorkspaceTopBar(highlightMore: boolean) {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(20).fontColor([AppDesign.text(this.appDark)])
      }
      .width(40)
      .height(40)
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)

      Column({ space: 1 }) {
        Text('我的画布')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))
          .maxLines(1)
        Text('4×4')
          .fontSize(12)
          .fontColor(AppDesign.muted(this.appDark))
          .maxLines(1)
      }
      .alignItems(HorizontalAlign.Start)
      .layoutWeight(1)

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.arrow_counterclockwise')).fontSize(18).fontColor([AppDesign.muted(this.appDark)])
      }
      .width(38)
      .height(38)
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)
      .opacity(0.65)

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.arrow_clockwise')).fontSize(18).fontColor([AppDesign.muted(this.appDark)])
      }
      .width(38)
      .height(38)
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)
      .opacity(0.45)

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.picture_on_square')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
      }
      .width(38)
      .height(38)
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)

      Button('更多', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
        .height(38)
        .padding({ left: 14, right: 14 })
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .fontColor(highlightMore ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
        .attributeModifier(highlightMore ? undefined : immersiveChrome(this.appDark, false))
        .backgroundColor(highlightMore ? AppDesign.selected(this.appDark) : Color.Transparent)
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .alignItems(VerticalAlign.Center)
  }

  /** 1:1 exact replica of Index.ets homeDock() */
  @Builder
  private realHomeDock(scheduleActive: boolean, plusPulse: boolean) {
    Row({ space: 8 }) {
      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(19).fontColor([AppDesign.text(this.appDark)])
          Text('图层')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.text(this.appDark))
            .maxLines(1)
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
            .fontColor([scheduleActive ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
          Text('定时')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(scheduleActive ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
        }.hitTestBehavior(HitTestMode.None)
      }
      .height(48)
      .padding({ left: 14, right: 14 })
      .attributeModifier(scheduleActive ? undefined : immersiveChrome(this.appDark, false))
      .backgroundColor(scheduleActive ? AppDesign.selected(this.appDark) : Color.Transparent)
      .visualEffect(illuminatedPillLight(false))

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.paintpalette')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
          Text('背景').fontSize(13).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
        }.hitTestBehavior(HitTestMode.None)
      }
      .height(48)
      .padding({ left: 14, right: 14 })
      .attributeModifier(immersiveChrome(this.appDark, false))
      .backgroundColor(Color.Transparent)
      .visualEffect(illuminatedPillLight(false))

      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(22).fontColor([AppDesign.onSelected(this.appDark)])
      }
      .width(48)
      .height(48)
      .backgroundColor(AppDesign.selected(this.appDark))
      .shadow({ radius: 20, color: this.appDark ? '#58000000' : '#20000000', offsetY: 7 })
      .visualEffect(ambientSourceLight(this.appDark, plusPulse))
      .scale({ x: plusPulse ? 1.08 : 1, y: plusPulse ? 1.08 : 1 })
    }
    .width(358)
    .height(48)
  }

  /** 1:1 exact replica of Index.ets cardActions() floating bar */
  @Builder
  private realCardActionBar(isFilled: boolean) {
    Row() {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.ERROR }) {
        SymbolGlyph($r('sys.symbol.trash')).fontSize(22).fontColor(['#D3423C'])
      }.width(48).height(44).backgroundColor(Color.Transparent)

      Divider().vertical(true).width(1).height(24).color(AppDesign.border(this.appDark)).margin({ left: 6, right: 6 })

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 5 }) {
          SymbolGlyph(isFilled ? $r('sys.symbol.square_and_square') : $r('sys.symbol.fullscreen'))
            .fontSize(19)
            .fontColor([AppDesign.text(this.appDark)])
          Text(isFilled ? '缩回' : '铺满')
            .fontSize(14)
            .fontColor(AppDesign.text(this.appDark))
        }
      }.width(84).height(44).padding(0).backgroundColor(Color.Transparent)

      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_and_pencil')).fontSize(22).fontColor([AppDesign.text(this.appDark)])
          Text('编辑').fontSize(16).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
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

  /** Chapter 1: 1:1 real workspace canvas — add card -> cardActions -> fill canvas */
  @Builder
  private stageCanvas() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.realWorkspaceTopBar(false)

        Stack({ alignContent: Alignment.Center }) {
          // Real 344x344 4x4 board
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width('100%')
              .height('100%')
              .backgroundColor(this.appDark ? '#201F1C' : '#F3EFE6')

            // Background sticky note visible before full-bleed fill
            Column({ space: 6 }) {
              Text('周末备忘').fontSize(14).fontWeight(FontWeight.Bold).fontColor('#3A3127')
              Text('· 取胶片').fontSize(12).fontColor('#6E6254')
              Text('· 买鲜花').fontSize(12).fontColor('#6E6254')
            }
            .width(142)
            .height(142)
            .padding(16)
            .alignItems(HorizontalAlign.Start)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#FFF7E0')
            .borderRadius(18)
            .shadow({ radius: 14, color: '#20000000', offsetY: 5 })
            .translate({ x: -72, y: 66 })
            .rotate({ angle: -5 })
            .opacity(this.demoPhase === 2 ? 0 : 1)

            // Real CardFace template morphing from floating card -> full-bleed board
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

            // Real cardActions floating bar (identical to Index.ets)
            Stack() {
              this.realCardActionBar(false)
            }
            .translate({ y: 122 })
            .opacity(this.demoPhase === 1 ? 1 : 0)
            .scale({ x: this.demoPhase === 1 ? 1 : 0.9, y: this.demoPhase === 1 ? 1 : 0.9 })
          }
          .width(BOARD_W)
          .height(BOARD_W)
          .borderRadius(this.boardRadius())
          .clip(true)
          .border({ width: 0.5, color: AppDesign.border(this.appDark) })
          .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })
        }
        .width('100%')
        .layoutWeight(1)

        Stack() {
          this.realHomeDock(false, this.demoPhase === 0)
        }
        .width('100%')
        .padding({ bottom: 18 })
      }
      .width('100%')
      .height('100%')

      // Finger ripple: Phase 0 taps real '+' circle; Phase 1 taps real '铺满'
      this.touchRing(REAL_W - 40, REAL_H - 42, this.demoPhase === 0)
      this.touchRing(REAL_W * 0.45, 366, this.demoPhase === 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Chapter 2: 1:1 real workspace + real timing popup switching day/night scene */
  @Builder
  private stageSchedule() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.realWorkspaceTopBar(false)

        Stack({ alignContent: Alignment.Center }) {
          Stack() {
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
          .borderRadius(this.boardRadius())
          .clip(true)
          .border({ width: 0.5, color: AppDesign.border(this.appDark) })
          .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })
        }
        .width('100%')
        .layoutWeight(1)

        Stack() {
          this.realHomeDock(this.demoPhase <= 1, false)
        }
        .width('100%')
        .padding({ bottom: 18 })
      }
      .width('100%')
      .height('100%')

      // Real timing popup card (matches Index.ets bindPopup radius:24, menuBackground)
      Column({ space: 10 }) {
        Row() {
          Text('定时场景').fontSize(16).fontWeight(FontWeight.Bold).fontColor(AppDesign.text(this.appDark))
          Blank()
          Text('自动生效').fontSize(12).fontColor(AppDesign.muted(this.appDark))
        }.width('100%')

        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.calendar')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
          Column({ space: 2 }) {
            Text('日间月历').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
            Text('08:00 – 21:59').fontSize(11).fontColor(AppDesign.muted(this.appDark))
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          SymbolGlyph($r('sys.symbol.checkmark')).fontSize(16).fontColor([AppDesign.muted(this.appDark)])
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(14)
        .backgroundColor(AppDesign.surface(this.appDark))

        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.clock')).fontSize(18).fontColor([AppDesign.onSelected(this.appDark)])
          Column({ space: 2 }) {
            Text('床头夜光').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.onSelected(this.appDark))
            Text('22:00 – 07:59 · 到点自动切').fontSize(11).fontColor(AppDesign.onSelected(this.appDark)).opacity(0.8)
          }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          SymbolGlyph($r('sys.symbol.checkmark')).fontSize(16).fontColor([AppDesign.onSelected(this.appDark)])
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 10, bottom: 10 })
        .borderRadius(14)
        .backgroundColor(AppDesign.selected(this.appDark))
      }
      .width(342)
      .padding(16)
      .borderRadius(24)
      .backgroundColor(menuBackground(this.appDark))
      .shadow({ radius: 26, color: this.appDark ? '#66000000' : '#24000000', offsetY: 10 })
      .position({ x: 24, y: 292 })
      .opacity(this.demoPhase === 1 ? 1 : 0)
      .scale({ x: this.demoPhase === 1 ? 1 : 0.92, y: this.demoPhase === 1 ? 1 : 0.92 })
      .hitTestBehavior(HitTestMode.None)

      this.touchRing(218, REAL_H - 42, this.demoPhase === 0)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Chapter 3: 1:1 real workspace topbar '更多' -> real native dropdown menu '添加到桌面' */
  @Builder
  private stagePinDesktop() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.realWorkspaceTopBar(this.demoPhase <= 1)

        Stack({ alignContent: Alignment.Center }) {
          Stack() {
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
          .borderRadius(this.boardRadius())
          .clip(true)
          .border({ width: 0.5, color: AppDesign.border(this.appDark) })
          .shadow({ radius: this.demoPhase === 2 ? 28 : 20, color: '#28000000', offsetY: this.demoPhase === 2 ? 12 : 8 })
          .scale({ x: this.demoPhase === 2 ? 0.9 : 1, y: this.demoPhase === 2 ? 0.9 : 1 })

          // Real native HarmonyOS promptAction toast pill
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(15).fontColor(['#FFFFFF'])
            Text('已将「我的画布」添加到桌面').fontSize(14).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
          }
          .height(42)
          .padding({ left: 18, right: 18 })
          .borderRadius(21)
          .backgroundColor('#E61C1C1E')
          .shadow({ radius: 18, color: '#38000000', offsetY: 8 })
          .translate({ y: 140 })
          .opacity(this.demoPhase === 2 ? 1 : 0)
          .scale({ x: this.demoPhase === 2 ? 1 : 0.92, y: this.demoPhase === 2 ? 1 : 0.92 })
        }
        .width('100%')
        .layoutWeight(1)

        Stack() {
          this.realHomeDock(false, false)
        }
        .width('100%')
        .padding({ bottom: 18 })
      }
      .width('100%')
      .height('100%')

      // Real workspaceMoreMenu dropdown anchored right under '更多'
      Column({ space: 2 }) {
        Row({ space: 10 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(17)
            .fontColor([this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
          Text('添加到桌面')
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(44)
        .padding({ left: 14, right: 14 })
        .borderRadius(12)
        .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : Color.Transparent)

        Row() {
          Text('分享画布').fontSize(15).fontColor(AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(42)
        .padding({ left: 14, right: 14 })

        Row() {
          Text('复制画布').fontSize(15).fontColor(AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(42)
        .padding({ left: 14, right: 14 })

        Row() {
          Text('导入作品').fontSize(15).fontColor(AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(42)
        .padding({ left: 14, right: 14 })
      }
      .width(172)
      .padding(6)
      .borderRadius(20)
      .backgroundColor(menuBackground(this.appDark))
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
      .shadow({ radius: 26, color: this.appDark ? '#66000000' : '#26000000', offsetY: 10 })
      .position({ x: REAL_W - 188, y: 58 })
      .opacity(this.demoPhase === 1 ? 1 : 0)
      .scale({ x: this.demoPhase === 1 ? 1 : 0.9, y: this.demoPhase === 1 ? 1 : 0.9 })
      .hitTestBehavior(HitTestMode.None)

      this.touchRing(REAL_W - 44, 28, this.demoPhase === 0)
      this.touchRing(REAL_W - 102, 86, this.demoPhase === 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Chapter 4: 1:1 real PetSpaceOverlay titlebar + real pet-depth-clock + real PetLightButton dock */
  @Builder
  private stagePetSpace() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        // Real PetSpaceOverlay header (xmark + 小贴空间 + share)
        Row({ space: 8 }) {
          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
          }
          .width(40)
          .height(40)
          .attributeModifier(immersiveChrome(this.appDark, false))
          .backgroundColor(Color.Transparent)

          Text('小贴空间')
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppDesign.text(this.appDark))
            .layoutWeight(1)

          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
            SymbolGlyph($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
          }
          .width(40)
          .height(40)
          .attributeModifier(immersiveChrome(this.appDark, false))
          .backgroundColor(Color.Transparent)
        }
        .width('100%')
        .height(56)
        .padding({ left: 16, right: 16 })

        Stack({ alignContent: Alignment.Center }) {
          Stack() {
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
          .borderRadius(this.boardRadius())
          .clip(true)
          .border({ width: 0.5, color: AppDesign.border(this.appDark) })
          .shadow({ radius: 22, color: this.appDark ? '#44000000' : '#14000000', offsetY: 8 })

          // Real CardCustomizer depth toggle pill floating cleanly on bottom edge
          Row({ space: 4 }) {
            Text('穿插景深')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase !== 2 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
              .padding({ left: 14, right: 14, top: 8, bottom: 8 })
              .borderRadius(16)
              .backgroundColor(this.demoPhase !== 2 ? AppDesign.selected(this.appDark) : Color.Transparent)
            Text('时间在前')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase === 2 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
              .padding({ left: 14, right: 14, top: 8, bottom: 8 })
              .borderRadius(16)
              .backgroundColor(this.demoPhase === 2 ? AppDesign.selected(this.appDark) : Color.Transparent)
          }
          .padding(4)
          .borderRadius(20)
          .backgroundColor(this.appDark ? '#E622211E' : '#EEFAF7F0')
          .shadow({ radius: 16, color: '#26000000', offsetY: 6 })
          .translate({ y: 126 })
        }
        .width('100%')
        .layoutWeight(1)

        // Exact PetSpaceOverlay 3-button dock: 装扮 / 布置 / 挂画 (height 44, PetLightButton style)
        Row({ space: 10 }) {
          Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 0 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.paintpalette'))
                .fontSize(16)
                .fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 0)])
              Text('装扮')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 0))
            }.padding({ left: 14, right: 14 })
          }
          .height(44)
          .backgroundColor(this.demoPhase === 0 ? AppDesign.selected(this.appDark) : (this.appDark ? '#18FFFFFF' : '#0E000000'))

          Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 1 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.square_stack_3d'))
                .fontSize(16)
                .fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 1)])
              Text('布置')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 1))
            }.padding({ left: 14, right: 14 })
          }
          .height(44)
          .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : (this.appDark ? '#18FFFFFF' : '#0E000000'))

          Button({ type: ButtonType.Capsule, buttonStyle: this.demoPhase === 2 ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
            Row({ space: 5 }) {
              SymbolGlyph($r('sys.symbol.picture_on_square'))
                .fontSize(16)
                .fontColor([AppDesign.choiceText(this.appDark, this.demoPhase === 2)])
              Text('挂画')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.choiceText(this.appDark, this.demoPhase === 2))
            }.padding({ left: 14, right: 14 })
          }
          .height(44)
          .backgroundColor(this.demoPhase === 2 ? AppDesign.selected(this.appDark) : (this.appDark ? '#18FFFFFF' : '#0E000000'))
        }
        .width('100%')
        .justifyContent(FlexAlign.Center)
        .padding({ bottom: 20 })
      }
      .width('100%')
      .height('100%')

      this.touchRing(REAL_W * 0.5, REAL_H - 42, this.demoPhase === 1)
    }
    .width(REAL_W)
    .height(REAL_H)
  }

  /** Chapter 5: Sleek Interactive AI Agent Box demonstrating Skill -> .fridge -> live CardFace */
  @Builder
  private stageAiAgent() {
    Column() {
      // Agent window header
      Row({ space: 10 }) {
        Stack() {
          Circle().width(10).height(10).fill('#28B463')
          Circle()
            .width(18)
            .height(18)
            .fill('#3328B463')
            .scale({ x: this.demoPhase === 0 ? 1.25 : 0.85, y: this.demoPhase === 0 ? 1.25 : 0.85 })
        }.width(18).height(18)

        Text('AI Agent')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))

        Row({ space: 4 }) {
          SymbolGlyph($r('sys.symbol.star')).fontSize(11).fontColor([AppDesign.muted(this.appDark)])
          Text('fridge-create')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.muted(this.appDark))
        }
        .height(24)
        .padding({ left: 9, right: 9 })
        .borderRadius(12)
        .backgroundColor(AppDesign.control(this.appDark))

        Blank()

        Button('获取 Skill', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .height(30)
          .padding({ left: 12, right: 12 })
          .fontSize(12)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.text(this.appDark))
          .backgroundColor(this.appDark ? '#22FFFFFF' : '#0E000000')
          .onClick((): void => this.onOpenSkill('https://gitee.com/alanmac/fridge-signing-system'))
      }
      .width('100%')
      .padding({ left: 18, right: 16, top: 16, bottom: 12 })

      Divider().color(AppDesign.border(this.appDark)).opacity(0.6)

      // Agent conversation body
      Column({ space: 14 }) {
        // User prompt bubble
        Row() {
          Blank()
          Text('帮我做一张 4×4 复古周末画布，带时钟和倒数日')
            .fontSize(14)
            .lineHeight(20)
            .fontColor(AppDesign.onSelected(this.appDark))
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .borderRadius(18)
            .backgroundColor(AppDesign.selected(this.appDark))
            .constraintSize({ maxWidth: 280 })
        }.width('100%')

        // Agent tool-execution step row
        Row({ space: 8 }) {
          SymbolGlyph(this.demoPhase === 0 ? $r('sys.symbol.timer') : $r('sys.symbol.checkmark'))
            .fontSize(14)
            .fontColor([this.demoPhase === 0 ? AppDesign.muted(this.appDark) : '#28B463'])
          Text(this.demoPhase === 0 ? '正在按 Skill 规范排布版式与配色…' : (this.demoPhase === 1 ? '已打包 weekend_retro.fridge · 4×4' : '已生成可离线编辑的 .fridge 作品'))
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.muted(this.appDark))
            .maxLines(1)
        }
        .padding({ left: 12, right: 12, top: 7, bottom: 7 })
        .borderRadius(12)
        .backgroundColor(AppDesign.control(this.appDark))
        .alignSelf(ItemAlign.Start)

        // Agent result card: Phase 1 shows .fridge package chip -> Phase 2 expands into live CardFace
        Stack({ alignContent: Alignment.Center }) {
          // .fridge package attachment
          Row({ space: 12 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(22).fontColor([AppDesign.onSelected(this.appDark)])
            }
            .width(46)
            .height(46)
            .borderRadius(14)
            .backgroundColor(AppDesign.selected(this.appDark))

            Column({ space: 3 }) {
              Text('weekend_retro.fridge')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppDesign.text(this.appDark))
              Text('4×4 画布包 · 可在冰箱贴内直接导入编辑')
                .fontSize(12)
                .fontColor(AppDesign.muted(this.appDark))
            }.alignItems(HorizontalAlign.Start).layoutWeight(1)
          }
          .width('100%')
          .padding(14)
          .borderRadius(18)
          .backgroundColor(this.appDark ? '#262522' : '#F8F5EE')
          .border({ width: 0.75, color: AppDesign.border(this.appDark) })
          .opacity(this.demoPhase === 1 ? 1 : 0)
          .scale({ x: this.demoPhase === 1 ? 1 : 0.92, y: this.demoPhase === 1 ? 1 : 0.92 })

          // Live generated CardFace preview
          Row({ space: 14 }) {
            Stack() {
              CardFace({
                card: this.demoAiCard,
                scaleFactor: 176 / BOARD_W,
                tick: this.tick,
                snapshot: true
              })
                .width(176)
                .height(176)
            }
            .width(176)
            .height(176)
            .borderRadius(20)
            .clip(true)
            .border({ width: 0.5, color: AppDesign.border(this.appDark) })
            .shadow({ radius: 16, color: '#24000000', offsetY: 6 })

            Column({ space: 10 }) {
              Text('画布已就绪')
                .fontSize(15)
                .fontWeight(FontWeight.Bold)
                .fontColor(AppDesign.text(this.appDark))
              Text('点首页「导入作品」打开，支持继续改字、换色、贴桌面。')
                .fontSize(12)
                .lineHeight(18)
                .fontColor(AppDesign.muted(this.appDark))
              Row({ space: 5 }) {
                SymbolGlyph($r('sys.symbol.square_and_arrow_down')).fontSize(13).fontColor([AppDesign.onSelected(this.appDark)])
                Text('导入作品').fontSize(12).fontWeight(FontWeight.Medium).fontColor(AppDesign.onSelected(this.appDark))
              }
              .height(32)
              .padding({ left: 12, right: 12 })
              .borderRadius(16)
              .backgroundColor(AppDesign.selected(this.appDark))
            }
            .alignItems(HorizontalAlign.Start)
            .layoutWeight(1)
          }
          .width('100%')
          .padding(14)
          .borderRadius(20)
          .backgroundColor(this.appDark ? '#262522' : '#F8F5EE')
          .border({ width: 0.75, color: AppDesign.border(this.appDark) })
          .opacity(this.demoPhase === 2 ? 1 : 0)
          .scale({ x: this.demoPhase === 2 ? 1 : 0.9, y: this.demoPhase === 2 ? 1 : 0.9 })
        }
        .width('100%')
        .layoutWeight(1)
      }
      .width('100%')
      .layoutWeight(1)
      .padding({ left: 18, right: 18, top: 16, bottom: 12 })

      // Agent composer bar at bottom
      Row({ space: 10 }) {
        Text('描述想要的画布风格、卡片与配色…')
          .fontSize(13)
          .fontColor(AppDesign.muted(this.appDark))
          .layoutWeight(1)
          .maxLines(1)
        Stack() {
          SymbolGlyph($r('sys.symbol.chevron_up')).fontSize(14).fontColor([AppDesign.onSelected(this.appDark)])
        }
        .width(32)
        .height(32)
        .borderRadius(16)
        .backgroundColor(AppDesign.selected(this.appDark))
      }
      .width(REAL_W - 32)
      .height(48)
      .padding({ left: 16, right: 8 })
      .margin({ bottom: 16 })
      .borderRadius(24)
      .backgroundColor(AppDesign.control(this.appDark))
      .border({ width: 0.5, color: AppDesign.border(this.appDark) })
    }
    .width(REAL_W)
    .height(REAL_H)
    .backgroundColor(AppDesign.surface(this.appDark))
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
          this.stageAiAgent()
        }
      }
      .width(REAL_W)
      .height(REAL_H)
      .scale({ x: this.stageScale(), y: this.stageScale() })
    }
    .width(this.stageDisplayW())
    .height(this.stageDisplayH())
    .borderRadius(28)
    .backgroundColor(stepId === 'ai' ? AppDesign.surface(this.appDark) : AppDesign.background(this.appDark))
    .border({ width: 0.8, color: this.appDark ? '#28FFFFFF' : '#16000000' })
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
      Row() {
        Text(TUTORIAL_STEPS[this.activeStep].tag + ' · ' + String(this.activeStep + 1) + '/' + String(TUTORIAL_STEPS.length))
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.muted(this.appDark))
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
      .padding({ left: 24, right: 20, top: this.safeTop + 10, bottom: 6 })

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
