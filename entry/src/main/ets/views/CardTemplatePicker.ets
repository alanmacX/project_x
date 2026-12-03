import { PetPoseAsset, petTemplatePoses } from '../model/PetTemplatePerformance';
import { prepareTemplateDigits } from '../model/TemplateFont';
import { CARD_TEMPLATES, CURATED_FEATURED_IDS, ADAPTIVE_ALBUM_IDS, PET_TEMPLATE_IDS, isPetTemplate, TemplateDefinition } from '../model/CardTemplate';
import { BOARD_W, FridgeCard, CapBlock } from '../model/CardSchema';
import { makeTemplateCards, applyPetTemplatePortrait, applyPetPoseAssets } from '../model/TemplateFactory';
import { TemplateFace } from './TemplateFace';
import { AppDesign } from '../model/AppDesign';
import { immersiveChrome } from '../model/ChromeMaterial';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';

interface PickerGroup {
  key: string;
  label: string;
  subKinds: string[];
  subLabels: string[];
}

const PICKER_GROUPS: PickerGroup[] = [
  { key: 'featured', label: '精选', subKinds: [], subLabels: [] },
  { key: 'pet', label: '小贴空间', subKinds: [], subLabels: [] },
  { key: 'spatial', label: '景深与封面', subKinds: ['all', 'depth', 'album'], subLabels: ['全部', '景深照片', '音乐专辑'] },
  { key: 'time', label: '时间与日历', subKinds: ['all', 'clock', 'date', 'calendar', 'lunar', 'worldclock', 'dayprogress', 'yearprogress'], subLabels: ['全部', '时钟', '日期', '台历', '农历', '世界钟', '今日进度', '年度进度'] },
  { key: 'life', label: '日程与记录', subKinds: ['all', 'weatherLocal', 'agenda', 'timetable', 'countdown', 'anniversary', 'battery'], subLabels: ['全部', '天气', '日程', '课程表', '倒数日', '纪念日', '电量'] },
  { key: 'ensemble', label: '一体表盘', subKinds: [], subLabels: [] }
];

const DEPTH_SHOWCASE_IDS: string[] = ['portrait-magazine', 'portrait', 'anniversary-zine', 'mix-portrait', 'mix-memory'];

class TemplatePickerSource implements IDataSource {
  private items: TemplateDefinition[] = [];
  private listeners: DataChangeListener[] = [];

  totalCount(): number { return this.items.length; }
  getData(index: number): TemplateDefinition { return this.items[index]; }
  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) this.listeners.push(listener);
  }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index = this.listeners.indexOf(listener);
    if (index >= 0) this.listeners.splice(index, 1);
  }
  replace(items: TemplateDefinition[]): void {
    this.items = items;
    this.listeners.forEach((listener: DataChangeListener): void => listener.onDataReloaded());
  }
}

@Component
export struct CardTemplatePicker {
  @Prop appDark: boolean = false;
  @Prop canvasAspect: number = 1;
  @Prop initialGridWidth: number = 300;
  onChoose: (id: string) => void = () => {};
  onCreative: () => void = () => {};
  onMaterials: () => void = () => {};
  onClose: () => void = () => {};
  loadPetPortrait: () => Promise<string> = async (): Promise<string> => '';
  loadPetBattery: () => Promise<CapBlock> = async (): Promise<CapBlock> => ({ k: 'battery' });
  loadPetTimetable: () => Promise<CapBlock> = async (): Promise<CapBlock> => ({ k: 'timetable' });
  @State private petCourses: CapBlock = { k: 'timetable' };
  private coursesRequested: boolean = false;
  @State private petBattery: CapBlock = { k: 'battery' };
  private batteryRequested: boolean = false;
  @State tab: number = 0;
  @State groupKey: string = 'featured';
  @State subFilter: string = 'all';
  @State gridWidth: number = 300;
  @State creativePressed: boolean = false;
  loadPetPoses: (shouldAbort?: () => boolean) => Promise<PetPoseAsset[]> = async (): Promise<PetPoseAsset[]> => [];
  @State private petPoses: PetPoseAsset[] = [];
  @State private petPortrait: string = '';
  private tick: number = 0;
  private active: boolean = false;
  private portraitPending: boolean = false;
  private posesPending: boolean = false;
  private source: TemplatePickerSource = new TemplatePickerSource();
  private gridScroller: Scroller = new Scroller();
  private cardCache: Map<string, FridgeCard> = new Map();

  aboutToAppear(): void {
    this.active = true;
    this.gridWidth = this.initialGridWidth;
    prepareTemplateDigits(this.getUIContext());
    this.tick = Math.floor(Date.now() / 60000) * 60000;
    this.source.replace(this.items());
  }

