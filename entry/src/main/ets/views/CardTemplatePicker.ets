import { CARD_TEMPLATES, CURATED_FEATURED_IDS, ADAPTIVE_ALBUM_IDS, TemplateDefinition } from '../model/CardTemplate';
import { FridgeCard } from '../model/CardSchema';
import { makeTemplateCards } from '../model/TemplateFactory';
import { TemplateFace } from './TemplateFace';
import { SettingsSegmented } from './SettingsSegmented';
import { AppDesign } from '../model/AppDesign';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';

interface PickerGroup {
  key: string;
  label: string;
  subKinds: string[];
  subLabels: string[];
}

const PICKER_GROUPS: PickerGroup[] = [
  { key: 'featured', label: '✦ 精选', subKinds: [], subLabels: [] },
  { key: 'spatial', label: '景深与封面', subKinds: ['all', 'depth', 'album'], subLabels: ['全部', '景深照片', '音乐专辑'] },
  { key: 'time', label: '时间与日历', subKinds: ['all', 'clock', 'date', 'calendar', 'lunar', 'worldclock', 'dayprogress', 'yearprogress'], subLabels: ['全部', '时钟', '日期', '台历', '农历', '世界钟', '今日进度', '年度进度'] },
  { key: 'life', label: '日程与记录', subKinds: ['all', 'agenda', 'timetable', 'countdown', 'anniversary', 'battery'], subLabels: ['全部', '日程', '课程表', '倒数日', '纪念日', '电量'] },
  { key: 'ensemble', label: '一体表盘', subKinds: [], subLabels: [] }
];

const DEPTH_SHOWCASE_IDS: string[] = ['portrait-magazine', 'portrait', 'anniversary-zine', 'anniversary-photo', 'mix-portrait', 'mix-memory'];

@Component
export struct CardTemplatePicker {
  @Prop appDark: boolean = false;
  @Prop canvasAspect: number = 1;
  onChoose: (id: string) => void = () => {};
  onCreative: () => void = () => {};
  onMaterials: () => void = () => {};
  onClose: () => void = () => {};
  @State tab: number = 0;
  @State groupKey: string = 'featured';
  @State subFilter: string = 'all';
  @State gridWidth: number = 300;
  @State creativePressed: boolean = false;
  private tick: number = Math.floor(Date.now() / 60000) * 60000;
  private cardCache: Map<string, FridgeCard> = new Map();

  private isWidePreview(): boolean {
    return this.canvasAspect >= 1.5;
  }

  private columns(): number {
    if (this.isWidePreview()) return this.gridWidth >= 720 ? 3 : 2;
    return this.gridWidth >= 860 ? 4 : this.gridWidth >= 620 ? 3 : 2;
  }

  private thumbnailWidth(): number {
    return Math.max(64, Math.min(220, (this.gridWidth - (this.columns() - 1) * 12) / this.columns() - 20));
  }

  private thumbnailHeight(): number {
    return this.isWidePreview() ? Math.round(this.thumbnailWidth() / 2) : this.thumbnailWidth();
  }

  private card(id: string): FridgeCard {
    const key = id + ':' + (this.isWidePreview() ? 'wide' : 'sq');
    let cached = this.cardCache.get(key);
    if (!cached) {
      const aspect = this.isWidePreview() ? 2 : 1;
      cached = makeTemplateCards(id, aspect, () => id, this.tick)[0];
      if (cached && this.isWidePreview() && cached.template && cached.w === cached.h) {
        cached.w = 260;
        cached.h = 130;
      }
      this.cardCache.set(key, cached);
    }
    return cached;
  }

  private activeGroup(): PickerGroup {
    return PICKER_GROUPS.find((g: PickerGroup): boolean => g.key === this.groupKey) ?? PICKER_GROUPS[0];
  }

