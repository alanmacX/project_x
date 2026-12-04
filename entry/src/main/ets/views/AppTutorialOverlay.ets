import { curves } from '@kit.ArkUI';
import { AppDesign } from '../model/AppDesign';
import { BOARD_W, FridgeCard } from '../model/CardSchema';
import { makeTemplateCards, applyPetTemplatePortrait } from '../model/TemplateFactory';
import { PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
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
    tag: '自由画布',
    title: '一块画布，就是一张桌面卡片',
    body: '点按底部「+」添加模板或自由卡片；选中后可自由拖放叠层，或一键「满画布」铺满整张小组件。'
  },
  {
    id: 'schedule',
    tag: '定时场景',
    title: '按时间与深浅色，自动换装',
    body: '在底部「定时」里绑定不同时段的专属场景，到点后 App 与桌面小组件自动平滑切换，无需手动更换。'
  },
  {
    id: 'pin',
    tag: '一键上桌',
    title: '点「更多」，直接贴上桌面',
    body: '点击右上角「更多 → 添加到桌面」，按当前画布尺寸一步直达桌面并自动绑定，省去重复选尺寸。'
  },
  {
    id: 'pet',
    tag: '小贴空间',
    title: '给小贴换装换景，模板同步更新',
    body: '从首页右下角进入「小贴空间」，装扮形象、切换 3D 世界或挂上照片，景深时钟与小贴模板自动跟随。'
  },
  {
    id: 'ai',
    tag: 'AI 创作',
    title: '用 AI 一句话生成整张画布',
    body: '搭配官方创作 Skill，让 AI 生成离线可编辑的 .fridge 作品包；点首页「导入作品」即可微调并一键上桌。'
  }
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
  @State private demoDayCard: FridgeCard = new FridgeCard();
  @State private demoNightCard: FridgeCard = new FridgeCard();
  @State private demoPinCard: FridgeCard = new FridgeCard();
  @State private demoPetCard: FridgeCard = new FridgeCard();
  @State private demoPetFrontCard: FridgeCard = new FridgeCard();
  @State private demoAiCard: FridgeCard = new FridgeCard();
  @State private petRoomReady: boolean = false;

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
        this.petRoomReady = true;
      }
    } catch (_) {}
  }

  private schedulePhaseAdvance(): void {
    if (this.demoTimer >= 0) clearTimeout(this.demoTimer);
    if (!this.alive) return;
    this.demoTimer = setTimeout((): void => {
      this.demoTimer = -1;
      if (!this.alive) return;
      this.getUIContext().animateTo({ duration: 520, curve: curves.springMotion(0.44, 0.84) }, (): void => {
        this.demoPhase = (this.demoPhase + 1) % 3;
      });
      this.schedulePhaseAdvance();
    }, 2150);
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

  private stageWidth(): number {
    if (this.isWideLayout()) {
      const availW = this.screenWidth * 0.46 - 40;
      const availH = this.screenHeight - this.safeTop - this.safeBottom - 110;
      return Math.max(220, Math.min(340, availW, availH * 0.78));
    }
    const availW = this.screenWidth - 48;
    const availH = this.screenHeight - this.safeTop - this.safeBottom - 300;
    return Math.max(228, Math.min(324, availW, availH * 0.82));
  }

  private stageHeight(): number {
    return Math.round(this.stageWidth() * 1.18);
  }

  private boardSize(): number {
    return Math.round(this.stageWidth() - 40);
  }

  private borderTint(): string {
    return this.appDark ? '#28FFFFFF' : '#16000000';
  }

  @Builder
  private touchRipple(xPos: number, yPos: number, active: boolean) {
    Stack() {
      Circle()
        .width(34)
        .height(34)
        .fill(this.appDark ? '#38FFFFFF' : '#261A1814')
        .scale({ x: active ? 1.15 : 0.6, y: active ? 1.15 : 0.6 })
      Circle()
        .width(18)
        .height(18)
        .fill(this.appDark ? '#CCFFFFFF' : '#B81A1814')
        .stroke(this.appDark ? '#FF141414' : '#FFFFFFFF')
        .strokeWidth(2)
    }
    .width(34)
    .height(34)
    .position({ x: xPos - 17, y: yPos - 17 })
    .opacity(active ? 1 : 0)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  private miniWorkspaceTopBar(titleText: string, dimLabel: string, highlightMore: boolean) {
    Row({ space: 6 }) {
      Stack() {
        SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(13).fontColor([AppDesign.text(this.appDark)])
      }
      .width(28)
      .height(28)
      .borderRadius(14)
      .backgroundColor(AppDesign.control(this.appDark))

      Column({ space: 1 }) {
        Text(titleText)
          .fontSize(12)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))
          .maxLines(1)
        Text(dimLabel)
          .fontSize(9)
          .fontColor(AppDesign.muted(this.appDark))
          .maxLines(1)
      }.alignItems(HorizontalAlign.Start).layoutWeight(1)

      Row({ space: 4 }) {
        Text('更多')
          .fontSize(11)
          .fontWeight(FontWeight.Medium)
          .fontColor(highlightMore ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
      }
      .height(28)
      .padding({ left: 11, right: 11 })
      .borderRadius(14)
      .backgroundColor(highlightMore ? AppDesign.selected(this.appDark) : AppDesign.control(this.appDark))
    }
    .width('100%')
    .padding({ left: 14, right: 14, top: 12, bottom: 8 })
  }

  @Builder
  private miniWorkspaceDock(highlightKind: string) {
    Row({ space: 6 }) {
      Row({ space: 4 }) {
        SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(12).fontColor([AppDesign.text(this.appDark)])
        Text('图层').fontSize(10).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
      }
      .height(30)
      .padding({ left: 10, right: 10 })
      .borderRadius(15)
      .backgroundColor(AppDesign.surface(this.appDark))
      .border({ width: 0.5, color: this.borderTint() })
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)

      Row({ space: 4 }) {
        SymbolGlyph($r('sys.symbol.timer'))
          .fontSize(12)
          .fontColor([highlightKind === 'schedule' ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
        Text('定时')
          .fontSize(10)
          .fontWeight(FontWeight.Medium)
          .fontColor(highlightKind === 'schedule' ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
      }
      .height(30)
      .padding({ left: 10, right: 10 })
      .borderRadius(15)
      .backgroundColor(highlightKind === 'schedule' ? AppDesign.selected(this.appDark) : AppDesign.surface(this.appDark))
      .border({ width: 0.5, color: this.borderTint() })

      Row({ space: 4 }) {
        SymbolGlyph($r('sys.symbol.paintpalette')).fontSize(12).fontColor([AppDesign.text(this.appDark)])
        Text('背景').fontSize(10).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
      }
      .height(30)
      .padding({ left: 10, right: 10 })
      .borderRadius(15)
      .backgroundColor(AppDesign.surface(this.appDark))
      .border({ width: 0.5, color: this.borderTint() })

      Stack() {
        SymbolGlyph($r('sys.symbol.plus')).fontSize(14).fontColor([AppDesign.onSelected(this.appDark)])
      }
      .width(30)
      .height(30)
      .borderRadius(15)
      .backgroundColor(AppDesign.selected(this.appDark))
      .scale({ x: highlightKind === 'add' ? 1.12 : 1, y: highlightKind === 'add' ? 1.12 : 1 })
    }
    .width('100%')
    .padding({ left: 14, right: 14, bottom: 12, top: 6 })
  }

  /** Chapter 1: Traditional Canvas — real CardFace + add + floating actions + fill toggle */
  @Builder
  private stageCanvas() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.miniWorkspaceTopBar('我的画布', '4×4', false)

        Stack({ alignContent: Alignment.Center }) {
          // Real 4x4 board container
          Stack({ alignContent: Alignment.Center }) {
            Column()
              .width('100%')
              .height('100%')
              .backgroundColor(this.appDark ? '#22211E' : '#F4EFE4')

            // Background decorative sticky card when not filled
            Column({ space: 4 }) {
              Text('周末清单').fontSize(10).fontWeight(FontWeight.Bold).fontColor('#3B3126')
              Text('· 买鲜花').fontSize(9).fontColor('#6E6153')
              Text('· 胶片冲洗').fontSize(9).fontColor('#6E6153')
            }
            .width(this.boardSize() * 0.44)
            .height(this.boardSize() * 0.44)
            .padding(10)
            .alignItems(HorizontalAlign.Start)
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#FFF7E2')
            .borderRadius(14)
            .shadow({ radius: 10, color: '#1F000000', offsetY: 4 })
            .translate({ x: -this.boardSize() * 0.2, y: this.boardSize() * 0.18 })
            .rotate({ angle: -5 })
            .opacity(this.demoPhase === 2 ? 0 : 1)

            // Real CardFace card morphing from floating sticker -> full-bleed canvas
            Stack() {
              CardFace({
                card: this.demoDayCard,
                scaleFactor: this.boardSize() / BOARD_W,
                tick: this.tick,
                snapshot: true
              })
                .width(this.boardSize())
                .height(this.boardSize())
            }
            .width(this.boardSize())
            .height(this.boardSize())
            .borderRadius(this.demoPhase === 2 ? 0 : 20)
            .clip(true)
            .shadow({ radius: this.demoPhase === 2 ? 0 : 16, color: '#28000000', offsetY: 6 })
            .scale({
              x: this.demoPhase === 0 ? 0.52 : (this.demoPhase === 1 ? 0.62 : 1),
              y: this.demoPhase === 0 ? 0.52 : (this.demoPhase === 1 ? 0.62 : 1)
            })
            .translate({
              x: this.demoPhase === 0 ? 34 : (this.demoPhase === 1 ? 18 : 0),
              y: this.demoPhase === 0 ? 28 : (this.demoPhase === 1 ? -10 : 0)
            })
            .rotate({ angle: this.demoPhase === 1 ? 3 : 0 })
            .opacity(this.demoPhase === 0 ? 0.85 : 1)

            // Real floating card action pill (删除 / 满画布 / 编辑)
            Row({ space: 10 }) {
              SymbolGlyph($r('sys.symbol.trash')).fontSize(12).fontColor(['#D6453A'])
              Row({ space: 3 }) {
                SymbolGlyph($r('sys.symbol.fullscreen'))
                  .fontSize(11)
                  .fontColor([this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
                Text(this.demoPhase === 2 ? '缩回' : '满画布')
                  .fontSize(10)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
              }
              .padding({ left: 8, right: 8, top: 4, bottom: 4 })
              .borderRadius(12)
              .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : Color.Transparent)

              Row({ space: 3 }) {
                SymbolGlyph($r('sys.symbol.square_and_pencil')).fontSize(11).fontColor([AppDesign.text(this.appDark)])
                Text('编辑').fontSize(10).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark))
              }
            }
            .height(32)
            .padding({ left: 12, right: 12 })
            .borderRadius(16)
            .backgroundColor(this.appDark ? '#EA252421' : '#F4FAF7F0')
            .border({ width: 0.5, color: this.borderTint() })
            .shadow({ radius: 14, color: '#24000000', offsetY: 5 })
            .translate({ y: this.boardSize() * 0.34 })
            .opacity(this.demoPhase === 1 ? 1 : 0)
            .scale({ x: this.demoPhase === 1 ? 1 : 0.88, y: this.demoPhase === 1 ? 1 : 0.88 })
          }
          .width(this.boardSize())
          .height(this.boardSize())
          .borderRadius(22)
          .clip(true)
          .border({ width: 0.5, color: this.borderTint() })
          .shadow({ radius: 18, color: this.appDark ? '#42000000' : '#14000000', offsetY: 8 })
        }
        .width('100%')
        .layoutWeight(1)

        this.miniWorkspaceDock(this.demoPhase === 0 ? 'add' : '')
      }
      .width('100%')
      .height('100%')

      // Touch indicator: Phase 0 taps '+', Phase 1 taps '满画布'
      this.touchRipple(this.stageWidth() - 29, this.stageHeight() - 27, this.demoPhase === 0)
      this.touchRipple(this.stageWidth() * 0.49, this.stageHeight() * 0.66, this.demoPhase === 1)
    }
    .width('100%')
    .height('100%')
  }

  /** Chapter 2: Scheduled Scenes — real day/night CardFace swap with live schedule pill */
  @Builder
  private stageSchedule() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.miniWorkspaceTopBar('我的画布', '4×4', false)

        // Native scheduled scene floating status capsule
        Row({ space: 6 }) {
          SymbolGlyph(this.demoPhase === 0 ? $r('sys.symbol.calendar') : $r('sys.symbol.clock'))
            .fontSize(12)
            .fontColor([this.demoPhase === 0 ? AppDesign.text(this.appDark) : '#9AD0FF'])
          Text(this.demoPhase === 0 ? '日间计划 · 08:00–21:59' : '床头夜光 · 22:00 自动切换')
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.demoPhase === 0 ? AppDesign.text(this.appDark) : '#F5F7FA')
        }
        .height(28)
        .padding({ left: 12, right: 12 })
        .borderRadius(14)
        .backgroundColor(this.demoPhase === 0 ? AppDesign.control(this.appDark) : '#202633')
        .border({ width: 0.5, color: this.borderTint() })
        .margin({ bottom: 8 })

        Stack({ alignContent: Alignment.Center }) {
          Stack() {
            // Day real CardFace
            CardFace({
              card: this.demoDayCard,
              scaleFactor: (this.boardSize() - 24) / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(this.boardSize() - 24)
              .height(this.boardSize() - 24)
              .opacity(this.demoPhase === 0 ? 1 : 0)
              .scale({ x: this.demoPhase === 0 ? 1 : 0.94, y: this.demoPhase === 0 ? 1 : 0.94 })

            // Night real CardFace
            CardFace({
              card: this.demoNightCard,
              scaleFactor: (this.boardSize() - 24) / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(this.boardSize() - 24)
              .height(this.boardSize() - 24)
              .opacity(this.demoPhase === 0 ? 0 : 1)
              .scale({ x: this.demoPhase === 0 ? 1.04 : 1, y: this.demoPhase === 0 ? 1.04 : 1 })
          }
          .width(this.boardSize() - 24)
          .height(this.boardSize() - 24)
          .borderRadius(22)
          .clip(true)
          .border({ width: 0.5, color: this.borderTint() })
          .shadow({ radius: 18, color: this.appDark ? '#42000000' : '#14000000', offsetY: 8 })
        }
        .width('100%')
        .layoutWeight(1)

        this.miniWorkspaceDock('schedule')
      }
      .width('100%')
      .height('100%')

      this.touchRipple(this.stageWidth() * 0.55, this.stageHeight() - 27, this.demoPhase === 0)
    }
    .width('100%')
    .height('100%')
  }

  /** Chapter 3: 1-Tap Add to Desktop via real "更多 → 添加到桌面" menu */
  @Builder
  private stagePinDesktop() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        this.miniWorkspaceTopBar('我的画布', '4×4', this.demoPhase <= 1)

        Stack({ alignContent: Alignment.Center }) {
          // Real 4x4 card lifting softly when pinned to desktop
          Stack() {
            CardFace({
              card: this.demoPinCard,
              scaleFactor: this.boardSize() / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(this.boardSize())
              .height(this.boardSize())
          }
          .width(this.boardSize())
          .height(this.boardSize())
          .borderRadius(22)
          .clip(true)
          .border({ width: 0.5, color: this.borderTint() })
          .shadow({ radius: this.demoPhase === 2 ? 24 : 16, color: '#26000000', offsetY: this.demoPhase === 2 ? 12 : 6 })
          .scale({ x: this.demoPhase === 2 ? 0.88 : 1, y: this.demoPhase === 2 ? 0.88 : 1 })
          .translate({ y: this.demoPhase === 2 ? -10 : 0 })

          // Real native HarmonyOS confirmation toast capsule
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(12).fontColor(['#FFFFFF'])
            Text('已按 4×4 添加到桌面并自动绑定').fontSize(11).fontWeight(FontWeight.Medium).fontColor('#FFFFFF')
          }
          .height(32)
          .padding({ left: 14, right: 14 })
          .borderRadius(16)
          .backgroundColor('#E01D1D1F')
          .shadow({ radius: 14, color: '#33000000', offsetY: 6 })
          .translate({ y: this.boardSize() * 0.44 })
          .opacity(this.demoPhase === 2 ? 1 : 0)
          .scale({ x: this.demoPhase === 2 ? 1 : 0.9, y: this.demoPhase === 2 ? 1 : 0.9 })
        }
        .width('100%')
        .layoutWeight(1)

        this.miniWorkspaceDock('')
      }
      .width('100%')
      .height('100%')

      // Real native dropdown menu anchored directly under top-right '更多'
      Column({ space: 2 }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.plus'))
            .fontSize(13)
            .fontColor([this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
          Text('添加到桌面')
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(34)
        .padding({ left: 12, right: 12 })
        .borderRadius(10)
        .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : Color.Transparent)

        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontSize(12).fontColor([AppDesign.muted(this.appDark)])
          Text('分享画布').fontSize(12).fontColor(AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(32)
        .padding({ left: 12, right: 12 })

        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_and_square')).fontSize(12).fontColor([AppDesign.muted(this.appDark)])
          Text('复制画布').fontSize(12).fontColor(AppDesign.text(this.appDark))
        }
        .width('100%')
        .height(32)
        .padding({ left: 12, right: 12 })
      }
      .width(142)
      .padding(6)
      .borderRadius(16)
      .backgroundColor(this.appDark ? '#F22A2926' : '#FAFFFFFF')
      .border({ width: 0.5, color: this.borderTint() })
      .shadow({ radius: 22, color: this.appDark ? '#66000000' : '#26000000', offsetY: 10 })
      .position({ x: this.stageWidth() - 156, y: 44 })
      .opacity(this.demoPhase === 1 ? 1 : 0)
      .scale({ x: this.demoPhase === 1 ? 1 : 0.88, y: this.demoPhase === 1 ? 1 : 0.88 })
      .hitTestBehavior(HitTestMode.None)

      // Touch indicator: Phase 0 taps '更多', Phase 1 taps '添加到桌面'
      this.touchRipple(this.stageWidth() - 36, 26, this.demoPhase === 0)
      this.touchRipple(this.stageWidth() - 86, 66, this.demoPhase === 1)
    }
    .width('100%')
    .height('100%')
  }

  /** Chapter 4: Pet Space & Depth Clock — real pet-depth-clock CardFace + real Pet Space controls */
  @Builder
  private stagePetSpace() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row({ space: 6 }) {
          Text('小贴空间 · 实时联动')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppDesign.text(this.appDark))
            .layoutWeight(1)
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.leaf')).fontSize(11).fontColor([AppDesign.onSelected(this.appDark)])
            Text(this.demoPhase === 2 ? '时间在前' : '穿插景深')
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.onSelected(this.appDark))
          }
          .height(24)
          .padding({ left: 9, right: 9 })
          .borderRadius(12)
          .backgroundColor(AppDesign.selected(this.appDark))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 8 })

        Stack({ alignContent: Alignment.Center }) {
          Stack() {
            // Real pet-depth-clock CardFace (uses live cached 3D space room + portrait!)
            CardFace({
              card: this.demoPhase === 2 ? this.demoPetFrontCard : this.demoPetCard,
              scaleFactor: this.boardSize() / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(this.boardSize())
              .height(this.boardSize())
          }
          .width(this.boardSize())
          .height(this.boardSize())
          .borderRadius(22)
          .clip(true)
          .border({ width: 0.5, color: this.borderTint() })
          .shadow({ radius: 18, color: this.appDark ? '#42000000' : '#14000000', offsetY: 8 })
          .scale({ x: this.demoPhase === 1 ? 1.02 : 1, y: this.demoPhase === 1 ? 1.02 : 1 })

          // Sync confirmation badge
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.checkmark')).fontSize(11).fontColor(['#FFFFFF'])
            Text(this.petRoomReady ? '已跟随你的小贴空间' : '小贴形象与场景自动同步')
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor('#FFFFFF')
          }
          .height(26)
          .padding({ left: 11, right: 11 })
          .borderRadius(13)
          .backgroundColor('#CC1B1B1D')
          .translate({ y: this.boardSize() * 0.38 })
          .opacity(this.demoPhase >= 1 ? 1 : 0)
        }
        .width('100%')
        .layoutWeight(1)

        // Real Pet Space 3-button bottom bar (装扮 / 世界 / 挂画)
        Row({ space: 8 }) {
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.star'))
              .fontSize(12)
              .fontColor([this.demoPhase === 0 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
            Text('装扮')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase === 0 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
          }
          .height(32)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(16)
          .backgroundColor(this.demoPhase === 0 ? AppDesign.selected(this.appDark) : AppDesign.control(this.appDark))

          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.lightbulb'))
              .fontSize(12)
              .fontColor([this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
            Text('世界')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
          }
          .height(32)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(16)
          .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : AppDesign.control(this.appDark))

          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.picture_on_square'))
              .fontSize(12)
              .fontColor([this.demoPhase === 2 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
            Text('挂画')
              .fontSize(11)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase === 2 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
          }
          .height(32)
          .layoutWeight(1)
          .justifyContent(FlexAlign.Center)
          .borderRadius(16)
          .backgroundColor(this.demoPhase === 2 ? AppDesign.selected(this.appDark) : AppDesign.control(this.appDark))
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 14, top: 6 })
      }
      .width('100%')
      .height('100%')

      this.touchRipple(this.stageWidth() * 0.5, this.stageHeight() - 30, this.demoPhase === 1)
    }
    .width('100%')
    .height('100%')
  }

  /** Chapter 5: AI + Skill .fridge canvas creation & direct import */
  @Builder
  private stageAiCreate() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column() {
        Row({ space: 6 }) {
          Text('我的画布')
            .fontSize(12)
            .fontWeight(FontWeight.Bold)
            .fontColor(AppDesign.text(this.appDark))
            .layoutWeight(1)
          Row({ space: 4 }) {
            SymbolGlyph($r('sys.symbol.square_and_arrow_down'))
              .fontSize(12)
              .fontColor([this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark)])
            Text('导入作品')
              .fontSize(10)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.demoPhase === 1 ? AppDesign.onSelected(this.appDark) : AppDesign.text(this.appDark))
          }
          .height(26)
          .padding({ left: 10, right: 10 })
          .borderRadius(13)
          .backgroundColor(this.demoPhase === 1 ? AppDesign.selected(this.appDark) : AppDesign.control(this.appDark))
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 14, bottom: 8 })

        Stack({ alignContent: Alignment.Center }) {
          // Phase 0/1: AI prompt bubble + generated .fridge package card
          Column({ space: 10 }) {
            Column({ space: 4 }) {
              Text('“帮我做一张 4×4 周末看板画布”')
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.onSelected(this.appDark))
            }
            .padding({ left: 14, right: 14, top: 10, bottom: 10 })
            .borderRadius(16)
            .backgroundColor(AppDesign.selected(this.appDark))
            .alignSelf(ItemAlign.End)

            Row({ space: 10 }) {
              Stack() {
                SymbolGlyph($r('sys.symbol.square_stack_3d')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
              }
              .width(38)
              .height(38)
              .borderRadius(12)
              .backgroundColor(AppDesign.control(this.appDark))

              Column({ space: 2 }) {
                Text('weekend_board.fridge')
                  .fontSize(12)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(AppDesign.text(this.appDark))
                Text('AI 创作 Skill 生成 · 离线可编辑')
                  .fontSize(10)
                  .fontColor(AppDesign.muted(this.appDark))
              }.alignItems(HorizontalAlign.Start).layoutWeight(1)
            }
            .width('100%')
            .padding(12)
            .borderRadius(16)
            .backgroundColor(AppDesign.surface(this.appDark))
            .border({ width: 0.5, color: this.borderTint() })
            .shadow({ radius: 14, color: this.appDark ? '#44000000' : '#14000000', offsetY: 6 })
            .translate({ y: this.demoPhase === 1 ? -14 : 0 })
          }
          .width(this.boardSize())
          .opacity(this.demoPhase === 2 ? 0 : 1)
          .scale({ x: this.demoPhase === 2 ? 0.92 : 1, y: this.demoPhase === 2 ? 0.92 : 1 })

          // Phase 2: Real imported CardFace live on board
          Stack() {
            CardFace({
              card: this.demoAiCard,
              scaleFactor: this.boardSize() / BOARD_W,
              tick: this.tick,
              snapshot: true
            })
              .width(this.boardSize())
              .height(this.boardSize())
          }
          .width(this.boardSize())
          .height(this.boardSize())
          .borderRadius(22)
          .clip(true)
          .border({ width: 0.5, color: this.borderTint() })
          .shadow({ radius: 18, color: this.appDark ? '#42000000' : '#14000000', offsetY: 8 })
          .opacity(this.demoPhase === 2 ? 1 : 0)
          .scale({ x: this.demoPhase === 2 ? 1 : 0.9, y: this.demoPhase === 2 ? 1 : 0.9 })
        }
        .width('100%')
        .layoutWeight(1)

        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.star')).fontSize(11).fontColor([AppDesign.muted(this.appDark)])
          Text('可在首页右上角「更多」获取官方创作 Skill')
            .fontSize(10)
            .fontColor(AppDesign.muted(this.appDark))
        }
        .padding({ bottom: 14, top: 4 })
      }
      .width('100%')
      .height('100%')

      this.touchRipple(this.stageWidth() - 52, 26, this.demoPhase === 1)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  private stageFrame(stepId: string) {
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
        this.stageAiCreate()
      }
    }
    .width(this.stageWidth())
    .height(this.stageHeight())
    .borderRadius(28)
    .backgroundColor(AppDesign.surface(this.appDark))
    .border({ width: 0.8, color: this.borderTint() })
    .shadow({ radius: 28, color: this.appDark ? '#58000000' : '#18000000', offsetY: 12 })
    .clip(true)
  }

  @Builder
  private stepTextBlock(step: TutorialStepSpec) {
    Column({ space: 10 }) {
      Text(step.tag)
        .fontSize(12)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppDesign.muted(this.appDark))
        .padding({ left: 10, right: 10, top: 4, bottom: 4 })
        .borderRadius(12)
        .backgroundColor(AppDesign.control(this.appDark))

      Text(step.title)
        .fontSize(this.isWideLayout() ? 24 : 21)
        .fontWeight(FontWeight.Bold)
        .fontColor(AppDesign.text(this.appDark))
        .textAlign(this.isWideLayout() ? TextAlign.Start : TextAlign.Center)
        .maxLines(2)

      Text(step.body)
        .fontSize(14)
        .lineHeight(22)
        .fontColor(AppDesign.muted(this.appDark))
        .textAlign(this.isWideLayout() ? TextAlign.Start : TextAlign.Center)
        .maxLines(4)
    }
    .width('100%')
    .alignItems(this.isWideLayout() ? HorizontalAlign.Start : HorizontalAlign.Center)
    .padding({ left: 8, right: 8 })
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
    .padding({ left: 24, right: 24, bottom: this.safeBottom + 16, top: 8 })
  }

  build() {
    Column() {
      // Native top bar
      Row() {
        Text('使用指南 · ' + String(this.activeStep + 1) + '/' + String(TUTORIAL_STEPS.length))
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
      .padding({ left: 24, right: 20, top: this.safeTop + 10, bottom: 8 })

      // Native swipeable live-UI scenes
      Swiper(this.swiperController) {
        ForEach(TUTORIAL_STEPS, (step: TutorialStepSpec) => {
          if (this.isWideLayout()) {
            Row({ space: 36 }) {
              this.stageFrame(step.id)
              Column({ space: 20 }) {
                this.stepTextBlock(step)
                if (step.id === 'ai') {
                  Button('获取官方创作 Skill', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(40)
                    .padding({ left: 18, right: 18 })
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppDesign.text(this.appDark))
                    .backgroundColor(AppDesign.control(this.appDark))
                    .onClick((): void => this.onOpenSkill('https://gitee.com/alanmac/fridge-signing-system'))
                }
              }
              .layoutWeight(1)
              .alignItems(HorizontalAlign.Start)
              .justifyContent(FlexAlign.Center)
            }
            .width('100%')
            .height('100%')
            .padding({ left: 36, right: 36 })
            .justifyContent(FlexAlign.Center)
            .alignItems(VerticalAlign.Center)
          } else {
            Column({ space: 18 }) {
              this.stageFrame(step.id)
              this.stepTextBlock(step)
            }
            .width('100%')
            .height('100%')
            .padding({ left: 20, right: 20 })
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
