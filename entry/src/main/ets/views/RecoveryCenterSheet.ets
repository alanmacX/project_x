import { HdsNavigation, HdsNavigationTitleMode, TextStyleMode } from '@kit.UIDesignKit';
import { FridgeCard, FridgeState, BOARD_W } from '../model/CardSchema';
import { AppDesign } from '../model/AppDesign';
import { navigationChrome } from '../model/NavigationChrome';
import { sceneRect } from '../model/SceneLayout';
import { depthRenderCards } from '../model/DepthComposition';
import { cardRenderSnapshot } from '../model/CardViewSnapshot';
import { capabilityRenderTick } from '../model/CapabilityClock';
import { RecoveryWorkItem, loadRecoveryCatalog } from '../model/LibraryRecovery';
import { CanvasBackdrop } from './CanvasBackdrop';
import { CanvasFrame } from './CanvasFrame';
import { CardFace } from './CardFace';
import { SettingsSegmented } from './SettingsSegmented';

const FILTER_LABELS: string[] = ['全部', '草稿', '最近删除', '自动备份'];
const THUMB_STAGE: number = 76;

function formatRecoveryTime(timestamp: number): string {
  if (!timestamp || !Number.isFinite(timestamp)) return '最近保存';
  const d = new Date(timestamp);
  const pad = (n: number): string => (n < 10 ? '0' : '') + String(n);
  return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + ' ' + pad(d.getHours()) + ':' + pad(d.getMinutes());
}

function sourceBadgeText(kind: string): string {
  if (kind === 'draft') return '未保存草稿';
  if (kind === 'trash') return '最近删除';
  if (kind === 'checkpoint') return '历史备份';
  return '自动备份';
}

