import { PET_COURSE_PALETTE_NAMES } from '../model/PetTimetableScene';
import { TemplateEditorSchema, templateEditorSchema } from '../model/TemplateEditorSchema';
import { PetAppearanceArtwork, followsPetSpace, replacePetArtwork } from '../model/PetAppearanceProjection';
import { isPetClockRoomElement, PetClockSpaceFiles, setPetClockRoomAssets } from '../model/PetAppearanceProjection';
import { isPetTemplate } from '../model/CardTemplate';
import { SecondaryMenu } from './SecondaryMenu';
import { HdsNavigation, HdsNavigationTitleMode, IconStyleMode, TextStyleMode } from '@kit.UIDesignKit';
import { SpaceCollection, CollectedObject } from '../model/SpaceCollection';
import { AlbumSettings } from './AlbumSettings';
import { albumLibrary, activeAlbum, selectAlbum } from '../model/AlbumRotation';
import { bindMaterialPhoto, bindMaterialAlbum, filterMaterialAssets } from '../model/MaterialBinding';
import { FrameCallback, SymbolGlyphModifier, curves } from '@kit.ArkUI';
import { SceneRect } from '../model/SceneLayout';
import { motionFrameRate } from '../model/MotionPolicy';
import { CUSTOMIZER_ENTER_DURATION, CUSTOMIZER_EXIT_DURATION, customizerEntrancePose } from '../model/CustomizerTransition';
import { toggleTemplateCanvasFill } from '../model/TemplateCanvasPlacement';
import { constrainTemplatePhotoCover } from '../model/TemplatePhotoCover';
import { readPhotoSamples } from '../model/TemplatePhotoAnalysis';
import { common } from '@kit.AbilityKit';
import { FridgeState, FridgeCard, CanvasElement, CapBlock, ElementBox, AlbumCover, CanvasBackground, normalizeBackground } from '../model/CardSchema';
import { CARD_TEMPLATES, ADAPTIVE_ALBUM_IDS, TemplateDefinition, templateDefinition } from '../model/CardTemplate';
import { compositionDefinition } from '../model/CompositionCatalog';
import { makeTemplateCards } from '../model/TemplateFactory';
import { cardCapabilities, replaceCardCapability, migrateTemplateCard } from '../model/TemplateSources';
import { capabilityDescriptor } from '../model/CapabilityCatalog';
import { templateColors, templateContrastInk } from '../model/TemplateScene';
import { templateActionZones, applyTemplateAction, TemplateActionZone, civilDateKey } from '../model/TemplateActions';
import { cardViewSnapshot } from '../model/CardViewSnapshot';
import { PhotoCameraGesture, PhotoGesturePoint, isDepthClockTemplate, isDepthSubjectTemplate, photoControlRegion, photoCompositionViewport, encodeDepthGrid, recommendPhotoClock, autoFramePhotoDepth, PhotoSamples, photoClockDepthAllowed } from '../model/TemplatePhotoComposition';
import { CardFace } from './CardFace';
import { CapabilitySettings } from './CapabilitySettings';
import { TimeCapabilitySettings } from './TimeCapabilitySettings';
import { WeatherSettings } from './WeatherSettings';
import { WEATHER_KIND, WeatherSnapshot, decodeWeatherSnapshot } from '../model/WeatherData';
import { SettingsSegmented } from './SettingsSegmented';
import { ColorSetting } from './ColorSetting';
import { MaterialAssets, MaterialAsset } from '../model/MaterialAssets';
import { MinutePulse } from '../model/MinutePulse';
import { AppDesign } from '../model/AppDesign';
import { sheetBackground } from '../model/ChromeMaterial';
import { navigationChrome } from '../model/NavigationChrome';
import { menuBackground, immersiveChrome } from '../model/ChromeMaterial';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';

const SPATIAL_CROSS_IDS: string[] = ['portrait-magazine', 'portrait', 'anniversary-zine', 'anniversary-photo', 'mix-portrait', 'mix-memory'];

class CustomizerFrame extends FrameCallback {
  private action: () => void;
  constructor(action: () => void) { super(); this.action = action; }
  onFrame(): void { this.action(); }
}