  aboutToDisappear(): void {
    this.active = false;
  }

  private selectGroup(key: string, filter: string = 'all'): void {
    if (key !== this.groupKey || filter !== this.subFilter) {
      this.gridScroller.scrollToIndex(0, false);
      this.groupKey = key;
      this.subFilter = filter;
      this.source.replace(this.items());
    }
    if (key === 'pet' && !this.batteryRequested) {
      this.batteryRequested = true;
      this.loadPetBattery().then((cap: CapBlock): void => {
        if (this.active && cap.k === 'battery') this.petBattery = cap;
      }).catch((): void => {});
    }
    if (key === 'pet' && !this.coursesRequested) {
      this.coursesRequested = true;
      this.loadPetTimetable().then((cap: CapBlock): void => {
        if (this.active && cap.k === 'timetable') this.petCourses = cap;
      }).catch((): void => {});
    }
    if (key === 'pet' && !this.petPortrait && !this.portraitPending) {
      this.portraitPending = true;
      this.loadPetPortrait().then((uri: string): void => {
        if (this.active) {
          this.petPortrait = uri;
          this.requestPetPoses();
        }
      }).catch((): void => {}).finally((): void => { this.portraitPending = false; });
    } else if (key === 'pet' && this.petPortrait && this.petPoses.length === 0) {
      this.requestPetPoses();
    }
  }

  private requestPetPoses(): void {
    if (this.posesPending || !this.active || this.groupKey !== 'pet') return;
    this.posesPending = true;
    this.loadPetPoses((): boolean => !this.active || this.groupKey !== 'pet').then((assets: PetPoseAsset[]): void => {
      if (this.active && this.groupKey === 'pet' && assets.length > 0) this.petPoses = assets;
    }).catch((): void => {}).finally((): void => { this.posesPending = false; });
  }

  private isWidePreview(): boolean {
    return this.canvasAspect >= 1.5;
  }

  private columns(): number {
    if (this.isWidePreview()) return this.gridWidth >= 488 ? 3 : 2;
    return this.gridWidth >= 860 ? 4 : this.gridWidth >= 488 ? 3 : 2;
  }

  private thumbnailWidth(): number {
    return Math.max(64, Math.min(220, (this.gridWidth - (this.columns() - 1) * 12) / this.columns() - 2));
  }

  private thumbnailHeight(): number {
    return this.isWidePreview() ? this.thumbnailWidth() / 2 : this.thumbnailWidth();
  }

  private card(id: string): FridgeCard {
    const pet = isPetTemplate(id);
    const portrait = pet ? this.petPortrait : '';
    const battery = id === 'pet-battery' ? this.petBattery : undefined;
    const courses = id === 'pet-timetable' ? this.petCourses : undefined;
    const key = id + ':' + (this.isWidePreview() ? 'wide' : 'sq') + ':' + portrait + ':' +
      (battery ? [battery.percent, battery.charging, battery.chargeState, battery.refreshState].join('/') : '') +
      (petTemplatePoses(id).length ? ':' + this.petPoses.length : '') + (courses ? ':' + (courses.courses?.length ?? 0) : '');
    let cached = this.cardCache.get(key);
    if (!cached) {
      const aspect = this.isWidePreview() ? 2 : 1;
      cached = makeTemplateCards(id, aspect, () => id, this.tick)[0];
      if (cached?.template) {
        cached.template.fill = false;
      }
      if (battery) cached.capability = battery;
      if (courses) cached.capability = courses;
      applyPetTemplatePortrait(cached, portrait, () => id + '-portrait');
      let poseId = 0;
      if (petTemplatePoses(id).length) applyPetPoseAssets(cached, this.petPoses, () => id + '-pose-' + String(poseId++));
      this.cardCache.set(key, cached);
    }
    return cached;
  }

  private activeGroup(): PickerGroup {
    return PICKER_GROUPS.find((g: PickerGroup): boolean => g.key === this.groupKey) ?? PICKER_GROUPS[0];
  }

  private availableKinds(): string[] {
    const group = this.activeGroup();
    return group.subKinds.filter((kind: string): boolean => {
      if (kind === 'all') return true;
      if (kind === 'depth') return CARD_TEMPLATES.some((t: TemplateDefinition): boolean => DEPTH_SHOWCASE_IDS.includes(t.id));
      return CARD_TEMPLATES.some((t: TemplateDefinition): boolean => t.kind === kind);
    });
  }

