import { FridgeCard, BOARD_W, BOARD_H } from '../model/CardSchema';
import { AppDesign } from '../model/AppDesign';
import { RecoveryWorkItem, loadRecoveryCatalog } from '../model/LibraryRecovery';
import { CanvasBackdrop } from './CanvasBackdrop';
import { CardFace } from './CardFace';
import { SettingsSegmented } from './SettingsSegmented';

const FILTER_LABELS: string[] = ['全部', '草稿', '最近删除', '自动备份'];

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
  @Prop initialFilterIndex: number = 0;
  @Prop busy: boolean = false;
  onClose: () => void = () => {};
  onRestoreCopy: (item: RecoveryWorkItem) => void = () => {};
  @State items: RecoveryWorkItem[] = [];
  @State loading: boolean = true;
  @State loadError: string = '';
  @State filterIndex: number = 0;
  @State renderTick: number = Date.now();
  private alive: boolean = false;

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

  private thumbHeight(aspect: number): number {
    const ratio = Math.max(0.5, Math.min(2.2, aspect || 1));
    return Math.round(76 / ratio);
  }

  @Builder
  thumbnailView(item: RecoveryWorkItem) {
    Stack({ alignContent: Alignment.TopStart }) {
      CanvasBackdrop({ snapshot: true, showFrame: true, sceneBackground: item.state.background })
      ForEach(item.state.cards.filter((c: FridgeCard): boolean => !c.hidden), (card: FridgeCard) => {
        Stack() {
          CardFace({
            card: card,
            scaleFactor: 76 / BOARD_W,
            tick: this.renderTick,
            templateBackground: item.state.background
          }).width(card.w * (76 / BOARD_W)).height(card.h * (76 / BOARD_W))
        }
        .position({
          x: card.x * (76 / BOARD_W),
          y: card.y * (this.thumbHeight(item.state.canvasAspect) / BOARD_H)
        })
        .rotate({ angle: card.rot, centerX: 0, centerY: '100%' })
      }, (card: FridgeCard): string => item.itemId + '_' + card.id)
    }
    .width(76)
    .height(this.thumbHeight(item.state.canvasAspect))
    .borderRadius(12)
    .backgroundColor(AppDesign.control(this.appDark))
    .border({ width: 0.5, color: AppDesign.border(this.appDark) })
    .clip(true)
    .hitTestBehavior(HitTestMode.None)
  }

  @Builder
  workRow(item: RecoveryWorkItem) {
    Row({ space: 12 }) {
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
      Button('恢复为副本', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
        .height(44)
        .fontSize(13)
        .padding({ left: 14, right: 14 })
        .backgroundColor(AppDesign.selected(this.appDark))
        .fontColor(AppDesign.onSelected(this.appDark))
        .enabled(!this.busy)
        .onClick(() => this.onRestoreCopy(item))
    }
    .width('100%')
    .padding(14)
    .backgroundColor(AppDesign.surface(this.appDark))
    .borderRadius(20)
  }

  build() {
    Column({ space: 14 }) {
      Row() {
        Text('恢复作品')
          .fontSize(20)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.text(this.appDark))
          .layoutWeight(1)
        Button('关闭', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .height(44)
          .fontColor(AppDesign.text(this.appDark))
          .backgroundColor(AppDesign.control(this.appDark))
          .onClick(() => this.onClose())
      }.width('100%')

      SettingsSegmented({
        labels: FILTER_LABELS,
        selectedIndex: this.filterIndex,
        appDark: this.appDark,
        onSelect: (index: number) => { this.filterIndex = index; }
      })

      if (this.loading) {
        Column({ space: 10 }) {
          Text('正在读取…').fontSize(14).fontColor(AppDesign.muted(this.appDark))
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.loadError.length > 0) {
        Column({ space: 12 }) {
          Text('暂时无法读取恢复记录').fontSize(14).fontColor(AppDesign.muted(this.appDark))
          Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(44)
            .fontColor(AppDesign.text(this.appDark))
            .backgroundColor(AppDesign.control(this.appDark))
            .onClick(() => this.reload())
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else if (this.filteredItems().length === 0) {
        Column({ space: 8 }) {
          Text(this.filterIndex === 1 ? '暂无未保存草稿' : this.filterIndex === 2 ? '暂无最近删除的作品' : '暂无备份记录').fontSize(16).fontColor(AppDesign.text(this.appDark))
          Text('编辑或删除过的作品会留在这里').fontSize(13).fontColor(AppDesign.muted(this.appDark))
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      } else {
        List({ space: 10 }) {
          ForEach(this.filteredItems(), (item: RecoveryWorkItem) => {
            ListItem() { this.workRow(item) }
          }, (item: RecoveryWorkItem): string => item.itemId)
        }
        .width('100%')
        .layoutWeight(1)
        .scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ left: 20, right: 20, top: 16, bottom: 24 })
    .backgroundColor(AppDesign.background(this.appDark))
  }
}