@Component
export struct CardCustomizer {
  @Prop appDark: boolean = false;
  @Prop initialCard: FridgeCard = new FridgeCard();
  @Prop initialDocument: FridgeState = new FridgeState();
  @Prop libraryMode: boolean = false;
  @Prop libraryPurpose: string = 'image';
  @Prop libraryExpanded: boolean = true;
  @Prop libraryOriginX: number = 320;
  @Prop libraryOriginY: number = 68;
  @Prop animateEntrance: boolean = false;
  @Prop entranceOrigin: SceneRect = new SceneRect();
  @Prop returnOrigin: SceneRect = new SceneRect();
  @Prop @Watch('requestExit') exitRequest: number = 0;
  onExitStart: () => void = () => {};
  @State exitRunning: boolean = false;
  private previewRect: SceneRect = new SceneRect();
  onEntranceStart: () => void = () => {};
  onEntranceEnd: () => void = () => {};
  @State entranceX: number = 0;
  @State entranceY: number = 0;
  @State entranceScale: number = 1;
  @State entranceAngle: number = 0;
  @State entranceChrome: number = 1;
  @State entranceVisible: boolean = true;
  @State entranceRunning: boolean = false;
  private entranceMeasured: boolean = false;
  private entranceGeneration: number = 0;
  @Prop viewportW: number = 390;
  @Prop viewportH: number = 844;
  @Prop safeTop: number = 32;
  @Prop safeBottom: number = 24;
  onDone: (card: FridgeCard) => void = () => {};
  onCancel: () => void = () => {};
  onWeatherChanged: () => void = () => {};
  onPickObject: (card: FridgeCard) => void = () => {};
  @State objectLibrary: boolean = false;
  @State collectedObjects: CollectedObject[] = [];
  @State objectError: string = '';
  private objects: SpaceCollection = new SpaceCollection();
  onPick: (asset: MaterialAsset, subject: boolean) => void = () => {};
  @State ready: boolean = false;
  @State assetsReady: boolean = false;
  @State private selectingAssets: boolean = false;
  @State private selectedAssets: string[] = [];
  @State busy: boolean = false;
  @State error: string = '';
  @StorageProp('fridgeWeatherDisplayV1') private cachedWeather: string = '';
  @State face: FridgeCard = new FridgeCard();
  @State document: FridgeState = new FridgeState();
  @State assets: MaterialAsset[] = [];
  @State assetFilter: string = '全部';
  @State editTab: number = 0;
  @State sheet: boolean = false;
  @State sheetType: string = '';
  @State contentIndex: number = 0;
  @State toneIndex: number = 0;
  @State subjectMaterial: boolean = false;
  @State extractingSubject: boolean = false;
  @State donePressed: boolean = false;
  @State tick: number = Math.floor(Date.now() / 60000) * 60000;
  private context: common.UIAbilityContext | null = null;
  private library: MaterialAssets = new MaterialAssets();
  private camera: PhotoCameraGesture = new PhotoCameraGesture();
  private libraryScroller: Scroller = new Scroller();
  private materialTarget: string = 'library';
  private materialCapabilityIndex: number = 0;
  private materialReturnSheet: string = '';
  private materialOwner: string = '';
  private screen: string = 'edit';
  private minutePulse: MinutePulse = new MinutePulse(() => { if (this.alive) this.tick = Math.floor(Date.now() / 60000) * 60000; });
  private repaintTimer: number = -1;
  private alive: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.entranceRunning = this.animateEntrance && !this.libraryMode;
    this.entranceChrome = this.entranceRunning ? 0 : 1;
    this.entranceVisible = !this.entranceRunning;
    this.initialize();
    if (this.face.template?.id === 'pet-depth-clock' && this.face.template.petBackdrop === 'space' &&
      !this.face.elements.some(isPetClockRoomElement)) this.togglePetBackdrop(true);
    this.minutePulse.start();
  }

  aboutToDisappear(): void {
    this.entranceGeneration++;
    this.alive = false;
    this.screen = 'closed';
    this.minutePulse.stop();
    if (this.repaintTimer >= 0) { clearTimeout(this.repaintTimer); this.repaintTimer = -1; }
  }

  /** Live WYSIWYG thumbnail carrying the user's real photo, cutout, album cover, and capability data! */
  private liveVariantCard(id: string): FridgeCard {
    const clone = cardViewSnapshot(this.face);
    if (!clone.template) {
      const fresh = makeTemplateCards(id, this.face.w / Math.max(1, this.face.h), () => id, this.tick)[0];
      return fresh ?? new FridgeCard();
    }
    migrateTemplateCard(clone, id, this.tick);
    clone.w = this.face.w >= this.face.h * 1.5 ? 240 : 200;
    clone.h = this.face.w >= this.face.h * 1.5 ? 120 : 200;
    return clone;
  }

  private async initialize(): Promise<void> {
    this.context = this.getUIContext().getHostContext() as common.UIAbilityContext;
    this.face = cardViewSnapshot(this.initialCard);
    this.document = JSON.parse(JSON.stringify(this.initialDocument)) as FridgeState;
    if (this.supportsDepthSubject() && !this.currentPhoto()?.src && this.face.template && this.face.template.id !== 'anniversary-zine') {
      this.face.template.photoMode = 'photo';
      this.face.template.photoFraming = 'cover';
    }
    if (this.libraryMode && this.libraryPurpose === 'all') this.loadObjects();
    this.ready = true;
    if (this.libraryMode && this.libraryPurpose === 'album') this.assetFilter = '专辑';
    await this.loadAssets();
  }

  private async loadAssets(): Promise<void> {
    if (!this.context) return;
    this.error = '';
    try {
      await this.library.init(this.context);
      if (!this.alive) return;
      let dirty = false;
      for (const card of this.document.cards) {
        for (const el of card.elements) { if (el.kind === 'image' && el.src && this.library.remember(el, false)) dirty = true; }
        for (const cap of cardCapabilities(card)) { if (this.library.rememberAlbums(cap, false)) dirty = true; }
      }
      const photo = this.currentPhoto();
      if (photo?.src && this.library.remember(photo, false)) dirty = true;
      if (dirty) this.library.flushAsync().catch(() => {});
      this.assets = this.library.items.slice();
      this.assetsReady = true;
      const asset = this.library.match(photo?.src ?? '');
      this.toneIndex = Math.max(0, asset?.tones.indexOf(photo?.src ?? '') ?? 0);
      if (photo?.depthForeground && this.face.template && !this.face.template.depthGrid) {
        const samples = await readPhotoSamples(photo.depthForeground);
        if (this.alive && samples.width > 0 && this.face.template) {
          this.face.template.depthGrid = encodeDepthGrid(samples);
          constrainTemplatePhotoCover(this.face);
          this.publishFace();
        }
      }
    } catch (e) {
      this.error = (e as Error).message;
      this.toast('素材库读取失败，请重试');
    }
  }

  private measureEntrance(area: Area): void {
    if (Number(area.width) <= 0 || Number(area.height) <= 0 || this.exitRunning) return;
    const target = new SceneRect();
    target.x = Number(area.globalPosition.x);
    target.y = Number(area.globalPosition.y);
    target.w = Number(area.width);
    target.h = Number(area.height);
    this.previewRect = target;
    if (!this.entranceRunning || this.entranceMeasured) return;
    this.entranceMeasured = true;
    const pose = customizerEntrancePose(this.entranceOrigin, target), generation = ++this.entranceGeneration;
    this.entranceX = pose.x;
    this.entranceY = pose.y;
    this.entranceScale = pose.scale;
    this.entranceAngle = pose.angle;
    this.getUIContext().postFrameCallback(new CustomizerFrame(() => {
      if (!this.alive || generation !== this.entranceGeneration) return;
      this.entranceVisible = true;
      this.onEntranceStart();
      this.getUIContext().postFrameCallback(new CustomizerFrame(() => {
        if (!this.alive || generation !== this.entranceGeneration) return;
        this.getUIContext().animateTo({
          duration: CUSTOMIZER_ENTER_DURATION,
          curve: Curve.Friction,
          expectedFrameRateRange: motionFrameRate(),
          onFinish: () => {
            if (!this.alive || generation !== this.entranceGeneration) return;
            this.entranceRunning = false;
            this.onEntranceEnd();
          }
        }, () => {
          this.entranceX = 0;
          this.entranceY = 0;
          this.entranceScale = 1;
          this.entranceAngle = 0;
          this.entranceChrome = 1;
        });
      }));
    }));
  }

  private toast(message: string): void {
    if (this.alive) this.getUIContext().getPromptAction().showToast({ message: message });
  }

  private publishFace(): void {
    if (this.repaintTimer >= 0) { clearTimeout(this.repaintTimer); this.repaintTimer = -1; }
    this.face = cardViewSnapshot(this.face);
  }

  private schedulePublishFace(): void {
    if (this.repaintTimer >= 0) return;
    this.repaintTimer = setTimeout(() => {
      this.repaintTimer = -1;
      if (this.alive) this.face = cardViewSnapshot(this.face);
    }, 16);
  }

  private requestExit(): void {
    if (this.sheet) { this.closeSheet(); return; }
    this.cancelFace();
  }

  private exitFace(save: boolean): void {
    if (this.entranceRunning || this.exitRunning || this.busy || !this.alive) return;
    if (this.repaintTimer >= 0) this.publishFace();
    const next = cardViewSnapshot(this.face);
    if (!this.animateEntrance || this.libraryMode || this.previewRect.w <= 0) {
      if (save) this.onDone(next); else this.onCancel();
      return;
    }
    this.exitRunning = true;
    this.screen = 'leaving';
    this.sheet = false;
    if (!save) this.face = cardViewSnapshot(this.initialCard);
    const pose = customizerEntrancePose(this.returnOrigin, this.previewRect), generation = ++this.entranceGeneration;
    this.onExitStart();
    this.getUIContext().animateTo({
      duration: CUSTOMIZER_EXIT_DURATION,
      curve: Curve.Friction,
      expectedFrameRateRange: motionFrameRate(),
      onFinish: () => {
        if (!this.alive || generation !== this.entranceGeneration) return;
        if (save) this.onDone(next); else this.onCancel();
      }
    }, () => {
      this.entranceX = pose.x;
      this.entranceY = pose.y;
      this.entranceScale = pose.scale;
      this.entranceAngle = pose.angle;
      this.entranceChrome = 0;
    });
  }

  private finishFace(): void { this.exitFace(true); }
  private cancelFace(): void { this.exitFace(false); }

  private materialAlbum(): boolean {
    return this.materialTarget === 'album' || this.libraryMode && this.libraryPurpose === 'album';
  }

  private materialFilters(): string[] {
    return this.libraryMode && this.libraryPurpose !== 'album' ? ['全部', '照片', '抠图', '专辑'] : this.materialAlbum() ? ['专辑'] : ['照片', '抠图'];
  }

  private openMaterials(target: string, index: number = 0): void {
    if (this.busy) return;
    this.materialReturnSheet = this.sheet ? this.sheetType : '';
    this.materialTarget = target;
    this.materialCapabilityIndex = index;
    this.materialOwner = this.face.id;
    this.subjectMaterial = false;
    this.assetFilter = target === 'album' ? '专辑' : '照片';
    this.sheetType = 'materials';
    this.sheet = true;
  }

  private closeSheet(): void {
    if (this.busy) return;
    if (this.sheetType === 'materials' && this.materialReturnSheet) {
      this.sheetType = this.materialReturnSheet;
      this.materialReturnSheet = '';
      return;
    }
    this.sheet = false;
    this.materialReturnSheet = '';
  }

  private async useMaterial(item: MaterialAsset): Promise<void> {
    if (this.busy || !this.assetsReady) return;
    if (this.libraryMode) {
      this.contentIndex = this.assets.findIndex((a: MaterialAsset): boolean => a.id === item.id);
      this.sheetType = 'asset';
      this.sheet = true;
      return;
    }
    if (this.materialOwner !== this.face.id) return;
    const owner = this.face.id, target = this.materialTarget, index = this.materialCapabilityIndex;
    if (target === 'album') {
      this.busy = true;
      try {
        await this.library.prepareAlbum(item);
        if (!this.alive || this.screen !== 'edit' || this.face.id !== owner || this.materialTarget !== target) return;
        if (!bindMaterialAlbum(this.face, index, item)) { this.toast('最多添加 12 张封面'); return; }
        if (this.face.capability?.k === 'album') {
          this.face.capability.albumRotationMinutes = 0;
          const coverUri = item.albumCover || item.original;
          this.face.capability.albumItems = (this.face.capability.albumItems ?? []).filter((a: AlbumCover): boolean => a.cover === coverUri);
        }
      } catch (e) { this.toast((e as Error).message); return; } finally { if (this.alive) this.busy = false; }
    } else {
      this.attachPhoto(this.face, item, false);
      this.toneIndex = 0;
      this.camera.reset();
      this.smartClock();
    }
    this.assets = this.library.items.slice();
    this.publishFace();
    this.closeSheet();
  }

  private async confirmLibraryAsset(): Promise<void> {
    const item = this.assets[this.contentIndex];
    if (!item || this.busy) return;
    this.busy = true;
    try {
      if (this.libraryPurpose === 'album') await this.library.prepareAlbum(item);
      if (!this.alive) return;
      this.sheet = false;
      this.onPick(item, this.libraryPurpose !== 'album' && this.subjectMaterial);
    } catch (e) { this.toast((e as Error).message); } finally { if (this.alive) this.busy = false; }
  }

  private label(card: FridgeCard): string {
    return templateDefinition(card.template?.id ?? '')?.name
      ?? (card.capability ? capabilityDescriptor(card.capability.k).name : card.elements.some((e: CanvasElement): boolean => e.kind === 'image') ? '照片贴纸' : '文字贴纸');
  }

  private currentPhoto(): CanvasElement | undefined {
    return this.face.elements.find((e: CanvasElement): boolean => e.kind === 'image');
  }

  private photoTemplate(): boolean {
    return isDepthSubjectTemplate(this.face.template?.id ?? '');
  }

  private depthClockTemplate(): boolean {
    return isDepthClockTemplate(this.face.template?.id ?? '');
  }

  private supportsDepthSubject(): boolean {
    return isDepthSubjectTemplate(this.face.template?.id ?? '');
  }

  private supportsPhotoCamera(): boolean {
    return isDepthSubjectTemplate(this.face.template?.id ?? '');
  }

  private isAdaptiveAlbum(): boolean {
    return ADAPTIVE_ALBUM_IDS.includes(this.face.template?.id ?? '');
  }

  private editableCapabilities(): CapBlock[] {
    return cardCapabilities(this.face).filter((c: CapBlock): boolean =>
      ['countdown', 'anniversary', 'worldclock', 'timetable', 'agenda', 'album', WEATHER_KIND].includes(c.k)
      || (this.face.template?.id === 'clock-bezel' && c.k === 'clock')
    );
  }

  private contentAvailable(): boolean {
    const tid = this.face.template?.id ?? '';
    return tid === 'pet-depth-clock' || tid === 'pet-weather' || tid === 'pet-countdown' || tid === 'pet-timetable'
      || (!this.face.template && this.face.elements.length > 0)
      || this.photoTemplate()
      || tid === 'clock-bezel'
      || this.editableCapabilities().length > 0;
  }

  private editorSchema(): TemplateEditorSchema {
    return templateEditorSchema(this.face);
  }

  private contentTabLabel(): string {
    return this.editorSchema().contentTabLabel;
  }

  private editorTabKinds(): string[] {
    if (!this.face.template) {
      return this.contentAvailable() ? ['shape', 'color', 'content'] : ['shape', 'color'];
    }
    const schema = this.editorSchema();
    const hasColor = schema.supportsPalette || schema.supportsPaper || schema.supportsInk || schema.supportsFilmTone;
    const kinds: string[] = this.contentAvailable() ? ['content'] : [];
    if (hasColor || !kinds.length) kinds.push('color');
    return kinds;
  }

  private editorTabLabels(): string[] {
    if (!this.face.template) {
      return this.contentAvailable() ? ['外形', '材质', '内容'] : ['外形', '材质'];
    }
    const colorLabel = this.photoTemplate() ? '色调' : '色彩';
    return this.editorTabKinds().map((kind: string): string => kind === 'content' ? this.contentTabLabel() : colorLabel);
  }

  private activeTabKind(): string {
    const kinds = this.editorTabKinds();
    return kinds[Math.min(Math.max(0, this.editTab), kinds.length - 1)] ?? 'color';
  }

  private selectTabKind(kind: string): void {
    const idx = this.editorTabKinds().indexOf(kind);
    if (idx >= 0) this.editTab = idx;
  }

  loadPetAppearance: (id: string) => Promise<PetAppearanceArtwork> = async (): Promise<PetAppearanceArtwork> => new PetAppearanceArtwork();
  loadPetRoomBackdrop: (wide: boolean) => Promise<PetClockSpaceFiles> = async (): Promise<PetClockSpaceFiles> => ({ backdrop: '', foreground: '' });

  private async togglePetBackdrop(useSpace: boolean): Promise<void> {
    if (this.busy || !this.face.template || this.face.template.id !== 'pet-depth-clock') return;
    if (!useSpace) {
      this.face.template.petBackdrop = undefined;
      this.face.elements = this.face.elements.filter((e: CanvasElement): boolean => !isPetClockRoomElement(e));
      this.publishFace();
      return;
    }
    const owner = this.face.id;
    const wide = this.face.w / Math.max(1, this.face.h) >= 1.5;
    this.busy = true;
    try {
      const files = await this.loadPetRoomBackdrop(wide);
      if (!this.alive || owner !== this.face.id || this.face.template?.id !== 'pet-depth-clock') return;
      if (!files.backdrop || !files.foreground) { this.toast('暂时无法生成小贴空间场景'); return; }
      this.face.template.petBackdrop = 'space';
      setPetClockRoomAssets(this.face, files);
      this.publishFace();
    } catch (_) {
      if (this.alive) this.toast('暂时无法生成小贴空间场景');
    } finally {
      if (this.alive) this.busy = false;
    }
  }

  private async followSpacePet(): Promise<void> {
    if (this.busy || !this.face.template || !isPetTemplate(this.face.template.id)) return;
    const owner = this.face.id, id = this.face.template.id;
    this.busy = true;
    try {
      const art = await this.loadPetAppearance(id);
      if (!this.alive || owner !== this.face.id || this.face.template?.id !== id) return;
      if (!art.portrait) { this.toast('暂时无法读取小贴形象'); return; }
      this.face.template.petAppearance = 'space';
      replacePetArtwork(this.face, art);
      this.publishFace();
    } catch (_) { if (this.alive) this.toast('暂时无法读取小贴形象'); }
    finally { if (this.alive) this.busy = false; }
  }

  private directImportFacePhoto(): void {
    if (this.busy || !this.assetsReady) return;
    this.materialReturnSheet = '';
    this.materialTarget = 'face';
    this.materialCapabilityIndex = 0;
    this.materialOwner = this.face.id;
    this.subjectMaterial = false;
    this.importPhoto();
  }

  private directImportAlbumCover(): void {
    if (this.busy || !this.assetsReady) return;
    this.materialReturnSheet = '';
    this.materialTarget = 'album';
    this.materialCapabilityIndex = 0;
    this.materialOwner = this.face.id;
    this.subjectMaterial = false;
    this.importPhoto();
  }

  private toggleFillInCustomizer(): void {
    if (!this.face.template) return;
    toggleTemplateCanvasFill(this.face, this.document.canvasAspect || 1);
    this.camera.reset();
    this.clampPhoto();
    if (this.depthClockTemplate() && this.face.template.clockAuto) this.smartClock();
    this.publishFace();
  }

  private faceWithLiveWeather(card: FridgeCard): FridgeCard {
    if (card.capability?.k !== WEATHER_KIND || card.capability.weatherSnapshot || !this.cachedWeather) return card;
    try {
      const snap = decodeWeatherSnapshot(JSON.parse(this.cachedWeather) as WeatherSnapshot);
      if (!snap) return card;
      const copy = cardViewSnapshot(card);
      if (copy.capability) copy.capability.weatherSnapshot = snap;
      return copy;
    } catch (_) {
      return card;
    }
  }

  private previewTemplateBackground(): CanvasBackground {
    const bg = normalizeBackground(this.document.background);
    if (this.face.template?.fill) {
      bg.mode = 'solid';
      bg.color = templateColors(this.faceWithLiveWeather(this.face), this.tick)[0];
      bg.src = '';
    }
    return bg;
  }

  private albumLibraryAssets(): MaterialAsset[] {
    return this.assets.filter((a: MaterialAsset): boolean => a.category === '专辑' || !!a.albumCover);
  }

  private async applyFullAlbumLibraryRotation(minutes: number): Promise<void> {
    const cap = this.face.capability;
    if (!cap || cap.k !== 'album' || this.busy) return;
    const albums = this.albumLibraryAssets();
    if (albums.length < 2) {
      this.toast('请先在专辑库中添加至少两张专辑');
      return;
    }
    this.busy = true;
    try {
      const covers: AlbumCover[] = [];
      for (const item of albums.slice(0, 12)) {
        await this.library.prepareAlbum(item);
        if (!this.alive) return;
        covers.push({
          id: item.id,
          cover: item.albumCover || item.original,
          background: item.albumBackground || item.albumCover || item.original,
          title: item.albumTitle || '',
          artist: item.albumArtist || '',
          tint: item.albumTint || '',
          edges: item.albumEdges
        });
      }
      this.assets = this.library.items.slice();
      const currentId = activeAlbum(cap, this.tick).id;
      const picked = covers.find((c: AlbumCover): boolean => c.id === currentId) ?? covers[0];
      const next = selectAlbum(JSON.parse(JSON.stringify(cap)) as CapBlock, picked);
      next.albumItems = covers;
      next.albumRotationMinutes = minutes;
      next.albumRotationStart = Date.now();
      next.readingTint = picked.tint || next.readingTint;
      this.setCap(next, 0);
    } catch (e) {
      if (this.alive) this.toast((e as Error).message);
    } finally {
      if (this.alive) this.busy = false;
    }
  }

  private attachPhoto(card: FridgeCard, item: MaterialAsset, subject: boolean): void {
    bindMaterialPhoto(card, item, subject);
    if (card.template && card.template.id === 'anniversary-zine' && item.subject) {
      card.template.photoMode = 'subject';
      card.template.photoFraming = 'fit';
    }
    constrainTemplatePhotoCover(card);
    if (this.supportsDepthSubject()) {
      this.selectTabKind('content');
      if (!item.subject) {
        this.autoExtractSubject(item.id);
      }
    }
  }

  /** Race-safe automatic cutout: matches asset identity even if the user switched film tones while extracting! */
  private async autoExtractSubject(assetId: string): Promise<void> {
    if (this.extractingSubject || !this.alive) return;
    const owner = this.face.id;
    if (!this.currentPhoto()?.src) return;
    this.extractingSubject = true;
    try {
      await this.library.cutout(assetId);
      const item = this.library.items.find((a: MaterialAsset): boolean => a.id === assetId);
      const curPhoto = this.currentPhoto();
      const curAsset = this.library.match(curPhoto?.src ?? '');
      if (!this.alive || this.screen !== 'edit' || this.face.id !== owner || !curPhoto || curAsset?.id !== assetId || !item?.subject) return;
      curPhoto.depthForeground = item.subject;
      curPhoto.depthCrop = JSON.parse(JSON.stringify(item.crop)) as ElementBox;
      curPhoto.depthSourceAspect = item.aspect;
      curPhoto.depthEnabled = true;
      if (this.face.template) {
        this.face.template.depth = true;
        if (this.face.template.id === 'anniversary-zine') {
          this.face.template.photoMode = 'subject';
          this.face.template.photoFraming = 'fit';
        }
      }
      if (this.toneIndex > 0) {
        const refreshedTone = await this.library.tone(item, this.toneIndex);
        if (this.alive && this.face.id === owner && this.currentPhoto() === curPhoto) {
          curPhoto.src = refreshedTone;
        }
      }
      this.assets = this.library.items.slice();
      this.publishFace();
      await this.smartClock();
    } catch (_) {
    } finally {
      this.extractingSubject = false;
    }
  }

  private async extractCurrentPhoto(): Promise<void> {
    const item = this.library.match(this.currentPhoto()?.src ?? '');
    if (!item || this.busy || this.extractingSubject) return;
    await this.autoExtractSubject(item.id);
    if (this.alive && !this.currentPhoto()?.depthForeground) {
      this.toast('未识别到清晰前景主体');
    }
  }

  private async suggestClock(card: FridgeCard): Promise<void> {
    const photo = card.elements.find((e: CanvasElement): boolean => e.kind === 'image'), t = card.template;
    if (!photo || !t || !isDepthSubjectTemplate(t.id)) return;
    try {
      constrainTemplatePhotoCover(card);
      const subject = photo.depthForeground ? await readPhotoSamples(photo.depthForeground) : new PhotoSamples();
      const original = await readPhotoSamples(photo.src);
      if (subject.width > 0) t.depthGrid = encodeDepthGrid(subject);
      if (isDepthClockTemplate(t.id)) {
        t.depth = !!photo.depthForeground;
        t.clockAuto = true;
        t.clockPosition = 'top';
        if (photo.depthForeground && autoFramePhotoDepth(card)) {
          const choice = recommendPhotoClock(card, subject, original, templateColors(card)[0]);
          t.clockInk = choice.ink || '#FFFFFF';
        } else {
          const choice = recommendPhotoClock(card, subject, original, templateColors(card)[0]);
          t.clockPosition = choice.position;
          t.clockInk = choice.ink;
        }
      } else {
        t.depth = !!photo.depthForeground;
        if (photo.depthForeground && t.photoMode === 'photo') autoFramePhotoDepth(card);
      }
    } catch (_) {
      if (isDepthClockTemplate(t.id)) t.clockPosition = 'top';
      t.clockInk = '#FFFFFF';
      t.depth = !!photo.depthForeground;
    }
  }

  private async smartClock(): Promise<void> {
    const id = this.face.id, before = JSON.stringify(this.face), next = cardViewSnapshot(this.face);
    await this.suggestClock(next);
    if (this.screen === 'edit' && this.face.id === id && JSON.stringify(this.face) === before) {
      this.face = next;
      this.publishFace();
    }
  }

  private async importPhoto(): Promise<void> {
    if (this.busy || !this.assetsReady) return;
    this.busy = true;
    const target = this.materialTarget, owner = this.materialOwner;
    try {
      const item = await this.library.importPhoto();
      if (!this.alive) return;
      const autoAlbum = this.assetFilter === '专辑' || this.materialAlbum();
      if (item && autoAlbum) {
        await this.library.prepareAlbum(item);
        if (!this.alive) return;
      }
      this.assets = this.library.items.slice();
      this.busy = false;
      if (item && target === this.materialTarget && owner === this.materialOwner) {
        if (this.libraryMode) {
          if (autoAlbum) this.assetFilter = '专辑';
          else this.assetFilter = this.libraryPurpose === 'album' ? '专辑' : '全部';
          this.useMaterial(item);
        } else if (target !== 'library') {
          await this.useMaterial(item);
        }
      }
    } catch (e) { this.toast((e as Error).message); } finally { if (this.alive) this.busy = false; }
  }

  private async extract(): Promise<void> {
    if (this.busy) return;
    const asset = this.assets[this.contentIndex];
    if (!asset) return;
    this.busy = true;
    try {
      await this.library.cutout(asset.id);
      this.assets = this.library.items.slice();
      this.toast('主体已存入素材库');
    } catch (e) { this.toast((e as Error).message); } finally { if (this.alive) this.busy = false; }
  }

  private async tone(index: number): Promise<void> {
    const photo = this.currentPhoto(), asset = this.library.match(photo?.src ?? '');
    if (!photo || !asset || this.busy) return;
    const id = this.face.id;
    this.busy = true;
    try {
      const src = await this.library.tone(asset, index);
      if (this.screen === 'edit' && this.face.id === id && this.library.match(this.currentPhoto()?.src ?? '')?.id === asset.id) {
        this.currentPhoto()!.src = src;
        this.toneIndex = index;
        this.publishFace();
      }
    } catch (e) { this.toast((e as Error).message); } finally { if (this.alive) this.busy = false; }
  }

  private variants(): TemplateDefinition[] {
    return [];
  }

  private changeDesign(id: string): void {
    if (!this.face.template || id === this.face.template.id) return;
    migrateTemplateCard(this.face, id, this.tick);
    this.camera.reset();
    this.clampPhoto();
    if (this.editTab >= this.editorTabKinds().length) this.editTab = 0;
    this.publishFace();
    if (isDepthSubjectTemplate(id) && !!this.currentPhoto()?.src) this.smartClock();
  }

  private setCap(cap: CapBlock, index: number): void {
    const old = cardCapabilities(this.face)[index];
    if (old) { replaceCardCapability(this.face, old, cap); this.publishFace(); }
  }

  private setText(txt: string): void {
    const text = this.face.elements.find((e: CanvasElement): boolean => e.kind === 'text');
    if (text) { text.text = txt; this.publishFace(); }
  }

  /** Spatial mode index: 0 = 穿插景深 (photo+depth), 1 = 纯享原图 (photo, no depth), 2 = 透明抠像 (subject only) */
  private spatialModeIndex(): number {
    const t = this.face.template;
    if (!t) return 0;
    if (t.photoMode !== 'photo') return 2;
    return t.depth !== false ? 0 : 1;
  }

  /** NEVER wipes zoom / offsetX / offsetY when toggling between spatial depth, original wallpaper, and cutout! */
  private setSpatialMode(idx: number): void {
    const t = this.face.template;
    if (!t) return;
    const hasSub = !!this.currentPhoto()?.depthForeground;
    if (idx === 2 && !hasSub) return;
    this.camera.reset();
    if (idx === 2) {
      t.photoMode = 'subject';
      t.photoFraming = 'fit';
      t.depth = true;
    } else if (idx === 1) {
      t.photoMode = 'photo';
      t.photoFraming = 'cover';
      t.depth = false;
      this.clampPhoto();
    } else {
      t.photoMode = 'photo';
      t.photoFraming = 'cover';
      t.depth = true;
      this.clampPhoto();
    }
    this.publishFace();
  }

  private clampPhoto(): void {
    constrainTemplatePhotoCover(this.face);
  }

  /** Pure, predictable camera gesture: pan & two-finger anchored zoom without hijacking taps to jump the clock! */
  private photoTouch(event: TouchEvent): void {
    if (!this.supportsPhotoCamera() || !this.currentPhoto()?.src || !this.face.template) return;
    event.stopPropagation();
    const t = this.face.template;
    if (event.type === TouchType.Cancel) { this.camera.reset(); return; }
    const excluded = event.type === TouchType.Up ? event.changedTouches.map((p: TouchObject): number => p.id) : [];
    const scaleFactor = this.faceWidth() / Math.max(1, this.face.w);
    const viewport = photoCompositionViewport(this.face, scaleFactor);
    const points: PhotoGesturePoint[] = event.touches.filter((p: TouchObject): boolean => !excluded.includes(p.id))
      .map((p: TouchObject): PhotoGesturePoint => ({ id: p.id, x: (p.x - viewport.offsetX) / viewport.unit, y: (p.y - viewport.offsetY) / viewport.unit }));
    const pose = this.camera.update(points, t, photoControlRegion(this.face));
    t.zoom = pose.zoom;
    t.offsetX = pose.offsetX;
    t.offsetY = pose.offsetY;
    this.clampPhoto();
    if (event.type === TouchType.Up) this.publishFace();
    else this.schedulePublishFace();
  }

  private pickCapabilityDate(cap: CapBlock, index: number): void {
    const raw = cap.date ?? '';
    const parsed = new Date(raw + 'T12:00:00');
    const selectedDate = isNaN(parsed.getTime()) ? new Date() : parsed;
    this.getUIContext().showDatePickerDialog({
      selected: selectedDate,
      onAccept: (res: DatePickerResult) => {
        if (res.year === undefined || res.month === undefined || res.day === undefined) return;
        const formatted = res.year + '-' + ('0' + (res.month + 1)).slice(-2) + '-' + ('0' + res.day).slice(-2);
        const next = JSON.parse(JSON.stringify(cap)) as CapBlock;
        next.date = formatted;
        if (next.k === 'countdown') {
          next.seed = civilDateKey(Date.now());
        } else if (!next.seed) {
          next.seed = formatted;
        }
        this.setCap(next, index);
      }
    });
  }

  private reuseDocumentTimetable(index: number): void {
    let found: CapBlock | undefined = undefined;
    for (const c of this.document.cards) {
      for (const cp of cardCapabilities(c)) {
        if (cp.k === 'timetable' && (cp.courses ?? []).length > 0) {
          found = cp;
          break;
        }
      }
      if (found) break;
    }
    if (!found) {
      this.toast('当前画布暂无已录课程，请点击“从教务系统导入课表”');
      return;
    }
    const target = cardCapabilities(this.face)[index];
    if (!target) return;
    const next = JSON.parse(JSON.stringify(target)) as CapBlock;
    next.semester = found.semester;
    next.courses = JSON.parse(JSON.stringify(found.courses ?? []));
    next.holidayDates = JSON.parse(JSON.stringify(found.holidayDates ?? []));
    next.teachingDays = JSON.parse(JSON.stringify(found.teachingDays ?? []));
    next.courseChanges = JSON.parse(JSON.stringify(found.courseChanges ?? []));
    this.setCap(next, index);
    this.toast('已同步复用课表（' + (next.courses ?? []).length + ' 门）');
  }

  private paletteName(index: number): string {
    if (this.face.template?.id === 'pet-timetable') return PET_COURSE_PALETTE_NAMES[index];
    return this.isAdaptiveAlbum() ? ['封面主色', '浅瓷底', '海报色', '深曜底'][index] : ['主打', '暖调', '高饱', '暗夜'][index];
  }
  private palettePreviewColors(p: string): string[] {
    const clone = cardViewSnapshot(this.faceWithLiveWeather(this.face));
    clone.paper = '';
    clone.ink = '';
    if (clone.template) clone.template.palette = p;
    return templateColors(clone, this.tick);
  }

  private paletteSwatchPair(p: string): string[] {
    const colors = this.palettePreviewColors(p);
    const useInk = this.editorSchema().swatchUsesInk
      || colors[2].toUpperCase() === colors[0].toUpperCase();
    return [colors[0], useInk ? colors[1] : colors[2]];
  }

  private liveCap(index: number, fallback: CapBlock): CapBlock {
    const list = cardCapabilities(this.face);
    return index >= 0 && index < list.length ? list[index] : fallback;
  }

  private clockInkIsWhite(): boolean {
    const t = this.face.template;
    if (!t) return true;
    const ink = t.clockInk || (t.id === 'portrait-magazine' && t.photoMode !== 'subject' ? '#FFFFFF' : templateColors(this.faceWithLiveWeather(this.face), this.tick)[1]);
    return templateContrastInk(ink) !== '#FFFFFF';
  }

  private wideEditor(): boolean { return this.viewportW >= 640 && this.viewportW >= this.viewportH * 1.1; }

  private faceWidth(): number {
    const chromeReserve = this.wideEditor() ? 108 : 292;
    return Math.max(84, Math.min(this.wideEditor() ? this.viewportW * 0.5 - 44 : this.viewportW - 44, 412, (this.viewportH - this.safeTop - this.safeBottom - chromeReserve) * this.face.w / Math.max(1, this.face.h)));
  }

  private filteredAssets(): MaterialAsset[] {
    return filterMaterialAssets(this.assets, this.assetFilter);
  }

  private materialChipBorder(): string {
    return this.appDark ? '#777777' : '#888888';
  }

  @Builder
  chip(label: string, active: boolean, action: () => void) {
    Button(label, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
      .height(40)
      .fontSize(13)
      .fontWeight(active ? FontWeight.Medium : FontWeight.Normal)
      .padding({ left: 16, right: 16 })
      .fontColor(AppDesign.choiceText(this.appDark, active))
      .backgroundColor(AppDesign.choice(this.appDark, active))
      .border({ width: 1, color: active ? Color.Transparent : this.materialChipBorder() })
      .onClick(action)
  }

  private loadObjects(): void {
    if (!this.context) return;
    try {
      this.objects.init(this.context);
      this.collectedObjects = this.objects.items.slice();
      this.objectError = '';
    } catch (e) { this.objectError = (e as Error).message; }
  }

  private removeObject(id: string): void {
    this.getUIContext().showAlertDialog({
      title: '移出素材库？',
      message: '画布上正在使用的卡片不受影响。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: {
        value: '移出',
        fontColor: '#C43A35',
        action: () => {
          try {
            this.objects.remove(id);
            this.collectedObjects = this.objects.items.slice();
          } catch (e) { this.toast((e as Error).message); }
        }
      }
    });
  }

  private objectScale(item: CollectedObject): number {
    return Math.min((this.viewportW / 2 - 64) / Math.max(1, item.card.w), 136 / Math.max(1, item.card.h));
  }

  @Builder
  objectGrid() {
    Column({ space: 16 }) {
      if (this.objectError) {
        Column({ space: 10 }) {
          Text(this.objectError).fontSize(13).fontColor(AppDesign.muted(this.appDark))
          Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(40)
            .fontColor(AppDesign.text(this.appDark))
            .backgroundColor(AppDesign.surface(this.appDark))
            .onClick(() => this.loadObjects())
        }.width('100%').padding({ top: 32 }).alignItems(HorizontalAlign.Center)
      }
      if (!this.collectedObjects.length) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.star'))
            .fontSize(32)
            .fontColor([AppDesign.muted(this.appDark)])
          Text('还没有收藏的卡片')
            .fontSize(18)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.text(this.appDark))
          Text('在图层菜单中打开“背面留言与收藏”，\n可以把做好的卡片收进这里。')
            .fontSize(13)
            .fontColor(AppDesign.muted(this.appDark))
            .lineHeight(21)
            .textAlign(TextAlign.Center)
        }.width('100%').padding({ top: 96, bottom: 96 }).alignItems(HorizontalAlign.Center)
      } else {
        Grid() {
          ForEach(this.collectedObjects, (item: CollectedObject) => {
            GridItem() {
              Column({ space: 10 }) {
                Stack() {
                  CardFace({ card: item.card, scaleFactor: this.objectScale(item), tick: this.tick })
                    .width(item.card.w * this.objectScale(item))
                    .height(item.card.h * this.objectScale(item))
                }
                .width('100%')
                .height(160)
                .backgroundColor(AppDesign.surface(this.appDark))
                .borderRadius(20)
                .border({ width: 0.5, color: AppDesign.border(this.appDark) })
                .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
                .onClick(() => this.onPickObject(item.card))
                .accessibilityText('贴上 ' + item.name)

                Row({ space: 6 }) {
                  Text(item.name)
                    .fontSize(14)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppDesign.text(this.appDark))
                    .maxLines(1)
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .layoutWeight(1)
                  Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
                    SymbolGlyph($r('sys.symbol.ellipsis_circle'))
                      .fontSize(18)
                      .fontColor([AppDesign.muted(this.appDark)])
                      .hitTestBehavior(HitTestMode.None)
                  }
                  .width(36)
                  .height(36)
                  .backgroundColor(Color.Transparent)
                  .accessibilityText('管理 ' + item.name)
                  .bindMenu(this.secondaryMenu([{ value: '移出素材库', action: () => this.removeObject(item.id) }]),
                    { backgroundColor: menuBackground(this.appDark), backgroundBlurStyle: BlurStyle.NONE })

                  Button('贴上', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(36)
                    .padding({ left: 12, right: 12 })
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppDesign.onSelected(this.appDark))
                    .backgroundColor(AppDesign.selected(this.appDark))
                    .onClick(() => this.onPickObject(item.card))
                }.width('100%')
              }.width('100%')
            }
          }, (item: CollectedObject): string => item.id)
        }
        .columnsTemplate(this.wideEditor() ? '1fr 1fr 1fr' : '1fr 1fr')
        .columnsGap(14)
        .rowsGap(20)
        .width('100%')
      }
    }.width('100%')
  }

  @Builder
  libraryPage() {
    Stack({ alignContent: Alignment.Top }) {
      Scroll(this.libraryScroller) {
        Column({ space: 16 }) {
          this.materialGrid(false)
        }
        .width('100%')
        .padding({ left: 20, right: 20, top: 76 + this.safeTop, bottom: 32 + this.safeBottom })
      }
      .width('100%')
      .height('100%')
      .align(Alignment.Top)
      .scrollBar(BarState.Off)
      .edgeEffect(EdgeEffect.Spring, { alwaysEnabled: true })
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])

      HdsNavigation() {
      }
      .titleMode(HdsNavigationTitleMode.MINI)
      .opacity(this.libraryExpanded ? 1 : 0)
      .scale({ x: this.libraryExpanded ? 1 : 0.94, y: this.libraryExpanded ? 1 : 0.94, centerX: this.libraryOriginX, centerY: this.libraryOriginY })
      .animation({ duration: this.libraryExpanded ? 240 : 180, curve: Curve.FastOutSlowIn })
      .titleBar({
        enableComponentSafeArea: true,
        avoidLayoutSafeArea: true,
        content: {
          title: { mainTitle: this.libraryPurpose === 'album' ? '封面库' : '素材库' },
          backIcon: {
            icon: new SymbolGlyphModifier($r('sys.symbol.xmark')).fontSize(20).fontColor([AppDesign.text(this.appDark)]),
            label: '关闭素材库',
            type: IconStyleMode.NORMAL,
            isEnabled: !this.busy,
            action: () => this.onCancel()
          },
          menu: {
            maxCount: 1,
            value: [
              {
                content: {
                  icon: new SymbolGlyphModifier($r('sys.symbol.plus')).fontSize(20).fontColor([AppDesign.text(this.appDark)]),
                  label: '导入照片',
                  type: IconStyleMode.NORMAL,
                  isEnabled: this.assetsReady && !this.busy && !this.selectingAssets,
                  action: () => { this.materialTarget = this.libraryMode ? this.materialTarget : 'library'; this.importPhoto(); }
                }
              }
            ]
          }
        },
        style: navigationChrome(this.appDark, true)
      })
      .bindToScrollable([this.libraryScroller])
      .hideBackButton(false)
      .hideToolBar(true)
      .mode(NavigationMode.Stack)
      .width('100%')
      .height(this.safeTop + 68)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .backgroundColor(Color.Transparent)
      .zIndex(2)
      .hitTestBehavior(HitTestMode.Transparent)
    }.width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  private toggleAssetSelection(id:string):void {
    if(this.busy)return;
    this.selectedAssets=this.selectedAssets.includes(id)?this.selectedAssets.filter(key=>key!==id):this.selectedAssets.concat([id]);
  }

  private confirmAssetRemoval():void {
    if(this.busy||!this.selectedAssets.length)return;
    const ids=this.selectedAssets.slice();
    this.getUIContext().showAlertDialog({
      title:'移出 '+ids.length+' 项素材？',
      message:'已经使用这些素材的画布不受影响。',
      primaryButton:{value:'取消',action:()=>{}},
      secondaryButton:{value:'移出',fontColor:'#C43A35',action:()=>this.removeAssets(ids)}
    });
  }

  private async removeAssets(ids:string[]):Promise<void> {
    if(this.busy)return;
    this.busy=true;
    try{
      await this.library.removeMany(ids);
      if(!this.alive)return;
      this.assets=this.library.items.slice();
      this.selectingAssets=false;this.selectedAssets=[];
    }catch(e){if(this.alive)this.toast((e as Error).message);}
    finally{this.busy=false;}
  }

  @Builder
  materialGrid(inSheet: boolean) {
    Column({ space: 14 }) {
      Row({ space: 8 }) {
        Row({ space: 6 }) {
          ForEach(this.materialFilters(), (label: string, fIdx: number) => {
            Button(label, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .layoutWeight(1)
              .height(40)
              .padding({ left: 4, right: 4 })
              .fontSize(13)
              .fontColor(AppDesign.choiceText(this.appDark, this.assetFilter === label))
              .backgroundColor(AppDesign.choice(this.appDark, this.assetFilter === label))
              .border({ width: 1, color: this.assetFilter === label ? Color.Transparent : this.materialChipBorder() })
              .scale({ x: (!inSheet && !this.libraryExpanded) ? 0.35 : 1, y: (!inSheet && !this.libraryExpanded) ? 0.35 : 1 })
              .translate({ x: (!inSheet && !this.libraryExpanded) ? (96 - fIdx * 20) : 0, y: (!inSheet && !this.libraryExpanded) ? -54 : 0 })
              .opacity((!inSheet && !this.libraryExpanded) ? 0 : 1)
              .animation({ curve: curves.interpolatingSpring(0, 1, 255, 24), delay: !inSheet ? (this.libraryExpanded ? fIdx * 24 : 0) : 0 })
              .onClick(() => {
                this.assetFilter = label;
                this.subjectMaterial = label === '抠图';
              })
          }, (label: string) => label)
        }.layoutWeight(1)

        if (inSheet) {
          Button('相册导入', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(40)
            .padding({ left: 14, right: 14 })
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.onSelected(this.appDark))
            .backgroundColor(AppDesign.selected(this.appDark))
            .enabled(this.assetsReady && !this.busy)
            .onClick(() => this.importPhoto())
        }
      }.width('100%')

      if(!inSheet&&this.libraryMode&&this.libraryPurpose==='all'&&this.assetsReady&&!this.error&&(this.assets.length>0||this.selectingAssets)){
        Row({space:10}){
          Text(this.selectingAssets?'已选 '+this.selectedAssets.length+' 项':'管理素材')
            .fontSize(13).fontColor(AppDesign.muted(this.appDark)).layoutWeight(1)
          if(this.selectingAssets){
            Button('移出',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
              .height(36).fontColor('#C43A35').backgroundColor(AppDesign.control(this.appDark))
              .enabled(this.selectedAssets.length>0&&!this.busy).onClick(()=>this.confirmAssetRemoval())
          }
          this.chip(this.selectingAssets?'取消':'多选',false,()=>{
            if(this.busy)return;
            this.selectingAssets=!this.selectingAssets;this.selectedAssets=[];
          })
        }.width('100%')
      }

      if (this.error) {
        Column({ space: 10 }) {
          Text('素材库读取失败：' + this.error).fontSize(13).fontColor(AppDesign.muted(this.appDark)).maxLines(3)
          Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(40)
            .padding({ left: 20, right: 20 })
            .fontColor(AppDesign.text(this.appDark))
            .backgroundColor(AppDesign.control(this.appDark))
            .border({ width: 1, color: this.materialChipBorder() })
            .onClick(() => this.loadAssets())
        }.width('100%').padding({ top: 24 }).alignItems(HorizontalAlign.Center)
      } else if (!this.assetsReady) {
        Column({ space: 12 }) {
          LoadingProgress().width(28).height(28).color(AppDesign.text(this.appDark))
          Text('正在读取素材…').fontSize(14).fontColor(AppDesign.muted(this.appDark))
        }.width('100%').padding({ top: 72, bottom: 72 }).alignItems(HorizontalAlign.Center)
      } else if (this.filteredAssets().length === 0) {
        Column({ space: 12 }) {
          SymbolGlyph($r('sys.symbol.picture_on_square'))
            .fontSize(32)
            .fontColor([AppDesign.muted(this.appDark)])
          Text(this.assetFilter === '专辑' ? '还没有专辑封面' : this.assetFilter === '抠图' ? '还没有提取过的主体' : '还没有照片')
            .fontSize(17)
            .fontWeight(FontWeight.Medium)
            .fontColor(AppDesign.text(this.appDark))
          Text(this.assetFilter === '抠图' ? '选入照片后会自动离线提取主体' : '从相册导入一次，可在多张画布重复使用')
            .fontSize(13)
            .fontColor(AppDesign.muted(this.appDark))
          Button('从相册导入', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .height(44)
            .padding({ left: 24, right: 24 })
            .backgroundColor(AppDesign.selected(this.appDark))
            .fontColor(AppDesign.onSelected(this.appDark))
            .enabled(this.assetsReady && !this.busy)
            .onClick(() => { this.materialTarget = inSheet ? this.materialTarget : 'library'; this.importPhoto(); })
        }.width('100%').padding({ top: 72, bottom: 72 }).alignItems(HorizontalAlign.Center)
      } else {
        Grid() {
          ForEach(this.filteredAssets(), (asset: MaterialAsset, idx: number) => {
            GridItem() {
              Column({ space: 8 }) {
                Image(this.assetFilter === '抠图' ? asset.subject : this.materialAlbum() && asset.albumCover ? asset.albumCover : asset.original)
                  .objectFit(this.assetFilter === '抠图' ? ImageFit.Contain : ImageFit.Cover)
                  .autoResize(true)
                  .syncLoad(false)
                  .interpolation(ImageInterpolation.Medium)
                  .width('100%')
                  .aspectRatio(1)
                  .borderRadius(18)
                  .backgroundColor(AppDesign.surface(this.appDark))
                  .border({ width: this.selectingAssets&&!inSheet&&this.selectedAssets.includes(asset.id)?3:0.5,
                    color: this.selectingAssets&&!inSheet&&this.selectedAssets.includes(asset.id)?AppDesign.selected(this.appDark):AppDesign.border(this.appDark) })
                Text(asset.name)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .fontSize(14)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppDesign.text(this.appDark))
                  .width('100%')
                Text(asset.category === '专辑' ? '专辑封面' : asset.subject ? '含主体抠图' : '照片')
                  .fontSize(11)
                  .fontColor(AppDesign.muted(this.appDark))
                  .width('100%')
              }
              .scale({ x: (!inSheet && !this.libraryExpanded) ? 0.22 : 1, y: (!inSheet && !this.libraryExpanded) ? 0.22 : 1 })
              .translate({
                x: (!inSheet && !this.libraryExpanded) ? (idx % 2 === 0 ? 112 : 42) : 0,
                y: (!inSheet && !this.libraryExpanded) ? -(96 + Math.min(4, Math.floor(idx / 2)) * 62) : 0
              })
              .opacity((!inSheet && !this.libraryExpanded) ? 0 : 1)
              .animation({
                curve: curves.interpolatingSpring(0, 1, 230, 22),
                delay: !inSheet ? (this.libraryExpanded ? 32 + Math.min(idx, 10) * 30 : Math.min(idx, 6) * 12) : 0
              })
              .accessibilityDescription(this.selectingAssets&&!inSheet?(this.selectedAssets.includes(asset.id)?'已选中':'未选中'):'')
              .clickEffect({ level: ClickEffectLevel.LIGHT, scale: 0.97 })
              .onClick(() => {
                if(!inSheet&&this.selectingAssets){this.toggleAssetSelection(asset.id);return;}
                if (!inSheet && !this.libraryMode) { this.materialTarget = 'library'; this.sheet = true; }
                this.useMaterial(asset);
              })
            }
          }, (asset: MaterialAsset): string => asset.id)
        }
        .columnsTemplate(this.viewportW >= 840 ? '1fr 1fr 1fr 1fr' : (this.viewportW >= 600 ? '1fr 1fr 1fr' : '1fr 1fr'))
        .columnsGap(14)
        .rowsGap(18)
        .cachedCount(2)
        .width('100%')
        .layoutWeight(inSheet ? 1 : 0)
      }
    }
    .width('100%')
    .padding(inSheet ? { left: 20, right: 20 } : 0)
    .layoutWeight(inSheet ? 1 : 0)
  }

  @Builder
  editorPreview() {
    Column({ space: 8 }) {
      if (this.face.template && this.extractingSubject) {
        Row({ space: 6 }) {
          LoadingProgress().width(14).height(14).color(AppDesign.text(this.appDark))
          Text('正在自动分离前景主体…').fontSize(11).fontColor(AppDesign.text(this.appDark))
        }
        .height(32)
        .padding({ left: 12, right: 12 })
        .borderRadius(16)
        .backgroundColor(AppDesign.surface(this.appDark))
        .opacity(this.entranceChrome)
      }

      Stack() {
        Stack({ alignContent: Alignment.TopStart }) {
          CardFace({ card: this.face, scaleFactor: this.faceWidth() / this.face.w, tick: this.tick, templateBackground: this.previewTemplateBackground() })
            .width('100%')
            .height('100%')
            .hitTestBehavior(HitTestMode.None)

          if (this.supportsPhotoCamera() && !!this.currentPhoto()?.src) {
            Column()
              .width('100%')
              .height('100%')
              .backgroundColor('#01000000')
              .onTouch((e: TouchEvent) => this.photoTouch(e))
              .accessibilityText('单指平移构图，双指围绕指间中心缩放')
          } else if (templateActionZones(this.face).length > 0) {
            ForEach(templateActionZones(this.face), (zone: TemplateActionZone) => {
              Column()
                .width(zone.wPct + '%')
                .height(zone.hPct + '%')
                .position({ x: zone.xPct + '%', y: zone.yPct + '%' })
                .backgroundColor('#01000000')
                .accessibilityText(zone.label)
                .onClick(() => {
                  if (applyTemplateAction(this.face, zone.operation, Date.now())) {
                    this.publishFace();
                  }
                })
            }, (zone: TemplateActionZone): string => zone.key)
          } else if (this.contentAvailable() && !this.photoTemplate()) {
            Column()
              .width('100%')
              .height('100%')
              .backgroundColor('#01000000')
              .onClick(() => {
                if (this.face.capability?.k === 'album' && !activeAlbum(this.face.capability, this.tick).cover) {
                  this.openMaterials('album');
                } else {
                  this.selectTabKind('content');
                }
              })
          }

          if (this.photoTemplate() && !this.currentPhoto()?.src) {
            Column() {
              Row({ space: 8 }) {
                Button('选择照片', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
                  .height(42)
                  .padding({ left: 20, right: 20 })
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppDesign.onSelected(this.appDark))
                  .backgroundColor(AppDesign.selected(this.appDark))
                  .enabled(this.assetsReady && !this.busy)
                  .onClick(() => this.directImportFacePhoto())
                if (this.assets.length > 0) {
                  Button('素材库', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(42)
                    .padding({ left: 16, right: 16 })
                    .fontSize(13)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(AppDesign.text(this.appDark))
                    .backgroundColor(this.appDark ? '#CC262420' : '#E6F6F2E9')
                    .onClick(() => this.openMaterials('face'))
                }
              }
              .padding(8)
              .borderRadius(28)
              .backgroundColor(this.appDark ? '#B81C1B18' : '#CCF6F2E9')
              .backgroundBlurStyle(BlurStyle.COMPONENT_REGULAR)
            }.width('100%').height('100%').justifyContent(FlexAlign.Center)
          }
        }
        .width(this.faceWidth())
        .height(this.face.h * this.faceWidth() / Math.max(1, this.face.w))
        .borderRadius(24)
        .border({ width: 0.5, color: this.appDark ? '#24FFFFFF' : '#14000000' })
        .shadow({ radius: 32, color: this.appDark ? '#66000000' : '#20000000', offsetY: 14 })
        .clip(true)
        .onAreaChange((_before: Area, after: Area) => this.measureEntrance(after))
        .scale({ x: this.entranceScale, y: this.entranceScale })
        .rotate({ angle: this.entranceAngle })
        .translate({ x: this.entranceX, y: this.entranceY })
        .opacity(this.entranceVisible ? 1 : 0)
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%').justifyContent(FlexAlign.Center)
  }

  private helperCaption(): string {
    if (this.supportsPhotoCamera() && !!this.currentPhoto()?.src) {
      if (this.depthClockTemplate() && this.face.template?.depth !== false && !!this.currentPhoto()?.depthForeground && !photoClockDepthAllowed(this.face)) {
        return '主体遮挡数字较多已自动前置时间 · 轻拖照片下移即可恢复穿插景深';
      }
      return '直接在卡片上单指平移、双指缩放照片';
    }
    const kind = this.activeTabKind();
    if (kind === 'shape') return '调整自由卡片外形与边框';
    if (kind === 'color') return this.isAdaptiveAlbum() ? '根据当前专辑封面实时生成和谐色彩' : this.photoTemplate() ? '切换照片胶片色调与画报底色' : '切换整卡主色与强调色搭配';
    return '直接调整当前模板的专属内容与交互';
  }

  @Builder
  editorControls() {
    Column({ space: 8 }) {
      Text(this.helperCaption())
        .fontSize(12)
        .maxLines(1)
        .textOverflow({ overflow: TextOverflow.Ellipsis })
        .fontColor(AppDesign.muted(this.appDark))

      Column({ space: 12 }) {
        if (this.editorTabLabels().length > 1) {
          Column() {
            SettingsSegmented({
              labels: this.editorTabLabels(),
              selectedIndex: Math.min(this.editTab, this.editorTabLabels().length - 1),
              appDark: this.appDark,
              onSelect: (index: number) => {
                this.editTab = index;
                this.camera.reset();
              }
            })
          }.padding({ left: 16, right: 16 })
        }

        /* Direct state-switched body (NO outer horizontal Swiper stealing inner horizontal scroll!) */
        Column() {
          if (this.activeTabKind() === 'shape') {
            this.styleControls()
          } else if (this.activeTabKind() === 'color') {
            this.colorControls()
          } else {
            this.contentControls()
          }
        }
        .width('100%')
        .constraintSize({ minHeight: 148, maxHeight: 260 })
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .padding({ top: 12, bottom: 14 })
      .borderRadius(28)
      .backgroundColor(this.appDark ? '#D425231F' : '#DCF6F2E9')
      .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
      .visualEffect(illuminatedPillLight(false))
    }
    .width('100%')
    .padding({ left: 16, right: 16 })
    .opacity(this.entranceChrome)
  }

  @Builder
  editor() {
    Stack({ alignContent: Alignment.Top }) {
      Column() {
        if (this.wideEditor()) {
          Row() {
            Column() { this.editorPreview() }.width('50%').height('100%')
            Scroll() { this.editorControls() }.width('50%').height('100%').scrollBar(BarState.Off)
          }.width('100%').layoutWeight(1)
        } else {
          Column() { this.editorPreview() }.width('100%').layoutWeight(1)
          this.editorControls()
        }
      }
      .width('100%')
      .height('100%')
      .padding({ top: this.safeTop + 56, bottom: this.safeBottom + 10 })
      .enabled(!this.entranceRunning && !this.exitRunning)

      HdsNavigation() {
      }
      .titleMode(HdsNavigationTitleMode.MINI)
      .titleBar({
        enableComponentSafeArea: true,
        avoidLayoutSafeArea: true,
        content: {
          title: { mainTitle: this.label(this.face) },
          backIcon: {
            label: '取消',
            type: TextStyleMode.NORMAL,
            isEnabled: !this.entranceRunning && !this.exitRunning && !this.busy,
            action: () => this.cancelFace()
          },
          menu: {
            maxCount: 1,
            value: [
              {
                content: {
                  label: '完成',
                  type: TextStyleMode.NORMAL,
                  isEnabled: !this.entranceRunning && !this.exitRunning && !this.busy,
                  action: () => this.finishFace()
                }
              }
            ]
          }
        },
        style: navigationChrome(this.appDark, true)
      })
      .hideBackButton(false)
      .hideToolBar(true)
      .mode(NavigationMode.Stack)
      .width('100%')
      .height(this.safeTop + 68)
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .backgroundColor(Color.Transparent)
      .opacity(this.entranceChrome)
      .zIndex(2)
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }

  private openContent(): void {
    this.sheetType = this.face.elements.some((e: CanvasElement): boolean => e.kind === 'text') && !this.face.template ? 'text' : 'content';
    this.contentIndex = 0;
    this.sheet = true;
  }

  @Builder
  styleControls() {
    Column() {
      if (this.face.template && this.variants().length > 0) {
        Scroll() {
          Row({ space: 12 }) {
            ForEach(this.variants(), (t: TemplateDefinition) => {
              Column({ space: 6 }) {
                Stack() {
                  CardFace({
                    card: this.liveVariantCard(t.id),
                    scaleFactor: 74 / Math.max(1, this.liveVariantCard(t.id).w),
                    tick: this.tick
                  })
                    .width(74)
                    .height(74 * this.liveVariantCard(t.id).h / Math.max(1, this.liveVariantCard(t.id).w))
                    .hitTestBehavior(HitTestMode.None)
                }
                .width(84)
                .height(84)
                .borderRadius(18)
                .backgroundColor(AppDesign.control(this.appDark))
                .border({
                  width: this.face.template?.id === t.id ? 2.5 : 0.5,
                  color: this.face.template?.id === t.id ? AppDesign.selected(this.appDark) : AppDesign.border(this.appDark)
                })
                .clip(true)

                Text(t.name)
                  .fontSize(11)
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .fontWeight(this.face.template?.id === t.id ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor(this.face.template?.id === t.id ? AppDesign.text(this.appDark) : AppDesign.muted(this.appDark))
              }.width(84).onClick(() => this.changeDesign(t.id))
            }, (t: TemplateDefinition): string => t.id + ':' + (this.currentPhoto()?.src ?? '') + ':' + (this.face.capability?.albumCover ?? ''))
          }.padding({ left: 16, right: 16 })
        }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
      } else {
        Row({ space: 10 }) {
          ForEach(['rect', 'round', 'pill'], (shape: string, index: number) => {
            this.chip(['圆角', '圆形', '胶囊'][index], this.face.shape === shape, () => {
              this.face.shape = shape;
              this.publishFace();
            })
          }, (shape: string): string => shape)
        }
        Row() {
          Text('显示细边框').fontSize(14).fontColor(AppDesign.text(this.appDark))
          Blank()
          Toggle({ type: ToggleType.Switch, isOn: this.face.frame })
            .onChange((v: boolean) => {
              this.face.frame = v;
              this.publishFace();
            })
        }.width('100%').padding({ left: 24, right: 24, top: 12 })
      }
    }.width('100%')
  }

  @Builder
  colorControls() {
    Column({ space: 12 }) {
      if (this.photoTemplate() && !this.currentPhoto()?.src) {
        Row({ space: 10 }) {
          this.chip('从相册选图', true, () => this.directImportFacePhoto())
          if (this.assets.length > 0) {
            this.chip('素材库', false, () => this.openMaterials('face'))
          }
        }
      } else if (this.photoTemplate() && this.currentPhoto()) {
        if (this.editorSchema().supportsFilmTone) {
          Scroll() {
            Row({ space: 12 }) {
              ForEach(['原片', '暖胶片', '冷青调', '柔玫瑰', '银盐黑白'], (name: string, index: number) => {
                Column({ space: 6 }) {
                  Button({ type: ButtonType.Circle }) {}
                    .width(40)
                    .height(40)
                    .backgroundColor(['#AFBB8D', '#D9A773', '#7DA4C9', '#C88EA7', '#6E716B'][index])
                    .accessibilityText(name)
                    .border({
                      width: this.toneIndex === index ? 3 : 1,
                      color: this.toneIndex === index ? AppDesign.selected(this.appDark) : AppDesign.border(this.appDark)
                    })
                    .enabled(!this.busy)
                    .onClick(() => this.tone(index))
                  Text(name)
                    .fontSize(11)
                    .fontWeight(this.toneIndex === index ? FontWeight.Medium : FontWeight.Normal)
                    .fontColor(this.toneIndex === index ? AppDesign.text(this.appDark) : AppDesign.muted(this.appDark))
                }.width(56)
              }, (name: string): string => name)
            }.padding({ left: 16, right: 16 })
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
        }

        if (this.face.template && this.editorSchema().supportsPaper) {
          Row({ space: 12 }) {
            Text(this.editorSchema().paperLabel).fontSize(12).fontColor(AppDesign.muted(this.appDark))
            ForEach(['', 'cream', 'cobalt', 'ink'], (pal: string) => {
              Button({ type: ButtonType.Circle }) {
                Column()
                  .width(10)
                  .height(10)
                  .borderRadius(5)
                  .backgroundColor(this.paletteSwatchPair(pal)[1])
              }
                .width(30)
                .height(30)
                .backgroundColor(this.paletteSwatchPair(pal)[0])
                .border({
                  width: !this.face.paper && this.face.template?.palette === pal ? 2.5 : 1,
                  color: !this.face.paper && this.face.template?.palette === pal ? AppDesign.selected(this.appDark) : AppDesign.border(this.appDark)
                })
                .onClick(() => {
                  this.face.template!.palette = pal;
                  this.face.template!.clockInk = '';
                  this.face.paper = '';
                  this.face.ink = '';
                  this.publishFace();
                })
            }, (pal: string): string => pal || 'default')
            Column() {
              ColorSetting({
                label: '自定义',
                compact: true,
                color: this.face.paper || templateColors(this.faceWithLiveWeather(this.face), this.tick)[0],
                automatic: !this.face.paper,
                canReset: !!this.face.paper,
                sourceKey: this.face.id + ':photo-paper',
                appDark: this.appDark,
                onPick: (c: string): void => {
                  this.face.paper = c;
                  this.publishFace();
                }
              })
            }.width(this.face.paper ? 96 : 48)
          }
        }
      } else if (this.face.template) {
        if (this.editorSchema().supportsPalette) {
          Row({ space: 18 }) {
            ForEach(['', 'cream', 'cobalt', 'ink'], (pal: string, index: number) => {
              Column({ space: 6 }) {
                Button({ type: ButtonType.Circle }) {
                  Column()
                    .width(14)
                    .height(14)
                    .borderRadius(7)
                    .backgroundColor(this.paletteSwatchPair(pal)[1])
                }
                  .width(44)
                  .height(44)
                  .accessibilityText(this.paletteName(index))
                  .backgroundColor(this.paletteSwatchPair(pal)[0])
                  .border({
                    width: !this.face.paper && !this.face.ink && this.face.template?.palette === pal ? 3 : 1,
                    color: !this.face.paper && !this.face.ink && this.face.template?.palette === pal ? AppDesign.selected(this.appDark) : AppDesign.border(this.appDark)
                  })
                  .onClick(() => {
                    this.face.template!.palette = pal;
                    this.face.paper = '';
                    this.face.ink = '';
                    this.publishFace();
                  })
                Text(this.paletteName(index))
                  .fontSize(11)
                  .fontColor(!this.face.paper && !this.face.ink && this.face.template?.palette === pal ? AppDesign.text(this.appDark) : AppDesign.muted(this.appDark))
              }
            }, (pal: string): string => pal || 'default')
          }
        }
        Row({ space: 10 }) {
          if (this.editorSchema().supportsPaper) {
            Column() {
              ColorSetting({
                label: this.editorSchema().paperLabel,
                color: this.face.paper || templateColors(this.faceWithLiveWeather(this.face), this.tick)[0],
                automatic: !this.face.paper,
                canReset: !!this.face.paper,
                sourceKey: this.face.id + ':paper',
                appDark: this.appDark,
                onPick: (c: string): void => {
                  this.face.paper = c;
                  this.publishFace();
                }
              })
            }.layoutWeight(1)
          }
          if (this.editorSchema().supportsInk) {
            Column() {
              ColorSetting({
                label: this.editorSchema().inkLabel,
                color: this.face.ink || (!this.editorSchema().supportsPaper ? '#FFFFFF' : templateColors(this.faceWithLiveWeather(this.face), this.tick)[1]),
                automatic: !this.face.ink,
                canReset: !!this.face.ink,
                sourceKey: this.face.id + ':ink',
                appDark: this.appDark,
                onPick: (c: string): void => {
                  this.face.ink = c;
                  this.publishFace();
                }
              })
            }.layoutWeight(1)
          }
        }.width('100%').padding({ left: 16, right: 16 })
      } else {
        Row({ space: 12 }) {
          ForEach(['white', 'cream', 'kraft', 'mint', 'blue', 'pink', 'dark'], (mat: string, index: number) => {
            Button({ type: ButtonType.Circle }) {}
              .width(36)
              .height(36)
              .backgroundColor(['#FFFFFF', '#F2E6C8', '#C3A77F', '#B8CCAC', '#A6C3D9', '#DFB8BD', '#202520'][index])
              .border({
                width: !this.face.paper && !this.face.ink && this.face.material === mat ? 3 : 1,
                color: !this.face.paper && !this.face.ink && this.face.material === mat ? AppDesign.selected(this.appDark) : AppDesign.border(this.appDark)
              })
              .onClick(() => {
                this.face.material = mat;
                this.face.paper = '';
                this.face.ink = '';
                this.publishFace();
              })
          }, (mat: string): string => mat)
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Center)
  }

  @Builder
  contentControls() {
    Column({ space: 10 }) {
      if (this.face.template?.id === 'pet-depth-clock') {
        Column({ space: 10 }) {
          SettingsSegmented({
            labels: ['纯色底', '跟随小贴空间'],
            selectedIndex: this.face.template.petBackdrop === 'space' ? 1 : 0,
            appDark: this.appDark,
            onSelect: (index: number) => {
              this.togglePetBackdrop(index === 1);
            }
          })
        }.width('100%').padding({ left: 16, right: 16 })
      } else if (this.supportsDepthSubject()) {
        if (!this.currentPhoto()?.src) {
          Row({ space: 10 }) {
            this.chip('从相册选图', true, () => this.directImportFacePhoto())
            if (this.assets.length > 0) {
              this.chip('素材库', false, () => this.openMaterials('face'))
            }
            if (!this.depthClockTemplate()) {
              this.chip('修改日期与标题', false, () => this.openContent())
            }
          }
        } else {
          /* Clean spatial mode selector — NEVER resets zoom/offset! */
          Row({ space: 8 }) {
            if (this.currentPhoto()?.depthForeground) {
              Column() {
                if (this.editorSchema().photoModeKind === 'cutout2') {
                  SettingsSegmented({
                    labels: ['原图', '抠像'],
                    selectedIndex: this.face.template?.depth ? 1 : 0,
                    appDark: this.appDark,
                    onSelect: (idx: number) => {
                      if (!this.face.template) return;
                      this.face.template.depth = idx === 1;
                      this.publishFace();
                    }
                  })
                } else {
                  SettingsSegmented({
                    labels: ['穿插景深', '纯享原图', '透明抠像'],
                    selectedIndex: this.spatialModeIndex(),
                    appDark: this.appDark,
                    onSelect: (idx: number) => this.setSpatialMode(idx)
                  })
                }
              }.layoutWeight(1)
            } else {
              Button(this.extractingSubject ? '正在分离前景…' : '✦ 提取主体开启景深', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(36)
                .fontSize(12)
                .fontWeight(FontWeight.Medium)
                .layoutWeight(1)
                .enabled(!this.extractingSubject)
                .fontColor(AppDesign.onSelected(this.appDark))
                .backgroundColor(AppDesign.selected(this.appDark))
                .onClick(() => this.extractCurrentPhoto())
            }

            Button('换图', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(36).fontSize(12).padding({ left: 12, right: 12 })
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.control(this.appDark))
              .onClick(() => this.directImportFacePhoto())

            Button('复位', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(36).fontSize(12).padding({ left: 12, right: 12 })
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.control(this.appDark))
              .onClick(() => {
                if (!this.face.template) return;
                this.face.template.zoom = 1;
                this.face.template.offsetX = 0;
                this.face.template.offsetY = 0;
                this.camera.reset();
                this.clampPhoto();
                this.publishFace();
              })
          }.width('100%').padding({ left: 16, right: 16 })

          /* Smooth Zoom Slider */
          Row({ space: 8 }) {
            SymbolGlyph($r('sys.symbol.minus')).fontSize(13).fontColor([AppDesign.muted(this.appDark)])
            Slider({
              value: this.face.template?.zoom ?? 1,
              min: this.editorSchema().minPhotoZoom,
              max: 3.6,
              step: 0.02
            })
              .layoutWeight(1)
              .onChange((val: number, mode: SliderChangeMode) => {
                if (!this.face.template) return;
                this.camera.reset();
                this.face.template.zoom = val;
                this.clampPhoto();
                if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.publishFace();
                else this.schedulePublishFace();
              })
            SymbolGlyph($r('sys.symbol.plus')).fontSize(13).fontColor([AppDesign.muted(this.appDark)])
            Text((this.face.template?.zoom ?? 1).toFixed(1) + '×')
              .fontSize(11)
              .width(34)
              .textAlign(TextAlign.End)
              .fontColor(AppDesign.muted(this.appDark))
          }.width('100%').height(28).padding({ left: 16, right: 16 })

          /* Typography Placement & Contrast Row (scrolls smoothly with ZERO outer Swiper theft!) */
          Scroll() {
            Row({ space: 6 }) {
              if (this.depthClockTemplate()) {
                Button('✦ 智能构图', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(32).fontSize(12).padding({ left: 12, right: 12 })
                  .fontColor(AppDesign.choiceText(this.appDark, !!this.face.template?.clockAuto))
                  .backgroundColor(AppDesign.choice(this.appDark, !!this.face.template?.clockAuto))
                  .onClick(() => this.smartClock())
                ForEach(['top', 'bottom', 'top-left', 'top-right', 'bottom-left', 'bottom-right'], (pos: string, idx: number) => {
                  Button(['上方', '下方', '左上', '右上', '左下', '右下'][idx], { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                    .height(32).fontSize(12).padding({ left: 12, right: 12 })
                    .fontColor(AppDesign.choiceText(this.appDark, !this.face.template?.clockAuto && (this.face.template?.clockPosition ?? 'top') === pos))
                    .backgroundColor(AppDesign.choice(this.appDark, !this.face.template?.clockAuto && (this.face.template?.clockPosition ?? 'top') === pos))
                    .onClick(() => {
                      this.face.template!.clockPosition = pos;
                      this.face.template!.clockAuto = false;
                      this.publishFace();
                    })
                }, (pos: string): string => pos + ':' + String(this.face.template?.clockAuto) + ':' + (this.face.template?.clockPosition ?? 'top'))
              }
              if (this.editorSchema().supportsClockInkToggle) {
                Button('白字', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(32).fontSize(12).padding({ left: 12, right: 12 })
                  .fontColor(AppDesign.choiceText(this.appDark, this.clockInkIsWhite()))
                  .backgroundColor(AppDesign.choice(this.appDark, this.clockInkIsWhite()))
                  .onClick(() => {
                    this.face.template!.clockInk = '#FFFFFF';
                    this.face.template!.clockAuto = false;
                    this.publishFace();
                  })
                Button('深字', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(32).fontSize(12).padding({ left: 12, right: 12 })
                  .fontColor(AppDesign.choiceText(this.appDark, !this.clockInkIsWhite()))
                  .backgroundColor(AppDesign.choice(this.appDark, !this.clockInkIsWhite()))
                  .onClick(() => {
                    this.face.template!.clockInk = '#202222';
                    this.face.template!.clockAuto = false;
                    this.publishFace();
                  })
              }
              if (!this.depthClockTemplate()) {
                Button('修改标题与日期', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(32).fontSize(12).padding({ left: 14, right: 14 })
                  .fontColor(AppDesign.onSelected(this.appDark))
                  .backgroundColor(AppDesign.selected(this.appDark))
                  .onClick(() => this.openContent())
              }
            }.padding({ left: 16, right: 16 })
          }.scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).width('100%')
        }
      } else if (this.face.template?.id === 'clock-bezel' && this.face.capability) {
        /* 2. Inline Bezel Timer Controls (previously missing in UI!) */
        Column({ space: 10 }) {
          SettingsSegmented({
            labels: ['15 分钟', '25 分钟', '45 分钟'],
            selectedIndex: Math.max(0, [15, 25, 45].indexOf(this.face.capability.bezelMinutes ?? 25)),
            appDark: this.appDark,
            onSelect: (idx: number) => {
              const next = JSON.parse(JSON.stringify(this.face.capability!)) as CapBlock;
              next.bezelMinutes = [15, 25, 45][idx];
              this.setCap(next, 0);
            }
          })
          Row({ space: 10 }) {
            this.chip('记一圈推进', true, () => {
              if (applyTemplateAction(this.face, 'bezelLap', Date.now())) this.publishFace();
            })
            this.chip('重置表圈', false, () => {
              const next = JSON.parse(JSON.stringify(this.face.capability!)) as CapBlock;
              next.bezelProgress = 0;
              next.bezelLaps = [];
              next.bezelRound = 1;
              this.setCap(next, 0);
            })
          }
        }.padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Center)
      } else if (this.face.template?.id === 'anniversary-ritual' && this.face.capability) {
        /* 3. Inline Habit Stamp Controls */
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            TextInput({ text: this.face.capability.title ?? '', placeholder: '习惯名称（如：晨间手冲）' })
              .height(40).borderRadius(12).fontSize(14).layoutWeight(1)
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.control(this.appDark))
              .onChange((v: string) => {
                const next = JSON.parse(JSON.stringify(this.face.capability!)) as CapBlock;
                next.title = v;
                this.setCap(next, 0);
              })
            Button((this.face.capability.ritualDates ?? []).includes(civilDateKey(Date.now())) ? '今日已打卡' : '✦ 今日打卡', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(40).padding({ left: 14, right: 14 }).fontSize(13)
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .onClick(() => {
                if (applyTemplateAction(this.face, 'ritualStamp', Date.now())) this.publishFace();
              })
          }.width('100%')
        }.padding({ left: 16, right: 16 })
      } else if (templateDefinition(this.face.template?.id ?? '')?.kind !== 'ensemble' && (this.face.capability?.k === 'countdown' || this.face.capability?.k === 'anniversary')) {
        /* 4. Direct Inline Title + Native DatePicker for Single Countdown / Anniversary! */
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            TextInput({ text: this.face.capability.title ?? '', placeholder: this.face.capability.k === 'countdown' ? '事件名称（如：东京休假）' : '纪念名称（如：橘猫安家）' })
              .height(42).borderRadius(14).fontSize(14).layoutWeight(1)
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.control(this.appDark))
              .onChange((v: string) => {
                const next = JSON.parse(JSON.stringify(this.face.capability!)) as CapBlock;
                next.title = v;
                this.setCap(next, 0);
              })
            Button(this.face.capability.date || '选择日期', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(42).padding({ left: 16, right: 16 }).fontSize(13)
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .onClick(() => this.pickCapabilityDate(this.face.capability!, 0))
          }.width('100%')
        }.padding({ left: 16, right: 16 })
      } else if (this.face.template?.id === 'mix-duo' && cardCapabilities(this.face)[1]) {
        /* 4b. Direct Inline Countdown Editor for mix-duo (no extra popup!) */
        Column({ space: 10 }) {
          Row({ space: 8 }) {
            TextInput({ text: cardCapabilities(this.face)[1].title ?? '', placeholder: '倒数事件名称（如：东京休假）' })
              .height(42).borderRadius(14).fontSize(14).layoutWeight(1)
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.control(this.appDark))
              .onChange((v: string) => {
                const target = cardCapabilities(this.face)[1];
                if (!target) return;
                const next = JSON.parse(JSON.stringify(target)) as CapBlock;
                next.title = v;
                this.setCap(next, 1);
              })
            Button(cardCapabilities(this.face)[1].date || '选择日期', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(42).padding({ left: 16, right: 16 }).fontSize(13)
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .onClick(() => this.pickCapabilityDate(cardCapabilities(this.face)[1], 1))
          }.width('100%')
        }.padding({ left: 16, right: 16 })
      } else if (this.face.template?.id === 'pet-weather') {
        /* 4c. Clean Segmented Depth + Weather Settings for pet-weather */
        Column({ space: 10 }) {
          SettingsSegmented({
            labels: ['小贴在前', '温度在前'],
            selectedIndex: this.face.template.petForeground !== false ? 0 : 1,
            appDark: this.appDark,
            onSelect: (index: number) => {
              if (!this.face.template) return;
              this.face.template.petForeground = index === 0 ? undefined : false;
              this.publishFace();
            }
          })
          this.chip('设置城市与天气来源', true, () => { this.contentIndex = 0; this.sheetType = 'content'; this.sheet = true; })
        }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Center)
      } else if (this.face.capability?.k === 'album') {
        /* 5. Album Library Only: Fixed Single Album OR Full-Library Rotation */
        Column({ space: 10 }) {
          SettingsSegmented({
            labels: ['固定单张', '全库轮换'],
            selectedIndex: (this.face.capability.albumRotationMinutes ?? 0) > 0 ? 1 : 0,
            appDark: this.appDark,
            onSelect: (idx: number) => {
              if (!this.face.capability) return;
              if (idx === 0) {
                const cur = activeAlbum(this.face.capability, this.tick);
                const next = selectAlbum(JSON.parse(JSON.stringify(this.face.capability)) as CapBlock, cur);
                next.albumRotationMinutes = 0;
                if (cur.cover) next.albumItems = [cur];
                this.setCap(next, 0);
              } else {
                this.applyFullAlbumLibraryRotation(this.face.capability.albumRotationMinutes || 60);
              }
            }
          })
          if ((this.face.capability.albumRotationMinutes ?? 0) > 0) {
            Row({ space: 6 }) {
              ForEach([60, 180, 360, 1440], (mins: number, i: number) => {
                this.chip(['1小时', '3小时', '6小时', '每天'][i], this.face.capability?.albumRotationMinutes === mins, () => {
                  this.applyFullAlbumLibraryRotation(mins);
                })
              }, (mins: number): string => String(mins))
            }
          } else {
            Row({ space: 8 }) {
              this.chip(
                this.albumLibraryAssets().length > 0 ? '从专辑库选择' : '前往专辑库添加',
                true,
                () => this.openMaterials('album')
              )
              this.chip('编辑专辑信息', false, () => this.openContent())
            }
          }
        }.width('100%').padding({ left: 16, right: 16 }).alignItems(HorizontalAlign.Center)
      } else {
        Row({ space: 8 }) {
          if (this.currentPhoto() && !isPetTemplate(this.face.template?.id ?? '')) {
            this.chip('相册换图', true, () => this.directImportFacePhoto())
            this.chip('素材库', false, () => this.openMaterials('face'))
          }
          if (this.face.elements.some((e: CanvasElement): boolean => e.kind === 'text') && !this.face.template) {
            this.chip('编辑文字', true, () => { this.sheetType = 'text'; this.sheet = true; })
          }
          if (this.editableCapabilities().length > 0) {
            this.chip(
              this.face.capability?.k === 'agenda' ? '添加待办 / 同步日历'
                : this.face.capability?.k === 'timetable' ? '导入与管理课表'
                : this.face.capability?.k === 'worldclock' ? '选择城市与名称'
                : this.face.capability?.k === WEATHER_KIND ? '设置城市与天气来源'
                : '配置各项内容',
              true,
              () => { this.contentIndex = 0; this.sheetType = 'content'; this.sheet = true; }
            )
          }
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Center)
  }

  private removeAlbum(cap: CapBlock, index: number, id: string): void {
    let next = selectAlbum(cap, activeAlbum(cap, this.tick));
    next.albumItems = albumLibrary(cap).filter((a: AlbumCover): boolean => a.id !== id);
    if (next.albumId === id) {
      next.albumId = '';
      next.albumCover = '';
      next.albumBackground = '';
      next.title = '';
      next.artist = '';
      if (next.albumItems.length) next = selectAlbum(next, next.albumItems[0]);
    }
    if ((next.albumItems ?? []).length < 2) next.albumRotationMinutes = 0;
    this.setCap(next, index);
  }

  @Builder
  albumContent(cap: CapBlock, index: number) {
    AlbumSettings({
      section: 'metadata',
      showPresentation: false,
      cap: cap,
      cardId: this.face.id,
      appDark: this.appDark,
      tick: this.tick,
      onUpdate: (_id: string, next: CapBlock) => this.setCap(next, index)
    })
    Row({ space: 8 }) {
      Text('轮换唱片箱 · ' + albumLibrary(cap).length + '/12')
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(AppDesign.text(this.appDark))
        .layoutWeight(1)
      Button('相册选图', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
        .height(36).padding({ left: 14, right: 14 }).fontSize(13)
        .fontColor(AppDesign.onSelected(this.appDark))
        .backgroundColor(AppDesign.selected(this.appDark))
        .onClick(() => { this.materialTarget = 'album'; this.materialCapabilityIndex = index; this.materialOwner = this.face.id; this.importPhoto(); })
      Button('封面库', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
        .height(36).padding({ left: 14, right: 14 }).fontSize(13)
        .fontColor(AppDesign.text(this.appDark))
        .backgroundColor(AppDesign.control(this.appDark))
        .onClick(() => this.openMaterials('album', index))
    }.width('100%')

    if (albumLibrary(cap).length) {
      Scroll() {
        Row({ space: 12 }) {
          ForEach(albumLibrary(cap), (album: AlbumCover) => {
            Column({ space: 6 }) {
              Button({ type: ButtonType.Normal }) {
                Image(album.cover).autoResize(true).objectFit(ImageFit.Cover).width(72).height(72).borderRadius(12)
              }
              .padding(3)
              .backgroundColor(Color.Transparent)
              .border({
                width: 2,
                color: activeAlbum(cap, this.tick).id === album.id ? AppDesign.selected(this.appDark) : Color.Transparent
              })
              .borderRadius(16)
              .onClick(() => this.setCap(selectAlbum(cap, album), index))

              Button('移除', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(30).fontSize(12)
                .backgroundColor(AppDesign.control(this.appDark))
                .fontColor(AppDesign.muted(this.appDark))
                .onClick(() => this.removeAlbum(cap, index, album.id))
            }
          }, (album: AlbumCover): string => album.id)
        }.padding({ bottom: 4 })
      }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)

      Text('定时轮换').fontSize(14).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).width('100%')
      SettingsSegmented({
        labels: ['关闭', '1小时', '3小时', '6小时', '每天'],
        selectedIndex: Math.max(0, [0, 60, 180, 360, 1440].indexOf(cap.albumRotationMinutes ?? 0)),
        appDark: this.appDark,
        onSelect: (i: number) => {
          if (i > 0 && albumLibrary(cap).length < 2) { this.toast('请先添加至少两张封面'); return; }
          const next = selectAlbum(cap, activeAlbum(cap, this.tick));
          next.albumRotationMinutes = [0, 60, 180, 360, 1440][i];
          this.setCap(next, index);
        }
      })
    }
  }

  private slotHeaderLabel(cap: CapBlock, index: number): string {
    const face = compositionDefinition(this.face.template?.id ?? '');
    if (face && face.slots[index]) return face.slots[index].role;
    return capabilityDescriptor(cap.k).name;
  }

  @Builder
  sheetBody() {
    Column({ space: 16 }) {
      Row() {
        Text(
          this.sheetType === 'materials' ? (this.materialAlbum() ? '封面库' : '照片库')
            : this.sheetType === 'content' ? (this.face.capability?.k === 'album' ? '专辑资料与轮换' : '编辑内容细节')
            : this.sheetType === 'text' ? '编辑文字'
            : this.sheetType === 'asset' ? '素材详情'
            : '设置'
        )
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))
          .layoutWeight(1)

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(17).fontColor([AppDesign.text(this.appDark)])
        }
        .width(40)
        .height(40)
        .backgroundColor(AppDesign.control(this.appDark))
        .accessibilityText('关闭面板')
        .onClick(() => this.closeSheet())
      }.width('100%').padding({ left: 20, right: 20, top: 14 })

      if (this.sheetType === 'materials') {
        this.materialGrid(true)
      } else if (this.sheetType === 'text') {
        Scroll() {
          Column({ space: 16 }) {
            TextArea({ text: this.face.elements.find((e: CanvasElement): boolean => e.kind === 'text')?.text ?? '', placeholder: '写点什么…' })
              .height(140)
              .fontColor(AppDesign.text(this.appDark))
              .backgroundColor(AppDesign.surface(this.appDark))
              .borderRadius(16)
              .fontSize(20)
              .onChange((text: string) => this.setText(text))
            Row({ space: 12 }) {
              Text('字号').fontSize(14).fontColor(AppDesign.text(this.appDark))
              Slider({ value: this.face.elements.find((e: CanvasElement): boolean => e.kind === 'text')?.fs ?? 24, min: 12, max: 60, step: 1 })
                .layoutWeight(1)
                .onChange((val: number, mode: SliderChangeMode) => {
                  const e = this.face.elements.find((el: CanvasElement): boolean => el.kind === 'text');
                  if (e) {
                    e.fs = val;
                    if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) this.publishFace();
                    else this.schedulePublishFace();
                  }
                })
            }
            SettingsSegmented({
              labels: ['左对齐', '居中', '右对齐'],
              selectedIndex: Math.max(0, ['left', 'center', 'right'].indexOf(this.face.elements.find((e: CanvasElement): boolean => e.kind === 'text')?.align ?? 'left')),
              appDark: this.appDark,
              onSelect: (index: number) => {
                const e = this.face.elements.find((el: CanvasElement): boolean => el.kind === 'text');
                if (e) { e.align = ['left', 'center', 'right'][index]; this.publishFace(); }
              }
            })
            Button('完成', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(48).width('100%')
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .onClick(() => { this.sheet = false; })
          }.width('100%').padding({ left: 20, right: 20, bottom: 20 })
        }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Off)
      } else if (this.sheetType === 'content') {
        Scroll() {
          Column({ space: 16 }) {
            ForEach(cardCapabilities(this.face), (cap: CapBlock, index: number) => {
              if (['countdown', 'anniversary', 'worldclock', 'album', 'timetable', 'agenda', WEATHER_KIND].includes(cap.k)) {
                Column({ space: 12 }) {
                  if (cardCapabilities(this.face).length > 1) {
                    Text(this.slotHeaderLabel(cap, index))
                      .fontSize(15)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(AppDesign.text(this.appDark))
                      .width('100%')
                  }
                  if (['countdown', 'anniversary'].includes(cap.k)) {
                    TextInput({ text: this.liveCap(index, cap).title ?? '', placeholder: cap.k === 'countdown' ? '事件名称（如：东京休假）' : '纪念标题（如：橘猫安家）' })
                      .height(46)
                      .borderRadius(14)
                      .fontColor(AppDesign.text(this.appDark))
                      .backgroundColor(AppDesign.control(this.appDark))
                      .onChange((v: string) => {
                        const live = this.liveCap(index, cap);
                        const next = JSON.parse(JSON.stringify(live)) as CapBlock;
                        next.title = v;
                        this.setCap(next, index);
                      })
                    Row({ space: 10 }) {
                      Text(cap.k === 'countdown' ? '目标日期' : '起始日期')
                        .fontSize(14)
                        .fontColor(AppDesign.text(this.appDark))
                        .layoutWeight(1)
                      Button(this.liveCap(index, cap).date || '选择日期', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
                        .height(42)
                        .padding({ left: 18, right: 18 })
                        .fontSize(14)
                        .fontColor(AppDesign.onSelected(this.appDark))
                        .backgroundColor(AppDesign.selected(this.appDark))
                        .onClick(() => this.pickCapabilityDate(this.liveCap(index, cap), index))
                    }.width('100%')
                  } else if (cap.k === 'worldclock') {
                    TimeCapabilitySettings({ cap: this.liveCap(index, cap), appDark: this.appDark, onUpdate: (next: CapBlock) => this.setCap(next, index) })
                  } else if (cap.k === WEATHER_KIND) {
                    WeatherSettings({ appDark: this.appDark, onChanged: () => this.onWeatherChanged() })
                  } else if (cap.k === 'album') {
                    this.albumContent(this.liveCap(index, cap), index)
                  } else if (['timetable', 'agenda'].includes(cap.k)) {
                    CapabilitySettings({
                      useMaterialLibrary: true,
                      isTemplate: !!this.face.template,
                      onChooseAlbum: () => this.openMaterials('album', index),
                      onReuseTimetable: () => this.reuseDocumentTimetable(index),
                      cap: this.liveCap(index, cap),
                      cardId: this.face.id,
                      appDark: this.appDark,
                      tick: this.tick,
                      onUpdate: (_id: string, next: CapBlock) => this.setCap(next, index)
                    })
                  }
                }
                .width('100%')
                .padding(16)
                .borderRadius(20)
                .backgroundColor(AppDesign.surface(this.appDark))
              }
            }, (cap: CapBlock, index: number): string => this.face.id + '_' + String(index) + '_' + cap.k)
          }.padding({ left: 20, right: 20, bottom: 24 }).width('100%')
        }.layoutWeight(1).width('100%').align(Alignment.Top).scrollBar(BarState.Off)
      } else if (this.sheetType === 'asset' && this.assets[this.contentIndex]) {
        Scroll() {
          Column({ space: 16 }) {
            Stack() {
              Image(
                this.libraryPurpose === 'album' && this.assets[this.contentIndex].albumCover
                  ? this.assets[this.contentIndex].albumCover
                  : this.subjectMaterial ? this.assets[this.contentIndex].subject : this.assets[this.contentIndex].original
              )
                .objectFit(ImageFit.Contain)
                .autoResize(true)
                .width('100%')
                .height(Math.min(230, this.viewportH * 0.28))
            }
            .width('100%')
            .padding(12)
            .borderRadius(20)
            .backgroundColor(AppDesign.surface(this.appDark))

            Text(this.assets[this.contentIndex].name)
              .maxLines(2)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .fontSize(18)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.appDark))

            if (this.libraryPurpose === 'album' || this.assets[this.contentIndex].category === '专辑' || !!this.assets[this.contentIndex].albumCover) {
              Column({ space: 10 }) {
                TextInput({ text: this.assets[this.contentIndex].albumTitle ?? '', placeholder: '专辑名（如：午夜漫游）' })
                  .height(44).borderRadius(14).fontSize(14).maxLength(160)
                  .fontColor(AppDesign.text(this.appDark))
                  .placeholderColor(AppDesign.muted(this.appDark))
                  .backgroundColor(AppDesign.control(this.appDark))
                  .onChange((v: string) => {
                    const current = this.assets[this.contentIndex];
                    if (!current) return;
                    this.library.updateAlbumMeta(current.id, v, current.albumArtist ?? '').then((): void => {
                      if (this.alive) this.assets = this.library.items.slice();
                    }).catch((): void => {});
                  })
                TextInput({ text: this.assets[this.contentIndex].albumArtist ?? '', placeholder: '歌手名（如：橘子海）' })
                  .height(44).borderRadius(14).fontSize(14).maxLength(160)
                  .fontColor(AppDesign.text(this.appDark))
                  .placeholderColor(AppDesign.muted(this.appDark))
                  .backgroundColor(AppDesign.control(this.appDark))
                  .onChange((v: string) => {
                    const current = this.assets[this.contentIndex];
                    if (!current) return;
                    this.library.updateAlbumMeta(current.id, current.albumTitle ?? '', v).then((): void => {
                      if (this.alive) this.assets = this.library.items.slice();
                    }).catch((): void => {});
                  })
              }.width('100%')
            } else {
              Row({ space: 10 }) {
                this.chip('原图', !this.subjectMaterial, () => { this.subjectMaterial = false; })
                if (this.assets[this.contentIndex].subject) {
                  this.chip('抠图', this.subjectMaterial, () => { this.subjectMaterial = true; })
                } else {
                  this.chip('提取主体', false, () => this.extract())
                }
              }
            }

            if (this.assets[this.contentIndex].category !== '专辑') {
              Button('归入专辑封面分类', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(44).width('100%')
                .backgroundColor(AppDesign.control(this.appDark))
                .fontColor(AppDesign.text(this.appDark))
                .onClick(() => {
                  this.library.categorizeAlbum(this.assets[this.contentIndex]).then((): void => {
                    if (!this.alive) return;
                    this.assets = this.library.items.slice();
                    this.toast('已归入专辑分类');
                  }).catch((error: Error): void => { if (this.alive) this.toast(error.message); });
                })
            }

            Button(this.libraryPurpose === 'album' ? '使用这张封面' : '使用这个素材', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(48).width('100%')
              .backgroundColor(AppDesign.selected(this.appDark))
              .fontColor(AppDesign.onSelected(this.appDark))
              .enabled(!this.busy)
              .onClick(() => this.confirmLibraryAsset())
          }.width('100%').padding(20)
        }.width('100%').layoutWeight(1).scrollBar(BarState.Off)
      }
    }
    .width('100%')
    .height('100%')
    .padding({ bottom: this.safeBottom + 8 })
    .backgroundColor(Color.Transparent)
    .enabled(!this.busy)
  }

  @Builder
  private secondaryMenu(items: MenuElement[]) {
    SecondaryMenu(items, this.appDark)
  }

  build() {
    Stack() {
      if (!this.libraryMode) {
        Column()
          .width('100%')
          .height('100%')
          .backgroundColor(AppDesign.background(this.appDark))
          .opacity(this.entranceChrome)
          .hitTestBehavior(HitTestMode.None)
      }
      if (!this.ready) {
        Column({ space: 16 }) {
          Text(this.error || '正在打开…').fontColor(AppDesign.text(this.appDark))
          Button('返回', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(44)
            .fontColor(AppDesign.text(this.appDark))
            .backgroundColor(AppDesign.surface(this.appDark))
            .onClick(() => this.onCancel())
        }.width('100%').height('100%').justifyContent(FlexAlign.Center).backgroundColor(AppDesign.background(this.appDark))
      } else if (this.libraryMode) {
        this.libraryPage()
      } else {
        this.editor()
      }
      if (this.busy) {
        Column({ space: 8 }) {
          LoadingProgress().width(28).height(28).color(AppDesign.text(this.appDark))
          Text('正在处理…').fontSize(12).fontColor(AppDesign.text(this.appDark))
        }
        .padding(20)
        .borderRadius(20)
        .backgroundColor(this.appDark ? '#D825231F' : '#E0F6F2E9')
        .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
        .hitTestBehavior(HitTestMode.Block)
      }
      Column()
        .width(1)
        .height(1)
        .bindSheet($$this.sheet, this.sheetBody, {
          height: '78%',
          preferType: this.viewportW >= 600 ? SheetType.CENTER : SheetType.BOTTOM,
          width: Math.min(560, this.viewportW),
          keyboardAvoidMode: SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,
          showClose: false,
          dragBar: true,
          backgroundColor: sheetBackground(this.appDark),
          maskColor: this.appDark ? '#88000000' : '#40000000',
          blurStyle: BlurStyle.NONE,
          onWillDismiss: (action: DismissSheetAction) => {
            if (this.busy) return;
            if (this.sheetType === 'materials' && this.materialReturnSheet) {
              this.closeSheet();
              return;
            }
            this.materialReturnSheet = '';
            this.sheet = false;
            action.dismiss();
          }
        })
    }
    .width('100%')
    .height('100%')
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
  }
}