  private items(): TemplateDefinition[] {
    if (this.groupKey === 'featured') {
      const out: TemplateDefinition[] = [];
      for (const fid of CURATED_FEATURED_IDS) {
        const found = CARD_TEMPLATES.find((t: TemplateDefinition): boolean => t.id === fid);
        if (found) out.push(found);
      }
      return out;
    }
    if (this.groupKey === 'spatial') {
      if (this.subFilter === 'depth') {
        return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => DEPTH_SHOWCASE_IDS.includes(t.id));
      }
      if (this.subFilter === 'album') {
        return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => t.kind === 'album');
      }
      return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => DEPTH_SHOWCASE_IDS.includes(t.id) || ADAPTIVE_ALBUM_IDS.includes(t.id) || t.kind === 'album');
    }
    if (this.groupKey === 'ensemble') {
      return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => t.kind === 'ensemble');
    }
    const g = this.activeGroup();
    const allowed = this.subFilter === 'all' ? g.subKinds.filter((k: string): boolean => k !== 'all') : [this.subFilter];
    return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => allowed.includes(t.kind));
  }

  private tilePedestal(): string {
    return this.appDark ? '#16FFFFFF' : '#7AF6F2E9';
  }

  build() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        Text('添加卡片')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))
          .layoutWeight(1)
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.picture_on_square'))
              .fontSize(16)
              .fontColor([AppDesign.text(this.appDark)])
            Text('素材库')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.appDark))
          }.hitTestBehavior(HitTestMode.None)
        }
        .height(40)
        .padding({ left: 14, right: 14 })
        .backgroundColor(AppDesign.surface(this.appDark))
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => this.onMaterials())

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(17)
            .fontColor([AppDesign.text(this.appDark)])
            .hitTestBehavior(HitTestMode.None)
        }
        .width(40)
        .height(40)
        .backgroundColor(AppDesign.surface(this.appDark))
        .accessibilityText('关闭')
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => this.onClose())
      }
      .height(44)
      .width('100%')

      SettingsSegmented({
        labels: ['模板库', '自由创作'],
        selectedIndex: this.tab,
        appDark: this.appDark,
        onSelect: (i: number) => { this.tab = i; }
      })

      if (this.tab === 0) {
        Column({ space: 10 }) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(PICKER_GROUPS, (g: PickerGroup) => {
                Button(g.label, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(38)
                  .padding({ left: 15, right: 15 })
                  .fontSize(13)
                  .fontWeight(this.groupKey === g.key ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor(AppDesign.choiceText(this.appDark, this.groupKey === g.key))
                  .backgroundColor(this.groupKey === g.key ? AppDesign.selected(this.appDark) : AppDesign.surface(this.appDark))
                  .onClick(() => {
                    this.groupKey = g.key;
                    this.subFilter = 'all';
                  })
              }, (g: PickerGroup): string => g.key)
            }.padding({ top: 2, bottom: 2 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')

          if (this.activeGroup().subKinds.length > 0) {
            Scroll() {
              Row({ space: 6 }) {
                ForEach(this.activeGroup().subKinds, (sk: string, idx: number) => {
                  Button(this.activeGroup().subLabels[idx] ?? sk, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(30)
                    .padding({ left: 12, right: 12 })
                    .fontSize(12)
                    .fontColor(AppDesign.choiceText(this.appDark, this.subFilter === sk))
                    .backgroundColor(AppDesign.choice(this.appDark, this.subFilter === sk))
                    .onClick(() => { this.subFilter = sk; })
                }, (sk: string): string => this.groupKey + '_' + sk)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }

          Grid() {
            ForEach(this.items(), (item: TemplateDefinition) => {
              GridItem() {
                Button({ type: ButtonType.ROUNDED_RECTANGLE, buttonStyle: ButtonStyleMode.NORMAL }) {
                  Column({ space: 10 }) {
                    Stack({ alignContent: Alignment.TopStart }) {
                      TemplateFace({
                        card: this.card(item.id),
                        scaleFactor: this.thumbnailWidth() / Math.max(1, this.card(item.id).w),
                        tick: this.tick
                      })
                        .width('100%')
                        .height('100%')
                    }
                    .width(this.thumbnailWidth())
                    .height(this.thumbnailHeight())
                    .borderRadius(20)
                    .shadow({ radius: 14, color: this.appDark ? '#36000000' : '#12000000', offsetY: 5 })
                    .clip(true)

                    Text(item.name)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(AppDesign.text(this.appDark))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .padding({ left: 10, right: 10, top: 10, bottom: 12 })
                  .width('100%')
                }
                .borderRadius(24)
                .backgroundColor(this.tilePedestal())
                .onClick(() => this.onChoose(item.id))
              }
            }, (item: TemplateDefinition): string => item.id + '_' + (this.isWidePreview() ? 'w' : 's'))
          }
          .columnsTemplate(this.columns() === 4 ? '1fr 1fr 1fr 1fr' : this.columns() === 3 ? '1fr 1fr 1fr' : '1fr 1fr')
          .columnsGap(12)
          .rowsGap(12)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .width('100%')
          .onAreaChange((_before: Area, after: Area) => { this.gridWidth = Number(after.width); })
        }
        .width('100%')
        .layoutWeight(1)
      } else {
        Column({ space: 20 }) {
          Blank()
          Column({ space: 18 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.plus'))
                .fontSize(36)
                .fontColor([AppDesign.text(this.appDark)])
            }
            .width(84)
            .height(84)
            .borderRadius(26)
            .backgroundColor(AppDesign.control(this.appDark))
            .visualEffect(illuminatedPillLight(false))

            Column({ space: 6 }) {
              Text('从空白卡片开始')
                .fontSize(19)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.text(this.appDark))
              Text('自由拼贴照片、手写文字、异形抠图与动态能力')
                .fontSize(13)
                .fontColor(AppDesign.muted(this.appDark))
                .textAlign(TextAlign.Center)
            }.alignItems(HorizontalAlign.Center)

            Button('新建自由卡片', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(48)
              .padding({ left: 32, right: 32 })
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .visualEffect(ambientSourceLight(this.appDark, this.creativePressed))
              .onTouch((e: TouchEvent) => {
                if (e.type === TouchType.Down) this.creativePressed = true;
                else if (e.type === TouchType.Up || e.type === TouchType.Cancel) this.creativePressed = false;
              })
              .onClick(() => this.onCreative())
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 36, bottom: 36 })
          .borderRadius(28)
          .backgroundColor(this.tilePedestal())
          .alignItems(HorizontalAlign.Center)
          Blank()
        }
        .width('100%')
        .layoutWeight(1)
      }
    }
    .padding({ left: 20, right: 20, top: 14, bottom: 20 })
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