  private items(): TemplateDefinition[] {
    if (this.groupKey === 'pet') {
      return CARD_TEMPLATES.filter((t: TemplateDefinition): boolean => PET_TEMPLATE_IDS.includes(t.id));
    }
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
        .backgroundColor(Color.Transparent)
        .attributeModifier(immersiveChrome(this.appDark, false))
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
        .backgroundColor(Color.Transparent)
        .attributeModifier(immersiveChrome(this.appDark, false))
        .accessibilityText('关闭')
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => this.onClose())
      }
      .height(44)
      .width('100%')

      Row({ space: 4 }) {
        ForEach(['模板库', '自由创作'], (label: string, index: number) => {
          Button(label, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(40).layoutWeight(1).fontSize(14).fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.choiceText(this.appDark, this.tab === index))
            .backgroundColor(this.tab === index ? AppDesign.selected(this.appDark) : Color.Transparent)
            .accessibilityDescription(this.tab === index ? '已选中' : '')
            .onClick((): void => { this.tab = index; })
        }, (label: string): string => label)
      }.width('100%').padding(3).borderRadius(24).backgroundColor(AppDesign.surface(this.appDark))

      if (this.tab === 0) {
        Column({ space: 10 }) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(PICKER_GROUPS, (g: PickerGroup) => {
                Button(g.label, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(40)
                  .padding({ left: 15, right: 15 })
                  .fontSize(13)
                  .fontWeight(this.groupKey === g.key ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor(AppDesign.choiceText(this.appDark, this.groupKey === g.key))
                  .backgroundColor(this.groupKey === g.key ? AppDesign.selected(this.appDark) : AppDesign.surface(this.appDark))
                  .accessibilityDescription(this.groupKey === g.key ? '已选中' : '')
                  .onClick(() => this.selectGroup(g.key))
              }, (g: PickerGroup): string => g.key)
            }.padding({ top: 2, bottom: 2 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')

          if (this.availableKinds().length > 1) {
            Scroll() {
              Row({ space: 6 }) {
                ForEach(this.availableKinds(), (sk: string) => {
                  Button(this.activeGroup().subLabels[this.activeGroup().subKinds.indexOf(sk)] ?? sk, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(36)
                    .padding({ left: 12, right: 12 })
                    .fontSize(12)
                    .fontColor(AppDesign.choiceText(this.appDark, this.subFilter === sk))
                    .backgroundColor(AppDesign.choice(this.appDark, this.subFilter === sk))
                    .accessibilityDescription(this.subFilter === sk ? '已选中' : '')
                    .onClick(() => this.selectGroup(this.groupKey, sk))
                }, (sk: string): string => this.groupKey + '_' + sk)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .width('100%')
          }

          if (this.groupKey === 'pet') {
            Text('把现在的小贴带上桌面')
              .fontSize(12).fontColor(AppDesign.muted(this.appDark)).width('100%')
          }

          Grid(this.gridScroller) {
            LazyForEach(this.source, (item: TemplateDefinition) => {
              GridItem() {
                Button({ type: ButtonType.ROUNDED_RECTANGLE, buttonStyle: ButtonStyleMode.NORMAL }) {
                  Column({ space: 8 }) {
                    TemplateFace({
                      card: this.card(item.id),
                      scaleFactor: this.thumbnailWidth() / BOARD_W,
                      tick: this.tick,
                      fixedPreview: true
                    })
                    .width(this.thumbnailWidth())
                    .height(this.thumbnailHeight())
                    .borderRadius(16)
                    .border({ width: 0.5, color: this.appDark ? '#28FFFFFF' : '#18000000' })
                    .clip(true)

                    Text(item.name)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(AppDesign.text(this.appDark))
                      .maxLines(1)
                      .width(this.thumbnailWidth())
                      .padding({ left: 2, right: 2 })
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .padding({ top: 1, bottom: 10 })
                  .hitTestBehavior(HitTestMode.None)
                  .width('100%')
                }
                .padding(0)
                .borderRadius(16)
                .backgroundColor(Color.Transparent)
                .accessibilityText(item.name)
                .onClick(() => this.onChoose(item.id))
              }
            }, (item: TemplateDefinition): string => item.id + '_' + (this.isWidePreview() ? 'w' : 's'))
          }
          .columnsTemplate(this.columns() === 4 ? '1fr 1fr 1fr 1fr' : this.columns() === 3 ? '1fr 1fr 1fr' : '1fr 1fr')
          .columnsGap(12)
          .rowsGap(12)
          .cachedCount(1)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .width('100%')
          .onAreaChange((_before: Area, after: Area) => {
            const width = Math.round(Number(after.width));
            if (width > 0 && this.gridWidth !== width) this.gridWidth = width;
          })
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