@Component
export struct RecoveryCenterSheet {
  @Prop appDark: boolean = false;
  @Prop safeTop: number = 0;
  @Prop safeBottom: number = 0;
  @Prop initialFilterIndex: number = 0;
  @Prop busy: boolean = false;
  onClose: () => void = () => {};
  onRestoreCopy: (item: RecoveryWorkItem) => void = () => {};
  @State items: RecoveryWorkItem[] = [];
  @State loading: boolean = true;
  @State loadError: string = '';
  @State filterIndex: number = 0;
  @State renderTick: number = Math.floor(Date.now() / 60000) * 60000;
  private alive: boolean = false;
  private listScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.alive = true;
    this.filterIndex = Math.max(0, Math.min(FILTER_LABELS.length - 1, this.initialFilterIndex));
    this.reload();
  }

  aboutToDisappear(): void {
    this.alive = false;
  }

  private async reload(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    this.loading = true;
    this.loadError = '';
    try {
      const list = await loadRecoveryCatalog(context);
      if (!this.alive) return;
      this.items = list;
    } catch (e) {
      if (this.alive) this.loadError = (e as Error).message;
    } finally {
      if (this.alive) this.loading = false;
    }
  }

  private filteredItems(): RecoveryWorkItem[] {
    if (this.filterIndex === 1) return this.items.filter((i: RecoveryWorkItem): boolean => i.sourceKind === 'draft');
    if (this.filterIndex === 2) return this.items.filter((i: RecoveryWorkItem): boolean => i.sourceKind === 'trash');
    if (this.filterIndex === 3) return this.items.filter((i: RecoveryWorkItem): boolean => i.sourceKind === 'fast_backup' || i.sourceKind === 'checkpoint');
    return this.items;
  }

  private thumbWidth(aspect: number): number {
    const ratio = Math.max(0.5, Math.min(2.2, aspect || 1));
    return ratio >= 1 ? THUMB_STAGE : Math.round(THUMB_STAGE * ratio);
  }

  private thumbHeight(aspect: number): number {
    const ratio = Math.max(0.5, Math.min(2.2, aspect || 1));
    return ratio >= 1 ? Math.round(THUMB_STAGE / ratio) : THUMB_STAGE;
  }

  private artworkCards(state: FridgeState): FridgeCard[] {
    return depthRenderCards(state.cards.filter((card: FridgeCard): boolean => !card.hidden).map((card: FridgeCard): FridgeCard => cardRenderSnapshot(card)))
      .sort((a: FridgeCard, b: FridgeCard): number => a.z - b.z);
  }

  @Builder
  thumbnailView(item: RecoveryWorkItem) {
    Stack() {
      Stack({ alignContent: Alignment.TopStart }) {
        CanvasBackdrop({ snapshot: true, showFrame: false, sceneBackground: item.state.background })
          .width('100%')
          .height('100%')
        ForEach(this.artworkCards(item.state), (card: FridgeCard) => {
          CardFace({
            snapshot: true,
            offscreen: true,
            widget: true,
            card: card,
            scaleFactor: this.thumbWidth(item.state.canvasAspect) / BOARD_W,
            tick: capabilityRenderTick(card.capability, this.renderTick),
            templateBackground: item.state.background
          })
            .width(card.w * (this.thumbWidth(item.state.canvasAspect) / BOARD_W))
            .height(card.h * (this.thumbWidth(item.state.canvasAspect) / BOARD_W))
            .position(sceneRect(card, this.thumbWidth(item.state.canvasAspect), this.thumbHeight(item.state.canvasAspect)))
            .rotate({ angle: card.rot, centerX: 0, centerY: '100%' })
            .zIndex(card.z)
        }, (card: FridgeCard): string => item.itemId + '_' + card.id)
        if (item.state.background.frameStyle !== 'none') {
          CanvasFrame({
            snapshot: true,
            material: item.state.background.frameMaterial,
            style: item.state.background.frameStyle,
            square: Math.abs((item.state.canvasAspect || 1) - 1) < 0.05
          }).width('100%').height('100%').zIndex(100000)
        }
      }
      .width(this.thumbWidth(item.state.canvasAspect))
      .height(this.thumbHeight(item.state.canvasAspect))
      .borderRadius(12)
      .border({ width: 0.5, color: this.appDark ? '#28FFFFFF' : '#18000000' })
      .shadow({ radius: 10, color: this.appDark ? '#3A000000' : '#14000000', offsetY: 3 })
      .clip(true)
    }
    .width(THUMB_STAGE + 8)
    .height(THUMB_STAGE + 8)
    .borderRadius(16)
    .backgroundColor(this.appDark ? '#1AFFFFFF' : '#7AF6F2E9')
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  workRow(item: RecoveryWorkItem) {
    Row({ space: 14 }) {
      this.thumbnailView(item)
      Column({ space: 4 }) {
        Text(item.name)
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.text(this.appDark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        Text(formatRecoveryTime(item.timestamp))
          .fontSize(12)
          .fontColor(AppDesign.muted(this.appDark))
          .width('100%')
        Text(sourceBadgeText(item.sourceKind) + ' · ' + item.dimension.replace('*', '×') + ' · ' + item.cardCount + ' 张')
          .fontSize(12)
          .fontColor(AppDesign.muted(this.appDark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .width('100%')
        if (item.missingAssets > 0) {
          Text('有 ' + item.missingAssets + ' 张配图缺失')
            .fontSize(11)
            .fontColor('#B86B28')
            .maxLines(1)
            .width('100%')
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)

      Button('恢复为副本', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
        .height(40)
        .fontSize(13)
        .fontWeight(FontWeight.Medium)
        .padding({ left: 14, right: 14 })
        .backgroundColor(AppDesign.control(this.appDark))
        .fontColor(AppDesign.text(this.appDark))
        .border({ width: 0.5, color: AppDesign.border(this.appDark) })
        .enabled(!this.busy)
        .onClick(() => this.onRestoreCopy(item))
    }
    .width('100%')
    .padding(12)
    .backgroundColor(AppDesign.surface(this.appDark))
    .borderRadius(20)
  }

  build() {
    Stack({ alignContent: Alignment.Top }) {
      Column().width('100%').height('100%').backgroundColor(AppDesign.background(this.appDark))
      HdsNavigation() {
        List({ space: 10, scroller: this.listScroller }) {
          ListItem() {
            SettingsSegmented({
              labels: FILTER_LABELS,
              selectedIndex: this.filterIndex,
              appDark: this.appDark,
              onSelect: (index: number) => { this.filterIndex = index; }
            })
          }.padding({ bottom: 4 })

          if (this.loading) {
            ListItem() {
              Column({ space: 10 }) {
                LoadingProgress().width(28).height(28).color(AppDesign.muted(this.appDark))
                Text('正在读取…').fontSize(14).fontColor(AppDesign.muted(this.appDark))
              }.width('100%').padding({ top: 96, bottom: 96 }).alignItems(HorizontalAlign.Center)
            }
          } else if (this.loadError.length > 0) {
            ListItem() {
              Column({ space: 14 }) {
                Text('暂时无法读取恢复记录').fontSize(15).fontColor(AppDesign.muted(this.appDark))
                Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(44)
                  .padding({ left: 24, right: 24 })
                  .fontColor(AppDesign.text(this.appDark))
                  .backgroundColor(AppDesign.surface(this.appDark))
                  .onClick(() => this.reload())
              }.width('100%').padding({ top: 96, bottom: 96 }).alignItems(HorizontalAlign.Center)
            }
          } else if (this.filteredItems().length === 0) {
            ListItem() {
              Column({ space: 10 }) {
                SymbolGlyph($r('sys.symbol.clock'))
                  .fontSize(32)
                  .fontColor([AppDesign.muted(this.appDark)])
                Text(this.filterIndex === 1 ? '暂无未保存草稿' : this.filterIndex === 2 ? '暂无最近删除的作品' : '暂无备份记录')
                  .fontSize(16)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppDesign.text(this.appDark))
                Text('编辑或删除过的作品会留在这里')
                  .fontSize(13)
                  .fontColor(AppDesign.muted(this.appDark))
              }.width('100%').padding({ top: 96, bottom: 96 }).alignItems(HorizontalAlign.Center)
            }
          } else {
            ForEach(this.filteredItems(), (item: RecoveryWorkItem) => {
              ListItem() { this.workRow(item) }
            }, (item: RecoveryWorkItem): string => item.itemId)
          }
        }
        .width('100%')
        .height('100%')
        .cachedCount(4)
        .padding({ left: 16, right: 16 })
        .contentStartOffset(76 + this.safeTop)
        .contentEndOffset(28 + this.safeBottom)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
        .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])
      }
      .titleMode(HdsNavigationTitleMode.MINI)
      .titleBar({
        enableComponentSafeArea: true,
        avoidLayoutSafeArea: true,
        content: {
          title: {
            mainTitle: '恢复作品',
            subTitle: this.items.length > 0 ? this.items.length + ' 条本地记录' : undefined
          },
          menu: {
            maxCount: 1,
            value: [{
              content: {
                label: '关闭',
                type: TextStyleMode.NORMAL,
                isEnabled: true,
                action: () => this.onClose()
              }
            }]
          }
        },
        style: navigationChrome(this.appDark, true)
      })
      .bindToScrollable([this.listScroller])
      .hideBackButton(true)
      .hideToolBar(true)
      .mode(NavigationMode.Stack)
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .backgroundColor(Color.Transparent)
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
