import { LengthMetrics } from '@kit.ArkUI';
import { fileIo } from '@kit.CoreFileKit';
import { PetPortraitPose, PetPoseAsset, petTemplatePoses } from '../model/PetTemplatePerformance';
import { PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
import { prepareTemplateDigits } from '../model/TemplateFont';
import { CARD_TEMPLATES, CURATED_FEATURED_IDS, PET_TEMPLATE_IDS, isPetTemplate, TemplateDefinition } from '../model/CardTemplate';
import { BOARD_W, FridgeCard, CapBlock, CanvasElement, AgendaItem, CourseItem, AlbumCover } from '../model/CardSchema';
import { makeTemplateCards, applyPetTemplatePortrait, applyPetPoseAssets } from '../model/TemplateFactory';
import { cardCapabilities } from '../model/TemplateSources';
import { WEATHER_KIND, WeatherSnapshot } from '../model/WeatherData';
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
  { key: 'all', label: '全部', subKinds: [], subLabels: [] },
  { key: 'pet', label: '小贴空间', subKinds: [], subLabels: [] },
  { key: 'depth', label: '景深照片', subKinds: [], subLabels: [] },
  { key: 'album', label: '音乐封面', subKinds: [], subLabels: [] },
  { key: 'time', label: '时间与日历', subKinds: ['all', 'clock', 'date', 'calendar', 'lunar', 'worldclock', 'dayprogress', 'yearprogress'], subLabels: ['全部', '时钟', '日期', '台历', '农历', '世界钟', '今日进度', '年度进度'] },
  { key: 'life', label: '日程与记录', subKinds: ['all', 'agenda', 'timetable', 'countdown', 'anniversary'], subLabels: ['全部', '日程', '课程表', '倒数日', '纪念日'] },
  { key: 'status', label: '天气与电量', subKinds: ['all', 'weatherLocal', 'battery'], subLabels: ['全部', '天气', '电量'] },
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
  loadPetRoomBackdrop: (wide: boolean) => Promise<PetClockSpaceFiles> = async (): Promise<PetClockSpaceFiles> => ({ backdrop: '', foreground: '' });
  loadPetBattery: () => Promise<CapBlock> = async (): Promise<CapBlock> => ({ k: 'battery' });
  loadPetTimetable: () => Promise<CapBlock> = async (): Promise<CapBlock> => ({ k: 'timetable' });
  @State private petClockRoom: PetClockSpaceFiles = { backdrop: '', foreground: '' };
  private clockRoomRequested: boolean = false;
  @State private petCourses: CapBlock = { k: 'timetable' };
  private coursesRequested: boolean = false;
  @State private petBattery: CapBlock = { k: 'battery' };
  private batteryRequested: boolean = false;
  @State tab: number = 0;
  @State groupKey: string = 'featured';
  @State subFilter: string = 'all';
  @State private searching:boolean=false;
  @State private searchText:string='';
  @State gridWidth: number = 300;
  @State creativePressed: boolean = false;
  loadPetPoses: (poses:PetPortraitPose[],shouldAbort?: () => boolean) => Promise<PetPoseAsset[]> = async (): Promise<PetPoseAsset[]> => [];
  @State private petPoses: PetPoseAsset[] = [];
  @State private petPortrait: string = '';
  @State private samplePhoto: string = '';
  @State private sampleCutout: string = '';
  @State private sampleAlbumCovers: string[] = [];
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
    this.selectGroup(this.groupKey);
    this.prepareSampleAssets();
  }

  private async prepareSampleAssets(): Promise<void> {
    const context = this.getUIContext().getHostContext();
    if (!context) return;
    const ensureRaw = async (name: string): Promise<string> => {
      const path = context.filesDir + '/' + name;
      try {
        if (!fileIo.accessSync(path)) {
          const bytes = await context.resourceManager.getRawFileContent(name);
          const file = await fileIo.open(path, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
          try { await fileIo.write(file.fd, bytes.buffer); } finally { await fileIo.close(file); }
        }
        return 'file://' + path;
      } catch (_) { return ''; }
    };
    const photo = await ensureRaw('sample-tabby.jpg');
    const cutout = await ensureRaw('sample-tabby-cutout.png');
    const album1 = await ensureRaw('sample-album-cover.jpg');
    const album2 = await ensureRaw('sample-album-cover-3.jpg');
    const album3 = await ensureRaw('sample-album-cover-2.jpg');
    const albums: string[] = [album1, album2, album3].filter((u: string): boolean => u.length > 0);
    if (this.active && (photo || cutout || albums.length > 0)) {
      this.samplePhoto = photo;
      this.sampleCutout = cutout;
      this.sampleAlbumCovers = albums;
      this.cardCache.clear();
      this.source.replace(this.items());
    }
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
    const needsPet = this.items().some((t: TemplateDefinition): boolean => isPetTemplate(t.id));
    if (this.items().some(t=>t.id==='pet-depth-clock') && !this.clockRoomRequested) {
      this.clockRoomRequested = true;
      this.loadPetRoomBackdrop(this.isWidePreview()).then((pair: PetClockSpaceFiles): void => {
        if (this.active && pair.backdrop && pair.foreground) {
          this.petClockRoom = pair;
          this.cardCache.clear();
          this.source.replace(this.items());
        }
      }).catch((): void => {});
    }
    if (this.items().some(t=>t.id==='pet-battery') && !this.batteryRequested) {
      this.batteryRequested = true;
      this.loadPetBattery().then((cap: CapBlock): void => {
        if (this.active && cap.k === 'battery') this.petBattery = cap;
      }).catch((): void => {});
    }
    if (this.items().some(t=>t.id==='pet-timetable') && !this.coursesRequested) {
      this.coursesRequested = true;
      this.loadPetTimetable().then((cap: CapBlock): void => {
        if (this.active && cap.k === 'timetable') this.petCourses = cap;
      }).catch((): void => {});
    }
    if (needsPet && !this.petPortrait && !this.portraitPending) {
      this.portraitPending = true;
      this.loadPetPortrait().then((uri: string): void => {
        if (this.active) {
          this.petPortrait = uri;
          this.requestPetPoses();
        }
      }).catch((): void => {}).finally((): void => { this.portraitPending = false; });
    } else if (needsPet && this.petPortrait) {
      this.requestPetPoses();
    }
  }

  private hasPetItems(): boolean {
    return this.items().some((t: TemplateDefinition): boolean => isPetTemplate(t.id));
  }

  private requestPetPoses(): void {
    if (this.posesPending || !this.active || !this.hasPetItems()) return;
    const items=this.items();
    const poses=Array.from(new Set<PetPortraitPose>(items.flatMap(t=>petTemplatePoses(t.id))))
      .filter(pose=>!this.petPoses.some(asset=>asset.pose===pose));
    if(!poses.length)return;
    const key=this.groupKey+'|'+this.subFilter+'|'+this.searchText;
    this.posesPending = true;
    this.loadPetPoses(poses,():boolean=>!this.active||key!==this.groupKey+'|'+this.subFilter+'|'+this.searchText)
      .then((assets:PetPoseAsset[]):void=>{if(this.active&&assets.length)this.petPoses=this.petPoses.concat(assets);})
      .catch(()=>{})
      .finally(()=>{
        this.posesPending=false;
        if(this.active&&key!==this.groupKey+'|'+this.subFilter+'|'+this.searchText)this.requestPetPoses();
      });
  }

  private isWidePreview(): boolean {
    return this.canvasAspect >= 1.5;
  }

  private columns(): number {
    if (this.isWidePreview()) return this.gridWidth >= 488 ? 3 : 2;
    return this.gridWidth >= 780 ? 4 : this.gridWidth >= 488 ? 3 : 2;
  }

  private thumbnailWidth(): number {
    return Math.max(64, Math.min(230, (this.gridWidth - (this.columns() - 1) * 12) / this.columns() - 2));
  }

  private thumbnailHeight(): number {
    return this.isWidePreview() ? this.thumbnailWidth() / 2 : this.thumbnailWidth();
  }

  private hydratePreviewCard(id: string, card: FridgeCard): void {
    const now = new Date(this.tick);
    const dayKey = (offsetDays: number): string => {
      const d = new Date(this.tick + offsetDays * 86400000);
      return d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2);
    };
    if ((DEPTH_SHOWCASE_IDS.includes(id) || id === 'mix-memory') && this.samplePhoto) {
      const el = new CanvasElement();
      el.id = id + '-sample-photo';
      el.kind = 'image';
      el.src = this.samplePhoto;
      el.depthForeground = this.sampleCutout;
      el.depthEnabled = !!this.sampleCutout;
      el.depthSourceAspect = 830 / 1280;
      el.w = 1;
      el.h = 1;
      card.elements = [el];
      if (card.template) {
        card.template.photoMode = 'photo';
        card.template.photoFraming = 'cover';
        card.template.depth = !!this.sampleCutout;
        card.template.depthGrid = '0044000000000000008f400008f60000008ffd98cfd00000007fffffff800000006fffffff400000005fffffff82000000efffffffff840000ffffffffffff50009fffffffffff80002fffffffffff80000fffffffffff400009fffffffffb000008fe88ffff10000007f804ff0000000008fc08ff0000000007840000000000';
        if (id === 'portrait-magazine') {
          card.template.photoMode = 'subject';
          card.template.photoFraming = 'auto';
          card.template.clockPosition = 'top';
          card.template.clockInk = '#F7F4EC';
          card.template.zoom = 1.24;
          card.template.offsetY = -0.06;
        } else if (id === 'portrait') {
          card.template.clockPosition = 'top';
          card.template.clockInk = '#FFFFFF';
          card.template.zoom = 1.0;
          card.template.offsetY = 0.27;
        } else if (id === 'mix-portrait') {
          card.template.clockPosition = 'top';
          card.template.clockInk = '#FFFFFF';
          card.template.zoom = 1.0;
          card.template.offsetY = 0.16;
        } else {
          card.template.zoom = 1.0;
          card.template.offsetY = 0.10;
        }
      }
    }
    for (const cap of cardCapabilities(card)) {
      if (cap.k === 'album' && (this.sampleAlbumCovers.length > 0 || this.samplePhoto)) {
        const srcs = this.sampleAlbumCovers.length > 0 ? this.sampleAlbumCovers : [this.samplePhoto];
        const catalog: AlbumCover[] = [
          { id: 'sample-album-1', cover: srcs[0], background: '', title: '海岸夜行', artist: '落日航线', tint: '#2D487B' },
          { id: 'sample-album-2', cover: srcs[1] || srcs[0], background: '', title: '林檎标本', artist: '植物志', tint: '#A6382A' },
          { id: 'sample-album-3', cover: srcs[2] || srcs[0], background: '', title: '海风邮政', artist: '岛屿电台', tint: '#2A6C7E' }
        ];
        const primaryIdx = (id === 'album-mat' || id === 'album-bento' || id === 'album-ink')
          ? 1
          : (id === 'album-fullbleed' || id === 'album-sleeve-stage')
            ? 2
            : 0;
        const ordered: AlbumCover[] = [
          catalog[primaryIdx],
          catalog[(primaryIdx + 1) % catalog.length],
          catalog[(primaryIdx + 2) % catalog.length]
        ];
        const cover = ordered[0];
        cap.albumId = cover.id;
        cap.albumCover = cover.cover;
        cap.albumBackground = cover.background;
        cap.title = cover.title;
        cap.artist = cover.artist;
        cap.readingTint = cover.tint;
        cap.albumItems = ordered;
      } else if (cap.k === 'agenda' && (!cap.events || cap.events.length === 0)) {
        const items: AgendaItem[] = [
          { id: 'e1', title: '产品视觉评审', start: this.tick + 1800000, end: this.tick + 5400000, location: '3F 工作室', allDay: false },
          { id: 'e2', title: '手冲咖啡小憩', start: this.tick + 7200000, end: this.tick + 9000000, location: '窗边吧台', allDay: false },
          { id: 'e3', title: '傍晚河滨散步', start: this.tick + 10800000, end: this.tick + 14400000, location: '滨江步道', allDay: true }
        ];
        cap.events = items;
      } else if (cap.k === 'timetable' && (!cap.courses || cap.courses.length === 0)) {
        const weekday = now.getDay() === 0 ? 7 : now.getDay();
        const monday = new Date(now.getFullYear(), now.getMonth(), now.getDate() - (weekday - 1));
        cap.semester = monday.getFullYear() + '-' + ('0' + (monday.getMonth() + 1)).slice(-2) + '-' + ('0' + monday.getDate()).slice(-2);
        const courses: CourseItem[] = [
          { id: 'c1', name: '交互设计', room: 'A-302', day: weekday, start: '08:30', end: '10:05', firstWeek: 1, lastWeek: 18, parity: 0 },
          { id: 'c2', name: '色彩构成', room: 'B-204', day: weekday, start: '10:25', end: '12:00', firstWeek: 1, lastWeek: 18, parity: 0 },
          { id: 'c3', name: '摄影实践', room: '影棚 1', day: weekday, start: '14:00', end: '15:35', firstWeek: 1, lastWeek: 18, parity: 0 },
          { id: 'c4', name: '现代建筑', room: 'C-108', day: weekday < 7 ? weekday + 1 : 1, start: '09:00', end: '10:35', firstWeek: 1, lastWeek: 18, parity: 0 }
        ];
        cap.courses = courses;
      } else if (cap.k === 'countdown') {
        cap.title = '东京休假';
        cap.date = dayKey(18);
        cap.seed = dayKey(0);
      } else if (cap.k === 'anniversary') {
        cap.title = '橘猫安家';
        cap.date = dayKey(-365);
        cap.seed = cap.date;
      } else if (cap.k === WEATHER_KIND) {
        const snap = new WeatherSnapshot();
        snap.source = 'metno';
        snap.city = '上海';
        snap.celsius = 22;
        snap.condition = '晴';
        snap.observedAt = this.tick;
        snap.fetchedAt = this.tick;
        snap.expiresAt = this.tick + 10800000;
        cap.weatherSnapshot = snap;
      } else if (cap.k === 'battery' && (cap.percent === undefined || cap.percent < 0)) {
        cap.percent = 86;
        cap.charging = false;
      }
    }
  }

  private card(id: string): FridgeCard {
    const pet = isPetTemplate(id);
    const portrait = pet ? this.petPortrait : '';
    const battery = id === 'pet-battery' ? this.petBattery : undefined;
    const courses = id === 'pet-timetable' ? this.petCourses : undefined;
    const key = id + ':' + (this.isWidePreview() ? 'wide' : 'sq') + ':' + portrait + ':' + this.samplePhoto + ':' +
      (battery ? [battery.percent, battery.charging, battery.chargeState, battery.refreshState].join('/') : '') +
      (petTemplatePoses(id).length ? ':' + this.petPoses.length : '') + (courses ? ':' + (courses.courses?.length ?? 0) : '') +
      (id === 'pet-depth-clock' ? ':' + this.petClockRoom.backdrop : '');
    let cached = this.cardCache.get(key);
    if (!cached) {
      const aspect = this.isWidePreview() ? 2 : 1;
      cached = makeTemplateCards(id, aspect, () => id, this.tick)[0];
      if (cached?.template) {
        cached.template.fill = false;
      }
      if (battery) cached.capability = JSON.parse(JSON.stringify(battery)) as CapBlock;
      if (courses && (courses.courses?.length ?? 0) > 0) cached.capability = JSON.parse(JSON.stringify(courses)) as CapBlock;
      this.hydratePreviewCard(id, cached);
      applyPetTemplatePortrait(cached, portrait, () => id + '-portrait');
      let poseId = 0;
      if (petTemplatePoses(id).length) applyPetPoseAssets(cached, this.petPoses, () => id + '-pose-' + String(poseId++));
      if (id === 'pet-depth-clock' && this.petClockRoom.backdrop && this.petClockRoom.foreground) {
        setPetClockRoomAssets(cached, this.petClockRoom);
      }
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
    const query=this.searchText.trim().toLowerCase();
    if(query){
      return CARD_TEMPLATES.filter(t=>{
        const aliases=PICKER_GROUPS.flatMap(g=>g.subKinds.includes(t.kind)?[g.label,g.subLabels[g.subKinds.indexOf(t.kind)]]:[]);
        return [t.name,t.id,t.kind,isPetTemplate(t.id)?'小贴':'',...aliases].some(label=>label.toLowerCase().includes(query));
      });
    }
    if(this.groupKey==='all')return CARD_TEMPLATES;
    if(this.groupKey==='depth')return CARD_TEMPLATES.filter(t=>DEPTH_SHOWCASE_IDS.includes(t.id));
    if(this.groupKey==='album')return CARD_TEMPLATES.filter(t=>t.kind==='album');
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

        Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}){
          SymbolGlyph($r('sys.symbol.magnifyingglass')).fontSize(18).fontColor([AppDesign.text(this.appDark)])
        }.width(44).height(44).backgroundColor(AppDesign.surface(this.appDark)).accessibilityText(this.searching?'关闭搜索':'搜索模板')
          .onClick(()=>{
            this.searching=!this.searching;this.tab=0;
            if(!this.searching){this.searchText='';this.source.replace(this.items());this.selectGroup(this.groupKey);}
          })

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
      .padding({ left: 20, right: 20 })

      if(this.searching){
        Row() {
          TextInput({text:this.searchText,placeholder:'搜索名称或用途，例如天气'})
            .height(44).width('100%').fontSize(15).fontColor(AppDesign.text(this.appDark)).backgroundColor(AppDesign.surface(this.appDark))
            .onChange((value:string)=>{
              this.searchText=value;this.source.replace(this.items());this.gridScroller.scrollToIndex(0,false);
              this.selectGroup(this.groupKey,this.subFilter);
            })
        }.width('100%').padding({ left: 20, right: 20 })
      }else{
        Scroll(){
          Row({space:8}){
            Button('自由创作',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
              .height(40).padding({left:14,right:14}).fontSize(13).fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.choiceText(this.appDark,this.tab===1))
              .backgroundColor(AppDesign.choice(this.appDark,this.tab===1))
              .accessibilityDescription(this.tab===1?'已选中':'')
              .onClick(()=>{this.tab=1;})
            ForEach(PICKER_GROUPS,(group:PickerGroup)=>{
              Button(group.label,{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
                .height(40).padding({left:13,right:13}).fontSize(13)
                .fontWeight(this.tab===0&&this.groupKey===group.key?FontWeight.Medium:FontWeight.Normal)
                .fontColor(AppDesign.choiceText(this.appDark,this.tab===0&&this.groupKey===group.key))
                .backgroundColor(AppDesign.choice(this.appDark,this.tab===0&&this.groupKey===group.key))
                .accessibilityDescription(this.tab===0&&this.groupKey===group.key?'已选中':'')
                .onClick(()=>{this.tab=0;this.selectGroup(group.key);})
            },(group:PickerGroup)=>group.key)
          }.padding({left:20,right:20,top:2,bottom:2})
        }
        .scrollable(ScrollDirection.Horizontal)
        .scrollBar(BarState.Off)
        .edgeEffect(EdgeEffect.Spring)
        .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(24) })
        .width('100%')
      }

      if(this.tab===0){
        Column({space:10}){
          if (!this.searching&&this.availableKinds().length>1) {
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
              }.padding({ left: 20, right: 20 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .edgeEffect(EdgeEffect.Spring)
            .fadingEdge(true, { fadingEdgeLength: LengthMetrics.vp(24) })
            .width('100%')
          }

          if (this.groupKey === 'pet'&&!this.searching) {
            Text('把现在的小贴带上桌面')
              .fontSize(12).fontColor(AppDesign.muted(this.appDark)).width('100%').padding({ left: 20, right: 20 })
          }

          if(this.searching&&this.items().length===0){
            Column({space:8}){
              Text('没找到匹配的模板').fontSize(17).fontColor(AppDesign.text(this.appDark))
              Text('试试用途或模板名称').fontSize(13).fontColor(AppDesign.muted(this.appDark))
            }.width('100%').layoutWeight(1).padding({ left: 20, right: 20 }).justifyContent(FlexAlign.Center)
          }else{
          Column() {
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
          }.width('100%').layoutWeight(1).padding({ left: 20, right: 20 })
          }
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
        .padding({ left: 20, right: 20 })
        .layoutWeight(1)
      }
    }
    .padding({ top: 14, bottom: 20 })
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
