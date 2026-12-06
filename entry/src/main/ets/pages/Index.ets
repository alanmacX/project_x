import { loadPetArtwork, loadPetClockRooms, projectCurrentPet } from '../model/PetAppearanceHost';
import { PetAppearanceArtwork, projectPetCard, followsPetSpace, followsPetClockRoom, setPetClockRoomAssets, PetClockSpaceFiles } from '../model/PetAppearanceProjection';
import { WidgetFrameMetrics, widgetFrameMetrics } from '../model/WidgetFrameGeometry';
import { rememberedGalleryPreview } from '../model/GalleryPreviewCache';
import { registerWidget, selectWidgetCanvas } from '../model/WidgetRegistry';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { SecondaryMenu } from '../views/SecondaryMenu';
import { SpaceCollection, collectableCard } from '../model/SpaceCollection';
import { SpaceObjectSheet } from '../views/SpaceObjectSheet';
import { RecoveryCenterSheet } from '../views/RecoveryCenterSheet';
import { RecoveryWorkItem, StartupRecoveryCandidate, prepareDetachedRestoreState, listStartupRecoveryCandidates, executeStartupRecovery, stageRecoveryDiagnosticsFile } from '../model/LibraryRecovery';
import { recoverLibraryFromValues } from '../model/LibraryStorage';
import { PrivateArchiveImportResult, copyBytesToPickerUri } from '../model/PrivateLibraryArchive';
import { exportPrivateArchiveJob, importPrivateArchiveJob } from '../model/PrivateArchiveFiles';
import { CanvasEditHistory, CanvasEditSnapshot, canvasEditSnapshot } from '../model/CanvasEditHistory';
import { placeAddedTemplate, enforceSingleTemplateFill, templateFillState, restoreTemplateFillState } from '../model/TemplateFillPolicy';
import { CUSTOMIZER_ENTER_DURATION, CUSTOMIZER_EXIT_DURATION } from '../model/CustomizerTransition';
import { CardCustomizer } from '../views/CardCustomizer';
import { MaterialAsset, writeMaterialFile } from '../model/MaterialAssets';
import { MinutePulse } from '../model/MinutePulse';
import { TemplatePhotoEditor } from '../views/TemplatePhotoEditor';
import { cardCapabilities, replaceCardCapability } from '../model/TemplateSources';
import { compositionDefinition } from '../model/CompositionCatalog';
import { compositionPaletteState, restoreCompositionPalette, setCompositionPalette } from '../model/CompositionPalette';
import { templateColors } from '../model/TemplateScene';
import { prepareTemplateDigits } from '../model/TemplateFont';
import { makeTemplateCards, applyPetTemplatePortrait, applyPetPoseAssets } from '../model/TemplateFactory';
import { isPetTemplate } from '../model/CardTemplate';
import { templateDefinition, CardTemplate, copyCardTemplate } from '../model/CardTemplate';
import { CardTemplatePicker } from '../views/CardTemplatePicker';
import { CompanionPetSheet } from '../views/CompanionPetSheet';
import { CompanionPetView } from '../views/CompanionPetView';
import { removePetFramePhoto } from '../model/PetFramePhoto';
import { PET_ICON_SIZE, PetSpaceOverlay, petHomeX, petHomeY } from '../views/PetSpaceOverlay';
import { AppTutorialOverlay } from '../views/AppTutorialOverlay';
import { PetProfile, PetPlacement, loadPetProfile, savePetProfile, normalizePetProfile, normalizePetPlacement, resolvePetAction, recordPetBondEvent, petAppearanceKey, petClockRoomKey } from '../model/PetProfile';
import { getLibraryPreferences } from '../model/LibraryStorage';
import { toggleTemplateCanvasFill } from '../model/TemplateCanvasPlacement';
import { bindMaterialAlbum } from '../model/MaterialBinding';
import { projectCapabilityData } from '../model/CapabilityProjection';
import { prepareSceneImages, trimSceneImages } from '../model/SceneImageCache';
import { GalleryAnchor, GalleryController, galleryReturnTargetVisible } from '../model/CanvasGallery';
import { primeGalleryPreviews, pruneGalleryPreviews } from '../model/GalleryPreviewCache';
import { cardActionAnchor, CardActionAnchor } from '../model/CardActionPlacement';
import { CANVAS_PAGE_DURATION } from '../model/CanvasPageMotion';
import { navigationChrome } from '../model/NavigationChrome';
import lazy { CanvasGallery } from '../views/CanvasGallery';
import { depthElement, hasDepthSubject, internalDepth, depthOwner, depthRenderCards } from '../model/DepthComposition';
import { canvasRotationEnabled } from '../model/CanvasRotation';
import { prepareReadingTints, ReadingTintRequest, ReadingTintResult } from '../model/ReadingMaterialWorker';
import { cardSource, hash } from '../model/BackgroundInputs';
import { cardCapabilityRenderTick } from '../model/CapabilityClock';
import lazy { HookPlacement } from '../views/HookPlacement';
import lazy { EditorVisualChoices } from '../views/EditorVisualChoices';
import { editorWorkspace, EditorWorkspace } from '../model/EditorWorkspace';
import { applyEditorShape, editorReadingPlacement } from '../model/EditorVisualChoices';
import { sameTimetable, useSavedTimetable } from '../model/TimetableLibrary';
import { edgeAttachment } from '../model/EdgeAttachment';
import { capabilityAttachmentEdges } from '../model/CanvasLayout';
import { preferredReadingStyle, defaultReadingStyle } from '../model/ReadingStylePolicy';
import { CompositionOverflow, compositionOverflow, isReadingComposition, snapComposition, readingStyles } from '../model/ReadingComposition';
import { CenterGuides } from '../views/CenterGuides';
import lazy { ReadingComparison } from '../views/ReadingComparison';
import { CardDeletionFlight } from '../views/CardDeletionFlight';
import lazy { enhanceImageJob, supportsSuperResolution } from '../model/SuperResolution';
import { EnhancementPreview } from '../views/EnhancementPreview';
import { revealStartup } from '../model/StartupPresentation';
import { removeStagedTemplate } from '../model/IncomingTemplate';
import { workspaceLayout, canvasToolsLayout } from '../model/WorkspaceLayout';
import { cardContainsPoint } from '../model/CardHitTest';
import lazy { SceneSchedulePanel } from '../views/SceneSchedulePanel';
import { SceneRule, SavedSceneLayout, normalizeSceneRules } from '../model/SceneScheduleSchema';
import { ScheduledScene, SceneOccurrence, activeSceneRule, nextSceneBoundary, projectScheduledScene, resolveScheduledScene, captureSceneLayout, dismissScene, setNormalSceneLayout, refreshNormalSceneLayout } from '../model/SceneSchedule';
import { EditorLayerMotion } from '../model/EditorLayerMotion';
import lazy { EditorLayerTarget, EditorLayerHandles } from '../views/EditorLayerControls';
import { startupMark } from '../model/StartupTrace';
import { image } from '@kit.ImageKit';
import { formBindingData, formInfo, formProvider } from '@kit.FormKit';
import { Want } from '@kit.AbilityKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { assertCanvasCapacity, CANVAS_CARD_TARGET, CANVAS_CARD_LIMIT, canvasCapacityHint } from '../model/CanvasCapacity';
import { AddFormMenuItem, SymbolGlyphModifier, FrameCallback, LengthMetrics, curves } from '@kit.ArkUI';
import { chromeMaterial, sheetBackground, menuBackground, immersiveChrome, prepareChromeMaterial } from '../model/ChromeMaterial';
import { ensurePetPortraitFile, ensurePetPoseAssets, ensurePetClockSpaceFiles, prunePetRenderTemps } from '../model/PetThumbnailCache';
import { PetPoseAsset, PetPortraitPose, PET_WIDGET_POSES, petTemplatePoses } from '../model/PetTemplatePerformance';
import { illuminatedPillLight } from '../model/SpatialLight';
import lazy { TimeCapabilitySettings } from '../views/TimeCapabilitySettings';
import lazy { SettingsSelect } from '../views/SettingsSelect';
import lazy { BackgroundFrameSettings } from '../views/BackgroundFrameSettings';
import lazy { SettingsSegmented } from '../views/SettingsSegmented';
import lazy { SettingsCounter } from '../views/SettingsCounter';
import { canvasToolsMotion, canvasToolsTransition, settingsContentSwap, settingsReveal, settingsDialogOpen, settingsDialogClose } from '../model/SettingsMotion';
import lazy { CapabilityDetails } from '../views/CapabilityDetails';
import lazy { WeekTimetable } from '../views/WeekTimetable';
import lazy { CapabilityPicker } from '../views/CapabilityPicker';
import { capabilityDescriptor } from '../model/CapabilityCatalog';
import { capabilityPreset } from '../model/CanvasLayout';
import { BatteryObserver } from '../model/BatteryObserver';
import { needsDataRefresh, capabilityRequestKey } from '../model/CapabilityData';
import { readCapability, invalidateCapabilityRead } from '../model/CapabilityService';
import lazy { WeatherSettings } from '../views/WeatherSettings';
import lazy { refreshWeatherLocation } from '../model/WeatherLocation';
import { WEATHER_KIND, WeatherSnapshot, decodeWeatherSnapshot } from '../model/WeatherData';
import { readLocalWeather, publishLocalWeather } from '../model/WeatherCache';
import lazy { CapabilitySettings } from '../views/CapabilitySettings';
import { primeRenderContours } from '../model/RenderContours';
import { storageSnapshot } from '../model/StorageSnapshot';
import { CanvasEntry, withScenePolicy, sceneDocumentExists } from '../model/CanvasLibrary';
import lazy { GroupSelection } from '../views/GroupSelection';
import { GroupBox, groupBox, groupMinimumScale, transformGroup } from '../model/GroupGeometry';
import { BoardMotion, GroupPose } from '../model/BoardMotion';
import { combineCards, ungroupCards, groupMembers, groupDragBounds, cleanGroups } from '../model/CardGroups';
import lazy { PhotoCrop } from '../views/PhotoCrop';
import lazy { prepareSceneRelief } from '../model/SceneRelief';
import { CanvasFrame } from '../views/CanvasFrame';
import { CanvasBackdrop } from '../views/CanvasBackdrop';
import { CanvasBackground, FridgeState, normalizeState, normalizeBackground, contrastingInk } from '../model/CardSchema';
import { backgroundSignature, createSmartBackground, importBackgroundPhoto, cropBackgroundPhoto } from '../model/BackgroundWorker';
import lazy { exportTemplate, inspectTemplate, materializeTemplateUri } from '../model/TemplateFiles';
import lazy { TemplateSummary, importedCards, fitImportedCanvas, remapSceneSchedules } from '../model/TemplatePackage';
import { picker } from '@kit.CoreFileKit';
import { ShareImageFooter } from '../views/ShareImageFooter';
import lazy { sharePixelMap, shareTemplateFile } from '../model/ImageShare';
import { taskpool } from '@kit.ArkTS';
import { common } from '@kit.AbilityKit';
import { AppDesign } from '../model/AppDesign';
import { arrivalOffset } from '../model/ArrivalGeometry';
import { motionFrameRate } from '../model/MotionPolicy';
import { HdsTabs, HdsTabsController, HdsNavigation, HdsNavigationTitleMode, IconStyleMode, TextStyleMode, ScrollEffectType, BlurStrategy, hdsMaterial } from '@kit.UIDesignKit';
import { EditorViewport, editorViewport } from '../model/EditorViewport';
import { SelectionHandles, selectionHandles } from '../model/SelectionHandles';
import { CardEditHistory } from '../model/CardEditHistory';
import lazy { ColorSetting } from '../views/ColorSetting';
import lazy { ColorSelector } from '../views/ColorSelector';
import { FridgeStore, FridgeCard, CanvasElement, ElementBox, ShapePoint, CapBlock, BOARD_W, BOARD_H, materialColors, shapeRadius, typeLabel } from '../model/FridgeModel';
import { CardCanvas } from '../views/CardCanvas';
import { cardStorageShell, cardViewSnapshot, cardRenderSnapshot } from '../model/CardViewSnapshot';
import { CardFace } from '../views/CardFace';
import { sceneRect, SceneRect, layerLabel } from '../model/SceneLayout';
import lazy { extractSubject, repairSubject } from '../model/SubjectShape';
import { BoardCard } from '../views/BoardCard';
import { constrainCapabilityDrag, cardCapabilityMinimum, capabilityBox, capabilityPlacement, safeContentBox, clampCardGeometry, ensureCapabilitySize, subjectSurfaceFactor, cardHandlePoint } from '../model/CanvasLayout';
import { fileIo } from '@kit.CoreFileKit';
import { cropCardToSubject } from '../model/SubjectGeometry';
import { applyCalendarAction } from '../model/CapabilityActions';
import { CapabilityView } from '../views/CapBlockView';
import { capabilityMinimum } from '../model/CapabilityMetrics';
import { photoAccessHelper } from '@kit.MediaLibraryKit';

const THEMES: string[] = ['white', 'cream', 'kraft', 'mint', 'blue', 'pink', 'dark'];
const EDITOR_NAV_INSET: number = 56;
const EDITOR_SAFE_GAP: number = 4;
const SHAPES: string[] = ['rect', 'round', 'pill', 'blob'];

/** Start a transition after the inspector's first measure, not on a guessed timer. */
class PreparedTransition extends FrameCallback {
  private start: () => void;
  private idle: boolean;
  constructor(start: () => void, idle: boolean = false) { super(); this.start = start; this.idle = idle; }
  // Idle callbacks can be indefinitely deferred on a busy/high-refresh display.
  // Queue transitions after the frame's synchronous measure/layout instead.
  onFrame(_time: number): void { if(!this.idle)setTimeout(()=>this.start(),0); }
  onIdle(_budget: number): void { if(this.idle)this.start(); }
}

@Entry
@Component
struct Index {
  @State navMenuOpen:boolean=false;
  @State navMenuItems:MenuElement[]=[];
  @State navMenuX:number=0;
  @State navMenuY:number=0;
  private navMenuResult:number=-1;
  private navMenuResolve:((index:number)=>void)|null=null;
  @State heroHideContent: boolean = false;
  private batteryObserver:BatteryObserver=new BatteryObserver();
  private refreshingCapabilities:boolean=false;
  private widgetRouteTimer:number=-1;
  private widgetRouteRunning:boolean=false;
  private widgetRoutePending:boolean=false;
  private widgetRouteRequest:number=0;
  @State deletionId:string='';
  @State deletionBitmap:image.PixelMap|undefined=undefined;
  private deletionX:number=0;private deletionY:number=0;
  private deletionW:number=0;private deletionH:number=0;private deletionAngle:number=0;
  private deletionTimer:number=-1;
  private enhancementDialog: CustomDialogController | null = null;
  private enhancementOpen: boolean = false;
  @State readingComparisonOpen: boolean = false;
  @State enhancingSubject: boolean = false;
  @State enhancingBackground: boolean = false;
  private photoCropDialog: CustomDialogController | null = null;
  @State galleryVisible: boolean = true;
  @State workspaceMounted: boolean = false;
  @State galleryMounted: boolean = true;
  private galleryAnchor: GalleryAnchor|null = null;
  private galleryAnchorWidth:number=0;
  private galleryAnchorHeight:number=0;
  @State galleryHeroSource:string='';
  @State private galleryReturnAnimating:boolean=false;
  @State galleryArtworkOpacity:number=1;
  @State galleryHeroOpacity:number=1;
  @State galleryHeroId:string='';
  @State galleryHeroX:number=0;
  @State galleryHeroY:number=0;
  @State galleryHeroW:number=0;
  @State galleryHeroH:number=0;
  @State private fillAnimating: boolean = false;
  @State private fillBackdropOpacity: number = 0;
  @State private fillPreviousBackground: CanvasBackground | null = null;
  @State private fillCardId: string = '';
  @State private fillTx: number = 0;
  @State private fillTy: number = 0;
  @State private fillScaleX: number = 1;
  @State private fillScaleY: number = 1;
  @State private fillRot: number = 0;
  private galleryController: GalleryController = new GalleryController();
  private galleryFrameResolve: (()=>void)|null = null;
  @State galleryTransitioning: boolean = false;
  private galleryTransitionGeneration: number = 0;
  private galleryTransitionTimer: number = -1;
  @State galleryRevision: number = 0;
  @StorageLink('launchFromWidget') @Watch('widgetLaunchChanged') launchFromWidget: boolean = false;
  @State canvasChanging: boolean = false;
  @State canvasEntries: CanvasEntry[] = [];
  @State canvasName: string = '我的画布';
  @StorageLink('routeCanvasId') @Watch('canvasRouteChanged') routeCanvasId: string = '';
  @State groupSelecting: boolean = false;
  @State groupSelection: string[] = [];
  @State boardMotion: BoardMotion = new BoardMotion();
  private movingGroupIds: string[] = [];
  private store: FridgeStore = new FridgeStore();
  @State @Watch('homeToolsChanged') scheduleOpen:boolean=false;
  @State sceneEditing:boolean=false;
  @State scenePanelTab:number=0;
  private scenePanelDraft:SceneRule|null=null;
  @State sceneEntries:CanvasEntry[]=[];
  @State copyTargetOpen:boolean=false;
  private sceneReturnId:string='';
  private sceneNavigationBusy:boolean=false;
  private scenePanelGeneration:number=0;
  private sceneToggleRequests:Record<string,number>={};
  @State scheduleRules:SceneRule[]=[];
  @State savedLayouts:SavedSceneLayout[]=[];
  @State normalLayoutId:string='';
  @State @Watch('syncDockBgState') scheduledName:string='';
  @State scheduledFocusId:string='';
  @State @Watch('syncDockBgState') scheduleTransition:boolean=false;
  @State schedulePhase:number=0;
  private timedScene:ScheduledScene|null=null;
  private scheduleVisualGeneration:number=0;
  private scheduleOverride:SceneRule|null=null;
  private scheduleTimer:number=-1;
  private scheduleGeneration:number=0;
  private scheduling:boolean=false;
  private context: Context | null = null;
  @State spaceObjectOpen:boolean=false;
  @State spaceObject:FridgeCard=new FridgeCard();
  @State spaceObjectName:string='';
  private spaceEditPending:string='';
  private spaceObjectCanvas:string='';
  @State recoveryCenterOpen:boolean=false;
  @State tutorialOpen:boolean=false;
  @State recoveryFilterIndex:number=0;
  @State startupCandidates:StartupRecoveryCandidate[]=[];
  @State startupRecovering:boolean=false;
  private frameRate: ExpectedFrameRateRange = motionFrameRate();
  private maintenanceTimer: number = -1;
  @State arriving: boolean = false;
  @State arrival: number = 0;
  @State private layerMotion:EditorLayerMotion = new EditorLayerMotion();
  private saveTimer: number = -1;
  private previewTimer: number = -1;
  private alive: boolean = true;
  private minutePulse:MinutePulse=new MinutePulse(()=>this.clockPulse());
  private layerStartX: number = 0;
  private layerStartY: number = 0;
  private layerFreeStart:boolean=false;
  private scroller: Scroller = new Scroller();
  private detailScroller: Scroller = new Scroller();
  private canvasHistory:CanvasEditHistory=new CanvasEditHistory();
  private canvasEditBefore:CanvasEditSnapshot|null=null;
  @State layerDragId:string='';
  @State layerDropId:string='';
  private layerDragStart:number=0;
  private layersScroller:Scroller=new Scroller();
  private layerScrollStart:number=0;
  private layerDragOffset:number=0;
  private layerListY:number=0;
  private layerListHeight:number=0;
  private layerScrollTimer:number=-1;
  private layerScrollDirection:number=0;
  private history: CardEditHistory = new CardEditHistory();
  private gestureGroup: string = '';
  @State undoAvailable: boolean = false;
  @State redoAvailable: boolean = false;
  @StorageLink('safeTop') @Watch('layoutBoard') safeTop: number = 36;
  @StorageLink('safeBottom') @Watch('layoutBoard') safeBottom: number = 24;
  @StorageLink('editCardId') @Watch('routeChanged') routedId: string = '';
  @StorageLink('viewCardId') @Watch('viewRouteChanged') viewRouteId: string = '';
  @StorageLink('incomingTemplateUri') @Watch('incomingTemplateChanged') incomingUri: string = '';
  @StorageLink('incomingTemplateError') @Watch('incomingTemplateChanged') incomingError: string = '';
  private incomingReview: boolean = false;
  private templateReviewOpen: boolean = false;
  private incomingTimer: number = -1;
  private incomingDeferred: string = '';
  @State viewing: boolean = false;
  @State ready: boolean = false;
  @State error: string = '';
  @State @Watch('syncDockBgState') cards: FridgeCard[] = [];
  @State private dockHasBg: boolean = false;
  @State cardIds: string[] = [];
  @State depthSceneIds:string[]=[];
  @State depthSceneMap:Record<string,FridgeCard>={};
  @State cardMap: Record<string, FridgeCard> = {};
  @State revision: number = 0;
  @State selectedId: string = '';
  @State activeBoardId: string = '';
  @State editing: boolean = false;
  @State settingsTab: number = 0;
  @State scatter: number = 0;
  @State showBackgroundOptions: boolean = false;
  @State showLayerOptions: boolean = false;
  @State editorSection:number=0;
  @State editorSheetTab:number=0;
  @State editorExpanded:boolean=false;
  @State editorSheetHeightVp:number=0;
  @State editorSheetOpen:boolean=false;
  @State @Watch('homeToolsChanged') homeToolsOpen:boolean=false;
  @State homeToolsMoving:boolean=false;
  private homeToolsMotionGeneration:number=0;
  @State capabilityPickerOpen:boolean=false;
  @State addCardOpen:boolean=false;
  @State petSheetOpen:boolean=false;
  @State petSpaceOpen:boolean=false;
  @State petSpaceReturning:boolean=false;
  private petReturnTimer:number=-1;
  @State petSpaceSheetOpen:boolean=false;
  @State petProfile:PetProfile=new PetProfile();
  @State petPlacement:PetPlacement=new PetPlacement();
  private scheduleSuppressedCanvasId:string='';
  @State petPhase:number=0;
  private petProfileWrite: Promise<void> = Promise.resolve();
  private petArtwork: PetAppearanceArtwork = new PetAppearanceArtwork();
  private petArtworkKey: string = '';
  private petArtworkPendingKey: string = '';
  private petBoardProjection: WeakMap<FridgeCard, FridgeCard> = new WeakMap();
  private petArtworkRequest: number = 0;
  private resizeStart: ElementBox = new ElementBox();
  private rotateStart: number = 0;
  private rotationVector: ShapePoint = { x: 0, y: -40 };
  @State showEditorContent: boolean = false;
  private fingerStartX: number = 0;
  private fingerStartY: number = 0;
  private fingerLastX: number = 0;
  private fingerLastY: number = 0;
  private hasGlobalFinger: boolean = false;
  @State panelLeft: number = 20;
  @State panelTop: number = 450;
  @State panelWidth: number = 350;
  @State panelHeight: number = 250;
  private colorDialog: CustomDialogController | null = null;
  @State editorMounted: boolean = false;
  @State editorReady: boolean = false;
  @State editorContentStage: number = 0;
  private editorMountGeneration: number = 0;
  @State preview: FridgeCard = new FridgeCard();
  @State boardScale: number = 1;
  @State boardLeft: number = 0;
  @State boardTop: number = 60;
  @State boardHeight: number = 470;
  @State screenWidth: number = 390;
  @State screenHeight: number = 844;
  @State canvasAspect: number = 1;
  @State canvasDimension: string = '4*4';
  @State heroActive: boolean = false;
  private editorBackPending:boolean=false;
  @State creatingTransition: boolean = false;
  @State transitionClipX: number = 0;
  @State transitionClipY: number = 0;
  @State transitionClipW: number = 390;
  @State transitionClipH: number = 844;
  @State transitionClipRadius: number = 0;
  @StorageLink('appDark') @Watch('sceneThemeChanged') appDark: boolean = false;
  @State heroRect: SceneRect = new SceneRect();
  @State heroBase: SceneRect = new SceneRect();
  @State heroScale: number = 1;
  @State heroX: number = 0;
  @State heroY: number = 0;
  @State heroAngle: number = 0;
  @State editorOpacity: number = 0;
  @State boardOpacity: number = 1;
  private transitionTimer: number = -1;
  @StorageLink('widgetDimension') widgetDimension: string = '';
  @StorageLink('widgetAspect') @Watch('widgetFrameChanged') widgetAspect: number = 0;
  @State layerId: string = '';
  @State layerDrag: string = '';
  @State layerDX: number = 0;
  @State layerDY: number = 0;
  @State boxPreview: ElementBox = new ElementBox();
  @State elementPreview: CanvasElement = new CanvasElement();
  @State textValue: string = '';
  @State titleValue: string = '';
  @State paperValue: string = '';
  @State inkValue: string = '';
  @State elementColor: string = '';
  @State busy: boolean = false;
  @State canvasBackground: CanvasBackground = new CanvasBackground();
  @State @Watch('homeToolsChanged') backgroundOpen: boolean = false;
  @State backgroundContentStage:number=0;
  private backgroundMountGeneration:number=0;
  @State backgroundBusy: boolean = false;
  @State sharing: boolean = false;
  private backgroundGeneration: number = 0;
  private backgroundTimer: number = -1;
  private readingTintTimer:number=-1;
  private readingTintBusy:boolean=false;
  @StorageLink('appBackgrounded') @Watch('appWentBackground') appBackgrounded: boolean = false;
  private appWentBackground(): void {
    if(this.appBackgrounded) {
      this.cancelGalleryTransition();this.cancelForegroundRefresh();this.finishCardDeletion();
      if(!this.ready)return;
      if(this.scheduleTransition){this.scheduleVisualGeneration++;this.scheduleTransition=false;this.schedulePhase=0;this.timedScene=null;this.scheduledName='';this.scheduledFocusId='';this.renderBoard();}
      this.flushPendingEdits();
    } else if(this.ready) {this.scheduleForegroundRefresh();this.incomingTemplateChanged();}
  }
  private flushPendingEdits():void {
    if(this.previewTimer>=0||this.gestureGroup.length>0)this.flushPreview();
    // Changes already publish at their commit. A pure window roundtrip has no
    // edits to serialize or deliver, and page-hide/background must not duplicate it.
    if(this.saveTimer>=0)this.persist(true);
    this.store.repairDesktopSelection().catch((e:Error):void=>{console.warn('Desktop binding migration: '+e.message);});
  }
  @StorageLink('appWindowFocused') @Watch('windowFocusChanged') appWindowFocused:boolean=true;
  private windowFocusChanged():void {if(!this.appWindowFocused)this.cancelForegroundRefresh();else if(this.ready)this.scheduleForegroundRefresh();}
  private foregroundGeneration:number=0;
  private pageVisible:boolean=true;
  private cancelForegroundRefresh():void {
    this.foregroundGeneration++;
    if(this.foregroundRefreshTimer>=0)clearTimeout(this.foregroundRefreshTimer);
    this.foregroundRefreshTimer=-1;
  }

  @State repairingSubjects: boolean = false;
  @State templateDataIndex:number=0;
  @State photoEditorOpen:boolean=false;
  @State tick: number = Math.floor(Date.now()/60000)*60000;
  private foregroundRefreshTimer: number = -1;

  aboutToAppear(): void {
    this.alive = true;
    this.context = this.getUIContext().getHostContext() ?? null;
    prepareTemplateDigits(this.getUIContext());
    this.initialize();
    this.minutePulse.start();
    this.batteryObserver.start(()=>{invalidateCapabilityRead('battery');this.refreshLiveData(true);});
  }
  private clockPulse():void {
    if(!this.alive||!this.ready||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
    if(this.galleryTransitioning||this.canvasChanging||this.deletionId||this.readingComparisonOpen||this.gestureGroup||this.activeBoardId||this.heroActive||this.arriving){this.scheduleForegroundRefresh();return;}
    this.tick=Math.floor(Date.now()/60000)*60000;this.refreshLiveData(false);this.updateScheduledScene(true);
  }
  private initialize(): void {
    if (this.context === null) return;
    const materialReady=prepareChromeMaterial();
    this.store.init(this.context,this.routeCanvasId).then(async () => {
      const ctx = this.context;
      let tutorialSeen = true;
      if (ctx) {
        try {
          const prefs = await getLibraryPreferences(ctx);
          this.petProfile = await loadPetProfile(prefs);
          tutorialSeen = (await prefs.get('fridge_tutorial_seen_v2', '') as string) === '1';
          publishLocalWeather((await readLocalWeather(ctx)).snapshot);
        } catch (_) {}
      }
      await materialReady; startupMark('material-ready');
      if (this.routeCanvasId && this.routeCanvasId!==this.store.state.canvasId) await this.store.openCanvas(this.routeCanvasId);
      const widgetLaunch=AppStorage.get<boolean>('launchFromWidget')===true;
      const routedLaunch=widgetLaunch||this.routedId.length>0||this.viewRouteId.length>0;
      if(routedLaunch)await prepareSceneImages(this.store.state);
      this.refreshCanvasList();
      // Refresh host geometry for the next launch without changing the visible arrival aspect.
      // Cached host geometry is enough for first paint. System IPC must not hold the screen blank.
      this.store.refreshCanvasSpecs().catch(() => {});
      if (!this.alive) return;
      for (const card of this.store.state.cards) {
        if (!ensureCapabilitySize(card)) this.error = '部分卡片内部空间不足，请放大、更换形状或移除能力';
      }
      this.syncHostCanvasGeometry();
      // The launcher already animates the form into this window. A second cold
      // scatter/prepare sequence underneath it fights quick gesture cancellation.
      this.galleryVisible = !routedLaunch;this.workspaceMounted=routedLaunch;this.galleryMounted=!routedLaunch;this.galleryArtworkOpacity=routedLaunch?1:0;
      if(!routedLaunch)await primeGalleryPreviews(this.context!.cacheDir,this.canvasEntries.map((entry:CanvasEntry)=>entry.id));
      this.canvasBackground = this.store.state.background; this.layoutBoard();
      startupMark('geometry-ready');
      if(!this.alive)return;
      this.ready = true; this.render(); this.retainCanvasImages(); this.queueReadingTints();this.queueRelief(); startupMark('scene-ready');
      if (!routedLaunch && !tutorialSeen && !this.error) this.tutorialOpen = true;
      this.getUIContext().postFrameCallback(new PreparedTransition(()=>{startupMark('scene-idle');this.checkWeatherLocation(this.foregroundGeneration);},true));
      this.scheduleBackground(); this.routeChanged(); this.viewRouteChanged(); this.incomingTemplateChanged();
      if(!this.viewRouteId && this.routeCanvasId===this.store.state.canvasId)AppStorage.setOrCreate('routeCanvasId','');
      if(widgetLaunch && !this.editing && !this.viewing && this.cardIds.length>0)this.prepareWidgetScene();
      else this.getUIContext().postFrameCallback(new PreparedTransition(() => { revealStartup(); }));
      this.scheduleMaintenance();
      if(this.routeCanvasId&&this.routeCanvasId!==this.store.state.canvasId)this.scheduleWidgetRoute();

    }).catch((e: Error) => {
      this.error = e.message;
      this.loadStartupRecoveryCandidates();
      this.getUIContext().postFrameCallback(new PreparedTransition(() => { revealStartup(); }));
    });
  }
  private cacheMaintained:boolean=false;
  private scheduleMaintenance(): void {
    if(this.maintenanceTimer>=0)clearTimeout(this.maintenanceTimer);
    this.maintenanceTimer = setTimeout(() => {
      this.maintenanceTimer = -1;
      if (!this.alive) return;
      if(!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
      if (this.arriving || this.heroActive || this.activeBoardId || this.gestureGroup || this.editing || this.busy ||
        this.petSpaceOpen || this.petSpaceReturning) {
        this.scheduleMaintenance(); return;
      }
      // Opening an unchanged canvas is not an edit: do not reserialize it or
      // trigger a desktop delivery immediately after the entrance.
      if(!this.cacheMaintained&&this.context){
        this.cacheMaintained=true;
        prunePetRenderTemps(this.context.filesDir).catch(()=>{});
        const ids=this.store.catalog.canvases.concat(this.store.catalog.scenes).map(entry=>entry.id);
        pruneGalleryPreviews(this.context.cacheDir,ids,ids.map(id=>this.galleryController.preview(id))).then(result=>console.info('GalleryCache removed='+result.removed+' reclaimedBytes='+result.bytes)).catch(()=>{});
      }
      this.store.repairDesktopSelection().catch((e:Error):void=>{console.warn('Desktop binding migration: '+e.message);});
      this.syncSchedules(); this.updateScheduledScene(true);
      this.repairStoredSubjects(); this.refreshCapabilities();
    }, 1200);
  }
  private refreshCanvasList(): void {
    const next = this.store.catalog.canvases;
    const sameEntries = this.canvasEntries.length === next.length &&
      next.every((c: CanvasEntry, idx: number): boolean => this.canvasEntries[idx].id === c.id && this.canvasEntries[idx].name === c.name);
    if (!sameEntries) {
      this.canvasEntries = next.map((c: CanvasEntry): CanvasEntry => ({ id: c.id, name: c.name }));
    }
    this.sceneEntries = this.store.catalog.scenes.slice();
    this.canvasName = this.store.activeName;
  }
  private async openGalleryCanvas(id: string): Promise<void> {
    if (!this.alive || this.galleryTransitioning || this.canvasChanging || this.busy || this.sharing || this.sceneNavigationBusy) return;
    if(this.galleryReturnAnimating)this.cancelGalleryTransition();
    this.canvasChanging = true;this.galleryController.pausePreviews();const intentGeneration=this.galleryTransitionGeneration;
    // Animate the pixels the user actually tapped, even while a newer preview is pending.
    this.galleryAnchor=this.galleryController.anchor(id,false);this.galleryAnchorWidth=this.screenWidth;this.galleryAnchorHeight=this.screenHeight;
    try {
      if(id===this.store.state.canvasId&&this.workspaceMounted&&this.ready&&!this.timedScene&&!this.sceneEditing){
        // The active document and its decoded surfaces survived the gallery.
        // Reopening it must not flush/reload preferences and rebuild every card.
        this.scenePanelGeneration++;this.cancelScheduledTransition();this.timedScene=null;this.scheduleOverride=null;this.scheduledName='';this.scheduledFocusId='';
      }else{await this.loadCanvas(id,true);}
      if (!this.alive||intentGeneration!==this.galleryTransitionGeneration) return;
      this.sceneEditing = false; this.selectedId = ''; this.groupSelecting = false; this.groupSelection = [];
      this.canvasFlightX = 0; this.canvasFlightY = 0; this.canvasFlightAngle = 0;
      this.boardOpacity = 1; this.scatter = 0; this.startupCardCount = -1;
      await this.setGalleryPage(false);
    } catch (e) { this.templateError('画布打开未完成', e as Error); }
    finally { this.canvasChanging = false; this.armScheduleTimer(); this.updateScheduledScene(true);if(!this.galleryVisible)this.scheduleForegroundRefresh(); }
  }
  private async showGallery(): Promise<void> {
    if (this.galleryVisible || this.galleryTransitioning || this.arriving || this.heroActive || this.editing || this.viewing || this.canvasChanging || this.busy || this.sharing || this.deletionId || this.activeBoardId || this.sceneNavigationBusy) return;
    if (this.sceneEditing) { await this.leaveTimedScene(); return; }
    this.canvasChanging = true;
    this.cancelGalleryWarm();
    this.scenePanelGeneration++; this.cancelScheduledTransition(); this.timedScene = null; this.scheduleOverride = null; this.scheduledName = ''; this.scheduledFocusId = ''; this.scheduleSuppressedCanvasId = '';
    this.homeToolsOpen = false; this.scheduleOpen = false; this.backgroundOpen = false; this.canvasMoreOpen = false;
    this.selectedId = ''; this.groupSelecting = false; this.groupSelection = [];
    try {
      this.flushPendingEdits();
      // save() captures the current document synchronously; disk persistence and
      // disposable previews must never gate returning to the retained gallery.
      const id=this.store.state.canvasId,saved=this.store.save(false),wasMounted=this.galleryMounted;
      this.refreshCanvasList();
      if((!wasMounted||!this.galleryController.preview(id))&&this.context){
        await primeGalleryPreviews(this.context.cacheDir,this.canvasEntries.map((entry:CanvasEntry)=>entry.id));
        if(!this.alive)return;
      }
      this.galleryMounted=true;
      if(!wasMounted){await this.waitGalleryFrame();if(!this.alive)return;await this.waitGalleryFrame();if(!this.alive)return;}
      let measuredAnchor=this.galleryController.anchor(id,false);
      if(!measuredAnchor&&wasMounted){await this.waitGalleryFrame();if(!this.alive)return;measuredAnchor=this.galleryController.anchor(id,false);}
      if(measuredAnchor){this.galleryAnchor=measuredAnchor;this.galleryAnchorWidth=this.screenWidth;this.galleryAnchorHeight=this.screenHeight;}
      else if(this.galleryAnchor?.id!==id||this.galleryAnchorWidth!==this.screenWidth||this.galleryAnchorHeight!==this.screenHeight)this.galleryAnchor=null;
      await this.setGalleryPage(true);
      AppStorage.setOrCreate('launchFromWidget', false);
      if(this.scheduleTimer>=0){clearTimeout(this.scheduleTimer);this.scheduleTimer=-1;}
      saved.catch((error:Error)=>{if(this.alive)this.templateError('画布保存未完成',error);});
    } catch(e){this.templateError('返回首页未完成',e as Error);}
    finally{this.canvasChanging=false;}
  }

  private async createGalleryCanvas(name: string, dimension: string): Promise<void> {
    await this.newCanvas(false, name, dimension);
  }
  private async duplicateGalleryCanvas(id: string): Promise<void> {
    if (this.canvasChanging || this.busy || this.sharing || this.sceneNavigationBusy) return;
    this.canvasChanging = true;
    try {
      const source = await this.store.canvasSnapshot(id);
      await this.store.save(false);
      const next = this.store.createCanvas(this.canvasTitle(id) + ' 副本', source);
      await this.loadCanvas(next, true);
      if (this.alive) { this.boardOpacity = 1; this.startupCardCount = -1; await this.setGalleryPage(false); }
    } catch (e) { this.templateError('画布复制未完成', e as Error); }
    finally { this.canvasChanging = false; this.armScheduleTimer(); this.updateScheduledScene(true); }
  }
  private async renameGalleryCanvas(id: string, name: string): Promise<void> {
    if (this.canvasChanging || this.busy || this.sharing || !name.trim()) return;
    const previous = this.canvasTitle(id); this.canvasChanging = true;
    try { this.store.renameCanvas(name, id); await this.store.save(false); }
    catch (e) { this.store.renameCanvas(previous, id); this.templateError('名称保存未完成', e as Error); }
    finally { this.canvasChanging = false; this.refreshCanvasList(); this.galleryRevision++; }
  }
  private workspaceChromeVisible():boolean {
    return !this.galleryVisible&&!this.canvasChanging&&!this.galleryTransitioning&&!this.customizerOpen&&!this.materialLibraryOpen;
  }
  private cancelGalleryTransition(): void {
    this.galleryTransitionGeneration++;
    const release=this.galleryFrameResolve;this.galleryFrameResolve=null;release?.();
    if (this.galleryTransitionTimer >= 0) clearTimeout(this.galleryTransitionTimer);
    this.galleryTransitionTimer = -1; this.galleryReturnAnimating=false;this.galleryTransitioning = false;this.galleryHeroSource='';this.galleryHeroId='';this.galleryArtworkOpacity=this.galleryVisible?0:1;
  }
  private waitGalleryFrame():Promise<void>{
    return new Promise<void>((resolve)=>{
      this.galleryFrameResolve=resolve;
      this.getUIContext().postFrameCallback(new PreparedTransition(()=>{if(this.galleryFrameResolve===resolve)this.galleryFrameResolve=null;resolve();}));
    });
  }
  private animateReturnPreview():void {
    const id=this.store.state.canvasId;
    const anchor=this.galleryAnchor;
    const matching=anchor?.id===id;
    let shared=matching&&this.galleryAnchorWidth===this.screenWidth&&this.galleryAnchorHeight===this.screenHeight&&galleryReturnTargetVisible(anchor,this.screenWidth,this.screenHeight,this.safeTop,this.safeBottom);
    const livePreview=this.galleryController.preview(id);
    const cached=this.context?rememberedGalleryPreview(this.context.cacheDir,id):null;
    const diskPreview=cached?.path??'';
    const blankPreview=cached?.empty===true&&this.cards.some(card=>!card.hidden);
    const preview=blankPreview?'':(livePreview||(matching&&anchor?.preview?anchor.preview:diskPreview));
    const generation=this.galleryTransitionGeneration;
    // Prefer cached pixels. For the first card, animate just the artwork above
    // the gallery; never capture the full window or fade native navigation.
    this.galleryReturnAnimating=true;this.galleryHeroId=shared&&anchor?anchor.id:'';this.galleryHeroSource=preview;this.galleryHeroOpacity=1;
    this.galleryHeroX=this.boardLeft;this.galleryHeroY=this.boardTop;
    this.galleryHeroW=BOARD_W*this.boardScale;this.galleryHeroH=this.boardHeight;
    const finish=():void=>{
      if(!this.alive||generation!==this.galleryTransitionGeneration)return;
      if(this.galleryTransitionTimer>=0)clearTimeout(this.galleryTransitionTimer);
      this.galleryTransitionTimer=-1;this.galleryReturnAnimating=false;this.galleryHeroSource='';this.galleryHeroId='';
      // Only refresh the returned canvas preview after the fly-back animation settles cleanly.
      if(this.galleryVisible){
        this.galleryController.prepare(id).then(()=>{
          if(this.alive&&generation===this.galleryTransitionGeneration&&this.galleryVisible&&!this.galleryReturnAnimating){
            this.galleryController.resumePreviews();
          }
        }).catch(()=>{});
      }
    };
    this.galleryTransitionTimer=setTimeout(finish,CANVAS_PAGE_DURATION+160);
    const runReturnMotion=(allowRetry:boolean):void=>{
      if(!this.alive||generation!==this.galleryTransitionGeneration||!this.galleryVisible)return;
      if(!shared){
        const late=this.galleryController.anchor(id,false);
        if(late&&galleryReturnTargetVisible(late,this.screenWidth,this.screenHeight,this.safeTop,this.safeBottom)){
          this.galleryAnchor=late;this.galleryAnchorWidth=this.screenWidth;this.galleryAnchorHeight=this.screenHeight;this.galleryHeroId=late.id;shared=true;
        }else if(!late&&allowRetry){
          this.getUIContext().postFrameCallback(new PreparedTransition(()=>runReturnMotion(false)));
          return;
        }
      }
      if(shared){this.animateGalleryPreview(true,finish);}
      else{
        // Only a mostly offscreen tile uses the local fallback; never scroll the homepage.
        // The cached image dissolves locally; gallery interaction stays enabled.
        this.getUIContext().animateTo({duration:180,curve:Curve.Friction,expectedFrameRateRange:this.frameRate,onFinish:finish},()=>{
          this.galleryHeroOpacity=0;
          this.galleryHeroX=this.boardLeft+BOARD_W*this.boardScale*.01;this.galleryHeroY=this.boardTop+this.boardHeight*.01;
          this.galleryHeroW=BOARD_W*this.boardScale*.98;this.galleryHeroH=this.boardHeight*.98;
        });
      }
    };
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>runReturnMotion(true)));
  }
  private async setGalleryPage(library: boolean): Promise<void> {
    if (this.galleryVisible === library) return;
    this.cancelGalleryTransition();
    if(library){
      // Homepage is a preview list, not a live scene awaiting a handoff.
      this.galleryArtworkOpacity=0;this.galleryVisible=true;
      this.galleryTransitioning=false;this.animateReturnPreview();
      return;
    }
    const generation = this.galleryTransitionGeneration;
    this.galleryTransitioning = true;
    if(!library){
      this.workspaceMounted=true;
      // Mount and measure the destination under the still-opaque gallery, then flush its render commands.
      await this.waitGalleryFrame();
      if(!this.alive||generation!==this.galleryTransitionGeneration)return;
      await this.waitGalleryFrame();
      if(!this.alive||generation!==this.galleryTransitionGeneration)return;
      // Local artwork is decoded on mount; avoid a full-window GPU readback that stalls navigation.
      if(!this.alive||generation!==this.galleryTransitionGeneration)return;
    }
    const anchor=this.galleryAnchor;
    const hasPreview=anchor?.preview&&anchor.id===this.store.state.canvasId&&this.galleryAnchorWidth===this.screenWidth&&this.galleryAnchorHeight===this.screenHeight&&anchor.y+anchor.h>this.safeTop&&anchor.y<this.screenHeight-this.safeBottom;
    if(hasPreview&&anchor){
      // Both directions move the very same cached preview. Only its rectangle changes.
      this.galleryHeroId=anchor.id;this.galleryHeroOpacity=1;this.galleryHeroSource=anchor.preview;
      this.galleryArtworkOpacity=.001;
      this.galleryHeroX=anchor.x;this.galleryHeroY=anchor.y;
      this.galleryHeroW=anchor.w;this.galleryHeroH=anchor.h;
      await this.waitGalleryFrame();
      if(!this.alive||generation!==this.galleryTransitionGeneration)return;
    }
    const finish = (): void => {
      if (!this.alive || generation !== this.galleryTransitionGeneration) return;
      // Hand over at the exact landing rectangle, with no second fade or opacity reset.
      this.galleryArtworkOpacity=1;
      this.cancelGalleryTransition();
      this.armScheduleTimer(); this.updateScheduledScene(true);
    };
    // Page/chrome visibility is not part of the artwork animation transaction.
    this.galleryVisible=false;
    if(!hasPreview){finish();return;}
    this.galleryTransitionTimer=setTimeout(finish,CANVAS_PAGE_DURATION+160);
    this.animateGalleryPreview(false,finish);
  }
  private animateGalleryPreview(library:boolean,onFinish:()=>void):void {
    const anchor=this.galleryAnchor;
    this.getUIContext().animateTo({duration:CANVAS_PAGE_DURATION,curve:Curve.Friction,expectedFrameRateRange:this.frameRate,onFinish},()=>{
      if(!anchor||(!this.galleryHeroSource&&!this.galleryReturnAnimating))return;
      this.galleryHeroX=library?anchor.x:this.boardLeft;this.galleryHeroY=library?anchor.y:this.boardTop;
      this.galleryHeroW=library?anchor.w:BOARD_W*this.boardScale;this.galleryHeroH=library?anchor.h:this.boardHeight;
    });
  }
  @Builder
  canvasWorkspaceContent() {
    Stack({alignContent:Alignment.TopStart}) {
        Stack({alignContent:Alignment.TopStart}) {
        this.board()
        if (this.editing && this.editorReady) {
          // Backdrop and chrome are separate from the persistent card surface.
          Stack({ alignContent: Alignment.TopStart }) {
            Column().width('100%').height('100%').backgroundColor(this.appBackground())
            Column().width(this.editorViewportWidth()).height(this.editorCanvasHeight()).backgroundColor(this.appPanel())
              .position({ x: 0, y: this.safeTop + 76 })
          }.width('100%').height('100%').opacity(this.editorOpacity).hitTestBehavior(HitTestMode.None)
        }
        this.editingScene()
        if(!this.viewing&&this.canvasBackground.frameStyle!=='none'){CanvasFrame({snapshot:true,material:this.canvasBackground.frameMaterial,style:this.canvasBackground.frameStyle,cornerPercent:this.boardFrameMetrics().cornerPercent}).width(BOARD_W*this.boardScale).height(this.boardHeight).position({x:this.boardLeft,y:this.boardTop}).opacity(this.boardOpacity).zIndex(100003).hitTestBehavior(HitTestMode.None)}
        }.id('canvasArtwork').width('100%').height('100%').opacity(this.galleryArtworkOpacity)
          .translate({x:this.canvasFlightX,y:this.canvasFlightY})
          .rotate({angle:this.canvasFlightAngle,centerX:this.boardLeft+BOARD_W*this.boardScale/2,centerY:this.boardTop+this.boardHeight/2})
          .hitTestBehavior(this.canvasChanging?HitTestMode.BLOCK_DESCENDANTS:HitTestMode.Transparent)
        Stack({alignContent:Alignment.TopStart}) {
          if(this.floatingHome()){
            if(this.homeToolsOpen||this.scheduleOpen||this.backgroundOpen){
              Column(){this.phoneTools()}.width(this.screenWidth-32).height(this.homeToolsHeight())
                .position({x:16,y:this.screenHeight-this.safeBottom-26-this.homeToolsHeight()})
                .transition(canvasToolsTransition())
            }
          }else{this.homeLayers()}
          this.homeDock()
        }.width('100%').height('100%').opacity(this.arriving?1:this.boardOpacity)
          .visibility(this.workspaceChromeVisible()?Visibility.Visible:Visibility.Hidden)
          .accessibilityLevel(this.editing||this.viewing?'no-hide-descendants':'auto')
          .hitTestBehavior(this.editing||this.viewing||this.canvasChanging?HitTestMode.BLOCK_DESCENDANTS:HitTestMode.Transparent)
        if(this.scheduledFocusId && !this.editing && this.workspaceChromeVisible()) {
          ForEach(this.cards.filter((card:FridgeCard)=>card.id===this.scheduledFocusId),(card:FridgeCard)=>{
            Button({type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}) {}
              .width(card.w*this.boardScale+this.focusedFringe(card).left+this.focusedFringe(card).right).height(card.h*this.boardScale+this.focusedFringe(card).top+this.focusedFringe(card).bottom).backgroundColor(Color.Transparent)
              .position({x:this.boardLeft+card.x*this.boardScale-this.focusedFringe(card).left,y:this.boardTop+card.y*this.boardHeight/BOARD_H-this.focusedFringe(card).top})
              .zIndex(100004).enabled(!this.scheduleTransition).accessibilityText('关闭中央展示并恢复画布').onClick((event:ClickEvent)=>{if(cardContainsPoint(card,event.x-this.focusedFringe(card).left,event.y-this.focusedFringe(card).top,this.boardScale))this.restoreScheduledScene();})
          },(card:FridgeCard)=>card.id)
        }
        if(this.scheduledName && !this.editing && this.workspaceChromeVisible()) {
          Button(this.scheduleOverride?'结束预览':this.timedScene?.focusId?'点击恢复':this.scheduledName+' · 返回编辑',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
            .height(44).fontSize(13).fontColor(this.appText()).backgroundColor(this.appSurface()).attributeModifier(immersiveChrome(this.appDark))
            .position({x:this.boardLeft+12,y:this.boardTop+12}).zIndex(100005).enabled(!this.scheduleTransition).onClick(()=>this.restoreScheduledScene())
        }
        if(!this.editing && !this.viewing && !this.arriving && this.workspaceChromeVisible() && !this.homeToolsOpen && !this.groupSelecting && this.selectedGroup().length>1) {
          GroupSelection({motion:this.boardMotion,box:this.selectedGroupBox(),minimum:groupMinimumScale(this.selectedGroup()),maximum:this.groupMaximumScale(),
            viewportW:BOARD_W*this.boardScale,viewportH:this.boardHeight,
            onBegin:()=>this.beginGroupTransform(),onFinish:(scale:number,angle:number)=>this.finishGroupTransform(scale,angle),onCancel:()=>this.cancelGroupTransform()})
            .position({x:this.boardLeft,y:this.boardTop}).zIndex(100003).hitTestBehavior(this.homeToolsMoving?HitTestMode.None:HitTestMode.Transparent)
        }
          // The embedded sheet belongs to the stable window root, not a rebuilding navigation body.
          Column().width(1).height(1).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .bindSheet($$this.addCardOpen,this.addCardSheet,{height:this.tabletSheetHeight('85%'),preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:this.tabletSheetWidth(920),showClose:false,dragBar:true,backgroundColor:sheetBackground(this.appDark)})
          Column().width(1).height(1).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .bindSheet($$this.petSheetOpen,this.petStudioSheet,{height:this.tabletSheetHeight('82%'),preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:this.tabletSheetWidth(680),showClose:false,dragBar:true,backgroundColor:sheetBackground(this.appDark)})
          if(this.petPlacement.enabled && !this.editing && !this.viewing && !this.galleryVisible) {
            CompanionPetView({
              profile: this.petProfile,
              action: resolvePetAction(this.petProfile, this.cardIds.length > 0 ? (this.cardMap[this.cardIds[0]]?.capability?.k ?? '') : '', Date.now(), this.petPlacement.actionOverride),
              phase: this.petPhase,
              sizeVp: Math.max(46, Math.min(82, BOARD_W * this.boardScale * 0.24 * this.petPlacement.scale)),
              interactive: true,
              onTapPet: () => { this.petPhase++; this.openPetSpace(); }
            })
              .position({
                x: this.boardLeft + BOARD_W * this.boardScale * this.petPlacement.x - 32,
                y: this.boardTop + this.boardHeight * this.petPlacement.y - 32
              })
              .zIndex(100002)
          }
          Column().width(1).height(1).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
            .bindSheet($$this.editorSheetOpen,this.editorSectionSheet,{
              mode:SheetMode.EMBEDDED,preferType:SheetType.BOTTOM,
              detents:[this.editorWorkspace().body*.40+this.safeBottom,this.editorWorkspace().body*.78+this.safeBottom],
              detentSelection:this.editorControlHeight()+this.safeBottom,
              showClose:false,dragBar:true,enableOutsideInteractive:true,maskColor:Color.Transparent,
              backgroundColor:this.appSurface(),
              blurStyle:BlurStyle.NONE,scrollSizeMode:ScrollSizeMode.CONTINUOUS,
              onHeightDidChange:(height:number)=>this.editorSheetHeightChanged(height),
              onDetentsDidChange:(height:number)=>{const expanded=this.getUIContext().px2vp(height)>this.editorWorkspace().body*.60;this.editorExpanded=expanded;},
              onWillDismiss:(action:DismissSheetAction)=>this.dismissEditorSheet(action),onWillSpringBackWhenDismiss:(action:SpringBackAction)=>action.springBack()
            })
        if(!this.spaceObjectOpen&&!this.editing&&!this.viewing&&!this.arriving&&this.workspaceChromeVisible()&&!this.homeToolsOpen&&!this.groupSelecting&&this.selectedGroup().length<2&&!this.scheduledName&&!this.scheduleTransition) {
          Stack({alignContent:Alignment.TopStart}) {
          ForEach(this.cardIds.filter((id:string)=>id===this.selectedId&&!this.cardMap[id].hidden),(id:string)=>{
            BoardCard({controlsOnly:true,appDark:this.appDark,card:this.cardMap[id],motion:this.boardMotion,selected:true,scaleFactor:this.boardScale,yScaleFactor:this.boardHeight/BOARD_H,
              boardLeft:0,boardTop:0,controlViewportWidth:BOARD_W*this.boardScale,controlViewportHeight:this.boardHeight,
              onDelete:(id:string)=>this.deleteCard(id),onEdit:(id:string)=>this.openEditor(id),
              onInteraction:(active:boolean)=>this.boardInteraction(id,active),onCommit:(next:FridgeCard)=>this.commitGeometry(next)})
          },(id:string)=>id)
          }.width(BOARD_W*this.boardScale).height(this.boardHeight).position({x:this.boardLeft,y:this.boardTop}).clip(true).hitTestBehavior(HitTestMode.Transparent)
        }
        Column().width(1).height(1).position({ x: this.selectedActionAnchor().x, y: this.selectedActionAnchor().y })
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          .bindPopup(this.showCardActions(), { builder: this.cardActions, width: this.cardMap[this.selectedId]?.template?260:176, radius: 26, targetSpace: 8,
            placement: this.selectedActionAnchor().above ? Placement.Top : Placement.Bottom,
            popupColor: menuBackground(this.appDark),
            backgroundBlurStyle: BlurStyle.NONE,
            enableArrow: false, autoCancel: false, focusable: false, mask: false })
        if (this.editorMounted) { this.editor() }


        if (this.viewing) { this.detail() }
    }.width('100%').height('100%')
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP])
  }
  @Builder
  private galleryReturnArtwork(){
    Stack({alignContent:Alignment.TopStart}){
      CanvasBackdrop({snapshot:true,sceneBackground:this.canvasBackground,showFrame:false}).width('100%').height('100%').zIndex(-200000)
      ForEach(this.depthSceneIds,(id:string)=>{
        if(!this.sceneCard(id).hidden){
          CardFace({snapshot:true,card:this.sceneCard(id),scaleFactor:this.boardScale,tick:cardCapabilityRenderTick(this.sceneCard(id),this.tick)})
            .width(this.sceneCard(id).w*this.boardScale).height(this.sceneCard(id).h*this.boardScale)
            .position({x:this.sceneCard(id).x*this.boardScale,y:this.sceneCard(id).y*this.boardHeight/BOARD_H})
            .rotate({angle:this.sceneCard(id).rot,centerX:0,centerY:'100%'})
            .zIndex(this.sceneCard(id).z)
        }
      },(id:string)=>id)
      if(this.canvasBackground.frameStyle!=='none'){
        CanvasFrame({snapshot:true,material:this.canvasBackground.frameMaterial,style:this.canvasBackground.frameStyle,cornerPercent:this.boardFrameMetrics().cornerPercent})
          .width('100%').height('100%').zIndex(200000)
      }
    }.width(BOARD_W*this.boardScale).height(this.boardHeight).clip(true).borderRadius(this.boardFrameMetrics().radius)
      .scale({x:this.galleryHeroW/Math.max(1,BOARD_W*this.boardScale),y:this.galleryHeroH/Math.max(1,this.boardHeight),centerX:0,centerY:0})
      .position({x:this.galleryHeroX,y:this.galleryHeroY}).opacity(this.galleryHeroOpacity)
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no-hide-descendants').zIndex(200001)
  }
  @Builder
  canvasNavigation() {
    HdsNavigation() {
      this.canvasWorkspaceContent()
    }.titleMode(HdsNavigationTitleMode.MINI)
      .titleBar({ enableComponentSafeArea: true, avoidLayoutSafeArea: true, content: {
        title: { mainTitle: this.canvasName, subTitle: this.canvasDimension.replace('*', '×') },
        backIcon: { icon: new SymbolGlyphModifier($r('sys.symbol.chevron_left')).fontSize(20).fontColor([this.appText()]),
          label: this.sceneEditing ? '返回定时设置' : '返回作品库', type: IconStyleMode.NORMAL,
          isEnabled: !this.canvasChanging && !this.galleryTransitioning && !this.busy && !this.sharing, action: () => this.showGallery() },
        menu: { maxCount: 4, value: [{ content: {icon:new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')).fontColor([this.appText()]),label:'撤销',type:IconStyleMode.NORMAL,isEnabled:this.undoAvailable&&this.canvasHistoryEnabled(),action:()=>this.restoreHistory(false)} },{ content: {icon:new SymbolGlyphModifier($r('sys.symbol.arrow_clockwise')).fontColor([this.appText()]),label:'重做',type:IconStyleMode.NORMAL,isEnabled:this.redoAvailable&&this.canvasHistoryEnabled(),action:()=>this.restoreHistory(true)} },
          { content: { icon: new SymbolGlyphModifier($r('sys.symbol.picture_on_square')).fontSize(20).fontColor([this.appText()]),
            label: '素材库', componentId: 'materialLibraryTrigger', type: IconStyleMode.NORMAL, isEnabled: !this.canvasChanging && !this.galleryTransitioning && !this.busy && !this.sharing,
            action: () => this.openMaterialLibrary(false, false) } },
          { content: { label: '更多', type: TextStyleMode.NORMAL, componentId: 'shareCanvas',
          isEnabled: !this.canvasChanging && !this.galleryTransitioning && !this.busy && !this.sharing, action: () => this.canvasMoreMenu() } }] }
      }, style: navigationChrome(this.appDark, true) })
      .hideBackButton(false).hideToolBar(true).mode(NavigationMode.Stack).backgroundColor(Color.Transparent)
      .width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
      .hideTitleBar(this.editing||this.viewing||this.arriving||!this.workspaceChromeVisible())
      .bindSheet($$this.weatherSettingsOpen,this.weatherSheet,{height:this.screenWidth>=600?Math.min(620,Math.round(Math.min(this.screenWidth,this.screenHeight)*0.85)):'70%',preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,
        width:this.tabletSheetWidth(620),showClose:true,dragBar:true,backgroundColor:sheetBackground(this.appDark),
        keyboardAvoidMode:SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE})
      .clip(false).hitTestBehavior(HitTestMode.Transparent)
  }
  @State private weatherSettingsOpen:boolean=false;
  private weatherChanged():void {
    this.galleryController.refreshVisible();
    this.store.refreshWidgets().catch((e:Error)=>this.templateError('桌面天气未同步',e));
  }
  private checkWeatherLocation(generation:number):void {
    const context=this.context as common.UIAbilityContext|null;
    const active=():boolean=>this.ready&&this.alive&&this.pageVisible&&this.appWindowFocused&&!this.appBackgrounded&&
      !this.weatherSettingsOpen&&!this.editing&&generation===this.foregroundGeneration;
    if(context&&active())refreshWeatherLocation(context,active).then(changed=>{if(changed&&this.alive)this.weatherChanged();});
  }
  @Builder private weatherSheet() {
    Scroll() {WeatherSettings({appDark:this.appDark,onChanged:()=>this.weatherChanged()})}
      .width('100%').padding({left:20,right:20,top:18,bottom:24}).align(Alignment.Top)
  }
  private async bindPinnedForm(canvasId: string, dimension: string, formId: string): Promise<void> {
    const context = this.context as common.UIAbilityContext | null;
    if (!context || !formId || !canvasId) return;
    const rawDim = dimension || (canvasId === this.store.state.canvasId && this.store.state.canvasAspect >= 1.5 ? '2*4' : '4*4');
    const dim = rawDim === '2*2' || rawDim === '2x2' ? '2*2' : (rawDim === '2*4' || rawDim === '2x4' ? '2*4' : '4*4');
    try {
      if (canvasId === this.store.state.canvasId) await this.store.save(false);
      // AddFormMenuItem callback can fire before FridgeFormAbility.onAddForm finishes registering the form.
      // registerWidget uses INSERT OR IGNORE, making cross-process registration idempotent.
      await registerWidget(context, formId, dim);
      await selectWidgetCanvas(context, formId, canvasId, dim);
      await this.store.refreshWidgets();
      const title = this.canvasTitle(canvasId) || '画布';
      if (this.alive) this.getUIContext().getPromptAction().showToast({ message: '已将「' + title + '」添加到桌面' });
    } catch (e) {
      hilog.error(0x0000, 'AddFormMenu', 'bindPinnedForm failed form=%{public}s canvas=%{public}s err=%{public}s', formId, canvasId, (e as Error).message);
      if (this.alive) this.templateError('桌面绑定未完成', e as Error);
    }
  }
  private async pinCanvasToDesktop(): Promise<void> {
    const context = this.context as common.UIAbilityContext | null;
    if (!context) return;
    const rawDim: string = this.store.state.canvasDimension || (this.store.state.canvasAspect >= 1.5 ? '2*4' : '4*4');
    const dimStr: string = rawDim === '2*2' || rawDim === '2x2' ? '2*2' : (rawDim === '2*4' || rawDim === '2x4' ? '2*4' : '4*4');
    const dimension: number = dimStr === '2*2'
      ? formInfo.FormDimension.Dimension_2_2
      : dimStr === '2*4'
        ? formInfo.FormDimension.Dimension_2_4
        : formInfo.FormDimension.Dimension_4_4;
    try {
      const prefs = await getLibraryPreferences(context);
      await prefs.put('fridge_pending_pin_v1', JSON.stringify({
        canvasId: this.store.state.canvasId,
        dimension: dimStr,
        at: Date.now()
      }));
      await prefs.flush();
    } catch (_) {}
    const want: Want = {
      bundleName: context.abilityInfo.bundleName,
      abilityName: 'FridgeFormAbility',
      parameters: {
        'ohos.extra.param.key.form_dimension': dimension,
        'ohos.extra.param.key.form_name': 'FridgeForm',
        'ohos.extra.param.key.module_name': 'entry',
        'canvasId': this.store.state.canvasId
      }
    };
    try {
      formProvider.openFormManager(want);
    } catch (_) {
      this.getUIContext().getPromptAction().showToast({ message: '请在桌面双指捏合添加「冰箱贴」卡片' });
    }
  }
  @State private canvasMoreOpen: boolean = false;
  private currentCanvasFormWant(): Want {
    const context = this.context as common.UIAbilityContext | null;
    const bundleName = context?.abilityInfo?.bundleName ?? 'com.fridgewidget.app';
    const rawDim: string = this.store.state.canvasDimension || (this.store.state.canvasAspect >= 1.5 ? '2*4' : '4*4');
    const dimStr: string = rawDim === '2*2' || rawDim === '2x2' ? '2*2' : (rawDim === '2*4' || rawDim === '2x4' ? '2*4' : '4*4');
    const dimension: number = dimStr === '2*2'
      ? formInfo.FormDimension.Dimension_2_2
      : dimStr === '2*4'
        ? formInfo.FormDimension.Dimension_2_4
        : formInfo.FormDimension.Dimension_4_4;
    return {
      bundleName: bundleName,
      abilityName: 'FridgeFormAbility',
      parameters: {
        'ohos.extra.param.key.form_dimension': dimension,
        'ohos.extra.param.key.form_name': 'FridgeForm',
        'ohos.extra.param.key.module_name': 'entry',
        'canvasId': this.store.state.canvasId
      }
    };
  }
  @Builder
  private workspaceMoreMenu() {
    Menu() {
      AddFormMenuItem(this.currentCanvasFormWant(), 'homeCanvasSurface', {
        formBindingData: formBindingData.createFormBindingData({}),
        style: { options: { content: '添加到桌面' } },
        callback: (err: BusinessError, formId: string) => {
          this.canvasMoreOpen = false;
          if (err && err.code !== 0) {
            hilog.error(0x0000, 'AddFormMenu', 'workspace add failed code=%{public}d msg=%{public}s', err.code, err.message ?? '');
            const msg = err.code === 16501017 ? '桌面空间不足，请清理桌面后重试' : '添加失败，请在桌面双指捏合添加';
            this.getUIContext().getPromptAction().showToast({ message: msg });
            return;
          }
          if (formId) {
            const dim = this.store.state.canvasDimension || (this.store.state.canvasAspect >= 1.5 ? '2*4' : '4*4');
            this.bindPinnedForm(this.store.state.canvasId, dim, formId);
          }
        }
      })
      MenuItem({ content: '分享画布' }).onClick(() => { this.canvasMoreOpen = false; this.shareCanvasById(this.store.state.canvasId); })
      MenuItem({ content: '复制画布' }).onClick(() => { this.canvasMoreOpen = false; this.duplicateGalleryCanvas(this.store.state.canvasId); })
      MenuItem({ content: '导入作品' }).onClick(() => { this.canvasMoreOpen = false; this.pickTemplate(); })
      if (this.store.state.cards.some((card: FridgeCard): boolean => cardCapabilities(card).some(cap => cap.k === WEATHER_KIND))) {
        MenuItem({ content: '天气来源' }).onClick(() => { this.canvasMoreOpen = false; this.weatherSettingsOpen = true; })
      }
    }
  }
  private canvasMoreMenu(): void {
    this.navMenuX = this.screenWidth - 72;
    this.navMenuY = this.safeTop + 64;
    try {
      const rect = this.getUIContext().getComponentUtils().getRectangleById('shareCanvas');
      if (rect.size.width > 0) {
        this.navMenuX = Math.min(this.screenWidth - 16, this.getUIContext().px2vp(rect.windowOffset.x + rect.size.width));
        this.navMenuY = this.getUIContext().px2vp(rect.windowOffset.y + rect.size.height) + 4;
      }
    } catch (_) {}
    this.canvasMoreOpen = true;
  }
  private canvasRouteChanged(): void { if(this.ready && this.routeCanvasId) this.scheduleWidgetRoute(); }
  private widgetLaunchChanged(): void { if (this.ready && this.launchFromWidget) this.scheduleWidgetRoute(); }
  private async foregroundSchedules(generation:number):Promise<void> {
    try{await this.store.reloadSceneAcknowledgements();}catch(_){}
    if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||generation!==this.foregroundGeneration)return;this.syncSchedules();this.refreshLiveData();this.updateScheduledScene();this.scheduleMaintenance();this.queueRelief();this.queueReadingTints();this.scheduleBackground();
    if(this.context)this.checkWeatherLocation(generation);
    this.prewarmGalleryAfterWidgetLaunch();
  }
  private scheduleForegroundRefresh():void {
    this.cancelForegroundRefresh();
    if(!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
    const generation=this.foregroundGeneration;
    this.foregroundRefreshTimer=setTimeout(()=>{
      this.foregroundRefreshTimer=-1;if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||generation!==this.foregroundGeneration)return;
      if(this.deletionId||this.arriving||this.heroActive||this.activeBoardId||this.layerDrag||this.gestureGroup){this.scheduleForegroundRefresh();return;}
      // Resume/PageShow arrive together. Reconcile once after the system's
      // window entrance, instead of invalidating the entire scene twice in it.
      const tick=Math.floor(Date.now()/60000)*60000;if(tick!==this.tick)this.tick=tick;this.foregroundSchedules(generation);
    },700);
  }
  private syncSchedules():void {
    this.normalLayoutId=this.store.state.sceneBaseLayoutId;
    if(this.scheduleRules.length>0||this.store.catalog.sceneRules.length>0)this.scheduleRules=this.store.catalog.sceneRules.slice();
    if(this.savedLayouts.length>0||this.store.state.sceneLayouts.length>0)this.savedLayouts=this.store.state.sceneLayouts.slice();
  }
  private armScheduleTimer():void {
    if(this.scheduleTimer>=0)clearTimeout(this.scheduleTimer);if(this.galleryVisible||this.galleryTransitioning||!this.alive||!this.ready||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||(!withScenePolicy(this.store.state,this.store.catalog,this.appDark).sceneRules.some(r=>r.enabled)&&!canvasRotationEnabled(this.store.catalog.rotation)))return;
    const wait=Math.min(60000,Math.max(100,nextSceneBoundary(withScenePolicy(this.store.state,this.store.catalog,this.appDark),Date.now())-Date.now()));
    this.scheduleTimer=setTimeout(()=>{this.scheduleTimer=-1;this.updateScheduledScene();},wait);
  }
  private closeTutorial(): void {
    this.tutorialOpen = false;
    const ctx = this.context;
    if (!ctx) return;
    getLibraryPreferences(ctx).then(async (prefs): Promise<void> => {
      await prefs.put('fridge_tutorial_seen_v2', '1');
      await prefs.flush();
    }).catch((): void => {});
  }
  private scheduleInteractionBusy():boolean {return !!(this.deletionId||this.scheduleTransition||this.arriving||this.editing||this.viewing||this.heroActive||this.activeBoardId||this.gestureGroup||this.backgroundOpen||this.templateReviewOpen||this.incomingReview||this.sharing||this.busy||this.customizerOpen||this.materialLibraryOpen||this.addCardOpen||this.spaceObjectOpen||this.petSheetOpen||this.petSpaceOpen||this.recoveryCenterOpen||this.tutorialOpen||this.canvasMoreOpen||this.weatherSettingsOpen);}
  private clearScheduledSceneState():void {
    this.timedScene=null;this.scheduleOverride=null;this.scheduledName='';this.scheduledFocusId='';
  }
  private async updateScheduledScene(force:boolean=false):Promise<void> {
    if(this.galleryVisible||this.galleryTransitioning||!this.alive||!this.ready||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||this.sceneEditing||this.sceneNavigationBusy||this.canvasChanging)return;
    if(!this.scheduleOverride && this.scheduleSuppressedCanvasId && this.store.state.canvasId===this.scheduleSuppressedCanvasId)return;
    if(!this.scheduleOverride && !this.timedScene && (!withScenePolicy(this.store.state,this.store.catalog,this.appDark).sceneRules.some(r=>r.enabled)&&!canvasRotationEnabled(this.store.catalog.rotation))) {
      if(this.scheduleTimer>=0)clearTimeout(this.scheduleTimer);this.scheduleTimer=-1;return;
    }
    if(this.scheduling||this.scheduleInteractionBusy()) {
      if(this.scheduleTimer>=0)clearTimeout(this.scheduleTimer);this.scheduleTimer=setTimeout(()=>this.updateScheduledScene(force),1000);return;
    }
    this.scheduling=true;const generation=this.scheduleGeneration,baseId=this.store.state.canvasId;
    try {
      let next:ScheduledScene;
      if(this.scheduleOverride) {
        const o=new SceneOccurrence();o.rule=this.scheduleOverride;o.token='preview';o.start=Date.now();o.end=Number.POSITIVE_INFINITY;
        const target=await this.store.canvasSnapshot(o.rule.targetId);if(target.cards.length!==1)throw new Error('请先添加中央卡片');next=projectScheduledScene(withScenePolicy(this.store.state,this.store.catalog,this.appDark),o,target);
      } else next=await resolveScheduledScene(withScenePolicy(this.store.state,this.store.catalog,this.appDark),Date.now(),async(id:string):Promise<FridgeState|null>=>{
        if(!sceneDocumentExists(this.store.catalog,id))return null;return this.store.canvasSnapshot(id);
      });
      if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||generation!==this.scheduleGeneration||baseId!==this.store.state.canvasId||this.sceneEditing||this.sceneNavigationBusy||this.canvasChanging||this.scheduleInteractionBusy())return;
      if(!force&&next.key===(this.timedScene?.key??'base')&&next.normalState.canvasId===this.store.state.canvasId)return;
      await primeRenderContours(next.state.cards,storageSnapshot(next.state));
      if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||generation!==this.scheduleGeneration||baseId!==this.store.state.canvasId||this.sceneEditing||this.sceneNavigationBusy||this.canvasChanging||this.scheduleInteractionBusy())return;
      this.applyScheduledScene(next);
    } catch(_) {if(this.scheduleOverride){this.scheduleOverride=null;this.getUIContext().getPromptAction().showToast({message:'请先完成中央卡片，再预览场景'});}}
    finally {this.scheduling=false;this.armScheduleTimer();}
  }
  private cancelScheduledTransition():void {
    this.scheduleVisualGeneration++;this.scheduleGeneration++;
    this.scheduleTransition=false;this.schedulePhase=0;
  }
  private applyScheduledScene(next:ScheduledScene):void {
    const previous=this.timedScene?.key??'base',differentCanvas=(this.timedScene?.state.canvasId??this.store.state.canvasId)!==next.state.canvasId;
    if(previous!==next.key){this.backgroundGeneration++;if(this.backgroundTimer>=0)clearTimeout(this.backgroundTimer);this.backgroundTimer=-1;this.backgroundBusy=false;}
    const apply=():void=>{if(next.normalState.canvasId!==this.store.state.canvasId){this.store.adoptCanvas(next.normalState);this.syncHostCanvasGeometry();this.layoutBoard();this.refreshCanvasList();this.persist(false);}this.timedScene=next.ruleId?next:null;this.scheduledFocusId=next.focusId;this.scheduledName=next.ruleId?next.name||'定时场景':'';if(previous!==next.key||differentCanvas){this.selectedId='';this.groupSelecting=false;this.groupSelection=[];}this.canvasBackground=next.state.background;this.renderBoard();if(previous!==next.key||differentCanvas)this.store.refreshWidgets().catch((e:Error)=>this.templateError('桌面刷新未完成',e));if(!next.ruleId&&previous!=='base')this.scheduleBackground();};
    if(previous===next.key&&!differentCanvas){apply();return;}
    const transitionGeneration=++this.scheduleVisualGeneration;this.scheduleTransition=true;
    if(differentCanvas||next.focusId.length>0||(this.timedScene?.focusId??'').length>0) {
      this.getUIContext().animateTo({duration:260,curve:Curve.EaseIn,expectedFrameRateRange:this.frameRate,onFinish:()=>{
        if(!this.alive||transitionGeneration!==this.scheduleVisualGeneration)return;apply();this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
          if(!this.alive||transitionGeneration!==this.scheduleVisualGeneration)return;this.getUIContext().animateTo({duration:460,curve:Curve.Friction,expectedFrameRateRange:this.frameRate,onFinish:()=>{if(transitionGeneration===this.scheduleVisualGeneration)this.scheduleTransition=false;}},()=>this.schedulePhase=0);
        }));
      }},()=>this.schedulePhase=1);
    } else this.getUIContext().animateTo({duration:560,curve:Curve.Friction,expectedFrameRateRange:this.frameRate,onFinish:()=>{if(transitionGeneration===this.scheduleVisualGeneration)this.scheduleTransition=false;}},apply);
  }
  private scheduleOffset(id:string,horizontal:boolean):number {
    if(this.schedulePhase===0)return 0;const card=this.cardMap[id];if(!card)return 0;
    const rect=sceneRect(card,BOARD_W*this.boardScale,this.boardHeight),dx=rect.x+rect.w/2-BOARD_W*this.boardScale/2,dy=rect.y+rect.h/2-this.boardHeight/2;
    const horizontalExit=Math.abs(dx)/(BOARD_W*this.boardScale)>=Math.abs(dy)/this.boardHeight;
    return (horizontal===horizontalExit?(horizontal?(dx<0?-1:1):(dy<0?-1:1))*Math.max(BOARD_W*this.boardScale,this.boardHeight)*1.5:0)*this.schedulePhase;
  }
  private focusedFringeCard:FridgeCard|null=null;
  private focusedFringeScale:number=0;
  private focusedFringeValue:CompositionOverflow=new CompositionOverflow();
  private focusedFringe(card:FridgeCard):CompositionOverflow {
    if(this.focusedFringeCard!==card||this.focusedFringeScale!==this.boardScale){this.focusedFringeCard=card;this.focusedFringeScale=this.boardScale;this.focusedFringeValue=compositionOverflow(card,this.boardScale);}return this.focusedFringeValue;
  }
  private restoreScheduledScene():void {
    if(this.scheduleTransition)return;
    if(this.scheduleOverride)this.scheduleOverride=null;
    else if(this.timedScene)dismissScene(withScenePolicy(this.store.state,this.store.catalog,this.appDark),this.timedScene.ruleId,this.timedScene.occurrence,Date.now());
    this.syncSchedules();this.persist(true);this.updateScheduledScene(true);
  }
  private sceneThemeChanged():void {
    if(!this.ready)return;
    if(this.store.catalog.rotation.mode==='theme'){this.cancelScheduledTransition();this.updateScheduledScene(true);}
    if(!this.petSpaceOpen&&!this.petSpaceReturning)this.refreshPetArtwork(this.petProfile,true);
    else this.petWidgetSyncPending=true;
  }
  private async openScenePanel(tab:number=-1):Promise<void> {
    if(!this.alive||!this.pageVisible||this.sceneNavigationBusy||this.canvasChanging||this.editing)return;
    const request=++this.scenePanelGeneration;if(tab>=0)this.scenePanelTab=tab;
    this.homeToolsOpen=false;this.backgroundOpen=false;this.refreshCanvasList();this.syncSchedules();this.scheduleOpen=true;
    try{await this.store.upgradeTimedScenes();if(!this.alive||!this.pageVisible||request!==this.scenePanelGeneration||!this.scheduleOpen)return;this.refreshCanvasList();this.syncSchedules();}catch(e){if(this.alive&&this.pageVisible&&request===this.scenePanelGeneration)this.templateError('场景读取失败',e as Error);}
  }
  private async editTimedScene(id:string='',create:boolean=false,source:FridgeCard|null=null):Promise<void> {
    if(this.busy||this.canvasChanging||this.sceneNavigationBusy)return;this.sceneNavigationBusy=true;this.scenePanelGeneration++;this.cancelScheduledTransition();
    try{
    this.sceneReturnId=this.store.catalog.activeId;await this.store.save(false);
    if(create){id=this.store.createTimedScene('定时场景 '+(this.store.catalog.scenes.length+1),source??undefined);const rule=new SceneRule();rule.id=this.store.newId();rule.kind='focus';rule.centralOnly=true;rule.untilDismissed=false;rule.targetId=id;rule.name=this.store.activeName;rule.start=(new Date().getHours()*60+new Date().getMinutes()+5)%1440;rule.enabled=true;rule.createdAt=Date.now();this.store.catalog.sceneRules.push(rule);await this.store.save(false);}
    else if(!await this.store.openCanvas(id))throw new Error('定时场景不存在');
    await primeRenderContours(this.store.state.cards,storageSnapshot(this.store.state));
    this.copyTargetOpen=false;this.scheduleOpen=false;this.scheduleOverride=null;this.timedScene=null;this.scheduledName='';this.scheduledFocusId='';
    this.syncHostCanvasGeometry();this.layoutBoard();this.sceneEditing=true;this.selectedId='';this.groupSelecting=false;this.groupSelection=[];this.canvasBackground=this.store.state.background;this.refreshCanvasList();this.syncSchedules();this.render();
    if(this.store.state.cards.length===0)this.addCard();
    }catch(e){this.templateError('场景编辑未完成',e as Error);}finally{this.sceneNavigationBusy=false;}
  }
  private async leaveTimedScene():Promise<void> {
    if(this.sceneNavigationBusy)return;this.sceneNavigationBusy=true;
    try{await this.store.save(true);await this.loadCanvas(this.store.catalog.canvases.some(c=>c.id===this.sceneReturnId)?this.sceneReturnId:this.store.catalog.activeId);this.sceneEditing=this.store.catalog.scenes.some(c=>c.id===this.store.state.canvasId);if(!this.sceneEditing){this.syncSchedules();this.scheduleOpen=true;this.armScheduleTimer();this.updateScheduledScene(true);}}catch(e){this.templateError('场景保存未完成',e as Error);}finally{this.sceneNavigationBusy=false;this.armScheduleTimer();this.updateScheduledScene(true);}
  }
  private async toggleSceneRule(id:string,value:boolean):Promise<void> {
    const rule=this.store.catalog.sceneRules.find(r=>r.id===id);if(!rule)return;
    const request=(this.sceneToggleRequests[id]??0)+1;this.sceneToggleRequests[id]=request;rule.enabled=value;this.syncSchedules();
    const current=():boolean=>this.sceneToggleRequests[id]===request&&this.store.catalog.sceneRules.find(r=>r.id===id)===rule;
    try {
      if(value){const target=await this.store.canvasSnapshot(rule.targetId);if(!current())return;if(target.cards.length!==1){rule.enabled=false;this.getUIContext().getPromptAction().showToast({message:'请先添加中央卡片'});}else{rule.createdAt=Date.now();rule.dismissed='';}}
      if(!current())return;this.cancelScheduledTransition();this.syncSchedules();this.armScheduleTimer();await this.store.save(true);if(current())this.updateScheduledScene(true);
    } catch(e){if(!current())return;rule.enabled=false;this.syncSchedules();this.templateError('场景无法启用',e as Error);}
  }
  @Builder
  scheduleEditor() {
    SceneSchedulePanel({rules:this.scheduleRules,scenes:this.sceneEntries,canvases:this.canvasEntries,rotation:this.store.catalog.rotation,appDark:this.appDark,initialTab:this.scenePanelTab,initialDraft:this.scenePanelDraft,onTabChange:(index:number)=>this.scenePanelTab=index,onDraftChange:(draft:SceneRule|null)=>this.scenePanelDraft=draft,
      onCreate:()=>this.editTimedScene('',true),onEditCard:id=>this.editTimedScene(id),
      onRotation:rotation=>{this.store.catalog.rotation=rotation;this.cancelScheduledTransition();this.armScheduleTimer();this.store.save(true).then(()=>this.updateScheduledScene(true)).catch((e:Error)=>this.templateError('轮换设置未保存',e));},
      onSave:source=>{const rule=normalizeSceneRules([source])[0];if(!rule)return;rule.centralOnly=true;rule.kind='focus';rule.untilDismissed=false;rule.dismissed='';rule.createdAt=Date.now();const i=this.store.catalog.sceneRules.findIndex(r=>r.id===rule.id);if(i<0)return;this.store.catalog.sceneRules[i]=rule;const entry=this.store.catalog.scenes.find(c=>c.id===rule.targetId);if(entry)entry.name=rule.name;this.cancelScheduledTransition();this.syncSchedules();this.refreshCanvasList();this.armScheduleTimer();this.store.save(true).then(()=>this.updateScheduledScene(true)).catch((e:Error)=>this.templateError('定时设置未保存',e));},
      onToggle:(id,value)=>this.toggleSceneRule(id,value),
      onRemove:id=>this.confirmDeleteTimedScene(id),
      onPreview:rule=>{this.scheduleOpen=false;this.scheduleOverride=rule;setTimeout(()=>{if(this.alive)this.updateScheduledScene(true);},240);}})

  }

  private confirmDeleteTimedScene(id:string):void {
    this.getUIContext().showAlertDialog({title:'删除定时场景？',message:'中央卡片和时间规则会一起删除。',primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'删除',fontColor:'#C43A35',action:()=>{this.removeTimedScene(id).catch((e:Error)=>this.templateError('场景未删除',e));}}});
  }
  private async removeTimedScene(id:string):Promise<void> {
    if(this.sceneNavigationBusy||this.canvasChanging)return;this.sceneNavigationBusy=true;this.scenePanelGeneration++;this.cancelScheduledTransition();
    try {
      const current=this.store.state.canvasId===id;
      if(this.scheduleOverride?.targetId===id)this.scheduleOverride=null;
      await this.store.deleteTimedScene(id);
      if(current){this.sceneEditing=false;this.backgroundOpen=false;this.syncHostCanvasGeometry();this.layoutBoard();this.canvasBackground=this.store.state.background;this.selectedId='';this.render();}
      this.scheduleGeneration++;this.refreshCanvasList();this.syncSchedules();this.armScheduleTimer();this.updateScheduledScene(true);
    } finally {this.sceneNavigationBusy=false;this.armScheduleTimer();this.updateScheduledScene(true);}
  }

  @State private canvasFlightY:number=0;
  @State private canvasFlightX:number=0;
  @State private canvasFlightAngle:number=0;
  private canvasFlightGeneration:number=0;
  private animateCanvasFlight(y:number,x:number,angle:number,duration:number,entering:boolean):Promise<void> {
    return new Promise<void>((resolve)=>{
      // The timeout settles navigation even if the window hides and ArkUI cancels onFinish.
      let finished=false;
      const finish=():void=>{if(finished)return;finished=true;clearTimeout(timer);resolve();};
      const timer=setTimeout(finish,duration+160);
      this.getUIContext().animateTo({duration:duration,curve:entering?Curve.Friction:Curve.EaseIn,expectedFrameRateRange:this.frameRate,onFinish:finish},()=>{
        this.canvasFlightY=y;this.canvasFlightX=x;this.canvasFlightAngle=angle;
      });
    });
  }
  private async chooseCanvas(id: string): Promise<void> {
    if (this.heroActive || this.activeBoardId || this.sharing || this.busy || this.canvasChanging || this.sceneNavigationBusy || this.scheduleTransition) return;
    if (this.editing) { this.getUIContext().getPromptAction().showToast({message:'请先完成当前卡片编辑'}); return; }
    if(this.galleryVisible){await this.openGalleryCanvas(id);return;}
    if(id===this.store.state.canvasId&&this.canvasBackground===this.store.state.background&&!this.scheduledName&&!this.timedScene)return;
    this.canvasChanging=true;this.selectedId='';
    const generation=++this.canvasFlightGeneration;
    const exit=this.animateCanvasFlight(this.screenHeight+this.boardHeight,this.screenWidth*.08,8,260,false);
    try {
      await this.loadCanvas(id,true,async():Promise<void>=>{
        await exit;
        if(!this.alive||generation!==this.canvasFlightGeneration)return;
        this.canvasFlightY=-this.screenHeight;this.canvasFlightX=-this.screenWidth*.04;this.canvasFlightAngle=-5;
      });
      if(this.alive&&generation===this.canvasFlightGeneration){
        // Let the new retained surfaces render offscreen before native transforms start.
        await new Promise<void>((resolve)=>setTimeout(resolve,32));
        await this.animateCanvasFlight(0,0,0,460,true);
      }
    }catch(e){this.templateError('画布切换未完成',e as Error);}
    finally{
      if(generation===this.canvasFlightGeneration){this.canvasFlightY=0;this.canvasFlightX=0;this.canvasFlightAngle=0;this.canvasChanging=false;this.armScheduleTimer();this.updateScheduledScene(true);this.scheduleForegroundRefresh();}
    }
  }

  private async loadCanvas(id:string,manual:boolean=false,beforeReveal:(()=>Promise<void>)|null=null):Promise<void> {
    this.scenePanelGeneration++;this.cancelScheduledTransition();
    try {
      this.backgroundGeneration++; if(this.backgroundTimer >= 0) clearTimeout(this.backgroundTimer); this.backgroundBusy = false;
      if(manual){if(!await this.store.selectCanvas(id,false))throw new Error('画布已不存在');}else{await this.store.save(false);if(!await this.store.openCanvas(id))return;await this.store.save(false);}
      await primeRenderContours(this.store.state.cards,storageSnapshot(this.store.state));
      // Derived relief must settle under the gallery, rather than replacing a vector surface mid-entrance.
      const artwork=this.store.state.cards.filter((card:FridgeCard)=>card.shape==='subject'&&card.cutout.startsWith('file://')&&(!card.reliefSrc||this.reliefKeys.get(card.id)!==this.reliefKey(card)));
      if(artwork.length){try{
        const relief=JSON.parse(await taskpool.execute(new taskpool.Task(prepareSceneRelief,JSON.stringify(artwork))) as string) as Record<string,string>;
        for(const card of artwork){if(relief[card.id]){card.reliefSrc=relief[card.id];this.reliefKeys.set(card.id,this.reliefKey(card));}}
      }catch(_){}}
      await prepareSceneImages(this.store.state);
      if(beforeReveal!==null){await beforeReveal();if(!this.alive)return;}
      this.sceneEditing=this.store.catalog.scenes.some(c=>c.id===this.store.state.canvasId);this.scheduleGeneration++;this.clearScheduledSceneState();this.syncSchedules();
      this.homeToolsOpen=false;this.backgroundOpen=false;this.scheduleOpen=false;this.addCardOpen=false;this.copyTargetOpen=false;this.spaceObjectOpen=false;this.petSheetOpen=false;this.weatherSettingsOpen=false;this.canvasMoreOpen=false;this.tutorialOpen=false;this.navMenuOpen=false;this.cancelGroupTransform();
      this.petPlacement=normalizePetPlacement(this.store.state.pet);
      this.selectedId = ''; this.activeBoardId = ''; this.groupSelection = []; this.groupSelecting = false;
      this.syncHostCanvasGeometry();this.layoutBoard();
      this.canvasBackground = this.store.state.background; this.refreshCanvasList();
      this.canvasEditBefore=null;this.syncHistoryAvailability();this.render();this.retainCanvasImages(); if(!manual)this.persist(true); this.scheduleBackground();
      this.refreshCapabilities();this.updateScheduledScene(true);
    } catch (e) { throw e as Error; }
  }
  private inspectSpaceObject():void{
    const card=this.current();if(!card||this.busy)return;
    this.homeToolsOpen=false;this.spaceObject=cardViewSnapshot(card);this.spaceObjectName=layerLabel(card);
    this.spaceObjectCanvas=this.store.state.canvasId;this.spaceObjectOpen=true;
  }
  private saveMemento(value:string):void{
    const card=this.store.findCard(this.spaceObject.id);
    if(!card||this.spaceObjectCanvas!==this.store.state.canvasId)return;
    this.beginCanvasEdit();card.memento=value.slice(0,2000);this.change();this.spaceObject=cardViewSnapshot(card);
    this.getUIContext().getPromptAction().showToast({message:'留言已保存'});
  }
  private collectObject():void{
    const card=this.store.findCard(this.spaceObject.id);if(!this.context||!card||this.spaceObjectCanvas!==this.store.state.canvasId)return;
    try{const library=new SpaceCollection();library.init(this.context);const added=library.save(card,layerLabel(card),this.canvasAspect);
      this.getUIContext().getPromptAction().showToast({message:added?'已收入素材库':'已在素材库中'});
    }catch(e){this.templateError('收藏未完成',e as Error);}
  }
  private useCollectedObject(source:FridgeCard):void{
    if(this.store.state.canvasId!==this.customizationCanvas||!this.canAddCards(1))return;
    const card=collectableCard(source,this.canvasAspect);card.id=this.store.newId();card.elements.forEach(el=>{const old=el.id;el.id=this.store.newId();if(card.html?.previewElementId===old)card.html.previewElementId=el.id;});
    const fit=Math.min(1,(BOARD_W-48)/card.w,(BOARD_W/this.canvasAspect-48)/card.h);card.w*=fit;card.h*=fit;card.x=(BOARD_W-card.w)/2;card.y=60;card.rot=0;this.clamp(card);
    this.beginCanvasEdit();this.store.addCard(card);this.closeLocalPanel();this.select(card.id);this.change();
  }
  @Builder
  spaceObjectSheet(){
    SpaceObjectSheet({card:this.spaceObject,name:this.spaceObjectName,dark:this.appDark,viewportWidth:Math.min(this.screenWidth,480),
      onClose:()=>this.spaceObjectOpen=false,onSave:(value:string)=>this.saveMemento(value),onCollect:()=>this.collectObject(),
      onEdit:()=>{this.spaceEditPending=this.spaceObject.id;this.spaceObjectOpen=false;}})
  }
  private openRecoveryCenter(filterIndex:number=0):void{
    if(this.busy||this.sharing||this.canvasChanging)return;
    this.recoveryFilterIndex=filterIndex;
    this.recoveryCenterOpen=true;
  }
  private async restoreFromRecoveryCenter(item:RecoveryWorkItem):Promise<void>{
    if(!this.context||this.busy||this.canvasChanging)return;
    this.busy=true;
    try{
      await this.store.save(false);
      const prepared=prepareDetachedRestoreState(item.stateJson);
      const copyTitle=(item.name.replace(/（恢复）$/,'')+'（恢复）').slice(0,40);
      const newId=this.store.createCanvas(copyTitle,prepared.state,prepared.state.canvasDimension);
      await this.loadCanvas(newId,true);
      await this.store.save(false);
      this.recoveryCenterOpen=false;
      if(this.alive){
        this.boardOpacity=1;this.startupCardCount=-1;
        await this.setGalleryPage(false);
        const msg=prepared.missingAssets>0
          ?'已恢复“'+copyTitle+'”（缺 '+prepared.missingAssets+' 张配图）'
          :'已恢复“'+copyTitle+'”';
        this.getUIContext().getPromptAction().showToast({message:msg,duration:3000});
      }
    }catch(e){
      this.templateError('恢复未完成',e as Error);
    }finally{
      this.busy=false;this.refreshCanvasList();this.galleryRevision++;
    }
  }
  private async exportFullPrivateBackup():Promise<void>{
    if(!this.context||this.busy||this.sharing||this.canvasChanging)return;
    this.busy=true;
    try{
      const values=await this.store.exportLibraryValues();
      const saveOpts=new picker.DocumentSaveOptions();
      const d=new Date();
      const stamp=d.getFullYear()+('0'+(d.getMonth()+1)).slice(-2)+('0'+d.getDate()).slice(-2);
      saveOpts.newFileNames=['冰箱贴备份_'+stamp+'.fridgelib'];
      saveOpts.fileSuffixChoices=['冰箱贴备份|.fridgelib','JSON|.json'];
      const uris=await new picker.DocumentViewPicker(this.context).save(saveOpts);
      if(!uris||uris.length===0)return;
      await taskpool.execute(new taskpool.Task(exportPrivateArchiveJob,JSON.stringify(values),this.context.filesDir,uris[0]));
      if(this.alive)this.getUIContext().getPromptAction().showToast({message:'备份已导出',duration:3000});
    }catch(e){
      this.templateError('导出未完成',e as Error);
    }finally{
      this.busy=false;
    }
  }
  private async importFullPrivateBackup():Promise<void>{
    if(!this.context||this.busy||this.sharing||this.canvasChanging)return;
    const selectOpts=new picker.DocumentSelectOptions();
    selectOpts.maxSelectNumber=1;
    selectOpts.fileSuffixFilters=['冰箱贴备份|.fridgelib','JSON|.json'];
    let pickedUri='';
    try{
      const uris=await new picker.DocumentViewPicker(this.context).select(selectOpts);
      if(!uris||uris.length===0)return;
      pickedUri=uris[0];
    }catch(e){
      this.templateError('未能打开文件',e as Error);return;
    }
    this.busy=true;
    try{
      const existingValues=await this.store.exportLibraryValues();
      const rawResult=await taskpool.execute(new taskpool.Task(importPrivateArchiveJob,pickedUri,this.context.filesDir,JSON.stringify(existingValues))) as string;
      const result=JSON.parse(rawResult) as PrivateArchiveImportResult;
      await recoverLibraryFromValues(this.context,result.mergedValueMap);
      if(result.materialsJson)writeMaterialFile(this.context.filesDir+'/material-library.json',result.materialsJson);
      if(result.collectedObjectsJson)writeMaterialFile(this.context.filesDir+'/collected-objects.json',result.collectedObjectsJson);
      await this.store.init(this.context,this.store.state.canvasId);
      this.refreshCanvasList();
      this.canvasBackground=this.store.state.background;
      this.render();
      this.galleryRevision++;
      const allIds=this.store.catalog.canvases.map((c:CanvasEntry):string=>c.id);
      await this.store.refreshSyncedWidgets(allIds);
      if(this.alive){
        this.getUIContext().getPromptAction().showToast({
          message:'已导入 '+result.importedCanvases+' 张画布',
          duration:3000
        });
      }
    }catch(e){
      this.templateError('导入未完成',e as Error);
    }finally{
      this.busy=false;
    }
  }
  private loadStartupRecoveryCandidates():void{
    if(!this.context)return;
    listStartupRecoveryCandidates(this.context).then((list:StartupRecoveryCandidate[])=>{
      if(this.alive)this.startupCandidates=list;
    }).catch(()=>{});
  }
  private async confirmStartupRecovery(candidate:StartupRecoveryCandidate):Promise<void>{
    if(!this.context||this.startupRecovering)return;
    this.startupRecovering=true;
    try{
      await executeStartupRecovery(this.context,candidate);
      if(!this.alive)return;
      this.error='';
      this.startupCandidates=[];
      this.initialize();
    }catch(_){
      if(this.alive)this.error='恢复未成功，请重试';
    }finally{
      this.startupRecovering=false;
    }
  }
  private async exportStartupDiagnostics():Promise<void>{
    if(!this.context||this.startupRecovering)return;
    this.startupRecovering=true;
    let stagedPath='';
    try{
      stagedPath=await stageRecoveryDiagnosticsFile(this.context,this.error);
      const saveOpts=new picker.DocumentSaveOptions();
      saveOpts.newFileNames=['冰箱贴诊断信息_'+Date.now()+'.json'];
      saveOpts.fileSuffixChoices=['诊断信息|.json'];
      const uris=await new picker.DocumentViewPicker(this.context).save(saveOpts);
      if(!uris||uris.length===0)return;
      const srcFile=await fileIo.open(stagedPath,fileIo.OpenMode.READ_ONLY);
      try{
        const sz=(await fileIo.stat(srcFile.fd)).size;
        const buf=new ArrayBuffer(sz);
        await fileIo.read(srcFile.fd,buf);
        copyBytesToPickerUri(uris[0],new Uint8Array(buf));
      }finally{
        await fileIo.close(srcFile.fd).catch(()=>{});
      }
      if(this.alive)this.getUIContext().getPromptAction().showToast({message:'诊断信息已导出',duration:3000});
    }catch(e){
      if(this.alive)this.templateError('导出未完成',e as Error);
    }finally{
      if(stagedPath){fileIo.unlink(stagedPath).catch(()=>{});}
      this.startupRecovering=false;
    }
  }
  private formatCandidateTime(ts:number):string{
    if(!ts)return '最近的备份';
    const d=new Date(ts);
    return d.getFullYear()+'-'+('0'+(d.getMonth()+1)).slice(-2)+'-'+('0'+d.getDate()).slice(-2)+' '+('0'+d.getHours()).slice(-2)+':'+('0'+d.getMinutes()).slice(-2);
  }
  private async newCanvas(duplicate: boolean, name: string = '', dimension: string = '4*4'): Promise<void> {
    if(this.canvasChanging || this.sceneNavigationBusy || this.busy || this.sharing)return;this.canvasChanging=true;
    try {
      await this.store.save(false);this.backgroundGeneration++;
      const source = duplicate ? this.store.state : undefined;
      const id = this.store.createCanvas(name.trim() || (duplicate ? this.canvasName+' 副本' : '画布 '+(this.canvasEntries.length+1)),source,dimension);
      this.scheduleSuppressedCanvasId = id;
      await this.loadCanvas(id,true); if(this.alive)await this.setGalleryPage(false);
    } catch(e) {this.templateError('画布未创建',e as Error);}finally{this.canvasChanging=false;this.armScheduleTimer();this.updateScheduledScene(true);}
  }
  private deleteCanvas(id: string): void {
    if(this.canvasEntries.length <= 1 || this.canvasChanging||this.sceneNavigationBusy) return;
    this.getUIContext().showAlertDialog({title:'删除“'+this.canvasTitle(id)+'”？',message:'删除后可在“恢复作品”中找回。',primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'删除',fontColor:'#C43A35',action:()=>{
      if(this.canvasChanging||this.sceneNavigationBusy)return;const active=this.store.state.canvasId===id;this.canvasChanging=true;this.cancelScheduledTransition();
      this.store.deleteCanvas(id).then(async()=>{if(active){await this.loadCanvas(this.store.catalog.activeId);}else this.refreshCanvasList();this.galleryRevision++;}).catch((e:Error)=>this.templateError('未能删除',e)).finally(()=>{this.canvasChanging=false;this.armScheduleTimer();this.updateScheduledScene(true);});
    }}});
  }
  private canvasTitle(id: string): string { return this.canvasEntries.find((entry: CanvasEntry)=>entry.id===id)?.name ?? ''; }
  private async openSkillRepository(url:string):Promise<void> {
    try {await (this.context as common.UIAbilityContext).openLink(url,{appLinkingOnly:false});}
    catch(_) {this.getUIContext().getPromptAction().showToast({message:'未能打开浏览器，请稍后重试'});}
  }
  private arrivalOffsets: Record<string, ShapePoint> = {};
  @State private startupCardCount: number = -1;
  private startupFromWidget:boolean=false;
  private prepareWidgetScene():void {
    // Keep the native starting surface during preparation, with cards already
    // in their final positions. Spread first construction across frames.
    this.startupFromWidget=true;this.arriving=true;this.arrival=0;this.boardOpacity=.01;
    this.startupCardCount=0;this.prepareStartupCard();
  }
  private startArrival(): void {
    this.startupFromWidget=false;
    if (this.editing || this.viewing || this.cardIds.length === 0) return;
    this.arrivalOffsets = {};
    this.cards.forEach((card: FridgeCard) => { this.arrivalOffsets[card.id] = arrivalOffset(card, BOARD_W * this.boardScale, this.boardHeight); });
    // A zero-alpha/offscreen face is culled by the renderer: its texture would
    // otherwise be uploaded for the first time halfway through the entrance.
    this.arriving = true; this.arrival = 0; this.boardOpacity = .01;
    // Do not construct every photo, contour and capability in one launch frame.
    // Build one stable card per frame before exposing the arrival animation.
    this.startupCardCount=0; this.prepareStartupCard();
  }
  private prepareStartupCard():void {
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(!this.alive || !this.arriving)return;
      if(this.startupCardCount<this.cardIds.length) {
        this.startupCardCount++;this.prepareStartupCard();return;
      }
      this.startupCardCount=-1;
      if(this.startupFromWidget){
        this.boardOpacity=1;this.arriving=false;this.startupFromWidget=false;startupMark('widget-surfaces-ready');
        this.getUIContext().postFrameCallback(new PreparedTransition(()=>revealStartup()));return;
      }
      startupMark('surfaces-ready');this.arrival=1;this.boardOpacity=0;
      this.getUIContext().postFrameCallback(new PreparedTransition(async ()=>{
        await revealStartup();
        if(!this.alive||!this.arriving)return;
        startupMark('arrival-start');
        this.getUIContext().animateTo({duration:520,curve:Curve.Friction,expectedFrameRateRange:this.frameRate,
          onFinish:()=>{if(this.alive){this.arriving=false;startupMark('arrival-end');}}},()=>{this.arrival=0;this.boardOpacity=1;});
      }));
    }));
  }
  private arrivalX(id: string): number { return this.arrival * (this.arrivalOffsets[id]?.x ?? 0); }
  private arrivalY(id: string): number { return this.arrival * (this.arrivalOffsets[id]?.y ?? 0); }
  private async repairStoredSubjects(): Promise<void> {
    if (this.context === null || this.repairingSubjects) return;
    const pending = this.store.state.cards.filter((card: FridgeCard) => card.cutout.startsWith('file://') && card.subjectVersion < 4);
    if (pending.length === 0) return;
    this.repairingSubjects = true;
    try {
      for (const card of pending) {
        if (!this.alive) break;
        if (this.store.findCard(card.id) !== card) continue;
        const src = card.cutout;
        try {
          const result = await repairSubject(src, this.context.filesDir);
          if (!this.alive || this.store.findCard(card.id) !== card || card.cutout !== src || card.subjectVersion >= 4) {
            try { await fileIo.unlink(result.src.slice(7)); } catch (_) {} continue;
          }
          if (card.shape === 'subject') { cropCardToSubject(card, result.crop); card.h = card.w / result.aspect; }
          card.subjectAspect = result.aspect; card.cutout = result.src; card.outline = result.outline; card.subjectVersion = 4; card.subjectInk = result.ink;
          if (!ensureCapabilitySize(card)) this.error = '部分卡片内部空间不足，请放大、更换形状或移除能力';
          this.clamp(card); this.render(); this.persist();
        } catch (_) { if (this.alive) this.error = '部分旧主体照片未能更新，请重新选择本地照片'; }
      }
    } finally { this.repairingSubjects = false; }
  }
  aboutToDisappear(): void { if(this.petWidgetSyncTimer>=0){clearTimeout(this.petWidgetSyncTimer);this.petWidgetSyncTimer=-1;} this.finishPetReturn();this.stopLayerScroll();this.cancelGalleryWarm();this.cancelGalleryTransition();this.canvasFlightGeneration++;this.canvasFlightY=0;this.canvasFlightX=0;this.canvasFlightAngle=0;this.canvasChanging=false; this.reliefGeneration++;if(this.reliefTimer>=0)clearTimeout(this.reliefTimer); this.finishNavMenu(-1); this.finishCardDeletion(); this.enhancementDialog?.close();this.enhancementDialog=null;this.enhancementOpen=false; this.photoCropDialog?.close();this.photoCropDialog=null; this.colorDialog?.close();this.colorDialog=null; if(this.foregroundRefreshTimer>=0)clearTimeout(this.foregroundRefreshTimer); this.capabilityPickerOpen=false;this.scheduleGeneration++;if(this.scheduleTimer>=0)clearTimeout(this.scheduleTimer); this.batteryObserver.stop(); if(this.widgetRouteTimer>=0)clearTimeout(this.widgetRouteTimer); if (this.previewTimer >= 0 || this.gestureGroup.length > 0) this.flushPreview(); this.alive = false; if(this.readingTintTimer>=0)clearTimeout(this.readingTintTimer); if(this.incomingTimer>=0)clearTimeout(this.incomingTimer); this.backgroundGeneration += 1; if (this.backgroundTimer >= 0) clearTimeout(this.backgroundTimer); if (this.maintenanceTimer >= 0) clearTimeout(this.maintenanceTimer); if (this.transitionTimer >= 0) clearTimeout(this.transitionTimer); this.activeBoardId = ''; this.persist(true); this.minutePulse.stop(); }
  onBackPress(): boolean {
    if(this.petSpaceSheetOpen){this.petSpaceSheetOpen=false;return true;}
    if(this.tutorialOpen){this.closeTutorial();return true;}
    if(this.petSpaceOpen){this.closePetSpace();return true;}
    if(this.recoveryCenterOpen){this.recoveryCenterOpen=false;return true;}
    if(this.spaceObjectOpen){this.spaceObjectOpen=false;return true;}
    if(this.customizerEntranceRunning||this.customizerExitRunning)return true;
    if(this.materialLibraryOpen){this.closeLocalPanel();return true;}
    if(this.customizerOpen){this.customizerExitRequest++;return true;}
    if(this.photoEditorOpen){this.finishPhotoEditor(null);return true;}
    if(this.galleryTransitioning)return true;
    if(this.galleryVisible&&this.galleryController.dismiss())return true;
    if(this.navMenuOpen){this.finishNavMenu(-1);return true;}
    if(this.deletionId)return true;
    if(this.scheduleOpen){this.scenePanelGeneration++;this.scheduleOpen=false;this.updateScheduledScene(true);return true;}
    if(this.backgroundOpen){this.closeBackgroundEditor();return true;}
    if(this.homeToolsOpen){this.homeToolsOpen=false;return true;}
    if(this.editing&&this.editorExpanded){this.expandEditor(false);return true;}
    if(this.showBackgroundOptions){this.showBackgroundOptions=false;return true;}
    if(this.showLayerOptions){this.showLayerOptions=false;return true;}
    if(this.readingComparisonOpen){this.readingComparisonOpen=false;return true;}
    if(this.addCardOpen){this.addCardOpen=false;return true;}
    if(this.capabilityPickerOpen){this.capabilityPickerOpen=false;return true;}
    if (this.heroActive) {if(this.editing)this.editorBackPending=true;return true;}
    if (this.viewing) { this.viewing = false; this.selectedId = ''; this.incomingTemplateChanged(); return true; }
    if (this.editing) { this.closeEditor(); return true; }
    if(this.sceneEditing){this.leaveTimedScene();return true;}
    if (this.selectedId.length > 0) { this.selectedId = ''; return true; }
    if (!this.galleryVisible) { this.showGallery(); return true; }
    return false;
  }
  // Use the live launcher ratio when available, as in the original full-host renderer.
  // This updates layout only; opening or rotating never clamps saved card positions.
  private syncHostCanvasGeometry():void {
    this.canvasDimension=this.store.state.canvasDimension;
    this.canvasAspect=this.canvasHostAspect(this.canvasDimension,this.store.state.canvasAspect);
  }
  private canvasHostAspect(dimension:string,fallback:number):number {
    const previous=this.widgetDimension===dimension&&this.widgetAspect>0?this.widgetAspect:(this.store.canvasSpecs[dimension]??fallback);
    return this.galleryController.aspect(dimension,previous);
  }
  private widgetFrameChanged(): void {
    if(this.ready){this.syncHostCanvasGeometry();this.layoutBoard();}
  }
  private workspaceGeometry() {
    return this.floatingHome()&&(this.homeToolsOpen||this.scheduleOpen||this.backgroundOpen)
      ?canvasToolsLayout(this.screenWidth,this.screenHeight,this.safeTop+72,this.safeBottom,this.canvasAspect,this.homeToolsHeight())
      :workspaceLayout(this.screenWidth,this.screenHeight,this.safeTop+56,this.safeBottom,this.canvasAspect);
  }
  private homeToolsChanged():void {
    const targetTab=this.selectedWorkspaceTab();
    this.panelTabsController.changeIndex(targetTab);
    this.dockTabsController.changeIndex(targetTab);
    if(!this.ready||this.editing||this.heroActive||!this.floatingHome()){this.homeToolsMotionGeneration++;this.homeToolsMoving=false;return;}
    const generation=++this.homeToolsMotionGeneration;this.homeToolsMoving=true;
    const motion=canvasToolsMotion(this.homeToolsOpen||this.scheduleOpen||this.backgroundOpen);
    motion.onFinish=()=>{if(this.alive&&generation===this.homeToolsMotionGeneration)this.homeToolsMoving=false;};
    this.getUIContext().animateTo(motion,()=>this.layoutBoard());
  }
  private layoutBoard(): void {
    const layout=this.workspaceGeometry();
    this.boardScale=layout.boardW/BOARD_W;this.boardHeight=layout.boardH;this.boardLeft=layout.boardX;this.boardTop=layout.boardY;
    this.panelLeft=layout.panelX;this.panelTop=layout.panelY;this.panelWidth=layout.panelW;this.panelHeight=layout.panelH;
  }
  private scatterOffset(id: string, horizontal: boolean): number {
    const card = this.cardMap[id]; if (card === undefined || id === this.selectedId) return 0;
    const selected = this.cardMap[this.selectedId];
    const cx = (card.x + card.w / 2) * this.boardScale, cy = card.y * this.boardHeight / BOARD_H + card.h * this.boardScale / 2;
    const sx = selected === undefined ? BOARD_W * this.boardScale / 2 : (selected.x + selected.w / 2) * this.boardScale;
    const sy = selected === undefined ? this.boardHeight / 2 : selected.y * this.boardHeight / BOARD_H + selected.h * this.boardScale / 2;
    let dx = cx - sx, dy = cy - sy;
    if (Math.abs(dx) + Math.abs(dy) < 1) { dx = card.z % 2 === 0 ? 1 : -1; dy = .5; }
    const length = Math.sqrt(dx * dx + dy * dy);
    return (horizontal ? dx : dy) / length * Math.max(BOARD_W * this.boardScale, this.boardHeight) * 1.2 * this.scatter;
  }

  private editorWorkspace():EditorWorkspace {return editorWorkspace(this.screenWidth,this.screenHeight,this.safeTop,this.safeBottom);}
  private editorLandscape(): boolean { return this.editorWorkspace().wide; }
  private editorViewportWidth(): number { return this.editorWorkspace().previewW; }
  private previewPaneHeight(): number {
    const workspace=this.editorWorkspace();
    return workspace.wide?workspace.body:Math.max(workspace.body*.22,Math.min(workspace.body*.60,workspace.body-(this.editorSheetHeightVp||workspace.body*.40)));
  }
  private editorControlHeight():number {return this.editorWorkspace().body*(this.editorExpanded?.78:.40);}
  private editingAngle(): number { return this.preview.rot; }
  private previewViewportCard:FridgeCard|null=null;
  private previewViewportKey:string='';
  private previewViewportValue:EditorViewport=new EditorViewport();
  private previewFringeCard:FridgeCard|null=null;
  private previewFringeTab:number=-1;
  private previewFringe:number[]=[0,0,0,0];
  private previewViewport(): EditorViewport {
    const width=this.editorViewportWidth(),landscape=this.editorLandscape(),pane=this.previewPaneHeight();
    const key=[this.screenHeight,this.safeTop,this.safeBottom,width,landscape,pane,this.settingsTab].join(':');
    if(this.previewViewportCard===this.preview&&this.previewViewportKey===key)return this.previewViewportValue;
    if(this.previewFringeCard!==this.preview||this.previewFringeTab!==this.settingsTab){
      const overflow=compositionOverflow(this.preview,1);
      this.previewFringe=this.settingsTab===0?[0,0,0,0]:[overflow.left,overflow.top,overflow.right,overflow.bottom];
      this.previewFringeCard=this.preview;this.previewFringeTab=this.settingsTab;
    }
    this.previewViewportValue=editorViewport(this.preview.w, this.preview.h, this.editingAngle(),width,
      this.screenHeight, this.safeTop, this.safeBottom,landscape,pane,this.previewFringe);
    this.previewViewportCard=this.preview;this.previewViewportKey=key;return this.previewViewportValue;
  }
  private editorScale(): number { return this.previewViewport().scale; }
  private editorRect(): SceneRect {
    const rect = new SceneRect(), scale = this.editorScale();
    rect.w = this.preview.w * scale; rect.h = this.preview.h * scale;
    rect.x = this.previewViewport().left; rect.y = this.safeTop + EDITOR_SAFE_GAP + EDITOR_NAV_INSET + this.previewViewport().top; rect.rot = this.editingAngle(); return rect;
  }
  private boardRect(): SceneRect {
    const rect = sceneRect(this.preview, this.boardScale * BOARD_W, this.boardHeight);
    rect.x += this.boardLeft; rect.y += this.boardTop; return rect;
  }
  @State customizerOpen:boolean=false;
  @State customizerEntranceOrigin:SceneRect=new SceneRect();
  @State customizerEntranceRunning:boolean=false;
  @State customizerReturnOrigin:SceneRect=new SceneRect();
  @State customizerExitRequest:number=0;
  @State customizerExitRunning:boolean=false;
  @State customizerSurfaceTaken:boolean=false;
  @State materialLibraryOpen:boolean=false;
  @State materialLibraryMounted:boolean=false;
  @State materialLibraryClosing:boolean=false;
  @State materialLibraryScale:number=0.08;
  @State materialLibraryRadius:number=36;
  @State materialLibraryOriginX:number=320;
  @State materialLibraryOriginY:number=68;
  @State materialLibraryOpacity:number=0;
  @State materialLibraryBackdrop:number=0;
  private materialLibraryGeneration:number=0;
  private customizationCanvas:string='';
  private customizationCard:string='';
  private materialElement:string='';
  @State materialPurpose:string='image';
  private materialCapabilityIndex:number=-1;
  private customizerFromCanvas:boolean=false;
  private stagedTemplateCards:FridgeCard[]=[];
  private openCustomizer(fromCanvas:boolean=false,created:boolean=false):void{
    if((this.busy&&!created)||this.heroActive||(!this.current()&&!this.stagedTemplateCards.length))return;
    this.customizerFromCanvas=fromCanvas;
    this.customizerEntranceOrigin=this.boardRect();
    this.customizerReturnOrigin=this.boardRect();this.customizerExitRunning=false;
    if(created){const rect=new SceneRect();rect.w=28;rect.h=28*this.preview.h/this.preview.w;rect.x=this.panelLeft+this.panelWidth-38;rect.y=this.panelTop+22-rect.h/2;this.customizerEntranceOrigin=rect;}
    this.customizerEntranceRunning=fromCanvas;this.customizerSurfaceTaken=false;
    this.customizationCanvas=this.store.state.canvasId;this.customizationCard=this.stagedTemplateCards[0]?.id??this.selectedId;
    this.editorSheetOpen=false;this.customizerOpen=true;
  }
  private customizerEntranceStart():void{
    if(!this.customizerOpen||!this.customizerFromCanvas)return;
    this.customizerSurfaceTaken=true;
    this.getUIContext().animateTo({duration:CUSTOMIZER_ENTER_DURATION,curve:Curve.Friction,expectedFrameRateRange:this.frameRate},()=>{this.boardOpacity=0;this.scatter=1;});
  }
  private customizerExitStart():void{
    if(!this.customizerOpen||!this.customizerFromCanvas)return;
    setTimeout(():void=>{
      if(!this.alive||!this.customizerOpen)return;
      this.customizerExitRunning=true;
      this.getUIContext().animateTo({duration:CUSTOMIZER_EXIT_DURATION,curve:Curve.Friction,expectedFrameRateRange:this.frameRate},()=>{this.boardOpacity=1;this.scatter=0;});
    },0);
  }
  private closeLocalPanel():void{
    if(this.materialLibraryOpen){
      if(this.materialLibraryClosing)return;
      this.materialLibraryClosing=true;
      this.materialLibraryGeneration++;
      if(this.materialLibraryOpacity===0){this.finishMaterialLibraryClose();return;}
      this.materialLibraryOpacity=0;
      this.getUIContext().animateTo({duration:260,curve:Curve.FastOutSlowIn,expectedFrameRateRange:this.frameRate,onFinish:()=>this.finishMaterialLibraryClose()},()=>{
        this.materialLibraryBackdrop=0;
      });
      return;
    }
    if(this.stagedTemplateCards.length){
      this.stagedTemplateCards=[];
      this.select('',true);
      this.preview=new FridgeCard();
      this.render();
    }
    this.customizerExitRunning=false;
    this.customizerEntranceRunning=false;this.customizerSurfaceTaken=false;this.boardOpacity=1;this.scatter=0;
    this.customizerOpen=false;this.customizerFromCanvas=false;
    if(this.editing&&!this.editorLandscape())this.editorSheetOpen=true;
  }
  private finishMaterialLibraryClose():void{
    this.materialLibraryMounted=false;
    this.materialLibraryOpen=false;
    this.materialLibraryClosing=false;
    if(this.editing&&!this.editorLandscape())this.editorSheetOpen=true;
  }
  private finishCustomizer(next:FridgeCard):void{
    const staged=this.stagedTemplateCards[0];
    if(staged&&staged.id===next.id&&this.store.state.canvasId===this.customizationCanvas){
      if(!this.canAddCards(1))return;
      this.beginCanvasEdit();
      const inserted=cardViewSnapshot(next);
      this.clamp(inserted);
      // An explicit fill transfers the placement role; it never replaces a card.
      const keepFill=inserted.template?.fill===true;
      if(keepFill&&!this.store.state.fillBackground)this.store.state.fillBackground=normalizeBackground(this.canvasBackground);
      this.store.addCards([inserted],keepFill?inserted.id:'');
      this.stagedTemplateCards=[];
      this.select(inserted.id);
      if(keepFill)this.templateCanvasBackground(true);
      this.change('add-template');
      this.syncFields();
      this.scheduleForegroundRefresh();
      this.petProfile=recordPetBondEvent(this.petProfile,'canvas_customize',Date.now());
      this.closeLocalPanel();
      return;
    }
    const old=this.store.findCard(this.customizationCard);
    if(old&&this.store.state.canvasId===this.customizationCanvas&&next.id===old.id){
      const i=this.store.state.cards.findIndex(c=>c.id===old.id);
      const fillChanged=!!old.template&&!!next.template&&old.template.fill!==next.template.fill;
      if(fillChanged&&next.template?.fill&&!this.store.state.fillBackground){
        this.store.state.fillBackground=normalizeBackground(this.canvasBackground);
      }
      if(!fillChanged){
        next.x=old.x;next.y=old.y;next.w=old.w;next.h=old.h;next.rot=old.rot;
      }else{
        this.clamp(next);
      }
      next.z=old.z;next.groupId=old.groupId;next.hidden=old.hidden;next.inDoor=old.inDoor;
      this.store.state.cards[i]=cardViewSnapshot(next);
      if(fillChanged){
        enforceSingleTemplateFill(this.store.state.cards,this.canvasAspect,next.id);
        if(next.template!.fill)this.templateCanvasBackground(true);else this.restoreFillBackground();
      }else{
        this.templateCanvasBackground(false);
      }
      if(this.customizerFromCanvas){this.history.record(next,'local-customization-'+Date.now(),compositionPaletteState(next,this.store.state.cards),this.canvasBackground,templateFillState(this.store.state.cards));this.undoAvailable=this.history.canUndo();this.redoAvailable=this.history.canRedo();}
      this.change('local-customization-'+Date.now());this.syncFields();
    }
    this.closeLocalPanel();
  }
  @Builder
  materialLibraryPage(){
    Stack(){
      Column().width('100%').height('100%')
        .backgroundColor(this.appDark ? '#B8141413' : '#CCEDE9DF')
        .backgroundBlurStyle(BlurStyle.BACKGROUND_THICK)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
        .opacity(this.materialLibraryBackdrop)
        .hitTestBehavior(HitTestMode.Block).accessibilityLevel('no')
      CardCustomizer({appDark:this.appDark,initialCard:this.renderPetCard(this.preview),initialDocument:this.store.state,
      libraryMode:true,libraryPurpose:this.materialPurpose,
      libraryExpanded:this.materialLibraryOpacity > 0 && !this.materialLibraryClosing,
      libraryOriginX:this.materialLibraryOriginX,libraryOriginY:this.materialLibraryOriginY,
      viewportW:this.screenWidth,viewportH:this.screenHeight,
      safeTop:this.safeTop,safeBottom:this.safeBottom,onCancel:()=>this.closeLocalPanel(),
      onPickObject:(card:FridgeCard)=>this.useCollectedObject(card),
      onPick:(asset:MaterialAsset,subject:boolean)=>this.useLibraryAsset(asset,subject)})
      .width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM],[SafeAreaEdge.TOP,SafeAreaEdge.BOTTOM])
      .hitTestBehavior(this.materialLibraryClosing?HitTestMode.None:HitTestMode.Default)
      .accessibilityLevel(this.materialLibraryClosing?'no-hide-descendants':'auto')
    }.width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM],[SafeAreaEdge.TOP,SafeAreaEdge.BOTTOM])
      .zIndex(230000)
  }
  private resolveMaterialOrigin(): void {
    let cx: number = Math.max(40, this.screenWidth - 88);
    let cy: number = this.safeTop + 28;
    try {
      const rect = this.getUIContext().getComponentUtils().getRectangleById('materialLibraryTrigger');
      if (rect && rect.size.width > 0 && rect.size.height > 0) {
        cx = this.getUIContext().px2vp(rect.windowOffset.x + rect.size.width / 2);
        cy = this.getUIContext().px2vp(rect.windowOffset.y + rect.size.height / 2);
      }
    } catch (_) {}
    this.materialLibraryOriginX = cx;
    this.materialLibraryOriginY = cy;
  }
  private openMaterialLibrary(replace:boolean=false,album:boolean=false):void{
    if(this.busy||this.customizerOpen||this.materialLibraryOpen||this.scheduledName||this.scheduleTransition)return;
    this.customizationCanvas=this.store.state.canvasId;this.customizationCard=replace||album?this.selectedId:'';this.materialElement=replace?this.layerId:'';
    this.materialPurpose=album?'album':replace?'image':'all';this.materialCapabilityIndex=album?this.templateDataIndex:-1;
    this.resolveMaterialOrigin();
    this.addCardOpen=false;this.homeToolsOpen=false;this.editorSheetOpen=false;
    this.materialLibraryOpacity=0;
    this.materialLibraryBackdrop=0;
    this.materialLibraryOpen=true;
    this.materialLibraryMounted=true;
    const generation=++this.materialLibraryGeneration;
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(!this.alive||generation!==this.materialLibraryGeneration)return;
      this.materialLibraryOpacity=1;
      this.getUIContext().animateTo({duration:240,curve:Curve.FastOutSlowIn,expectedFrameRateRange:this.frameRate},()=>{
        this.materialLibraryBackdrop=1;
      });
    }));
  }
  private useLibraryAsset(asset:MaterialAsset,subject:boolean):void{
    if(this.store.state.canvasId!==this.customizationCanvas){this.closeLocalPanel();return;}
    let card=this.customizationCard?this.store.findCard(this.customizationCard):null;
    if(this.customizationCard&&!card){this.closeLocalPanel();return;}
    if(this.materialPurpose==='album'&&card){if(!bindMaterialAlbum(card,this.materialCapabilityIndex,asset)){this.getUIContext().getPromptAction().showToast({message:'封面库最多保留 12 张'});return;}this.change('album-material-'+Date.now());this.syncFields();this.closeLocalPanel();return;}
    if(!this.editing)this.beginCanvasEdit();
    const replacing=card!==null;
    if(!card){if(!this.canAddCards(1))return;card=new FridgeCard();card.id=this.store.newId();card.w=210;card.h=Math.min(280,210/Math.max(.1,asset.aspect));card.x=(BOARD_W-card.w)/2;card.y=40;}
    let element=replacing?card.elements.find(e=>e.id===this.materialElement):undefined;
    if(replacing&&!element){this.closeLocalPanel();return;}
    if(!element){element=new CanvasElement();element.id=this.store.newId();element.kind='image';element.x=0;element.y=0;element.w=1;element.h=1;card.elements.push(element);}
    element.src=subject&&asset.subject?asset.subject:asset.original;element.animated=false;element.depthEnabled=false;element.depthForeground='';element.depthSourceAspect=subject?asset.aspect*asset.crop.w/Math.max(.001,asset.crop.h):asset.aspect;
    if(!replacing){this.clamp(card);this.store.addCard(card);this.select(card.id);}
    this.change('material-reuse-'+Date.now());this.syncFields();this.closeLocalPanel();
  }
  private openEditor(id: string, created: boolean = false): void {
    if(this.scheduledName||this.scheduleTransition){this.getUIContext().getPromptAction().showToast({message:'请先恢复原始画布再编辑'});return;}
    if (this.heroActive || this.arriving) return;
    this.homeToolsOpen=false;this.backgroundOpen=false;this.scheduleOpen=false;
    this.beginCanvasEdit();this.galleryVisible=false;
    if(this.store.findCard(id)?.template){
      this.select(id,true);this.homeToolsOpen=false;this.openCustomizer(true,created);return;
    }
    this.templateDataIndex=0;this.editorExpanded=false;this.editorSheetHeightVp=0;this.editorBackPending=false;
    this.editorContentStage=0;this.editorMountGeneration++;
    this.heroHideContent = false; this.select(id, true);if(this.current())this.history.reset(this.current()!,compositionPaletteState(this.current()!,this.store.state.cards),this.canvasBackground,templateFillState(this.store.state.cards)); this.scatter = 0; this.showEditorContent = false; this.showBackgroundOptions = false; this.showLayerOptions = false;this.editorSection=0;this.editorSheetTab=0;this.settingsTab=this.preview.capability!==null?1:0;
    this.heroRect = this.boardRect();
    if (created) {
      const rect = new SceneRect(); rect.w = 28; rect.h = 28 * this.preview.h / this.preview.w;
      rect.x = this.panelLeft + this.panelWidth - 38; rect.y = this.panelTop + 22 - rect.h / 2; this.heroRect = rect;
    }
    this.layerId=this.preview.capability!==null?'capability':(this.preview.elements.find((el:CanvasElement)=>el.behindCapability)?.id??'');this.syncFields();
    this.creatingTransition = created; this.heroBase = this.editorRect(); this.setHeroPose(this.heroRect); this.setTransitionClip(true);
    this.editorMounted = true; this.editorReady = true; this.scroller.scrollTo({ xOffset: 0, yOffset: 0 }); this.editorOpacity = 0; this.boardOpacity = 1; this.heroActive = true; this.editing = true;this.syncHistoryAvailability();this.editorSheetOpen=false;this.homeToolsOpen=false;
    this.prepareEditorMotion(() => {
      if (!this.alive || !this.editing || !this.heroActive) return;
      this.getUIContext().animateTo({ duration: 380, curve: Curve.Friction, expectedFrameRateRange: this.frameRate, onFinish: () => { if (this.alive) { this.heroActive = false; this.creatingTransition = false; this.layoutBoard();if(this.editorBackPending){this.editorBackPending=false;this.closeEditor();}else{this.editorSheetOpen=!this.editorLandscape();this.mountEditorSection(this.editorMountGeneration,1);} } } }, () => {
        this.setHeroPose(this.editorRect()); this.setTransitionClip(false); this.scatter = 1; this.boardOpacity = 0; this.editorOpacity = 1;
      });
    });
  }
  private mountEditorSection(generation:number,stage:number):void {
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(!this.alive||!this.editing||this.heroActive||generation!==this.editorMountGeneration)return;
      this.editorContentStage=stage;
      if(stage<2)this.mountEditorSection(generation,stage+1);
    }));
  }
  private async prepareEditorMotion(start: () => void): Promise<void> {
    // Measure native controls in place; snapshotting their backdrop filters corrupts sampling coordinates.
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(this.alive&&this.editing&&this.heroActive)start();
    }));
  }
  private setTransitionClip(board: boolean): void {
    this.transitionClipX = board ? this.boardLeft : 0; this.transitionClipY = board ? this.boardTop : 0;
    this.transitionClipW = board ? BOARD_W * this.boardScale : this.screenWidth;
    this.transitionClipH = board ? this.boardHeight : this.screenHeight;
    this.transitionClipRadius = board ? this.boardFrameMetrics().radius : 0;
  }
  private surfaceScale(): number { return this.heroActive ? this.heroScale * this.heroBase.w / (this.preview.w * this.boardScale) : this.editorScale() / this.boardScale; }
  private surfaceX(): number { return this.heroActive ? this.heroX : this.editorRect().x; }
  private surfaceY(): number { return this.heroActive ? this.heroY : this.editorRect().y; }
  private surfaceAngle(): number { return this.heroActive ? this.heroAngle : this.editingAngle(); }
  private transitionCardRect(id: string): SceneRect {
    const rect = sceneRect(this.cardMap[id], BOARD_W * this.boardScale, this.boardHeight);
    rect.x += this.boardLeft + this.scatterOffset(id, true); rect.y += this.boardTop + this.scatterOffset(id, false);
    return rect;
  }
  private appBackground(): string { return AppDesign.background(this.appDark); }
  private appSurface(): string { return AppDesign.surface(this.appDark); }
  private appPanel(): string { return this.appBackground(); }
  private appControl(): string { return AppDesign.control(this.appDark); }
  private appText(): string { return AppDesign.text(this.appDark); }
  private appMuted(): string { return AppDesign.muted(this.appDark); }
  private setHeroPose(rect: SceneRect): void {
    this.heroScale = rect.w / this.heroBase.w; this.heroX = rect.x; this.heroY = rect.y; this.heroAngle = rect.rot;
  }
  private closeEditor(): void {
    if (this.heroActive || !this.editing) return;
    if (this.previewTimer >= 0 || this.gestureGroup.length > 0) this.flushPreview();
    const origin=this.editorRect();this.editorSheetOpen=false;this.templateDataIndex=0;this.editorExpanded=false;this.editorSheetHeightVp=0;
    this.creatingTransition = false; this.heroHideContent = this.settingsTab === 0;
    this.heroBase = origin; this.setHeroPose(this.heroBase); this.setTransitionClip(false); this.heroActive = true;
    // Publish the edited card to the board once, before it fades back in.
    this.renderBoard();this.finishCanvasEdit();
    this.prepareEditorMotion(() => { this.getUIContext().animateTo({ duration: 340, curve: Curve.Friction, expectedFrameRateRange: this.frameRate, onFinish: () => {
      if (this.alive) { this.editing = false; this.editorReady = false; this.heroActive = false; this.editorBackPending=false;  this.selectedId = '';this.syncHistoryAvailability(); this.persist(true); this.scheduleBackground(); this.incomingTemplateChanged(); }
    } }, () => { this.setHeroPose(this.boardRect()); this.setTransitionClip(true); this.editorOpacity = 0; this.boardOpacity = 1; this.scatter = 0; }); });
  }
  private orderedCards(): FridgeCard[] { return this.cards.slice().sort((a: FridgeCard, b: FridgeCard) => Number(!!a.template?.fill)-Number(!!b.template?.fill)||b.z - a.z); }
  private holdBoardCard(id:string):void {
    if(this.editing||this.viewing||this.groupSelecting||this.scheduledName||this.scheduleTransition)return;
    this.select(id);
  }
  private moveCardLayer(id: string, upward: boolean): void {
    if(this.current()?.template?.fill)return;
    const sorted = this.store.state.cards.filter(c=>!c.template?.fill).sort((a: FridgeCard, b: FridgeCard) => a.z - b.z);
    const index = sorted.findIndex((card: FridgeCard) => card.id === id), other = index + (upward ? 1 : -1);
    if (index < 0 || other < 0 || other >= sorted.length) return;
    this.beginCanvasEdit();
    const card = sorted[index]; sorted[index] = sorted[other]; sorted[other] = card;
    sorted.forEach((item: FridgeCard, i: number) => { item.z = i + 1; }); this.store.state.maxZ = sorted.length;
    this.finishCanvasEdit();this.render(); this.persist();
  }
  private routeChanged(): void {
    if (!this.ready || this.routedId.length === 0) return;
    if(this.galleryVisible||(this.routeCanvasId&&this.routeCanvasId!==this.store.state.canvasId)){this.scheduleWidgetRoute();return;}
    if (this.store.findCard(this.routedId) !== null) { this.openEditor(this.routedId); }
    AppStorage.setOrCreate('editCardId', '');
  }
  private viewRouteChanged(): void { if(this.ready&&this.viewRouteId) this.scheduleWidgetRoute(); }
  private scheduleWidgetRoute():void {
    this.widgetRouteRequest++;
    if(this.widgetRouteTimer>=0)clearTimeout(this.widgetRouteTimer);
    this.widgetRouteTimer=setTimeout(()=>{this.widgetRouteTimer=-1;this.reloadWidgetRoute();},32);
  }
  private presentWidgetWorkspace():void {
    // A launcher entrance owns its animation. Restore the retained artwork even
    // when the previous page was the gallery (whose artwork opacity is zero).
    this.galleryVisible=false;this.workspaceMounted=true;this.cancelGalleryTransition();
    this.galleryArtworkOpacity=1;this.galleryController.pausePreviews();
  }
  private async reloadWidgetRoute():Promise<void> {
    if(!this.context || !this.alive)return;
    if(this.widgetRouteRunning){this.widgetRoutePending=true;return;}
    if(this.canvasChanging||this.galleryTransitioning||this.heroActive||this.arriving||this.activeBoardId){this.scheduleWidgetRoute();return;}
    this.widgetRouteRunning=true;this.widgetRoutePending=false;
    const request=this.widgetRouteRequest,canvas=this.routeCanvasId,id=this.viewRouteId;
    const previousCanvas=this.store.state.canvasId,previousActive=this.store.catalog.activeId;let published=false;
    this.cancelGalleryWarm();this.cancelForegroundRefresh();
    try {
      // A desktop tap is navigation, not an instruction to rebuild the same canvas.
      if(!id && !this.routedId && (!canvas||canvas===this.store.state.canvasId)){
        await prepareSceneImages(this.store.state);
        if(!this.alive||request!==this.widgetRouteRequest)return;
        this.presentWidgetWorkspace();published=true;
        AppStorage.setOrCreate('routeCanvasId','');this.scheduleForegroundRefresh();return;
      }
      this.canvasChanging=true;this.flushPendingEdits();
      this.backgroundGeneration++;
      // Keep hydrated documents/contours and load only the requested record.
      // Reinitializing the whole store discards those caches and loads the old
      // active canvas before loading the widget's bound canvas a second time.
      if(!await this.store.openCanvas(canvas||this.store.state.canvasId))throw new Error('画布已不存在');
      if(!this.alive||request!==this.widgetRouteRequest)return;
      await primeRenderContours(this.store.state.cards,storageSnapshot(this.store.state));
      if(!this.alive||request!==this.widgetRouteRequest)return;
      await prepareSceneImages(this.store.state);
      if(!this.alive||request!==this.widgetRouteRequest)return;
      this.scenePanelGeneration++;this.cancelScheduledTransition();this.timedScene=null;this.scheduleOverride=null;this.scheduledName='';this.scheduledFocusId='';this.sceneEditing=this.store.catalog.scenes.some(c=>c.id===this.store.state.canvasId);this.syncSchedules();
      this.homeToolsOpen=false;this.backgroundOpen=false;this.scheduleOpen=false;this.addCardOpen=false;this.copyTargetOpen=false;this.spaceObjectOpen=false;this.petSheetOpen=false;this.weatherSettingsOpen=false;this.canvasMoreOpen=false;this.tutorialOpen=false;this.recoveryCenterOpen=false;this.petSpaceOpen=false;this.petSpaceSheetOpen=false;this.navMenuOpen=false;this.customizerOpen=false;this.customizerSurfaceTaken=false;this.stagedTemplateCards=[];this.materialLibraryOpen=false;this.materialLibraryMounted=false;this.groupSelecting=false;this.groupSelection=[];this.canvasEditBefore=null;
      this.refreshCanvasList();this.syncHostCanvasGeometry();this.canvasBackground=this.store.state.background;
      this.editorMountGeneration++;this.editorSheetOpen=false;this.editorMounted=false;this.editorReady=false;
      this.photoEditorOpen=false;this.photoEditorCardId='';this.photoEditorCanvasId='';this.editing=false;this.heroActive=false;this.viewing=false;this.selectedId='';this.activeBoardId='';this.boardOpacity=1;this.scatter=0;this.render();this.layoutBoard();this.retainCanvasImages();
      this.presentWidgetWorkspace();published=true;
      AppStorage.setOrCreate('viewCardId','');
      if(this.routeCanvasId===canvas)AppStorage.setOrCreate('routeCanvasId','');
      if(id&&this.store.findCard(id)){this.select(id);this.viewing=true;}
      this.routeChanged();this.scheduleBackground();this.scheduleForegroundRefresh();
      this.store.save(false).catch(()=>{});
    }catch(_){if(request===this.widgetRouteRequest)this.error='画布读取失败，请重试';}
    finally{
      // openCanvas selects its hydrated document before the asynchronous contour/image work.
      // A superseded/failed route must not leave the visible page editing that hidden target.
      if(!published&&this.store.state.canvasId!==previousCanvas&&this.store.switchCanvas(previousCanvas))this.store.catalog.activeId=previousActive;
      this.canvasChanging=false;this.widgetRouteRunning=false;
      if(this.alive&&(this.widgetRoutePending||request!==this.widgetRouteRequest))this.scheduleWidgetRoute();
    }
  }
  private retainCanvasImages():void {
    const state=this.store.state;
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(this.alive&&this.store.state===state)trimSceneImages(state);
    }));
  }
  private calendarAction(operation: string): void {
    const card = this.current(); if (card !== null && applyCalendarAction(card, operation)) { this.render(); this.persist(); }
  }
  private current(): FridgeCard | null { return this.store.findCard(this.selectedId); }
  private currentElement(): CanvasElement | null { return this.current()?.elements.find((e: CanvasElement) => e.id === this.layerId) ?? null; }
  private currentBox(): ElementBox | null { const card=this.current();return this.layerId==='capability'?(card?.capability?card.capBox:null):this.currentElement(); }
  private renderPetCard(card: FridgeCard): FridgeCard {
    const base = cardRenderSnapshot(card);
    const cached = this.petBoardProjection.get(base);
    if (cached) return cached;
    const shown = projectPetCard(base, this.petArtwork);
    if (shown !== base) shown.renderContourKey = base.renderContourKey;
    this.petBoardProjection.set(base, shown);
    return shown;
  }
  private renderBoard(): void {
    const source = (this.timedScene?.state??this.store.state).cards;
    if (source.some(card => followsPetSpace(card) || followsPetClockRoom(card))) this.refreshPetArtwork(this.petProfile);
    const next = source.map((card: FridgeCard) => this.renderPetCard(card));
    if (next.length === this.cards.length && next.every((card: FridgeCard, index: number) => card === this.cards[index])) return;
    const projected=depthRenderCards(next),ids=projected.map(c=>c.id);
    if(ids.length!==this.depthSceneIds.length||ids.some((id,i)=>id!==this.depthSceneIds[i]))this.depthSceneIds=ids;
    const projectedMap:Record<string,FridgeCard>={};projected.forEach(c=>projectedMap[c.id]=c);
    if(Object.keys(this.depthSceneMap).length!==ids.length||ids.some(id=>this.depthSceneMap[id]===undefined))this.depthSceneMap=projectedMap;
    else projected.forEach(c=>{if(this.depthSceneMap[c.id]!==c)this.depthSceneMap[c.id]=c;});
    // Geometry edits keep the board and layer collections alive. Replacing both
    // containers forces every card/layer builder through the release frame.
    if(next.length===this.cards.length&&next.every((c:FridgeCard,i:number)=>c.id===this.cards[i].id)){
      for(let i=0;i<next.length;i++)if(next[i]!==this.cards[i]){this.cardMap[next[i].id]=next[i];this.cards[i]=next[i];}
      return;
    }
    this.cards = next;
    const map: Record<string, FridgeCard> = {};
    this.cards.forEach((item: FridgeCard) => { map[item.id] = item; });
    this.cardMap = map; this.cardIds = this.cards.map((item: FridgeCard) => item.id);
    if (this.backgroundOpen && this.hasFullCanvasTemplate()) this.closeBackgroundEditor();
  }
  private render(): void {
    if (!this.editing) this.renderBoard();
    const card = this.current(); if (card !== null) this.preview = cardRenderSnapshot(card);
    this.revision += 1;
    if (this.editing) {
      this.syncPreviewFields();
      this.editorSection = Math.min(this.editorSection, this.editorTools().length - 1);
    }
  }
  private continuousChange(mode: SliderChangeMode): void {
    if (this.gestureGroup.length === 0) {
      if (this.saveTimer >= 0) clearTimeout(this.saveTimer); this.saveTimer = -1;
      this.gestureGroup = 'continuous_' + Date.now();
    }
    if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) { this.flushPreview(); return; }
    if (this.previewTimer >= 0) return;
    this.previewTimer = setTimeout(() => { this.previewTimer = -1; if (this.alive) this.render(); }, 16);
  }
  private flushPreview(): void {
    if (this.previewTimer >= 0) clearTimeout(this.previewTimer); this.previewTimer = -1; if(this.layerMotion.id==='capability'&&this.current()?.capability)this.current()!.capability!.readingEdge=this.layerMotion.edge; this.change(); this.layerMotion.clear(); this.layerDrag=''; this.gestureGroup = '';
  }
  private select(id: string, refresh: boolean = false): void {
    if (!refresh && !this.editing && !this.viewing && this.selectedId === id) return;
    const selected = this.store.findCard(id);
    if (selected !== null && this.selectedId !== id) { this.history.reset(selected,compositionPaletteState(selected,this.store.state.cards),selected.template?this.canvasBackground:undefined,templateFillState(this.store.state.cards)); this.syncHistoryAvailability(); }
    this.selectedId = id; this.layerId = ''; this.syncFields();this.syncHistoryAvailability();
    const card = this.current(); if (card !== null) this.preview = cardRenderSnapshot(card);
  }
  private cloneElementBox(src: ElementBox | null): ElementBox {
    const out = new ElementBox();
    if (src) { out.x = src.x; out.y = src.y; out.w = src.w; out.h = src.h; out.rot = src.rot; out.opacity = src.opacity; }
    return out;
  }
  private cloneCanvasElement(src: CanvasElement | null): CanvasElement {
    const out = new CanvasElement();
    if (!src) return out;
    out.x = src.x; out.y = src.y; out.w = src.w; out.h = src.h; out.rot = src.rot; out.opacity = src.opacity;
    out.id = src.id; out.kind = src.kind; out.text = src.text; out.src = src.src; out.animated = src.animated;
    out.fs = src.fs; out.color = src.color; out.bold = src.bold; out.align = src.align;
    out.behindCapability = src.behindCapability; out.depthEnabled = src.depthEnabled; out.depthForeground = src.depthForeground;
    out.depthCrop = this.cloneElementBox(src.depthCrop); out.depthSourceAspect = src.depthSourceAspect;
    out.depthFront = src.depthFront; out.primitive = src.primitive;
    return out;
  }
  private syncPreviewFields(): void {
    this.boxPreview = this.cloneElementBox(this.currentBox());
    this.elementPreview = this.cloneCanvasElement(this.currentElement());
  }
  private syncFields(): void {
    this.syncPreviewFields();
    const card = this.current(), element = this.currentElement();
    this.textValue = element?.text ?? ''; this.elementColor = element?.color ?? '';
    this.titleValue = this.dataCapability(card)?.title ?? '';
    this.paperValue = card?.paper ?? ''; this.inkValue = card?.ink ?? '';
  }
  private change(group: string = this.gestureGroup, commitDelay: number = 260): void {
    const card = this.current();
    if (card !== null) {
      if (!ensureCapabilitySize(card)) {
        const index = this.store.state.cards.findIndex((item: FridgeCard) => item.id === card.id);
        if (this.preview.id === card.id && index >= 0) this.store.state.cards[index] = cardViewSnapshot(this.preview);
        this.getUIContext().getPromptAction().showToast({ message: card.capability?.k==='timetable' && card.capability.timetableMode==='day' ? '这张卡片放不下完整概览，请换更宽的底板或使用下一课' : '卡片内部空间不足，请放大、更换形状或移除能力' });
        this.syncFields(); this.render(); return;
      }
      if (card.capability !== null&&!card.template) card.capBox = capabilityPlacement(card);
      this.clamp(card);
      if (this.editing) { this.history.record(card, group,compositionPaletteState(card,this.store.state.cards),card.template?this.canvasBackground:undefined,templateFillState(this.store.state.cards)); this.undoAvailable = this.history.canUndo(); this.redoAvailable = this.history.canRedo(); }
    }
    if(!this.editing)this.finishCanvasEdit();
    this.render();
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer);
    this.scheduleBackground(); this.saveTimer = setTimeout(() => this.persist(true), commitDelay);
  }
  private beginCanvasEdit():void {if(!this.editing)this.canvasEditBefore=canvasEditSnapshot(this.store.state);}
  private finishCanvasEdit():void {
    if(this.canvasEditBefore){this.canvasHistory.record(this.canvasEditBefore,this.store.state);this.canvasEditBefore=null;}
    this.syncHistoryAvailability();
  }
  private syncHistoryAvailability():void {
    this.undoAvailable=this.editing?this.history.canUndo():this.canvasHistory.canUndo(this.store.state.canvasId);
    this.redoAvailable=this.editing?this.history.canRedo():this.canvasHistory.canRedo(this.store.state.canvasId);
  }
  private canvasHistoryEnabled():boolean{return !this.busy&&!this.activeBoardId&&!this.heroActive&&!this.deletionId&&!this.canvasChanging&&!this.scheduledName&&!this.scheduleTransition&&!this.layerDragId;}
  private restoreHistory(redo: boolean): void {
    if(!this.editing){
      if(!this.canvasHistoryEnabled()||!this.canvasHistory.restore(this.store.state,redo))return;
      this.canvasEditBefore=null;this.canvasBackground=this.store.state.background;
      if(!this.store.findCard(this.selectedId))this.selectedId='';
      if(this.groupSelection.length>0)this.groupSelection=this.groupSelection.filter((id:string)=>this.store.findCard(id)!==null);
      this.cancelGroupTransform();this.render();this.syncFields();this.syncHistoryAvailability();this.persist(true);return;
    }
    if (this.layerDrag.length > 0 || this.gestureGroup.length > 0 || this.heroActive || this.busy) return;
    if (this.previewTimer >= 0) this.flushPreview();
    const restored = redo ? this.history.redo() : this.history.undo(); if (restored === null) return;
    const index = this.store.state.cards.findIndex((card: FridgeCard) => card.id === restored.id);
    if (index < 0) return;
    this.store.state.cards[index] = restored;
    restoreTemplateFillState(this.history.fillState(),this.store.state.cards,this.canvasAspect);
    restoreCompositionPalette(this.history.paletteState(),this.store.state.cards);
    const background=this.history.backgroundState();if(restored.template&&background)this.applyBackground(background);
    if (this.layerId !== 'capability' && !restored.elements.some((el: CanvasElement) => el.id === this.layerId)) this.layerId = '';
    if (this.layerId === 'capability' && restored.capability === null) this.layerId = '';
    this.gestureGroup = ''; this.syncFields(); this.render();
    this.undoAvailable = this.history.canUndo(); this.redoAvailable = this.history.canRedo(); this.persist(true);
  }
  private duplicateElement(): void {
    const card = this.current(), element = this.currentElement(); if (card === null || element === null) return;
    const copy = JSON.parse(JSON.stringify(element)) as CanvasElement; copy.id = this.store.newId();
    copy.x = Math.min(1 - copy.w, copy.x + .04); copy.y = Math.min(1 - copy.h, copy.y + .04);
    card.elements.push(copy); this.layerId = copy.id; this.change(); this.syncFields();
  }
  private moveElementOrder(up: boolean): void {
    const card = this.current(), element = this.currentElement(); if (card === null || element === null) return;
    const peers = card.elements.filter((el: CanvasElement) => el.behindCapability === element.behindCapability);
    const at = peers.findIndex((el: CanvasElement) => el.id === element.id), next = at + (up ? 1 : -1);
    if (next < 0 || next >= peers.length) return;
    const a = card.elements.indexOf(element), b = card.elements.indexOf(peers[next]);
    card.elements[a] = peers[next]; card.elements[b] = element; this.change();
  }
  private saveErrorNoticeAt:number=0;
  private persist(syncWidgets: boolean = true): void {
    if (!this.ready || this.activeBoardId.length > 0) return;
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer); this.saveTimer = -1;
    refreshNormalSceneLayout(this.store.state);
    this.normalLayoutId=this.store.state.sceneBaseLayoutId;
    this.store.state.canvasAspect = this.canvasAspect; this.store.state.canvasDimension = this.canvasDimension;
    this.queueReadingTints();this.queueRelief();
    this.store.save(syncWidgets).catch((e: Error) => {
      this.error=e.message==='桌面组件同步未完成'?'桌面同步未完成':'保存未完成：'+e.message;
      if(this.alive&&e.message.includes('另存冲突草稿')){
        this.getUIContext().showAlertDialog({
          title:'画布已在别处更新',
          message:'刚才的修改已为你存为草稿，可在恢复作品中查看。',
          primaryButton:{value:'知道了',action:()=>{}},
          secondaryButton:{value:'查看草稿',action:()=>this.openRecoveryCenter(1)}
        });
        return;
      }
      if(this.alive&&Date.now()-this.saveErrorNoticeAt>3500){this.saveErrorNoticeAt=Date.now();this.templateError(e.message==='桌面组件同步未完成'?'桌面同步未完成':'当前画布保存未完成',e);}
    });
    this.refreshGalleryDocument();
    this.scheduleGalleryWarm();
  }
  private galleryWarmTimer:number=-1;
  private cancelGalleryWarm():void {if(this.galleryWarmTimer>=0)clearTimeout(this.galleryWarmTimer);this.galleryWarmTimer=-1;this.galleryController.cancelWarmPreviews();}
  private scheduleGalleryWarm():void {
    this.cancelGalleryWarm();
    if(!this.alive||!this.galleryMounted||this.galleryVisible||!this.galleryWarmAllowed())return;
    const id=this.store.state.canvasId;
    this.galleryWarmTimer=setTimeout(()=>{
      this.galleryWarmTimer=-1;
      if(this.alive&&this.store.state.canvasId===id&&this.galleryWarmAllowed())this.galleryController.warmPreview(id);
    },160);
  }
  private galleryWarmAllowed():boolean {
    return this.pageVisible&&this.appWindowFocused&&!this.appBackgrounded&&!this.galleryVisible&&!this.editing&&!this.viewing&&!this.busy&&!this.sharing&&!this.artworkInteractionBusy();
  }
  private galleryDocumentRefresh:number=0;
  private refreshGalleryDocument():void {
    if(!this.alive||!this.galleryMounted||!this.galleryVisible)return;
    const request=++this.galleryDocumentRefresh,id=this.store.state.canvasId;
    this.galleryController.prepare(id).then(()=>{
      if(this.alive&&request===this.galleryDocumentRefresh&&this.galleryVisible&&id===this.store.state.canvasId&&!this.canvasChanging&&!this.galleryTransitioning)this.galleryController.resumePreviews();
    }).catch(()=>{});
  }
  private reliefTimer:number=-1;
  private reliefBusy:boolean=false;
  private reliefGeneration:number=0;
  private reliefKeys:Map<string,string>=new Map();
  // Async artwork must never replace a surface during an interactive transform.
  private artworkInteractionBusy():boolean {
    return !!(this.activeBoardId||this.gestureGroup||this.heroActive||this.layerDrag||this.arriving||this.canvasChanging||this.galleryTransitioning||this.scheduleTransition||this.deletionId);
  }
  private artworkPageActive():boolean {return this.alive&&this.pageVisible&&this.appWindowFocused&&!this.appBackgrounded;}
  private reliefKey(c:FridgeCard):string{return [c.w,c.h,c.cutout,c.subjectVersion,c.paper,c.material,c.subjectPhoto,c.ink].join(':');}
  private queueRelief():void{
    if(!this.alive||!this.ready||this.reliefBusy)return;
    if(this.reliefTimer>=0)clearTimeout(this.reliefTimer);
    this.reliefTimer=setTimeout(()=>{this.reliefTimer=-1;this.prepareRelief();},180);
  }
  private async prepareRelief():Promise<void>{
    if(!this.artworkPageActive())return;
    if(this.artworkInteractionBusy()){this.queueRelief();return;}
    const id=this.store.state.canvasId,generation=++this.reliefGeneration;
    const sources=this.store.state.cards.filter((c:FridgeCard)=>c.shape==='subject'&&c.cutout.startsWith('file://')&&(!c.reliefSrc||this.reliefKeys.get(c.id)!==this.reliefKey(c)));
    if(!sources.length)return;
    const keys=sources.map((c:FridgeCard)=>this.reliefKey(c));
    this.reliefBusy=true;
    let deferred=false;
    try{
      const result=JSON.parse(await taskpool.execute(new taskpool.Task(prepareSceneRelief,JSON.stringify(sources))) as string) as Record<string,string>;
      if(!this.alive||id!==this.store.state.canvasId||generation!==this.reliefGeneration)return;
      if(!this.artworkPageActive()||this.artworkInteractionBusy()){deferred=true;return;}
      let changed=false;
      for(let i=0;i<sources.length;i++){
        const c=this.store.state.cards.find((v:FridgeCard)=>v.id===sources[i].id);
        if(c&&keys[i]===this.reliefKey(c)&&result[c.id]){this.reliefKeys.set(c.id,keys[i]);if(c.reliefSrc!==result[c.id]){c.reliefSrc=result[c.id];changed=true;}}
      }
      if(changed)this.render();
    }catch(_) { /* Keep the vector surface if derived artwork is unavailable. */ }finally{this.reliefBusy=false;
      if(this.artworkPageActive()&&(deferred||id!==this.store.state.canvasId||this.store.state.cards.some((c:FridgeCard)=>c.shape==='subject'&&c.cutout.startsWith('file://')&&(!sources.some((s:FridgeCard)=>s.id===c.id)||sources.some((s:FridgeCard,i:number)=>s.id===c.id&&keys[i]!==this.reliefKey(c))))))this.queueRelief();
    }
  }
  private readingTintKey(card:FridgeCard):string {return hash(cardSource(card)+'|'+card.subjectVersion);}
  private queueReadingTints():void {
    if(!this.alive||!this.ready||this.readingTintBusy)return;
    if(this.readingTintTimer>=0)clearTimeout(this.readingTintTimer);
    this.readingTintTimer=setTimeout(()=>{this.readingTintTimer=-1;this.refreshReadingTints();},900);
  }
  private async refreshReadingTints():Promise<void> {
    if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
    if(this.activeBoardId||this.gestureGroup||this.heroActive||this.layerDrag||this.arriving){this.queueReadingTints();return;}
    const requests:ReadingTintRequest[]=this.store.state.cards.filter((c:FridgeCard)=>c.capability!==null&&c.capability.k!=='album'&&cardSource(c).startsWith('file://')&&c.capability.readingTintKey!==this.readingTintKey(c)).map((c:FridgeCard):ReadingTintRequest=>({id:c.id,src:cardSource(c),key:this.readingTintKey(c)}));
    if(!requests.length)return;
    const canvasId=this.store.state.canvasId;this.readingTintBusy=true;
    try {
      const json=await taskpool.execute(new taskpool.Task(prepareReadingTints,JSON.stringify(requests))) as string;
      if(!this.alive||canvasId!==this.store.state.canvasId)return;
      if(this.activeBoardId||this.gestureGroup||this.heroActive||this.layerDrag||this.arriving)return;
      let changed=false;
      for(const result of JSON.parse(json) as ReadingTintResult[]) {
        const card=this.store.state.cards.find((c:FridgeCard)=>c.id===result.id);
        if(card?.capability&&this.readingTintKey(card)===result.key){card.capability.readingTint=result.tint;card.capability.readingTintKey=result.key;changed=true;}
      }
      if(changed){this.render();this.store.save(true).catch(()=>{});}
    }catch(_){}finally{this.readingTintBusy=false;}
  }
  private clamp(card: FridgeCard): void {
    clampCardGeometry(card,BOARD_W,BOARD_H,BOARD_W/this.canvasAspect);
  }
  private canAddCards(count: number): boolean {
    try { if(this.sceneEditing&&this.store.state.cards.length+count>1)throw new Error('定时场景只保留一张中央卡片');assertCanvasCapacity(this.store.state.cards.length, count); return true; }
    catch (e) { this.getUIContext().getPromptAction().showToast({message:(e as Error).message}); return false; }
  }
  private addCard():void {
    if(this.scheduledName||this.busy||this.canvasChanging||!this.canAddCards(1))return;
    this.addCardOpen=true;
  }
  private tabletSheetWidth(maxWidth: number): number {
    if (this.screenWidth < 600) return this.screenWidth;
    return Math.min(maxWidth, Math.round(this.screenWidth * 0.9));
  }
  private tabletSheetHeight(compactHeight: Length): Length {
    if (this.screenWidth < 600) return compactHeight;
    return Math.max(520, Math.round(Math.min(this.screenWidth, this.screenHeight) * 0.9));
  }
  @Builder
  addCardSheet(){CardTemplatePicker({appDark:this.appDark,canvasAspect:this.canvasAspect,initialGridWidth:Math.max(0,this.tabletSheetWidth(920)-40),loadPetPortrait:()=>this.loadTemplatePetPortrait(),loadPetRoomBackdrop:(wide:boolean)=>this.loadPetEditorRoomBackdrop(wide),loadPetBattery:()=>this.loadTemplatePetBattery(),loadPetTimetable:()=>this.loadTemplatePetTimetable(),loadPetPoses:(poses:PetPortraitPose[],shouldAbort?:()=>boolean)=>this.loadTemplatePetPoses(poses,shouldAbort),onClose:()=>{this.addCardOpen=false;},onMaterials:()=>this.openMaterialLibrary(),onChoose:(id:string)=>{this.addCardOpen=false;this.createTemplate(id);},onCreative:()=>{this.addCardOpen=false;this.addCreativeCard();}})}
  @Builder
  petStudioSheet(){
    CompanionPetSheet({
      appDark: this.appDark,
      initialProfile: this.petProfile,
      initialPlacement: this.petPlacement,
      onClose: () => { this.petSheetOpen = false; },
      onSave: (profile: PetProfile, placement: PetPlacement) => {
        this.petSheetOpen = false;
        this.savePetStudio(profile, placement);
      }
    })
  }
  private petHomeVisible(): boolean {
    return this.galleryVisible && !this.recoveryCenterOpen && !this.tutorialOpen && !this.customizerOpen &&
      !this.materialLibraryOpen && !this.galleryTransitioning && !this.galleryReturnAnimating && !this.canvasChanging;
  }
  private openPetSpace(): void {
    this.galleryMounted = true;
    this.petSpaceOpen = true;
    this.finishPetReturn();
  }
  private closePetSpace():void{
    if(!this.petSpaceOpen)return;
    this.petSpaceReturning=true;
    this.petSpaceOpen=false;
    clearTimeout(this.petReturnTimer);
    // Guard against suspension/software renderer failure before the boundary callback.
    this.petReturnTimer=setTimeout(()=>this.finishPetReturn(),900);
  }
  private petWidgetSyncPending: boolean = false;
  private finishPetReturn():void{
    clearTimeout(this.petReturnTimer);this.petReturnTimer=-1;
    if(this.petSpaceReturning)this.petSpaceReturning=false;
    if(!this.petSpaceOpen && this.petWidgetSyncPending)this.flushPendingPetSync();
  }
  private flushPendingPetSync(): void {
    if (!this.alive || this.petSpaceOpen || this.petSpaceReturning || !this.petWidgetSyncPending) return;
    this.petWidgetSyncPending = false;
    this.refreshPetArtwork(this.petProfile, true);
  }
  private async openPetStudio(): Promise<void> {
    try {
      const ctx = this.getUIContext().getHostContext();
      if (ctx) {
        const prefs = await getLibraryPreferences(ctx);
        this.petProfile = await loadPetProfile(prefs);
      }
    } catch (_) {}
    this.petPlacement = normalizePetPlacement(this.store.state.pet);
    this.petSheetOpen = true;
  }
  private async savePetStudio(profile: PetProfile, placement: PetPlacement): Promise<void> {
    this.petPlacement = normalizePetPlacement(placement);
    this.store.state.pet = this.petPlacement;
    this.change();
    this.persistPetAppearance(profile);
  }
  private persistPetAppearance(profile: PetProfile): void {
    const changed = petClockRoomKey(profile, this.appDark) !== petClockRoomKey(this.petProfile, this.appDark);
    const previousFrames = normalizePetProfile(this.petProfile).framePhotoIds;
    const retainedFrames = normalizePetProfile(profile).framePhotoIds;
    this.petProfile = profile;
    const ctx = this.context;
    if (!ctx) return;
    const deferHeavySync = this.petSpaceOpen || this.petSpaceReturning;
    if (changed) {
      if (deferHeavySync) {
        this.petWidgetSyncPending = true;
      } else {
        this.petWidgetSyncPending = false;
      }
    }
    this.petProfileWrite = this.petProfileWrite.then(async (): Promise<void> => {
      await savePetProfile(await getLibraryPreferences(ctx), profile);
      if (changed && !deferHeavySync) this.refreshPetArtwork(profile, true);
      if(this.alive && !deferHeavySync)this.scheduleForegroundRefresh();
      for (const id of previousFrames) {
        if (!retainedFrames.includes(id)) await removePetFramePhoto(ctx.filesDir, id);
      }
    }).catch((error: Error): void => {
      console.warn('Pet appearance save failed: ' + error.message);
    });
  }
  private petArtworkAppearanceKey: string = '';
  private petWidgetSyncTimer: number = -1;
  private schedulePetWidgetPush(): void {
    if (this.petWidgetSyncTimer >= 0) clearTimeout(this.petWidgetSyncTimer);
    this.petWidgetSyncTimer = setTimeout((): void => {
      this.petWidgetSyncTimer = -1;
      if (!this.alive || this.petSpaceOpen) return;
      this.petProfileWrite.then((): void => {
        if (!this.alive || this.petSpaceOpen) return;
        this.store.refreshWidgets().catch((e: Error): void => console.warn('Pet widget refresh: ' + e.message));
      }).catch((): void => {});
    }, 120);
  }
  private petArtworkSignature(profile: PetProfile): string {
    const source = (this.timedScene?.state ?? this.store.state).cards;
    const following = source.filter(followsPetSpace);
    const square = source.some(card => followsPetClockRoom(card) && card.w / Math.max(1, card.h) < 1.5);
    const wide = source.some(card => followsPetClockRoom(card) && card.w / Math.max(1, card.h) >= 1.5);
    const poses = PET_WIDGET_POSES.filter(pose => following.some(card => petTemplatePoses(card.template?.id ?? '').includes(pose))).join(',');
    return petAppearanceKey(profile) + '|p:' + poses + (square || wide ? '|' + petClockRoomKey(profile, this.appDark) + ':' + String(square) + ':' + String(wide) : '');
  }
  private refreshPetArtwork(profile: PetProfile, syncWidgets: boolean = false): void {
    const context = this.context;
    if (!context) return;
    const source = (this.timedScene?.state ?? this.store.state).cards;
    const following = source.filter(followsPetSpace);
    const neededPoses = PET_WIDGET_POSES.filter(pose => following.some(card => petTemplatePoses(card.template?.id ?? '').includes(pose)));
    const square = source.some(card => followsPetClockRoom(card) && card.w / Math.max(1, card.h) < 1.5);
    const wide = source.some(card => followsPetClockRoom(card) && card.w / Math.max(1, card.h) >= 1.5);
    // When on the gallery or a non-pet canvas, don't block the UI generating unused portraits;
    // still refresh visible gallery thumbnails and desktop widgets smoothly in the background.
    if (following.length === 0 && !square && !wide) {
      if (syncWidgets && !this.petSpaceOpen) {
        this.galleryController.refreshVisible();
        this.schedulePetWidgetPush();
      }
      return;
    }
    const key = this.petArtworkSignature(profile);
    if (key === this.petArtworkKey) {
      if (syncWidgets && !this.petSpaceOpen) {
        this.galleryController.refreshVisible();
        this.schedulePetWidgetPush();
      }
      return;
    }
    if (key === this.petArtworkPendingKey) {
      if (syncWidgets) this.petWidgetSyncPending = true;
      return;
    }
    this.petArtworkPendingKey = key;
    const request = ++this.petArtworkRequest;
    const appKey = petAppearanceKey(profile);
    const canReusePortrait = appKey === this.petArtworkAppearanceKey && !!this.petArtwork.portrait &&
      neededPoses.every(p => this.petArtwork.poses.some(a => a.pose === p));
    const shouldAbort = (): boolean =>
      !this.alive || request !== this.petArtworkRequest || this.petSpaceOpen || this.petArtworkSignature(this.petProfile) !== key;
    const prepareArtwork = async (): Promise<PetAppearanceArtwork> => {
      let art: PetAppearanceArtwork;
      if (following.length === 0) {
        art = new PetAppearanceArtwork();
        art.portrait = this.petArtworkAppearanceKey === appKey ? this.petArtwork.portrait : '';
        art.poses = this.petArtworkAppearanceKey === appKey ? this.petArtwork.poses.slice() : [];
      } else if (canReusePortrait) {
        art = new PetAppearanceArtwork();
        art.portrait = this.petArtwork.portrait;
        art.poses = this.petArtwork.poses.slice();
      } else {
        art = await loadPetArtwork(context, profile, neededPoses, shouldAbort);
      }
      if (!shouldAbort() && (square || wide)) await loadPetClockRooms(context, profile, this.appDark, square, wide, art,shouldAbort);
      return art;
    };
    prepareArtwork().then((art: PetAppearanceArtwork): void => {
      if (shouldAbort() || (following.length > 0 && !art.portrait)) {
        if (this.petSpaceOpen && this.petArtworkSignature(this.petProfile) === key) this.petWidgetSyncPending = true;
        return;
      }
      this.petArtworkKey = key;
      if (art.portrait) this.petArtworkAppearanceKey = appKey;
      this.petArtwork = art;
      this.petBoardProjection = new WeakMap();
      this.render();
      this.galleryController.refreshVisible();
      if (syncWidgets || this.petWidgetSyncPending) {
        this.petWidgetSyncPending = false;
        this.schedulePetWidgetPush();
      }
    }).catch((e: Error): void => console.warn('Pet artwork: ' + e.message)).finally((): void => {
      if (request === this.petArtworkRequest) this.petArtworkPendingKey = '';
    });
  }
  private async loadPetEditorArtwork(id: string): Promise<PetAppearanceArtwork> {
    const ctx = this.context;
    return ctx ? loadPetArtwork(ctx, normalizePetProfile(this.petProfile), petTemplatePoses(id)) : new PetAppearanceArtwork();
  }
  private async loadPetEditorRoomBackdrop(wide: boolean): Promise<PetClockSpaceFiles> {
    const ctx = this.context;
    return ctx ? ensurePetClockSpaceFiles(ctx.resourceManager, ctx.filesDir, normalizePetProfile(this.petProfile), this.appDark, wide) : { backdrop: '', foreground: '' };
  }
  private async loadTemplatePetTimetable(): Promise<CapBlock> {
    const request: CapBlock = { k: 'timetable' };
    const saved = await this.store.savedTimetable();
    return saved ? useSavedTimetable(request, saved) : request;
  }
  private async loadTemplatePetBattery(): Promise<CapBlock> {
    const request: CapBlock = { k: 'battery' };
    return this.context ? readCapability(request, this.context) : request;
  }
  private async loadTemplatePetPortrait(): Promise<string> {
    const ctx = this.context;
    return ctx ? ensurePetPortraitFile(ctx.resourceManager, ctx.filesDir, normalizePetProfile(this.petProfile)) : '';
  }
  private async loadTemplatePetPoses(poses: PetPortraitPose[], shouldAbort?: () => boolean): Promise<PetPoseAsset[]> {
    const ctx = this.context;
    if (!ctx) return [];
    return ensurePetPoseAssets(ctx.resourceManager, ctx.filesDir, normalizePetProfile(this.petProfile), poses, shouldAbort);
  }
  private async createTemplate(id:string):Promise<void>{
    const canvas=this.store.state.canvasId,cards=makeTemplateCards(id,this.canvasAspect,()=>this.store.newId());
    if(!cards.length||this.busy||!this.canAddCards(cards.length))return;
    this.busy=true;
    try{
      if (isPetTemplate(id)) {
        const charge = id === 'pet-battery' ? this.loadTemplatePetBattery().catch((): CapBlock | undefined => undefined) : undefined;
        const uri = await this.loadTemplatePetPortrait().catch((): string => '');
        const poses = petTemplatePoses(id);
        const assets = uri && poses.length ? await this.loadTemplatePetPoses(poses) : [];
        const battery = await charge;
        if (!this.alive || canvas !== this.store.state.canvasId) return;
        if (battery) cards[0].capability = battery;
        applyPetTemplatePortrait(cards[0], uri, () => this.store.newId());
        applyPetPoseAssets(cards[0], assets, () => this.store.newId());
        if (followsPetClockRoom(cards[0])) {
          const wide = cards[0].w / Math.max(1, cards[0].h) >= 1.5;
          try {
            const pair = await this.loadPetEditorRoomBackdrop(wide);
            if (!this.alive || canvas !== this.store.state.canvasId) return;
            setPetClockRoomAssets(cards[0], pair);
          } catch (_) { /* The portrait remains as the offline fallback. */ }
        }
      }
      if(cards.some(c=>cardCapabilities(c).some(cap=>cap.k==='timetable'))){
        const saved=await this.store.savedTimetable();if(!this.alive||canvas!==this.store.state.canvasId)return;
        for(const card of cards)for(const cap of cardCapabilities(card))if(cap.k==='timetable'){if(saved)replaceCardCapability(card,cap,useSavedTimetable(cap,saved));else{const d=new Date();d.setDate(d.getDate()-((d.getDay()+6)%7));cap.semester=d.getFullYear()+'-'+('0'+(d.getMonth()+1)).slice(-2)+'-'+('0'+d.getDate()).slice(-2);cap.courses=[];}}
      }
      if(canvas!==this.store.state.canvasId||this.canvasChanging||this.heroActive||this.arriving||this.customizerOpen||this.materialLibraryOpen||
        this.scheduledName||this.scheduleTransition)return;
      cards.forEach((card: FridgeCard) => {
        placeAddedTemplate(card,this.store.state.cards,this.canvasAspect);
        this.clamp(card);
      });
      // The customizer edits a draft; the live canvas is untouched until Done.
      this.stagedTemplateCards=cards;
      this.select('',true);
      this.preview=cardRenderSnapshot(cards[0]);
      this.openCustomizer(true,true);
    }catch(e){this.getUIContext().getPromptAction().showToast({message:(e as Error).message});}finally{this.busy=false;}
  }
  private dataCapability(card:FridgeCard|null=this.current()):CapBlock|null{return card?cardCapabilities(card)[this.templateDataIndex]??card.capability:null;}
  private dataPreview():CapBlock|null{return this.dataCapability(this.preview);}
  private templateSourceIndices():number[]{return cardCapabilities(this.preview).map((cap,index)=>['countdown','anniversary','worldclock','agenda','timetable','album',WEATHER_KIND].includes(cap.k)?index:-1).filter(index=>index>=0);}
  private templateSourceLabels():string[]{const face=compositionDefinition(this.preview.template?.id??'');return face?this.templateSourceIndices().map(index=>face.slots[index].role):[];}
  private photoEditorCardId:string='';
  private photoEditorCanvasId:string='';
  private openPhotoEditor():void{if(this.busy||this.heroActive)return;this.photoEditorCardId=this.selectedId;this.photoEditorCanvasId=this.store.state.canvasId;this.editorSheetOpen=false;this.photoEditorOpen=true;}
  private finishPhotoEditor(template:CardTemplate|null):void{
    const card=this.current();if(template&&card?.id===this.photoEditorCardId&&this.store.state.canvasId===this.photoEditorCanvasId&&card.template?.id===template.id){const sources=card.template.sources;card.template=copyCardTemplate(template,false);card.template!.sources=sources;this.change();}
    this.photoEditorOpen=false;this.photoEditorCardId='';this.photoEditorCanvasId='';if(this.editing&&!this.editorLandscape())this.editorSheetOpen=true;
  }
  private templatePhotoElement():CanvasElement|null {
    const card=this.current();if(!card)return null;let el=card.elements.find(e=>e.kind==='image');
    if(!el){el=new CanvasElement();el.id=this.store.newId();el.kind='image';el.x=0;el.y=0;el.w=1;el.h=1;card.elements.push(el);}this.layerId=el.id;return el;
  }
  private async templatePhotoPick():Promise<void>{
    if(this.busy)return;const card=this.current(),el=this.templatePhotoElement();if(!el||!card)return;const old=el.src;
    await this.pickImage();if(this.current()!==card)return;
    if(el.src&&el.src!==old){card.template!.zoom=1;card.template!.offsetX=0;card.template!.offsetY=0;this.change();if(!el.animated&&['portrait','portrait-magazine','mix-memory','face-memory-photo','mix-portrait','face-portrait-clock'].includes(card.template!.id))await this.setElementDepth(true);}
    if(!el.src)card.elements=card.elements.filter(e=>e!==el);this.layerId='';this.syncFields();
    if(this.current()===card&&el.src&&el.src!==old&&['portrait','portrait-magazine','mix-memory','face-memory-photo','mix-portrait','face-portrait-clock'].includes(card.template!.id))this.openPhotoEditor();
  }
  private async templateCutout():Promise<void>{if(this.busy)return;const card=this.current(),el=this.templatePhotoElement();if(!el||!card)return;if(!el.src)await this.pickImage();if(this.current()!==card)return;if(el.src)await this.setElementDepth(true);else card.elements=card.elements.filter(e=>e!==el);if(this.current()===card){this.layerId='';this.syncFields();}}
  private templateBrightness(hex:string):number{return parseInt(hex.slice(1,3),16)*.2126+parseInt(hex.slice(3,5),16)*.7152+parseInt(hex.slice(5,7),16)*.0722;}
  private templateCanvasBackground(force:boolean=true):void {
    const card=this.current();if(!card?.template?.fill)return;
    let colorCard: FridgeCard = card;
    if(card.capability?.k===WEATHER_KIND && !card.capability.weatherSnapshot){
      const raw = AppStorage.get<string>('fridgeWeatherDisplayV1') ?? '';
      if(raw){try{const snap=decodeWeatherSnapshot(JSON.parse(raw) as WeatherSnapshot);if(snap){colorCard=cardViewSnapshot(card);if(colorCard.capability)colorCard.capability.weatherSnapshot=snap;}}catch(_){}}
    }
    const resolvedBg=templateColors(colorCard,this.tick)[0];
    if(!force&&((card.template.background==='smart'&&this.canvasBackground.mode==='blend'&&this.canvasBackground.src.length>0)||(card.template.background!=='smart'&&this.canvasBackground.mode==='solid'&&this.canvasBackground.color===resolvedBg)))return;
    const bg=normalizeBackground(JSON.parse(JSON.stringify(this.canvasBackground)) as CanvasBackground);
    bg.mode=card.template.background==='smart'?'blend':'solid';bg.color=resolvedBg;bg.src='';
    this.applyBackground(bg);if(bg.mode==='blend')this.refreshBackground(true);
  }
  private templateSetting(key:string,value:string|number|boolean,mode?:SliderChangeMode):void{
    const card=this.current(),t=card?.template;if(!card||!t)return;
    if(key==='id'){const next=templateDefinition(String(value));if(next?.kind!==card.capability?.k)return;t.id=String(value);this.templateCanvasBackground();}
    else if(key==='palette'){setCompositionPalette(card,this.store.state.cards,String(value));t.clockInk='';this.templateCanvasBackground();}else if(key==='background'){t.background=String(value);this.templateCanvasBackground();}else if(key==='photoMode'){t.photoMode=String(value);t.zoom=1;t.offsetX=0;t.offsetY=0;}else if(key==='reset'){t.zoom=1;t.offsetX=0;t.offsetY=0;}else if(key==='depth')t.depth=value===true;
    else if(key==='fill'){if(t.fill!==(value===true))this.toggleCanvasFill();return;}
    else if(key==='zoom')t.zoom=Number(value);else if(key==='offsetX')t.offsetX=Number(value);else if(key==='offsetY')t.offsetY=Number(value);
    if(mode===undefined)this.change();else this.continuousChange(mode);
  }
  private addCreativeCard(): void {
    if(this.scheduledName){this.getUIContext().getPromptAction().showToast({message:'请先恢复原始画布再添加卡片'});return;}
    if (this.busy || this.canvasChanging || !this.canAddCards(1)) return;
    this.beginCanvasEdit();
    const card = new FridgeCard(); card.id = this.store.newId();
    const offset = (this.cards.length % 6) * 20; card.x += offset; card.y += offset;
    this.clamp(card); this.store.addCard(card); this.select(card.id); this.change(); this.openEditor(card.id, true);
  }
  private capabilitySelection:number=0;
  private async setCapability(k: string): Promise<void> {
    const selection=++this.capabilitySelection;
    const card = this.current(); if (card === null) return;
    if (card.capability?.k === k) { this.capabilityPickerOpen=false;this.settingsTab=1;this.layerId = 'capability'; this.syncFields(); this.scroller.scrollTo({ xOffset: 0, yOffset: 0 }); return; }
    if(card.template&&templateDefinition(card.template.id)?.kind!==k)card.template=undefined;
    if (k === 'none') { card.capability = null; this.layerId = ''; }
    else {
      let cap: CapBlock = { k:k,readingBlend:k==='album'?undefined:preferredReadingStyle(k),readingStyle:'surface' };
      if (k === 'countdown' || k === 'anniversary') {
        const date = new Date(); cap.date = date.getFullYear() + '-' + ('0' + (date.getMonth() + 1)).slice(-2) + '-' + ('0' + date.getDate()).slice(-2);
        cap.title = '';
      }
      if(k==='timetable') {
        try {
          const saved=await this.store.savedTimetable();
          if(!this.alive||selection!==this.capabilitySelection||this.current()!==card||this.store.findCard(card.id)!==card)return;
          if(saved)cap=useSavedTimetable(cap,saved);
          else {const d=new Date();d.setDate(d.getDate()-((d.getDay()+6)%7));cap.semester=d.getFullYear()+'-'+('0'+(d.getMonth()+1)).slice(-2)+'-'+('0'+d.getDate()).slice(-2);cap.courses=[];}
        }catch(e){this.getUIContext().getPromptAction().showToast({message:(e as Error).message});return;}
      }
      if (k === 'worldclock') cap.zone = 'Asia/Shanghai';
      if(k==='album') {card.html=undefined;card.shape='rect';card.frame=false;this.settingsTab=1;}
      this.settingsTab=1;card.capability = cap; card.capBox = capabilityPreset(card,'center'); this.layerId = 'capability';
    }
    this.capabilityPickerOpen=false;this.editorSheetTab=0;this.syncFields();this.editorSection=Math.min(3,this.editorTools().length-1); this.change(); this.scroller.scrollTo({ xOffset: 0, yOffset: 0 }); this.refreshCapabilities();
  }
  private addElement(kind: string): void {
    const card = this.current(); if (card === null || card.capability?.k==='album') return;
    const el = new CanvasElement(); el.id = this.store.newId(); el.kind = kind;
    el.y = 0.12 + (card.elements.length % 5) * 0.12; el.h = kind === 'text' ? 0.25 : 0.35;
    el.w = kind === 'shape' ? 0.3 : 0.7; el.color = kind === 'shape' ? '#D6DCE3' : '';
    el.text = kind === 'text' ? '文字' : ''; el.behindCapability = this.settingsTab === 0;
    const importGroup = kind === 'image' ? 'image_' + el.id + '_' + Date.now() : '';
    card.elements.push(el); this.layerId = el.id; this.syncFields(); this.change(importGroup);
    if (kind === 'image') this.pickImage(false, importGroup).then(() => {
      if (el.src.length === 0 && this.store.findCard(card.id) === card && card.elements.includes(el)) {
        card.elements = card.elements.filter((item: CanvasElement) => item.id !== el.id);
        if (this.layerId === el.id) this.layerId = ''; this.change(importGroup);
      }
    });
  }
  private removeElement(): void {
    const card = this.current(); if (card === null) return;
    if (this.layerId === 'capability') card.capability = null;
    else {if(card.html?.previewElementId===this.layerId)card.html=undefined;card.elements = card.elements.filter((e: CanvasElement) => e.id !== this.layerId);}
    this.layerId = ''; this.syncFields(); this.change();
  }
  @Builder
  copyTargets() {
    Scroll(){Column({space:12}) {
      Row() {
        Text('复制到').fontSize(20).fontWeight(FontWeight.Bold).fontColor(this.appText()).layoutWeight(1)
        Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}){SymbolGlyph($r('sys.symbol.xmark')).fontSize(17).fontColor([this.appText()])}.width(40).height(40).backgroundColor(this.appControl()).accessibilityText('关闭').onClick(()=>{this.copyTargetOpen=false;})
      }.width('100%')
      Text('画布').fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.appMuted()).width('100%')
      ForEach(this.canvasEntries.filter(c=>c.id!==this.store.state.canvasId),(entry:CanvasEntry)=>{Button(entry.name,{type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}).width('100%').height(48).borderRadius(16).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(()=>this.copyInto(entry.id))},(entry:CanvasEntry)=>entry.id)
      Text('定时场景 · 中央卡片').fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.appMuted()).width('100%')
      ForEach(this.sceneEntries.filter(c=>c.id!==this.store.state.canvasId),(entry:CanvasEntry)=>{Button(entry.name,{type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}).width('100%').height(48).borderRadius(16).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(()=>this.copyInto(entry.id))},(entry:CanvasEntry)=>entry.id)
      Button('新建定时场景并复制',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).width('100%').height(44).backgroundColor(this.appControl()).fontColor(this.appText()).enabled(this.sceneEntries.length<12).onClick(()=>this.editTimedScene('',true,this.current()))
    }.width('100%').padding(20)}.width('100%').height('100%').scrollBar(BarState.Off).backgroundColor(Color.Transparent)
  }
  private async copyInto(id:string,replace:boolean=false):Promise<void> {
    const card=this.current();if(!card||this.busy)return;this.busy=true;
    try{await this.store.save(false);if(!replace&&this.store.catalog.scenes.some(c=>c.id===id)&&(await this.store.canvasSnapshot(id)).cards.length>0){this.getUIContext().showAlertDialog({title:'替换中央卡片？',message:'这会替换目标场景中的中央卡片。',primaryButton:{value:'取消',action:()=>{}},secondaryButton:{value:'替换',action:()=>this.copyInto(id,true)}});return;}await this.store.copyCardTo(card,id,replace);this.copyTargetOpen=false;this.getUIContext().getPromptAction().showToast({message:'已复制到目标画布'});}catch(e){this.templateError('复制未完成',e as Error);}finally{this.busy=false;}
  }
  private duplicate(): void {
    if (this.busy || this.canvasChanging || !this.canAddCards(1)) return;
    const card = this.current(); if (card === null) return;
    this.beginCanvasEdit();
    const copy = JSON.parse(JSON.stringify(card)) as FridgeCard; copy.id = this.store.newId(); copy.groupId = ''; copy.x += 16; copy.y += 16;
    copy.elements.forEach((e: CanvasElement) => {const old=e.id;e.id = this.store.newId();if(copy.html?.previewElementId===old)copy.html.previewElementId=e.id;});
    this.clamp(copy); this.store.addCard(copy); this.select(copy.id); this.change();
  }
  private deleteCard(id: string): void {
    if(this.scheduledName||this.scheduleTransition){this.getUIContext().getPromptAction().showToast({message:'请先恢复原始画布再编辑'});return;}
    this.getUIContext().showAlertDialog({ title: '删除这张卡片？', message: '将从当前画布移除。',
      primaryButton: { value: '取消', action: () => {} },
      secondaryButton: { value: '删除', fontColor: '#C43A35', action: () => {
        this.beginCardDeletion(id);
      } }
    });
  }
  private async beginCardDeletion(id:string):Promise<void> {
    if(this.deletionId||!this.store.findCard(id))return;
    const canvas=this.store.state.canvasId,card=this.sceneCard(id);
    this.deletionId=id;
    this.deletionX=this.sceneX(id)-24;this.deletionY=this.sceneY(id)-24;
    const scale=this.sceneScale(id);
    this.deletionW=(card.w*this.boardScale+48)*scale;this.deletionH=(card.h*this.boardScale+48)*scale;
    this.deletionAngle=this.editing?this.surfaceAngle():card.rot;
    // A failed or slow capture must never block a confirmed deletion.
    this.deletionTimer=setTimeout(()=>this.finishCardDeletion(),1000);
    try {
      const pixelScale=this.getUIContext().vp2px(1);
      const captureScale=Math.min(1,640/(Math.max(this.deletionW,this.deletionH)*pixelScale));
      const bitmap=await this.getUIContext().getComponentSnapshot().get('deleteFace_'+id,{scale:captureScale,waitUntilRenderFinished:false});
      if(!this.alive||this.deletionId!==id||this.store.state.canvasId!==canvas){bitmap.release();return;}
      clearTimeout(this.deletionTimer);
      this.deletionBitmap=bitmap;
      this.deletionTimer=setTimeout(()=>this.finishCardDeletion(),1400);
    }catch(_){this.finishCardDeletion();}
  }
  private finishCardDeletion():void {
    if(this.deletionTimer>=0)clearTimeout(this.deletionTimer);this.deletionTimer=-1;
    const id=this.deletionId;if(!id)return;
    this.deletionId='';const bitmap=this.deletionBitmap;this.deletionBitmap=undefined;
    const wasEditing=this.editing;
    this.beginCanvasEdit();if(this.store.findCard(id)?.template?.fill)this.restoreFillBackground();
    this.store.removeCard(id);cleanGroups(this.store.state.cards);this.selectedId='';
    if(this.groupSelection.includes(id))this.groupSelection=this.groupSelection.filter(value=>value!==id);
    this.editing=false;this.editorMounted=false;this.editorReady=false;this.heroActive=false;this.boardOpacity=1;this.scatter=0;
    // Deletion has no editor values to validate or clone. Publish only the board.
    this.finishCanvasEdit();this.renderBoard();if(wasEditing)this.layoutBoard();
    if(this.saveTimer>=0)clearTimeout(this.saveTimer);
    this.scheduleBackground();this.saveTimer=setTimeout(()=>this.persist(true),120);
    // Let the Image detach before releasing its native storage.
    if(bitmap)setTimeout(()=>bitmap.release(),80);
  }
  private boardInteraction(id: string, active: boolean): void {
    if (active) { this.scheduleGeneration++;this.beginCanvasEdit();this.select(id); const card = this.store.findCard(id); this.movingGroupIds = card === null ? [] : groupMembers(this.store.state.cards, card).filter((c: FridgeCard) => c.id !== id).map((c: FridgeCard) => c.id); const foregrounds=this.depthSceneIds.filter(key=>this.depthSceneMap[key].depthPass==='foreground'&&[id,...this.movingGroupIds].includes(depthOwner(this.depthSceneMap[key])));this.boardMotion.ids = this.movingGroupIds.length>0||foregrounds.length>0?[id,...this.movingGroupIds,...foregrounds]:[]; }
    else {this.boardMotion.guideVertical=false;this.boardMotion.guideHorizontal=false; this.boardMotion.offset = { x: 0, y: 0 }; this.boardMotion.ids = []; this.movingGroupIds = []; }
    this.activeBoardId = active ? id : '';
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer); this.saveTimer = -1;
    if (!active) {
      this.finishCanvasEdit();this.select(id,true);
      this.scheduleBackground();
      // Commit and interaction-end belong to the same gesture. Publish once,
      // after the geometry handoff; backgrounding still flushes immediately.
      this.saveTimer = setTimeout(() => { this.saveTimer = -1; if (this.alive) this.persist(true); }, 32);
    }
  }
  private commitGeometry(updated: FridgeCard): void {
    const card = this.store.findCard(updated.id); if (card === null||card.template?.fill) return;
    const dx = updated.x - card.x, dy = updated.y - card.y;
    const translating=updated.w === card.w && updated.h === card.h && updated.rot === card.rot;
    if (translating) { for (const peer of groupMembers(this.store.state.cards, card)) if (peer.id !== card.id&&!peer.template?.fill) { peer.x += dx; peer.y += dy; } }
    this.boardMotion.offset = { x: 0, y: 0 };
    card.x = updated.x; card.y = updated.y; card.w = updated.w; card.h = updated.h; card.rot = updated.rot;
    if(!translating)this.clamp(card);

    // Geometry handoff only updates the visible board; hydrate inspector on entry.
    if (this.editing || this.viewing) this.render(); else this.renderBoard();
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer);
  }
  private async pickImage(subject: boolean = false, group: string = ''): Promise<void> {
    if (this.context === null || this.busy) return;
    const id = this.selectedId, elementId = this.layerId;
    this.busy = true;
    let input: fileIo.File | null = null, output: fileIo.File | null = null;
    let path = '';
    try {
      const options = new photoAccessHelper.PhotoSelectOptions(); options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE; options.maxSelectNumber = 1;
      const result = await new photoAccessHelper.PhotoViewPicker().select(options); if (result.photoUris.length === 0) return;
      const card = this.store.findCard(id); if (card === null) return;
      if (subject) {
        const shapeResult = await extractSubject(result.photoUris[0], this.context.filesDir);
        if (this.store.findCard(id) !== card) { await fileIo.unlink(shapeResult.src.slice(7)); return; }
        card.cutout = shapeResult.src; card.outline = shapeResult.outline; card.shape = 'subject'; card.subjectBorder = true; card.subjectVersion = 4; card.subjectInk = shapeResult.ink; card.subjectAspect = shapeResult.aspect;
        card.h = card.w / shapeResult.aspect;
        const fit = Math.min(1, 320 / card.w, 420 / card.h); card.w *= fit; card.h *= fit;
        card.capBox = safeContentBox(card); this.change(group);
      } else {
        const element = card.elements.find((e: CanvasElement) => e.id === elementId); if (element === undefined) return;
        input = await fileIo.open(result.photoUris[0], fileIo.OpenMode.READ_ONLY);
        path = this.context.filesDir + '/image_' + Date.now() + '.img';
        output = await fileIo.open(path, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE); await fileIo.copyFile(input.fd, output.fd);
        const header = new ArrayBuffer(6); fileIo.readSync(output.fd, header, { offset: 0, length: 6 });
        const bytes = new Uint8Array(header); const gif = bytes[0] === 71 && bytes[1] === 73 && bytes[2] === 70 && bytes[3] === 56 && (bytes[4] === 55 || bytes[4] === 57) && bytes[5] === 97;
        if (this.store.findCard(id) !== card || !card.elements.includes(element)) { await fileIo.unlink(path); return; }
        const metadata=image.createImageSource(output.fd);try{const info=await metadata.getImageInfo();element.depthSourceAspect=info.size.width/Math.max(1,info.size.height);}finally{await metadata.release();}
        element.src = 'file://' + path; element.animated = gif; element.depthEnabled=false;element.depthForeground=''; this.change(group);
      }
    } catch (e) {
      if (path.length > 0) { try { await fileIo.unlink(path); } catch (_) {} }
      this.getUIContext().getPromptAction().showToast({ message: subject ? '主体抠图失败：' + (e as Error).message : '照片读取失败，请重试' });
    } finally {
      if (input !== null) { try { fileIo.closeSync(input.fd); } catch (_) {} }
      if (output !== null) { try { fileIo.closeSync(output.fd); } catch (_) {} }
      this.busy = false;
    }
  }
  private async enhancePhoto(subject:boolean):Promise<void> {
    if(!this.context||this.enhancementOpen||this.enhancingSubject||this.enhancingBackground||this.busy||this.backgroundBusy)return;
    if(!supportsSuperResolution()){this.getUIContext().getPromptAction().showToast({message:'当前设备暂不支持画质增强'});return;}
    const card=subject?this.current():null,canvasId=this.store.state.canvasId;
    const src=subject?(card?.cutout??''):this.canvasBackground.src;
    if(!src)return;
    const filesDir=this.context.filesDir;
    if(subject)this.enhancingSubject=true;else this.enhancingBackground=true;
    let enhanced='';
    const discard=(uri:string):void=>{if(uri.startsWith('file://'))fileIo.unlink(uri.slice(7)).catch(()=>{});};
    try {
      enhanced=await taskpool.execute(new taskpool.Task(enhanceImageJob,src,filesDir,subject)) as string;
      const valid=():boolean=>this.alive&&this.store.state.canvasId===canvasId&&(subject?card!==null&&this.store.findCard(card.id)===card&&card.cutout===src:this.canvasBackground.mode==='photo'&&this.canvasBackground.src===src);
      if(!valid()){discard(enhanced);return;}
      const result=enhanced;
      this.enhancementDialog=new CustomDialogController({builder:EnhancementPreview({original:src,enhanced:result,appDark:this.appDark,previewWidth:Math.max(160,Math.min(340,this.screenWidth-80,this.screenHeight-this.safeTop-this.safeBottom-260)),
        onDiscard:()=>{this.enhancementOpen=false;discard(result);},onUse:()=>{
          this.enhancementOpen=false;
          if(!valid()){discard(result);return;}
          if(subject&&card){card.cutout=result;this.change();}
          else{const bg=normalizeBackground(JSON.parse(JSON.stringify(this.canvasBackground)) as CanvasBackground);bg.src=result;this.applyBackground(bg);}
        }}),customStyle:true,autoCancel:true,openAnimation:settingsDialogOpen(),closeAnimation:settingsDialogClose()});
      this.enhancementOpen=true;this.enhancementDialog.open();
    } catch(_) {this.enhancementOpen=false;if(enhanced)discard(enhanced);if(this.alive)this.getUIContext().getPromptAction().showToast({message:'画质增强未完成，请重试'});}
    finally{if(subject)this.enhancingSubject=false;else this.enhancingBackground=false;}
  }
  private pickDate(): void {
    const cap = this.dataCapability(); if (cap === null || cap === undefined) return;
    const card = this.current();
    this.getUIContext().showDatePickerDialog({ start: new Date('1900-01-01'), end: new Date('2100-12-31'), selected: new Date((cap.date ?? '2026-09-30') + 'T00:00:00'),
      onDateAccept: (d: Date) => {
        if (!card||!cardCapabilities(card).includes(cap)) return;
        cap.date = d.getFullYear() + '-' + ('0' + (d.getMonth() + 1)).slice(-2) + '-' + ('0' + d.getDate()).slice(-2); this.change();
      }
    });
  }
  onPageHide(): void { this.cancelGalleryWarm();this.cancelGalleryTransition();this.scenePanelGeneration++;this.pageVisible=false;this.cancelForegroundRefresh();this.flushPendingEdits(); }
  private compareReading():void {
    if(!this.current()?.capability||this.readingComparisonOpen||this.capabilityPickerOpen)return;
    this.readingComparisonOpen=true;
  }
  private prewarmGalleryAfterWidgetLaunch(): void {
    if (this.galleryMounted || this.galleryVisible || !this.context || !this.alive) return;
    setTimeout((): void => {
      if (!this.alive || this.galleryMounted || this.galleryVisible || !this.context) return;
      primeGalleryPreviews(this.context.cacheDir, this.canvasEntries.map((entry: CanvasEntry): string => entry.id)).then((): void => {
        if (this.alive && !this.galleryMounted && !this.galleryVisible) {
          this.galleryMounted = true;
        }
      }).catch((): void => {});
    }, 280);
  }
  onPageShow(): void { this.pageVisible=true;if(this.ready)this.scheduleForegroundRefresh(); }
  private taskSheetHeight(expanded:boolean=false):number {
    return Math.min(expanded?720:560,this.screenHeight*(expanded?.88:.70));
  }
  @Builder
  editorTaskSheet() {
    if(this.readingComparisonOpen){ReadingComparison({card:this.preview,appDark:this.appDark})}
    else{this.capabilityPickerSheet()}
  }
  private updateExtraCapability(id:string,next:CapBlock):void {
    const card=this.store.findCard(id);if(!card)return;const previous=cardCapabilities(card).find(cap=>cap.k===next.k);if(!previous)return;
    const courseDataChanged=next.k==='timetable'&&!sameTimetable(previous,next);
    if(next.k==='album'&&(next.albumPresentation??'cover')!==(previous.albumPresentation??'cover')) {
      if(next.albumPresentation==='row')card.h=card.w/2;else card.h=card.w;
    }
    replaceCardCapability(card,previous,next);this.syncFields();this.change();
    if(courseDataChanged&&cardCapabilities(this.store.findCard(id)!).includes(next))this.store.rememberTimetable(next).catch(()=>{if(this.alive)this.getUIContext().getPromptAction().showToast({message:'课表保存未成功，请重试'});});
  }
  private async reuseTimetable(id:string):Promise<void> {
    const card=this.store.findCard(id);if(!card)return;const previous=cardCapabilities(card).find(cap=>cap.k==='timetable');if(!previous)return;
    try {
      const saved=await this.store.savedTimetable();
      if(!this.alive||this.store.findCard(id)!==card||!cardCapabilities(card).includes(previous))return;
      if(!saved){this.getUIContext().getPromptAction().showToast({message:'没有已保存的课表，请导入或添加课程'});return;}
      this.updateExtraCapability(id,useSavedTimetable(previous,saved));
    }catch(e){if(this.alive)this.getUIContext().getPromptAction().showToast({message:(e as Error).message});}
  }
  private liveDataRefresh:Promise<void>|null=null;
  private liveDataPending:boolean=false;
  private liveDataForcePush:boolean=false;
  private refreshLiveData(forceWidgetPush:boolean=true):void {
    if(!this.ready||!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
    if(this.canvasChanging||this.galleryTransitioning||this.arriving||this.heroActive||this.activeBoardId||this.layerDrag||this.gestureGroup){this.scheduleForegroundRefresh();return;}
    if(forceWidgetPush)this.liveDataForcePush=true;
    if(this.liveDataRefresh){this.liveDataPending=true;return;}
    const pushRequested=this.liveDataForcePush;this.liveDataForcePush=false;
    const job=(async():Promise<void>=>{
      const changed=await this.refreshCapabilities();
      if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded)return;
      if(this.canvasChanging||this.galleryTransitioning||this.arriving||this.heroActive||this.activeBoardId||this.layerDrag||this.gestureGroup){this.scheduleForegroundRefresh();return;}
      this.galleryController.refreshVisible();
      // Only push desktop widgets when live data actually changed or explicitly requested;
      // desktop TextTimer already ticks pure time without minute-ly IPC/image churn.
      if(pushRequested||changed)await this.store.refreshWidgets();
    })();this.liveDataRefresh=job;
    job.catch((e:Error)=>console.warn('Live data refresh: '+e.message)).finally(()=>{
      if(this.liveDataRefresh===job)this.liveDataRefresh=null;
      if(this.liveDataPending){this.liveDataPending=false;this.refreshLiveData(this.liveDataForcePush);}
    });
  }
  private async refreshCapabilities():Promise<boolean> {
    if(!this.ready||!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||this.canvasChanging||this.galleryTransitioning||this.arriving||this.heroActive||this.activeBoardId||this.layerDrag||this.gestureGroup.length>0||this.refreshingCapabilities||!this.context)return false;
    this.refreshingCapabilities=true;const canvasId=this.store.state.canvasId,generation=this.foregroundGeneration;
    const sources:FridgeCard[]=[],previous:CapBlock[]=[],results:CapBlock[]=[],keys:string[]=[];
    let changed=false;
    try {
      for(const card of this.store.state.cards.slice())for(const cap of cardCapabilities(card)) {
        if(!needsDataRefresh(cap))continue;
        const key=capabilityRequestKey(cap),next=await readCapability(cap,this.context);
        if(!this.alive||!this.pageVisible||!this.appWindowFocused||this.appBackgrounded||generation!==this.foregroundGeneration||this.store.state.canvasId!==canvasId)return false;
        sources.push(card);previous.push(cap);results.push(next);keys.push(key);
      }
      if(this.gestureGroup||this.layerDrag||this.activeBoardId||this.arriving||this.heroActive||this.canvasChanging||this.galleryTransitioning||this.appBackgrounded){this.scheduleForegroundRefresh();return false;}
      sources.forEach((card:FridgeCard,index:number)=>{
        const cap=previous[index],next=results[index];
        if(this.store.findCard(card.id)!==card||!cardCapabilities(card).includes(cap)||capabilityRequestKey(cap)!==keys[index])return;
        if(cap.k==='battery'&&cap.percent===next.percent&&cap.charging===next.charging&&cap.chargeState===next.chargeState&&cap.refreshState===next.refreshState)return;
        if(JSON.stringify(next)===JSON.stringify(cap))return;
        replaceCardCapability(card,cap,next);changed=true;
      });
      if(changed){this.render();this.persist(true);this.updateScheduledScene(true);}
    }finally{this.refreshingCapabilities=false;}
    return changed;
  }


  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').backgroundColor(this.appBackground())
      if (!this.ready) {
        Column({ space: 14 }) {
          if (this.error.length > 0) {
            Column({ space: 12 }) {
              Text('暂时无法打开作品库').fontSize(18).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
              Text(this.startupCandidates.length > 0 ? '可以从最近的备份恢复作品，或稍后重试。' : '未能读取本地作品，请重试或导出诊断信息。').fontSize(14).fontColor(this.appMuted()).width('100%')
              if (this.startupCandidates.length > 0) {
                Column({ space: 8 }) {
                  Text('最近的备份').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
                  ForEach(this.startupCandidates.slice(0, 3), (cand: StartupRecoveryCandidate) => {
                    Row({ space: 10 }) {
                      Column({ space: 3 }) {
                        Text(this.formatCandidateTime(cand.timestamp)).fontSize(13).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
                        Text(cand.canvasCount + ' 张画布 · ' + cand.cardCount + ' 张卡片' + (cand.missingAssets > 0 ? ' · 缺 ' + cand.missingAssets + ' 张配图' : '')).fontSize(12).fontColor(this.appMuted()).width('100%')
                      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                      Button('恢复', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
                        .height(44).fontSize(13).backgroundColor(AppDesign.selected(this.appDark)).fontColor(AppDesign.onSelected(this.appDark))
                        .enabled(!this.startupRecovering).onClick(() => this.confirmStartupRecovery(cand))
                    }.width('100%').padding(12).backgroundColor(this.appControl()).borderRadius(14)
                  }, (cand: StartupRecoveryCandidate): string => cand.candidateId)
                }.width('100%').padding({ top: 4 })
              }
              Row({ space: 10 }) {
                Button('重试', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(44).layoutWeight(1).backgroundColor(this.appControl()).fontColor(this.appText())
                  .enabled(!this.startupRecovering).onClick(() => { this.error = ''; this.initialize(); })
                Button('导出诊断信息', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(44).layoutWeight(1).backgroundColor(this.appControl()).fontColor(this.appText())
                  .enabled(!this.startupRecovering).onClick(() => this.exportStartupDiagnostics())
              }.width('100%')
            }.width(Math.min(440, this.screenWidth - 32)).padding(20).backgroundColor(this.appSurface()).borderRadius(20)
          }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      } else {
        if (this.workspaceMounted || !this.galleryVisible) {
        Stack({alignContent:Alignment.TopStart}) {
          this.canvasNavigation()
        }.id('canvasWorkspace').width('100%').height('100%')
          .visibility(!this.galleryVisible||this.galleryTransitioning?Visibility.Visible:Visibility.Hidden)
          .hitTestBehavior(this.petSpaceOpen?HitTestMode.BLOCK_DESCENDANTS:(this.galleryVisible||this.customizerOpen||this.materialLibraryOpen||this.recoveryCenterOpen?HitTestMode.None:HitTestMode.Transparent))
          .accessibilityLevel(this.galleryVisible||this.customizerOpen||this.materialLibraryOpen||this.recoveryCenterOpen||this.petSpaceOpen?'no-hide-descendants':'auto')
        }
        if(this.galleryMounted){
          CanvasGallery({ entries: this.canvasEntries, appDark: this.appDark, viewportWidth: this.screenWidth, viewportHeight:this.screenHeight, safeTop: this.safeTop, safeBottom: this.safeBottom,
            busy: this.canvasChanging || this.galleryTransitioning || this.busy || this.sharing, returnAnimating: this.galleryReturnAnimating, warmAllowed:!this.petSpaceOpen&&!this.petSpaceReturning&&this.galleryWarmAllowed(), revision: this.galleryRevision, controller:this.galleryController, pageVisible:this.galleryVisible, chromeVisible:this.galleryVisible, heroId:this.galleryHeroId, previewMinute:this.tick,
            onLoad: async(id:string):Promise<FridgeState>=>{const source=await this.store.canvasPreviewSnapshot(id);const state=this.context?await projectCurrentPet(await projectCapabilityData(source,this.context),this.context,this.petProfile):source;state.canvasAspect=this.canvasHostAspect(state.canvasDimension,state.canvasAspect);return state;},
            onOpen: (id: string) => this.openGalleryCanvas(id), onCreate: (name: string, dimension: string) => this.createGalleryCanvas(name, dimension),
            onRename: (id: string, name: string) => this.renameGalleryCanvas(id, name),
            onDuplicate: (id: string) => this.duplicateGalleryCanvas(id), onShare: (id: string) => this.shareCanvasById(id),
            onPinForm: (canvasId: string, dimension: string, formId: string) => { this.bindPinnedForm(canvasId, dimension, formId); },
            onDelete: (id: string) => this.deleteCanvas(id), onImport: () => this.pickTemplate(),
            onRecovery: () => this.openRecoveryCenter(0),
            onTutorial: () => { this.tutorialOpen = true; },
            onExportBackup: () => this.exportFullPrivateBackup(), onImportBackup: () => this.importFullPrivateBackup(),
            onSkill: (url: string) => this.openSkillRepository(url) })
            .visibility(this.galleryVisible||this.galleryTransitioning?Visibility.Visible:Visibility.Hidden)
            .hitTestBehavior(this.petSpaceOpen?HitTestMode.BLOCK_DESCENDANTS:(this.galleryVisible&&!this.recoveryCenterOpen&&!this.materialLibraryOpen?HitTestMode.Transparent:HitTestMode.None))
            .accessibilityLevel(this.galleryVisible&&!this.recoveryCenterOpen&&!this.materialLibraryOpen&&!this.petSpaceOpen?'auto':'no-hide-descendants')
        }
        Column().width(1).height(1).position({x:this.navMenuX,y:this.navMenuY}).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          .bindMenu(this.navMenuOpen,this.navMenuItems,{placement:Placement.BottomRight,onDisappear:()=>this.finishNavMenu(this.navMenuResult)})
        Column().width(1).height(1).position({x:this.navMenuX,y:this.navMenuY}).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
          .bindMenu(this.canvasMoreOpen,this.workspaceMoreMenu,{placement:Placement.BottomRight,onDisappear:()=>{this.canvasMoreOpen=false;}})
        if(this.recoveryCenterOpen){Column(){RecoveryCenterSheet({appDark:this.appDark,safeTop:this.safeTop,safeBottom:this.safeBottom,initialFilterIndex:this.recoveryFilterIndex,busy:this.busy,onClose:()=>this.recoveryCenterOpen=false,onRestoreCopy:(item:RecoveryWorkItem)=>this.restoreFromRecoveryCenter(item)})}.width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM],[SafeAreaEdge.TOP,SafeAreaEdge.BOTTOM]).backgroundColor(AppDesign.background(this.appDark)).zIndex(225000)}
        if(this.tutorialOpen){AppTutorialOverlay({appDark:this.appDark,screenWidth:this.screenWidth,screenHeight:this.screenHeight,safeTop:this.safeTop,safeBottom:this.safeBottom,loadPetPortrait:()=>this.loadTemplatePetPortrait(),loadPetRoomBackdrop:(wide:boolean)=>this.loadPetEditorRoomBackdrop(wide),onOpenSkill:(url:string)=>this.openSkillRepository(url),onClose:()=>this.closeTutorial()}).width('100%').height('100%').zIndex(250000)}
        if(this.galleryMounted){
          PetSpaceOverlay({
            appDark:this.appDark,screenWidth:this.screenWidth,screenHeight:this.screenHeight,
            safeTop:this.safeTop,safeBottom:this.safeBottom,sheetOpen:$petSpaceSheetOpen,
            initialProfile:this.petProfile,open:this.petSpaceOpen,backgrounded:this.appBackgrounded,
            hostVisible:this.petHomeVisible(),
            onRequestClose:()=>this.closePetSpace(),onReturnSettled:()=>this.finishPetReturn(),
            onSave:(profile:PetProfile)=>{this.persistPetAppearance(profile);}
          }).width('100%').height('100%').expandSafeArea([SafeAreaType.SYSTEM],[SafeAreaEdge.TOP,SafeAreaEdge.BOTTOM]).zIndex(240000)
          // ArkUI creates a separate outer node for these call-site modifiers.
          .hitTestBehavior(this.petSpaceOpen ? HitTestMode.Default : HitTestMode.BLOCK_DESCENDANTS)
          .accessibilityLevel(this.petSpaceOpen ? 'auto' : 'no-hide-descendants')
        }
        if (!this.petSpaceOpen && this.petHomeVisible()) {
          // The only hit target above the gallery is the small button over the native 3D pet.
          Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL })
            .id('petHomeEntry').width(PET_ICON_SIZE + 14).height(PET_ICON_SIZE + 14)
            .position({ x: petHomeX(this.screenWidth) - 7, y: petHomeY(this.screenHeight, this.safeTop, this.safeBottom) - 7 })
            .backgroundColor(Color.Transparent).stateEffect(false).zIndex(240001)
            .accessibilityText('进入小贴空间').onClick((): void => this.openPetSpace())
        }
        if(this.customizerOpen){CardCustomizer({appDark:this.appDark,animateEntrance:this.customizerFromCanvas,entranceOrigin:this.customizerEntranceOrigin,returnOrigin:this.customizerReturnOrigin,exitRequest:this.customizerExitRequest,onExitStart:()=>this.customizerExitStart(),onEntranceStart:()=>this.customizerEntranceStart(),onEntranceEnd:()=>{this.customizerEntranceRunning=false;},initialCard:this.renderPetCard(this.preview),initialDocument:this.store.state,viewportW:this.screenWidth,viewportH:this.screenHeight,safeTop:this.safeTop,safeBottom:this.safeBottom,loadPetAppearance:(id:string)=>this.loadPetEditorArtwork(id),loadPetRoomBackdrop:(wide:boolean)=>this.loadPetEditorRoomBackdrop(wide),onWeatherChanged:()=>this.weatherChanged(),onDone:(card:FridgeCard)=>this.finishCustomizer(card),onCancel:()=>this.closeLocalPanel(),onPickObject:(card:FridgeCard)=>this.useCollectedObject(card),onPick:(asset:MaterialAsset,subject:boolean)=>this.useLibraryAsset(asset,subject)}).width('100%').height('100%').zIndex(220000)}
        if(this.photoEditorOpen){TemplatePhotoEditor({card:this.preview,sceneBackground:this.canvasBackground,appDark:this.appDark,viewportWidth:this.screenWidth,viewportHeight:this.screenHeight,safeTop:this.safeTop,safeBottom:this.safeBottom,tick:this.tick,onDone:(template:CardTemplate)=>this.finishPhotoEditor(template),onCancel:()=>this.finishPhotoEditor(null)}).width('100%').height('100%').zIndex(210000)}
        if(this.galleryReturnAnimating&&!this.galleryHeroSource){this.galleryReturnArtwork()}
        Image(this.galleryHeroSource).id('galleryTransitionArtwork').syncLoad(true).objectFit(ImageFit.Fill)
          .width(this.galleryHeroW).height(this.galleryHeroH)
          .borderRadius(widgetFrameMetrics(this.galleryHeroW,this.galleryHeroH).radius).clip(true)
          .position({x:this.galleryHeroX,y:this.galleryHeroY}).opacity(this.galleryHeroOpacity)
          .visibility(this.galleryHeroSource?Visibility.Visible:Visibility.Hidden)
          .hitTestBehavior(HitTestMode.None).accessibilityLevel('no').zIndex(200001)
        if(this.canvasChanging||this.galleryTransitioning){Column().width('100%').height('100%').backgroundColor(Color.Transparent).hitTestBehavior(HitTestMode.Block).zIndex(200002)}
        if(this.deletionId){
          Column().width('100%').height('100%').backgroundColor(Color.Transparent).hitTestBehavior(HitTestMode.Block).zIndex(200000)
          if(this.deletionBitmap!==undefined){CardDeletionFlight({bitmap:this.deletionBitmap,faceWidth:this.deletionW,faceHeight:this.deletionH,originX:this.deletionX,originY:this.deletionY,angle:this.deletionAngle,viewportWidth:this.screenWidth,viewportHeight:this.screenHeight,onDone:()=>this.finishCardDeletion()}).zIndex(200001)}
        }
        if(this.materialLibraryMounted){this.materialLibraryPage()}
      }
    }.width('100%').height('100%').backgroundColor(this.appBackground())

      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .bindSheet($$this.spaceObjectOpen,this.spaceObjectSheet,{height:SheetSize.FIT_CONTENT,keyboardAvoidMode:SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,showClose:false,dragBar:true,backgroundColor:sheetBackground(this.appDark),preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:Math.min(this.screenWidth,480),onDisappear:()=>{this.spaceObjectOpen=false;const id=this.spaceEditPending;this.spaceEditPending='';if(id&&this.spaceObjectCanvas===this.store.state.canvasId)this.openEditor(id);}})
      .onAreaChange((_: Area, area: Area) => {
        const width = Number(area.width), height = Number(area.height);
        if (width > 0 && height > 0 && (width!==this.screenWidth || height!==this.screenHeight)) { if(this.galleryTransitioning||this.galleryReturnAnimating)this.cancelGalleryTransition();this.screenWidth = width; this.screenHeight = height; AppStorage.setOrCreate('workspaceHeight',height);AppStorage.setOrCreate('workspaceWidth',width);if(!this.floatingHome()&&this.homeToolsOpen)this.homeToolsOpen=false;if(this.editing&&!this.heroActive)this.editorSheetOpen=!this.photoEditorOpen&&!this.customizerOpen&&!this.materialLibraryOpen&&!this.editorLandscape(); this.layoutBoard();if(this.customizerOpen)this.customizerReturnOrigin=this.boardRect(); }
      })
  }
  private showCardActions(): boolean {
    return !this.spaceObjectOpen&&!this.homeToolsOpen&&!this.navMenuOpen&&!this.addCardOpen && !this.customizerOpen && !this.materialLibraryOpen && !this.galleryVisible && !this.galleryTransitioning && !this.canvasChanging && !this.editing && !this.viewing && !this.arriving &&
      !this.heroActive && !this.fillAnimating && !this.activeBoardId && !this.groupSelecting && this.selectedGroup().length < 2 &&
      !this.scheduledName && !this.scheduleTransition && !this.deletionId &&
      !!this.cardMap[this.selectedId] && !this.cardMap[this.selectedId].hidden;
  }
  private selectedActionAnchor(): CardActionAnchor {
    const card = this.cardMap[this.selectedId]; if (!card) return new CardActionAnchor();
    const fringe = compositionOverflow(card, this.boardScale);
    return cardActionAnchor(card, this.boardScale, this.boardHeight / BOARD_H, this.boardLeft, this.boardTop, this.boardHeight,
      this.screenWidth, this.screenHeight, this.safeTop, this.safeBottom, [fringe.left, fringe.top, fringe.right, fringe.bottom],card.template?260:176);
  }
  private restoreFillBackground():void {
    const background=this.store.state.fillBackground;if(!background)return;
    this.store.state.fillBackground=undefined;this.canvasBackground=normalizeBackground(background);this.store.state.background=this.canvasBackground;
  }
  private boardFrameMetrics(): WidgetFrameMetrics {
    return widgetFrameMetrics(BOARD_W * this.boardScale, this.boardHeight);
  }

  private toggleCanvasFill(): void {
    const card = this.current();
    if (!card?.template || this.busy || this.fillAnimating || this.heroActive || this.customizerOpen ||
      this.scheduledName || this.canvasChanging) return;
    const oldRect = this.transitionCardRect(card.id);
    this.fillAnimating = true;
    this.fillPreviousBackground = normalizeBackground(this.canvasBackground);
    this.fillBackdropOpacity = 1;
    this.applyCanvasFill(card);
    const newRect = this.transitionCardRect(card.id);
    const uniformScale = Math.min(oldRect.w / Math.max(1, newRect.w), oldRect.h / Math.max(1, newRect.h));
    const scaledW = newRect.w * uniformScale;
    const scaledH = newRect.h * uniformScale;
    this.fillCardId = card.id;
    this.fillTx = (oldRect.x + (oldRect.w - scaledW) / 2) - newRect.x;
    this.fillTy = (oldRect.y + (oldRect.h - scaledH) / 2) - newRect.y;
    this.fillScaleX = uniformScale;
    this.fillScaleY = uniformScale;
    this.fillRot = oldRect.rot - newRect.rot;
    this.getUIContext().postFrameCallback(new PreparedTransition((): void => {
      if (!this.alive || this.fillCardId !== card.id || this.canvasChanging) {
        this.finishFillAnimation();
        return;
      }
      this.getUIContext().animateTo({
        curve: curves.interpolatingSpring(0, 1, 300, 34),
        expectedFrameRateRange: this.frameRate, onFinish: (): void => this.finishFillAnimation()
      }, (): void => {
        this.fillTx = 0;
        this.fillTy = 0;
        this.fillScaleX = 1;
        this.fillScaleY = 1;
        this.fillRot = 0;
        this.fillBackdropOpacity = 0;
      });
    }));
  }

  private finishFillAnimation(): void {
    this.fillAnimating = false;
    this.fillCardId = '';
    this.fillTx = 0;
    this.fillTy = 0;
    this.fillScaleX = 1;
    this.fillScaleY = 1;
    this.fillRot = 0;
    this.fillPreviousBackground = null;
    this.fillBackdropOpacity = 0;
  }

  private applyCanvasFill(card: FridgeCard): void {
    if (!card.template) return;
    this.beginCanvasEdit();
    if(!card.template.fill&&!this.store.state.fillBackground)this.store.state.fillBackground=normalizeBackground(this.canvasBackground);
    if(!toggleTemplateCanvasFill(card,this.canvasAspect))return;
    const released=enforceSingleTemplateFill(this.store.state.cards,this.canvasAspect,card.id),group='canvas-fill-'+Date.now();
    if(card.template.fill)this.templateCanvasBackground();else this.restoreFillBackground();
    this.change(group, 400);
    if(this.editing)this.history.record(card,group,compositionPaletteState(card,this.store.state.cards),this.canvasBackground,templateFillState(this.store.state.cards));
    if(released.length)this.getUIContext().getPromptAction().showToast({message:'已铺满画布'});
    this.syncHistoryAvailability();this.syncFields();
  }
  @Builder
  private secondaryMenu(items: MenuElement[]) {
    SecondaryMenu(items, this.appDark)
  }

  @Builder
  cardActions() {
    Row() {
      Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.ERROR }) {
        SymbolGlyph($r('sys.symbol.trash')).fontSize(22).fontColor(['#D3423C']).hitTestBehavior(HitTestMode.None)
      }.width(48).height(44).backgroundColor(Color.Transparent).accessibilityText('删除卡片').onClick(() => this.deleteCard(this.selectedId))
      Divider().vertical(true).width(1).height(24).color(AppDesign.border(this.appDark)).margin({ left: 6, right: 6 })
      if(this.cardMap[this.selectedId]?.template){
        Button({type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}){
          Row({space:5}){SymbolGlyph(this.cardMap[this.selectedId]?.template?.fill?$r('sys.symbol.square_and_square'):$r('sys.symbol.fullscreen')).fontSize(19).fontColor([this.appText()]).hitTestBehavior(HitTestMode.None);Text(this.cardMap[this.selectedId]?.template?.fill?'缩回':'铺满').fontSize(14).fontColor(this.appText()).hitTestBehavior(HitTestMode.None)}
        }.width(84).height(44).padding(0).backgroundColor(Color.Transparent).accessibilityText(this.cardMap[this.selectedId]?.template?.fill?'缩回原来布局':'模板铺满画布').onClick(()=>this.toggleCanvasFill())
      }
      Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
        Row({ space: 8 }) {
          SymbolGlyph($r('sys.symbol.square_and_pencil')).fontSize(22).fontColor([this.appText()]).hitTestBehavior(HitTestMode.None)
          Text('编辑').fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.appText()).hitTestBehavior(HitTestMode.None)
        }
      }.width(107).height(44).padding(0).backgroundColor(Color.Transparent).accessibilityText('编辑卡片内容').onClick(() => this.openEditor(this.selectedId))
    }.width(this.cardMap[this.selectedId]?.template?260:176).height(52).padding(4)
      .borderRadius(26).backgroundColor(menuBackground(this.appDark))
  }
  private sceneCard(id: string): FridgeCard { return this.editing && id === this.selectedId ? this.preview : this.depthSceneMap[id]??this.cardMap[id]; }
  private sceneScale(id: string): number { return this.editing && id === this.selectedId ? this.surfaceScale() : 1; }
  private sceneX(id: string): number { return this.editing && id === this.selectedId ? this.surfaceX() : this.transitionCardRect(id).x; }
  private sceneY(id: string): number { return this.editing && id === this.selectedId ? this.surfaceY() : this.transitionCardRect(id).y; }
  private sceneClipX(): number { return this.creatingTransition ? 0 : this.editing ? (this.heroActive ? this.transitionClipX : 0) : this.boardLeft; }
  private sceneClipY(): number { return this.creatingTransition ? 0 : this.editing ? (this.heroActive ? this.transitionClipY : 0) : this.boardTop; }
  private creationClip(id: string): boolean { return this.creatingTransition && id !== this.selectedId; }
  private creationClipX(id: string): number { return this.creationClip(id) ? this.transitionClipX : 0; }
  private creationClipY(id: string): number { return this.creationClip(id) ? this.transitionClipY : 0; }
  @Builder
  depthSceneLayer(id:string,renderId:string){
          Stack({ alignContent: Alignment.TopStart }) {
            Stack({ alignContent: Alignment.TopStart }) {
            BoardCard({ editorBackground:this.canvasBackground,showControls:false,layerMotion:this.layerMotion, controlViewportWidth: BOARD_W * this.boardScale, controlViewportHeight: this.boardHeight, motion: this.boardMotion, card: this.sceneCard(renderId), localCoordinates: true, scatterAngle: 0, editingSurface: this.editing,
              displayAngle: id === this.selectedId ? this.surfaceAngle() : this.cardMap[id].rot + this.scatter * (this.cardMap[id].z % 2 === 0 ? 9 : -9),
              selected: this.selectedId === id && !this.editing && !this.groupSelecting && this.selectedGroup().length < 2, scaleFactor: this.boardScale, yScaleFactor: this.boardHeight / BOARD_H,
              animateContent:this.editing&&!this.heroActive&&id===this.selectedId,
              hideContent: this.editing && id === this.selectedId && (this.heroActive ? this.heroHideContent : this.settingsTab === 0),
              movingLayerId: id === this.selectedId ? this.layerDrag : '',
              moveX: id === this.selectedId && this.editing ? this.layerDX * this.boardScale / this.editorScale() : 0, moveY: id === this.selectedId && this.editing ? this.layerDY * this.boardScale / this.editorScale() : 0, tick: cardCapabilityRenderTick(this.sceneCard(renderId),this.tick),
              getAlignmentAnchor:(card:FridgeCard)=>{const box=groupBox(groupMembers(this.store.state.cards,card),this.boardHeight/this.boardScale);return {x:box.x+box.w/2,y:box.y+box.h/2};},
              getMoveBounds: (card: FridgeCard) => groupDragBounds(this.store.state.cards, card, this.boardHeight/this.boardScale),
              onMove: (x: number, y: number) => { if (this.boardMotion.ids.length > 0) { this.boardMotion.offset = { x: x, y: y }; } },
              onSelect: (id: string) => this.selectLayerCard(id), onHold:(id:string)=>this.holdBoardCard(id), onDelete: (id: string) => this.deleteCard(id),
              onEdit: (id: string) => this.openEditor(id), onInteraction: (active: boolean) => this.boardInteraction(id, active), onCommit: (updated: FridgeCard) => this.commitGeometry(updated) })
          }.width(this.sceneCard(renderId).w * this.boardScale + 48).height(this.sceneCard(renderId).h * this.boardScale + 48)
            .scale({ x: this.sceneScale(id)*this.groupScale(id)*(id===this.fillCardId?this.fillScaleX:1), y: this.sceneScale(id)*this.groupScale(id)*(id===this.fillCardId?this.fillScaleY:1), centerX: this.groupPivotX(id), centerY: this.groupPivotY(id) })
            .rotate({angle:(this.boardMotion.transformIds.includes(id)?this.boardMotion.pose.angle:0)+(id===this.fillCardId?this.fillRot:0),centerX:this.groupPivotX(id),centerY:this.groupPivotY(id)})
            .position({ x: 0, y: 0 })
            .translate({ x: this.sceneX(id) - 24 - this.creationClipX(id) + this.arrivalX(id) + this.scheduleOffset(id,true) + (id===this.fillCardId?this.fillTx:0),
              y: this.sceneY(id) - 24 - this.creationClipY(id) + this.arrivalY(id) + this.scheduleOffset(id,false) + (id===this.fillCardId?this.fillTy:0) })
            .renderGroup(id === this.fillCardId)
            .hitTestBehavior(renderId!==id || this.editing || this.arriving || this.homeToolsMoving || this.scheduledName.length>0 || this.scheduleTransition ? HitTestMode.None : HitTestMode.Transparent)
          }.width(this.creationClip(id) ? this.transitionClipW : this.screenWidth)
            .height(this.creationClip(id) ? this.transitionClipH : this.screenHeight)
            .position({ x: this.creationClipX(id), y: this.creationClipY(id) })
            .borderRadius(this.creationClip(id) ? this.transitionClipRadius : 0).clip(this.creationClip(id))
            .opacity(this.customizerSurfaceTaken&&id===this.customizationCard?0:this.deletionBitmap!==undefined&&this.deletionId===id?0:this.editing && id === this.selectedId ? 1 : this.boardOpacity)
            .zIndex(this.activeBoardId === id || this.boardMotion.ids.includes(id) ? 100000 + this.sceneCard(renderId).z / (1 + this.sceneCard(renderId).z) : this.sceneCard(renderId).z)
            .hitTestBehavior(renderId!==id || this.editing || this.arriving || this.homeToolsMoving || this.scheduledName.length>0 || this.scheduleTransition ? HitTestMode.None : HitTestMode.Transparent)
  }
  @Builder
  editingScene() {
    // Stable IDs keep the actual board surfaces (including decoded photos) alive.
    // Cache each unrotated face; transforms remain outside its padded texture.
    Stack({ alignContent: Alignment.TopStart }) {
      Stack({ alignContent: Alignment.TopStart }) {
        ForEach(this.depthSceneIds.filter((id:string)=>!this.sceneCard(id).hidden&&(!this.editing||id===depthOwner(this.depthSceneMap[id])||depthOwner(this.depthSceneMap[id])!==this.selectedId)&&(this.startupCardCount<0||this.cardIds.slice(0,this.startupCardCount).includes(depthOwner(this.depthSceneMap[id])))), (id: string) => {
          this.depthSceneLayer(depthOwner(this.depthSceneMap[id]),id)
        }, (id: string) => id)
        CenterGuides({motion:this.boardMotion}).width(BOARD_W*this.boardScale).height(this.boardHeight).position({x:this.boardLeft,y:this.boardTop}).zIndex(200001).hitTestBehavior(HitTestMode.None)
      }.width(this.screenWidth).height(this.screenHeight)
        .position({ x: 0, y: 0 }).translate({ x: -this.sceneClipX(), y: -this.sceneClipY() }).hitTestBehavior(HitTestMode.Transparent)
    }.width(this.creatingTransition ? this.screenWidth : this.editing ? (this.heroActive ? this.transitionClipW : this.screenWidth) : BOARD_W * this.boardScale)
      .height(this.creatingTransition ? this.screenHeight : this.editing ? (this.heroActive ? this.transitionClipH : this.screenHeight) : this.boardHeight)
      .position({ x: 0, y: 0 }).translate({ x: this.sceneClipX(), y: this.sceneClipY() })
      .borderRadius(this.creatingTransition ? 0 : this.editing ? (this.heroActive ? this.transitionClipRadius : 0) : (this.boardFrameMetrics().radius)).clip(true)
      .hitTestBehavior(this.editing || this.arriving || this.homeToolsMoving || this.scheduledName.length>0 || this.scheduleTransition ? HitTestMode.None : HitTestMode.Transparent)
  }
  @Builder
  board() {
    Stack({ alignContent: Alignment.TopStart }) {
      Stack({ alignContent: Alignment.TopStart }) {
        CanvasBackdrop({ snapshot:true, sceneBackground: this.canvasBackground,showFrame:false }).width('100%').height('100%')
        if (this.fillPreviousBackground) {
          CanvasBackdrop({ snapshot:true, sceneBackground: this.fillPreviousBackground,showFrame:false })
            .width('100%').height('100%').opacity(this.fillBackdropOpacity).hitTestBehavior(HitTestMode.None)
        }
        Column().width('100%').height('100%').onClick(() => { if(this.cards.length===0)this.addCard();else this.selectedId = ''; })
        if (this.cards.length === 0) {
          Text('添加卡片').fontSize(16).fontColor(this.canvasBackground.mode==='transparent'?AppDesign.muted(this.appDark):(contrastingInk(this.canvasBackground.color)==='#FFFFFF'?'#B8FFFFFF':'#8A262824')).width('100%').height('100%').textAlign(TextAlign.Center).hitTestBehavior(HitTestMode.None)
        }
      }.width(BOARD_W * this.boardScale).height(this.boardHeight).borderRadius(this.boardFrameMetrics().radius).clip(true).backgroundColor(this.canvasBackground.mode==='transparent'?Color.Transparent:Color.White)
        .border({ width: this.canvasBackground.frameStyle==='none'?.5:0, color: AppDesign.border(this.appDark) }).id('homeCanvasSurface')
        .position({ x: this.boardLeft, y: this.boardTop })
    }.width('100%').height('100%').opacity(this.arriving ? 1 : this.boardOpacity).accessibilityLevel(this.editing || this.viewing ? 'no-hide-descendants' : 'auto').hitTestBehavior(this.editing || this.viewing || this.canvasChanging ? HitTestMode.BLOCK_DESCENDANTS : HitTestMode.Default)
  }
  private floatingHome():boolean {return workspaceLayout(this.screenWidth,this.screenHeight,this.safeTop,this.safeBottom,this.canvasAspect).floating;}
  private homeToolsHeight():number {const available=Math.max(80,this.screenHeight-this.safeTop-this.safeBottom-96);const limit=Math.min(560,available,Math.max(200,(this.screenHeight-this.safeTop-this.safeBottom)*(this.screenHeight<600?.78:.56)));return Math.min(limit,Math.max(232,216+Math.min(4,this.cards.length)*72));}
  @Builder
  phoneTools() {
    Stack({alignContent:Alignment.TopStart}) {this.homeLayers(true)}
      .width(this.screenWidth-32).height(this.homeToolsHeight()).hitTestBehavior(this.homeToolsMoving?HitTestMode.BLOCK_DESCENDANTS:HitTestMode.Default)
  }
  private closeBackgroundEditor():void {
    this.backgroundOpen=false;this.updateScheduledScene(true);
  }
  private hasFullCanvasTemplate(): boolean {
    return this.cards.some((card: FridgeCard): boolean => !card.hidden && card.template?.fill === true);
  }
  private openWorkspaceTab(index:number,floating:boolean):void {
    if(index===0){
      this.scenePanelGeneration++;
      this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,328,34)},()=>{
        this.scheduleOpen=false;this.backgroundOpen=false;
      });
      if(floating){this.refreshCanvasList();this.homeToolsOpen=!this.homeToolsOpen;}
      else if(this.scheduledName)this.updateScheduledScene(true);
    }else if(index===1){
      if(this.sceneEditing){this.leaveTimedScene();return;}
      if(this.scheduleOpen){
        this.scenePanelGeneration++;
        this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,328,34)},()=>{this.scheduleOpen=false;});
        this.updateScheduledScene(true);
      }
      else this.openScenePanel();
    }else if(!this.scheduledName&&!this.scheduleTransition&&!this.hasFullCanvasTemplate()){
      if(this.backgroundOpen)this.closeBackgroundEditor();else this.openBackgroundEditor();
    }
  }
  private backgroundTabAvailable():boolean {
    return !this.scheduledName&&!this.scheduleTransition&&!this.hasFullCanvasTemplate();
  }
  private syncDockBgState():void {
    const next=this.backgroundTabAvailable();
    if(next===this.dockHasBg)return;
    if(!this.ready||this.galleryVisible||this.canvasChanging){
      this.dockHasBg=next;
      return;
    }
    this.getUIContext().animateTo({curve:curves.interpolatingSpring(0,1,328,34)},()=>{
      this.dockHasBg=next;
    });
  }
  private dockSlotWidth():number {
    const available=this.floatingHome()?this.screenWidth-32:this.panelWidth-14;
    return Math.max(40,Math.min(72,(available-62)/3));
  }
  private dockGlassWidth():number {
    return this.dockSlotWidth()*(this.dockHasBg?3:2);
  }
  private dockTabsController: HdsTabsController = new HdsTabsController();
  private panelTabsController: TabsController = new TabsController();
  private lastDockTabAt: number = 0;
  private lastDockAddAt: number = 0;
  private selectedWorkspaceTab():number {
    return this.scheduleOpen?1:this.backgroundOpen&&this.backgroundTabAvailable()?2:0;
  }
  private handleDockTabAction(index:number,floating:boolean):void {
    const now=Date.now();
    if(now-this.lastDockTabAt<220)return;
    this.lastDockTabAt=now;
    this.openWorkspaceTab(index,floating);
  }
  private handleDockAddAction():void {
    if(this.scheduledName||this.scheduleTransition)return;
    const now=Date.now();
    if(now-this.lastDockAddAt<220)return;
    this.lastDockAddAt=now;
    this.addCard();
  }
  @Builder
  private plusDockTabBar() {
    Column()
      .width('100%').height('100%')
      .onClick(() => { this.handleDockAddAction(); })
  }
  @Builder
  private workspaceTabs(floating:boolean) {
    Row(){
      HdsTabs({index:this.selectedWorkspaceTab(),controller:this.dockTabsController}){
        TabContent(){Column().hitTestBehavior(HitTestMode.None)}
          .tabBar(new BottomTabBarStyle({normal:new SymbolGlyphModifier($r('sys.symbol.square_stack_3d'))},'图层'))
        TabContent(){Column().hitTestBehavior(HitTestMode.None)}
          .tabBar(new BottomTabBarStyle({normal:new SymbolGlyphModifier($r('sys.symbol.timer'))},this.sceneEditing?'完成':'定时'))
        if(this.dockHasBg){
          TabContent(){Column().hitTestBehavior(HitTestMode.None)}
            .tabBar(new BottomTabBarStyle({normal:new SymbolGlyphModifier($r('sys.symbol.paintpalette'))},'背景'))
        }
      }
      .width(this.dockGlassWidth()+48).height(104).barHeight(52)
      .barPosition(BarPosition.End).barOverlap(true).vertical(false).scrollable(false)
      .barFloatingStyle({
        barWidth:{smallWidth:this.dockGlassWidth(),mediumWidth:this.dockGlassWidth(),largeWidth:this.dockGlassWidth()},
        barBottomMargin:24,
        gradientMask:{maskColor:Color.Transparent},
        systemMaterialEffect:{
          materialType:hdsMaterial.MaterialType.IMMERSIVE,
          materialLevel:hdsMaterial.MaterialLevel.ADAPTIVE
        }
      })
      .hitTestBehavior(HitTestMode.Transparent)
      .onSelected((index:number)=>{
        if(index!==this.selectedWorkspaceTab())this.handleDockTabAction(index,floating);
      })
      .onTabBarClick((index:number)=>{this.handleDockTabAction(index,floating);})
      Stack({alignContent:Alignment.Bottom}){
        HdsTabs({index:0}){
          TabContent(){Column().hitTestBehavior(HitTestMode.None)}.tabBar(this.plusDockTabBar())
        }
        .width(100).height(104).barHeight(52)
        .barPosition(BarPosition.End).barOverlap(true).vertical(false).scrollable(false).animationDuration(0)
        .barFloatingStyle({
          barWidth:{smallWidth:52,mediumWidth:52,largeWidth:52},
          barBottomMargin:24,
          gradientMask:{maskColor:Color.Transparent},
          systemMaterialEffect:{
            materialType:hdsMaterial.MaterialType.IMMERSIVE,
            materialLevel:hdsMaterial.MaterialLevel.ADAPTIVE
          }
        })
        .hitTestBehavior(HitTestMode.Transparent)
        .accessibilityText('添加卡片')
        .onTabBarClick(()=>{this.handleDockAddAction();})
        Stack({alignContent:Alignment.Center}){
          SymbolGlyph($r('sys.symbol.plus')).fontSize(23).fontColor([this.appText()])
            .opacity(this.scheduledName||this.scheduleTransition?.38:1)
            .hitTestBehavior(HitTestMode.None)
        }.id('dockAddCard').width(56).height(56).margin({bottom:22}).borderRadius(28)
          .backgroundColor(Color.Transparent).zIndex(10)
          .hitTestBehavior(HitTestMode.Block)
          .accessibilityText('添加卡片')
          .onClick(()=>{this.handleDockAddAction();})
      }
      .width(100).height(104).margin({left:-40})
      .hitTestBehavior(HitTestMode.Transparent)
    }
    .height(104).alignItems(VerticalAlign.Bottom)
    .hitTestBehavior(HitTestMode.Transparent)
  }
  @Builder
  homeDock() {
    Column(){this.workspaceTabs(this.floatingHome())}
      .width(this.floatingHome()?this.screenWidth:this.panelWidth).height(104)
      .position({x:this.floatingHome()?0:this.panelLeft,y:this.screenHeight-this.safeBottom-84})
      .zIndex(12).hitTestBehavior(HitTestMode.Transparent)
  }
  private selectLayerCard(id: string): void {
    if(this.scheduledName||this.scheduleTransition){this.getUIContext().getPromptAction().showToast({message:'请先恢复原始画布再编辑'});return;}
    if (!this.groupSelecting) { this.select(id); return; }
    if(this.cardMap[id]?.template?.fill)return;
    this.groupSelection = this.groupSelection.includes(id) ? this.groupSelection.filter((value: string) => value !== id) : this.groupSelection.concat([id]);
  }
  private async preparePhotoDepth(card:FridgeCard,element:CanvasElement,canApply:()=>boolean=()=>true):Promise<boolean>{
    if(!this.context||element.animated||!element.src||!canApply())return false;
    if(element.depthForeground){card.elements.forEach(el=>el.depthEnabled=false);element.depthEnabled=true;return true;}
    const canvas=this.store.state.canvasId,src=element.src;
    const result=await extractSubject(src,this.context.filesDir);
    if(!this.alive||!canApply()||this.store.state.canvasId!==canvas||this.store.findCard(card.id)!==card||!card.elements.includes(element)||element.src!==src){await fileIo.unlink(result.src.slice(7));return false;}
    card.elements.forEach(el=>el.depthEnabled=false);
    element.depthForeground=result.src;element.depthCrop=result.crop;element.depthSourceAspect=result.sourceAspect;element.depthEnabled=true;return true;
  }
  private async setElementDepth(enabled:boolean):Promise<void>{
    const card=this.current(),element=this.currentElement();if(!card||!element||this.busy)return;
    if(!enabled){element.depthEnabled=false;this.change();return;}
    this.busy=true;
    try{if(await this.preparePhotoDepth(card,element,()=>this.editing&&this.selectedId===card.id))this.change();}
    catch(e){this.getUIContext().getPromptAction().showToast({message:(e as Error).message});}
    finally{this.busy=false;}
  }
  private existingDepthMenu(id:string):MenuElement[]{
    const card=this.store.findCard(id);if(!card)return [];
    const members=groupMembers(this.store.state.cards,card);
    const result:MenuElement[]=[{value:'普通组合',action:()=>{this.beginCanvasEdit();members.forEach(c=>c.depthGroup=false);this.finishCanvasEdit();this.renderBoard();this.persist(true);}}];
    for(const source of members.filter(c=>!c.template&&(hasDepthSubject(c)||c.elements.some(el=>el.kind==='image'&&!el.animated&&el.src.length>0))))result.push({value:'主体：'+layerLabel(source),action:()=>{this.groupSelection=members.map(c=>c.id);this.confirmDepthGroup(source.id);}});
    return result;
  }
  private depthGroupMenu():MenuElement[]{
    const selected=this.store.state.cards.filter(c=>this.groupSelection.includes(c.id));
    const groups=selected.map(c=>c.groupId).filter(id=>id.length>0);
    return this.store.state.cards.filter(c=>this.groupSelection.includes(c.id)||groups.includes(c.groupId)).filter(c=>!c.template&&(hasDepthSubject(c)||c.elements.some(el=>el.kind==='image'&&!el.animated&&el.src.length>0))).map((c:FridgeCard):MenuElement=>({value:'主体：'+layerLabel(c),action:()=>this.confirmDepthGroup(c.id)}));
  }
  private async confirmDepthGroup(id:string):Promise<void>{
    if(this.busy||this.groupSelection.length<2)return;
    const card=this.store.findCard(id),ids=this.groupSelection.slice(),canvas=this.store.state.canvasId;if(!card)return;
    this.beginCanvasEdit();this.busy=true;
    try{
      if(!hasDepthSubject(card)){const photo=card.elements.find(el=>el.kind==='image'&&!el.animated&&el.src.length>0);if(!photo||!await this.preparePhotoDepth(card,photo,()=>ids.length===this.groupSelection.length&&ids.every(key=>this.groupSelection.includes(key))))return;}
      if(this.store.state.canvasId!==canvas||this.store.findCard(id)!==card)return;
      combineCards(this.store.state.cards,ids,this.store.newId());card.depthGroup=true;
      this.groupSelecting=false;this.groupSelection=[];this.select(card.id);this.finishCanvasEdit();this.renderBoard();this.persist(true);
    }catch(e){this.getUIContext().getPromptAction().showToast({message:(e as Error).message});}finally{this.busy=false;}
  }
  private confirmGroup(): void {
    if (this.groupSelection.length < 2) return;
    this.beginCanvasEdit();combineCards(this.store.state.cards, this.groupSelection, this.store.newId()); this.groupSelecting = false; this.groupSelection = [];this.finishCanvasEdit(); this.renderBoard(); this.persist(true);
  }
  private selectedGroup():FridgeCard[] {
    const card=this.cardMap[this.selectedId];return card&&!card.template?.fill&&!card.hidden&&card.groupId?this.cards.filter((c:FridgeCard)=>c.groupId===card.groupId&&!c.hidden&&!c.template?.fill):[];
  }
  private selectedGroupBox():GroupBox {
    const logical=groupBox(this.selectedGroup(),this.boardHeight/this.boardScale),box=new GroupBox();
    box.x=logical.x*this.boardScale;box.y=logical.y*this.boardScale;box.w=logical.w*this.boardScale;box.h=logical.h*this.boardScale;return box;
  }
  private groupScale(id:string):number{return this.boardMotion.transformIds.includes(id)?this.boardMotion.pose.scale:1;}
  private groupPivotX(id:string):number {if(!this.boardMotion.transformIds.includes(id))return 24;return this.boardMotion.pivot.x-this.sceneX(id)+24;}
  private groupPivotY(id:string):number {if(!this.boardMotion.transformIds.includes(id))return 24;return this.boardMotion.pivot.y-this.sceneY(id)+24;}
  private groupMaximumScale():number {let max=4;for(const c of this.selectedGroup())max=Math.min(max,320/c.w,420/c.h);return Math.max(groupMinimumScale(this.selectedGroup()),max);}
  private beginGroupTransform():void {
    if(this.saveTimer>=0)clearTimeout(this.saveTimer);this.saveTimer=-1;
    this.beginCanvasEdit();const b=this.selectedGroupBox();this.boardMotion.pivot={x:this.boardLeft+b.x+b.w/2,y:this.boardTop+b.y+b.h/2};
    this.boardMotion.pose=new GroupPose();this.boardMotion.transformIds=this.selectedGroup().map((c:FridgeCard)=>c.id);
  }
  private cancelGroupTransform():void {this.boardMotion.pose=new GroupPose();this.boardMotion.transformIds=[];}
  private finishGroupTransform(scale:number,angle:number):void {
    const card=this.current();if(card===null){this.cancelGroupTransform();return;}
    const members=groupMembers(this.store.state.cards,card),height=this.boardHeight/this.boardScale;
    transformGroup(members,groupBox(members,height),height,scale,angle);
    this.cancelGroupTransform();this.finishCanvasEdit();this.renderBoard();this.scheduleBackground();this.persist(true);
  }
  private toggleCardVisibility(id:string):void {
    const card=this.store.findCard(id);if(card===null||this.scheduledName||this.scheduleTransition)return;
    this.beginCanvasEdit();card.hidden=!card.hidden;
    this.cancelGroupTransform();this.finishCanvasEdit();this.renderBoard();this.scheduleBackground();this.persist(true);
  }
  private releaseGroup(): void {
    const card = this.store.findCard(this.selectedId); if (card === null) return; this.beginCanvasEdit();this.cancelGroupTransform(); ungroupCards(this.store.state.cards, card.groupId);this.finishCanvasEdit(); this.renderBoard(); this.persist(true);
  }
  private beginLayerDrag(id:string):void {
    if(this.cardMap[id]?.template?.fill||this.scheduledName)return;
    this.beginCanvasEdit();this.select(id);this.layerDragId=id;this.layerDropId=id;
    this.layerScrollStart=this.layersScroller.currentOffset().yOffset;this.layerDragOffset=0;
    this.layerDragStart=this.orderedCards().filter(c=>!c.template?.fill).findIndex(c=>c.id===id);
  }
  private updateLayerDrop():void {
    const cards=this.orderedCards().filter(c=>!c.template?.fill),offset=this.layerDragOffset+this.layersScroller.currentOffset().yOffset-this.layerScrollStart;
    const index=Math.max(0,Math.min(cards.length-1,this.layerDragStart+Math.round(offset/76)));
    this.layerDropId=cards[index]?.id??this.layerDragId;
  }
  private scrollLayerDrag():void {
    if(!this.alive||!this.layerDragId||(this.floatingHome()&&!this.homeToolsOpen)||!this.layerScrollDirection){this.stopLayerScroll();return;}
    this.layersScroller.scrollBy(0,this.layerScrollDirection*10);this.updateLayerDrop();
    this.layerScrollTimer=setTimeout(()=>this.scrollLayerDrag(),40);
  }
  private stopLayerScroll():void {if(this.layerScrollTimer>=0)clearTimeout(this.layerScrollTimer);this.layerScrollTimer=-1;this.layerScrollDirection=0;}
  private updateLayerDrag(event:GestureEvent):void {
    if(!this.layerDragId)return;this.layerDragOffset=event.offsetY;this.updateLayerDrop();
    const y=event.fingerList[0]?.globalY??this.layerListY+this.layerListHeight/2;
    this.layerScrollDirection=y<this.layerListY+44?-1:y>this.layerListY+this.layerListHeight-44?1:0;
    if(this.layerScrollDirection&&this.layerScrollTimer<0)this.scrollLayerDrag();else if(!this.layerScrollDirection)this.stopLayerScroll();
  }
  private finishLayerReorder():void {
    this.stopLayerScroll();
    const cards=this.store.state.cards.filter(c=>!c.template?.fill).sort((a,b)=>b.z-a.z),from=cards.findIndex(c=>c.id===this.layerDragId),to=cards.findIndex(c=>c.id===this.layerDropId);
    if(from>=0&&to>=0&&from!==to){const moved=cards.splice(from,1)[0];cards.splice(to,0,moved);cards.forEach((c,index)=>c.z=cards.length-index);this.store.state.maxZ=Math.max(this.store.state.maxZ,cards.length);}
    this.layerDragId='';this.layerDropId='';this.finishCanvasEdit();this.render();this.persist(true);
  }
  private layerActions():MenuElement[] {
    const card=this.current();if(!card)return [];
    const items:MenuElement[]=[];
    if(!card.template?.fill){const ordered=this.orderedCards().filter(c=>!c.template?.fill),at=ordered.findIndex(c=>c.id===card.id);
      if(at>0)items.push({value:'上移一层',action:()=>this.moveCardLayer(card.id,true)});
      if(at<ordered.length-1)items.push({value:'下移一层',action:()=>this.moveCardLayer(card.id,false)});
    }
    items.push({value:'背面留言',action:()=>this.inspectSpaceObject()});
    items.push({value:'复制',action:()=>this.duplicate()},{value:'复制到别的场景',action:()=>this.copyTargetOpen=true});
    if(card.groupId){items.push({value:'取消组合',action:()=>this.releaseGroup()});items.push(...this.existingDepthMenu(card.id));}
    items.push({value:'删除卡片',action:()=>this.deleteCard(card.id)});return items;
  }
  @Builder
  homeLayerRow(id: string) {
              Row({ space: 8 }) {
                if (this.groupSelecting) {
                  Checkbox().select(this.groupSelection.includes(id)).enabled(!this.cardMap[id].template?.fill).shape(CheckBoxShape.CIRCLE).width(24).height(24).margin(10)
                    .responseRegion({x:-10,y:-10,width:44,height:44}).selectedColor(AppDesign.selected(this.appDark))
                    .unselectedColor(this.appMuted()).mark({strokeColor:AppDesign.onSelected(this.appDark)})
                    .accessibilityText('选择 '+layerLabel(this.cardMap[id]))
                    .onChange((checked:boolean)=>{if(this.groupSelecting && checked!==this.groupSelection.includes(id))this.selectLayerCard(id);})
                }
                Button({type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}) {
                  Row({space:12}) {
                    Stack() {
                      if(this.cardMap[id].shape==='subject'&&this.cardMap[id].subjectPhoto&&this.cardMap[id].cutout) {
                        Image(this.cardMap[id].cutout).width(44).height(44).objectFit(ImageFit.Contain).draggable(false)
                      } else {
                      CardFace({card:this.cardMap[id],scaleFactor:Math.min(44/this.cardMap[id].w,44/this.cardMap[id].h),tick:cardCapabilityRenderTick(this.cardMap[id],this.tick)})
                        .width(this.cardMap[id].w*Math.min(44/this.cardMap[id].w,44/this.cardMap[id].h)).height(this.cardMap[id].h*Math.min(44/this.cardMap[id].w,44/this.cardMap[id].h))
                      }
                    }.width(44).height(44).hitTestBehavior(HitTestMode.None)
                    Column({space:4}) {
                      Text(layerLabel(this.cardMap[id])).fontSize(14).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).fontColor(this.appText()).width('100%')
                      Text(this.cardMap[id].template?.fill?'铺满画布':this.cardMap[id].hidden?'已隐藏':this.cardMap[id].groupId?(this.cardMap[id].depthGroup?'景深组合':'组合'):this.cardMap[id].capability!==null?typeLabel(this.cardMap[id].capability?.k??''):'自由创作').fontSize(11).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).fontColor(this.appMuted()).width('100%')
                    }.layoutWeight(1).hitTestBehavior(HitTestMode.None)
                  }.width('100%')
                }.layoutWeight(1).height(48).padding(0).backgroundColor(Color.Transparent)
                  .accessibilityText('选择卡片 '+layerLabel(this.cardMap[id])).onClick(()=>this.selectLayerCard(id))
                if (!this.groupSelecting) {
                  if(!this.cardMap[id].template?.fill) {
                    Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}) {SymbolGlyph($r('sys.symbol.line_3_horizontal')).fontSize(18).fontColor([this.appMuted()]).hitTestBehavior(HitTestMode.None)}
                      .width(36).height(44).padding(0).backgroundColor(Color.Transparent).accessibilityText('拖动排序 '+layerLabel(this.cardMap[id]))
                      .enabled(!this.scheduledName&&!this.scheduleTransition)
                      .gesture(PanGesture({direction:PanDirection.Vertical,distance:4}).onActionStart(()=>this.beginLayerDrag(id))
                        .onActionUpdate((event:GestureEvent)=>this.updateLayerDrag(event)).onActionEnd(()=>this.finishLayerReorder()).onActionCancel(()=>{this.stopLayerScroll();this.layerDragId='';this.layerDropId='';this.canvasEditBefore=null;}))
                  }
                  Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}) {
                    SymbolGlyph(this.cardMap[id].hidden?$r('sys.symbol.eye_slash'):$r('sys.symbol.eye')).fontSize(18).fontColor([this.appText()]).hitTestBehavior(HitTestMode.None)
                  }.width(44).height(44).padding(0).backgroundColor(this.appControl()).accessibilityText(this.cardMap[id].hidden?'显示卡片':'隐藏卡片').enabled(!this.scheduledName&&!this.scheduleTransition).onClick(()=>this.toggleCardVisibility(id))

                }
              }.width('100%').height(68).padding({left:10,right:10,top:8,bottom:8}).borderRadius(16)
                .backgroundColor(this.layerDropId===id?(this.appDark?'#3C3932':'#E8E3D7'):!this.groupSelecting&&this.selectedId===id?(this.appDark?'#34322C':'#EFEBE1'):this.appControl())
                .border({width:!this.groupSelecting&&this.selectedId===id?1:0.5,color:!this.groupSelecting&&this.selectedId===id?AppDesign.selected(this.appDark):AppDesign.border(this.appDark)})
  }
  private homePanelTransition(_timing:boolean):TransitionEffect {
    return TransitionEffect.OPACITY.combine(TransitionEffect.scale({x:.97,y:.97}))
      .animation({curve:curves.interpolatingSpring(0,1,328,34)});
  }
  @Builder
  homeToolIslands(floating:boolean=false) {
        if(floating) {
          Row({space:8}) {
            Text('图层 · '+this.cards.length).fontSize(16).fontWeight(FontWeight.Bold).fontColor(this.appText()).padding({left:6}).layoutWeight(1)
            Button(this.groupSelecting?'取消':'多选',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(38).padding({left:14,right:14}).fontSize(13).fontWeight(FontWeight.Medium).backgroundColor(this.groupSelecting?AppDesign.selected(this.appDark):this.appControl()).fontColor(this.groupSelecting?AppDesign.onSelected(this.appDark):this.appText()).enabled(!this.scheduledName).onClick(()=>{this.scheduleOpen=false;this.backgroundOpen=false;this.groupSelecting=!this.groupSelecting;this.groupSelection=[];})
            Button('导入',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).id('importTemplate').height(38).fontSize(13).fontWeight(FontWeight.Medium).padding({left:14,right:14}).backgroundColor(this.appControl()).fontColor(this.appText()).enabled(!this.sharing&&!this.backgroundBusy).onClick(()=>this.pickTemplate())
            Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}){SymbolGlyph($r('sys.symbol.chevron_down')).fontSize(16).fontColor([this.appText()])}.width(38).height(38).backgroundColor(this.appControl()).accessibilityText('收起图层').onClick(()=>{this.homeToolsOpen=false;})
          }.width('100%').height(44).zIndex(10)
        }
  }
  @Builder
  homeLayers(floating:boolean=false) {
      Tabs({controller:this.panelTabsController}) {
        TabContent() {
          Stack({alignContent:Alignment.TopStart}) {
            Column() {
              if(floating){Blank().height(54)}
              else if(this.cards.length>1){
                Row(){
                  Text('图层 · '+this.cards.length).fontSize(13).fontColor(this.appMuted()).layoutWeight(1)
                  Button(this.groupSelecting?'取消':'多选',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
                    .height(34).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).enabled(!this.scheduledName)
                    .onClick(()=>{this.groupSelecting=!this.groupSelecting;this.groupSelection=[];})
                }.width('100%').padding({bottom:8})
              }
            List({space:8,scroller:this.layersScroller}) {
            if (this.cards.length >= CANVAS_CARD_TARGET) {
              ListItem() {Row({space:8}) {
                Text(this.cards.length + ' / ' + CANVAS_CARD_LIMIT).fontSize(12).fontColor(this.appMuted())
                  .accessibilityText('当前画布 '+this.cards.length+' 张卡片，最多 '+CANVAS_CARD_LIMIT+' 张')
                Text(canvasCapacityHint(this.cards.length)).fontSize(12).fontColor(this.appMuted()).layoutWeight(1).maxLines(2)
              }.width('100%').padding({bottom:12})}
            }

              ForEach(this.orderedCards(), (card:FridgeCard) => {
                ListItem(){this.homeLayerRow(card.id)}
              }, (card:FridgeCard)=>card.id)
            }.width('100%').layoutWeight(1).contentEndOffset(8).cachedCount(1).scrollBar(BarState.Off).clip(true).onAreaChange((_:Area,area:Area)=>{this.layerListY=Number(area.globalPosition.y);this.layerListHeight=Number(area.height);})
            if (this.homeActionHeight() > 0) {
            Column({ space: 12 }) {
            if (this.groupSelecting) {
              Row({space:8}) {
                Button('组合 ' + this.groupSelection.length + ' 张卡片', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.EMPHASIZED, role:ButtonRole.NORMAL })
                  .height(44).layoutWeight(1).fontSize(14).padding({left:18,right:18}).backgroundColor(this.groupSelection.length>1?AppDesign.selected(this.appDark):this.appControl()).fontColor(this.groupSelection.length>1?AppDesign.onSelected(this.appDark):this.appMuted()).opacity(1)
                  .accessibilityText('组合选中的 '+this.groupSelection.length+' 张卡片').accessibilityDescription(this.groupSelection.length<2?'至少选择两张卡片才能组合':'组合所选卡片').onClick(() => this.confirmGroup())
                Button('景深组合',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(44).padding({left:16,right:16}).fontSize(14).fontColor(this.appText()).backgroundColor(this.appControl()).enabled(!this.busy&&this.groupSelection.length>1&&this.depthGroupMenu().length>0).bindMenu(this.depthGroupMenu())
              }.width('100%')
            }
            if (!this.groupSelecting && this.selectedId.length > 0) {
              Row({space:8}) {
                Button('编辑',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.EMPHASIZED}).layoutWeight(1).height(44).fontSize(14).fontWeight(FontWeight.Medium)
                  .fontColor(AppDesign.onSelected(this.appDark)).backgroundColor(AppDesign.selected(this.appDark)).onClick(()=>this.openEditor(this.selectedId))
                Button('更多',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).layoutWeight(1).height(44).fontSize(14).fontColor(this.appText()).backgroundColor(this.appControl())
                  .accessibilityText('图层更多操作').bindMenu(this.layerActions())
                  .bindSheet($$this.copyTargetOpen,this.copyTargets,{height:this.taskSheetHeight(),preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:this.tabletSheetWidth(600),showClose:false,dragBar:true,backgroundColor:sheetBackground(this.appDark)})
              }.width('100%')
            }
            }.width('100%').padding({top:8,bottom:4})
            }
            }.width('100%').height('100%').padding({bottom:floating?26:34})
            this.homeToolIslands(floating)
          }.width('100%').height('100%')
        }
        TabContent() {
          Column(){this.scheduleEditor()}.width('100%').height('100%').padding({bottom:34})
        }
        if(this.backgroundTabAvailable()){
          TabContent() {
            Column(){
              if(this.backgroundOpen||this.backgroundContentStage>0){this.backgroundEditor()}
            }.width('100%').height('100%').padding({bottom:34})
          }
        }
      }.barHeight(0).scrollable(false).animationDuration(280)
        .width(floating?this.screenWidth-32:this.panelWidth).height(floating?this.homeToolsHeight():Math.max(this.panelHeight,this.screenHeight-this.safeBottom-26-this.panelTop)).padding(14)
        .backgroundColor(floating?(this.appDark?'#D624221E':'#DCF6F2E9'):this.appSurface())
        .backgroundBlurStyle(floating?BlurStyle.COMPONENT_THICK:BlurStyle.NONE)
        .border({width:floating?0.5:0,color:this.appDark?'#28FFFFFF':'#16000000'})
        .shadow(floating?{radius:28,color:this.appDark?'#58000000':'#20000000',offsetY:10}:{radius:0,color:Color.Transparent})
        .borderRadius(floating?24:AppDesign.sectionRadius).clip(true)
        .position({x:floating?0:this.panelLeft,y:floating?0:this.panelTop})
  }
  private homeActionHeight():number {return this.groupSelecting?60:this.selectedId.length===0?0:60;}
  private backgroundLabel(): string {
    return this.canvasBackground.mode === 'transparent' ? '桌面透明' : this.canvasBackground.mode === 'smart' ? '智能取色' : this.canvasBackground.mode === 'blend' ? '智能多色' : this.canvasBackground.mode === 'photo' ? '本地照片' : this.canvasBackground.mode === 'preset' ? '柔色预设' : '纯色';
  }
  private applyBackground(bg: CanvasBackground): void {
    const ownEdit=!this.editing&&!this.canvasEditBefore;if(ownEdit)this.beginCanvasEdit();
    this.backgroundGeneration += 1; this.backgroundBusy = false; this.canvasBackground = bg; this.store.state.background = bg;
    if(ownEdit)this.finishCanvasEdit();this.persist(true);
  }
  private scheduleBackground(): void {
    if (!this.artworkPageActive()||this.timedScene||!['smart','blend'].includes(this.canvasBackground.mode) || !this.ready) return;
    if (this.backgroundTimer >= 0) clearTimeout(this.backgroundTimer);
    this.backgroundTimer = setTimeout(() => { this.backgroundTimer = -1; this.refreshBackground(); }, 1200);
  }
  private async refreshBackground(force: boolean = false): Promise<void> {
    if (!this.artworkPageActive()||this.timedScene||this.context === null || !['smart','blend'].includes(this.canvasBackground.mode)) return;
    if(this.artworkInteractionBusy()){this.scheduleBackground();return;}
    this.store.state.background = this.canvasBackground; this.store.state.canvasAspect = this.canvasAspect;
    const signature = backgroundSignature(this.store.state);
    if (!force && signature === this.canvasBackground.signature) return;
    const canvasId=this.store.state.canvasId;
    const generation = ++this.backgroundGeneration; this.backgroundBusy = true;
    const state = new FridgeState(); state.background = this.canvasBackground; state.canvasAspect = this.canvasAspect;
    state.cards = this.store.state.cards.map((card: FridgeCard) => cardRenderSnapshot(card));
    try {
      const json = await taskpool.execute(new taskpool.Task(createSmartBackground, JSON.stringify(state), this.context.filesDir)) as string;
      if (!this.alive || generation !== this.backgroundGeneration) return;
      if(!this.artworkPageActive())return;
      if(canvasId!==this.store.state.canvasId||this.artworkInteractionBusy()||signature!==backgroundSignature(this.store.state)){this.scheduleBackground();return;}
      const next = normalizeBackground(JSON.parse(json) as CanvasBackground); this.applyBackground(next);
    } catch (_) { if (this.alive && generation === this.backgroundGeneration) this.getUIContext().getPromptAction().showToast({ message: '智能取色未完成，请重试' }); }
    finally { if (generation === this.backgroundGeneration) this.backgroundBusy = false; }
  }
  private chooseBackgroundMode(mode: string): void {
    if (mode === 'photo') { if (this.canvasBackground.photo.length > 0) { this.openBackgroundCrop(this.canvasBackground.photo); } else this.pickBackgroundPhoto(); return; }
    const bg = new CanvasBackground(); bg.frameStyle = this.canvasBackground.frameStyle; bg.frameMaterial = this.canvasBackground.frameMaterial; bg.mode = mode; bg.color = this.canvasBackground.color; bg.photo = this.canvasBackground.photo;
    this.applyBackground(bg); if (mode === 'smart' || mode === 'blend') this.refreshBackground(true);
  }
  private backgroundColorKey(): string { return 'canvas:' + this.store.state.canvasId; }
  private setBackgroundColor(color: string, key: string): void {
    if (!this.alive || key !== this.backgroundColorKey() || this.canvasBackground.mode !== 'solid') return;
    const bg = new CanvasBackground(); bg.frameStyle = this.canvasBackground.frameStyle; bg.frameMaterial = this.canvasBackground.frameMaterial; bg.color = color || '#FFFFFF'; bg.photo = this.canvasBackground.photo; this.applyBackground(bg);
  }
  private chooseBackgroundColor(): void {
    const key = this.backgroundColorKey();
    this.colorDialog = new CustomDialogController({ builder: ColorSelector({ initialColor: this.canvasBackground.color,
      onPick: (color: string) => this.setBackgroundColor(color, key) }), customStyle: true,
      openAnimation: settingsDialogOpen(), closeAnimation: settingsDialogClose(), alignment: DialogAlignment.Center, autoCancel: true }); this.colorDialog.open();
  }
  private async pickBackgroundPhoto(): Promise<void> {
    if (this.context === null || this.backgroundBusy) return;
    this.backgroundBusy = true;
    try {
      const options = new photoAccessHelper.PhotoSelectOptions(); options.MIMEType = photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE; options.maxSelectNumber = 1;
      const result = await new photoAccessHelper.PhotoViewPicker().select(options); if (result.photoUris.length === 0) return;
      const src = await taskpool.execute(new taskpool.Task(importBackgroundPhoto, result.photoUris[0], this.context.filesDir)) as string;
      if (!this.alive) return;
      this.openBackgroundCrop(src);
    } catch (_) { if (this.alive) this.getUIContext().getPromptAction().showToast({ message: '照片未导入，请重试' }); }
    finally { this.backgroundBusy = false; }
  }
  private openBackgroundCrop(src: string): void {
    this.photoCropDialog = new CustomDialogController({ builder: PhotoCrop({ source: src, aspect: this.canvasAspect, appDark: this.appDark, viewportWidth:this.screenWidth, viewportHeight:this.screenHeight-this.safeTop-this.safeBottom,
      onApply: (zoom: number, x: number, y: number) => { this.commitBackgroundCrop(src, zoom, x, y); } }), customStyle: true, openAnimation: settingsDialogOpen(), closeAnimation: settingsDialogClose(), autoCancel: false });
    this.photoCropDialog.open();
  }
  private async commitBackgroundCrop(src: string, zoom: number, x: number, y: number): Promise<void> {
    if (this.context === null) return; this.backgroundBusy = true; const generation = ++this.backgroundGeneration;
    try {
      const result = await taskpool.execute(new taskpool.Task(cropBackgroundPhoto, src, this.context.filesDir, this.canvasAspect, zoom, x, y)) as string;
      if (!this.alive || generation !== this.backgroundGeneration) return;
      const bg = new CanvasBackground(); bg.frameStyle = this.canvasBackground.frameStyle; bg.frameMaterial = this.canvasBackground.frameMaterial; bg.mode = 'photo'; bg.src = result; bg.photo = src; this.applyBackground(bg);
    } catch (_) { if (this.alive) this.getUIContext().getPromptAction().showToast({ message: '照片调整失败，请重试' }); }
    finally { if (generation === this.backgroundGeneration) this.backgroundBusy = false; }
  }
  private setBackgroundPreset(index: number): void {
    const palettes: string[][] = [['#C5B6A3','#83949A','#D5B6A9'],['#9EAF96','#B6B0C5','#D9C9A5'],['#859EB5','#B8C7C2','#C5B7AD']];
    const bg = new CanvasBackground(); bg.frameStyle = this.canvasBackground.frameStyle; bg.frameMaterial = this.canvasBackground.frameMaterial; bg.mode = 'blend'; bg.color = palettes[index][0];
    // Presets are generated locally by the same blend renderer; no remote photos.
    const state = new FridgeState(); state.canvasAspect = this.canvasAspect; state.background = bg;
    state.cards = palettes[index].map((color: string, i: number) => { const card = new FridgeCard(); card.id = 'preset'+i; card.paper = color; card.x = i === 1 ? 170 : 20; card.y = i === 2 ? 270 : 20; return card; });
    if (this.context === null) return;
    const generation = ++this.backgroundGeneration; this.backgroundBusy = true;
    taskpool.execute(new taskpool.Task(createSmartBackground, JSON.stringify(state), this.context.filesDir)).then((json: Object) => {
      if (!this.alive || generation !== this.backgroundGeneration) return;
      const next = normalizeBackground(JSON.parse(json as string) as CanvasBackground); next.mode = 'preset'; next.photo = this.canvasBackground.photo; this.applyBackground(next);
    }).catch(() => this.getUIContext().getPromptAction().showToast({ message: '预设生成失败' })).finally(() => { if (generation === this.backgroundGeneration) this.backgroundBusy = false; });
  }
  private openBackgroundEditor():void {
    if(Array.isArray(this.cards)&&this.cards.some((card:FridgeCard):boolean=>!card.hidden&&card.template?.fill===true)){
      this.closeBackgroundEditor();
      if(this.alive)this.getUIContext().getPromptAction().showToast({message:'全屏模板已覆盖画布背景'});
      return;
    }
    if(!this.context||this.sceneNavigationBusy||this.canvasChanging)return;this.scenePanelGeneration++;
    const generation=++this.backgroundMountGeneration;this.backgroundContentStage=0;
    this.homeToolsOpen=false;this.scheduleOpen=false;this.backgroundOpen=true;
    this.mountBackgroundSection(generation,1);
  }
  private mountBackgroundSection(generation:number,stage:number):void {
    this.getUIContext().postFrameCallback(new PreparedTransition(()=>{
      if(!this.alive||!this.backgroundOpen||generation!==this.backgroundMountGeneration)return;
      this.backgroundContentStage=stage;
      if(stage<2)this.mountBackgroundSection(generation,stage+1);
    }));
  }
  @Builder
  backgroundEditor() {
    Scroll() {
      Column({space:16}) {
        Column({space:12}) {
          Text('背景').fontSize(15).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
          if(this.backgroundContentStage>=1){
          SettingsSegmented({labels:['纯色','取色','多色','照片','透明'],selectedIndex:this.canvasBackground.mode==='preset'?2:Math.max(0,['solid','smart','blend','photo','transparent'].indexOf(this.canvasBackground.mode)),appDark:this.appDark,
            onSelect:(index:number)=>{if(!this.backgroundBusy)this.chooseBackgroundMode(['solid','smart','blend','photo','transparent'][index]);}}).enabled(!this.backgroundBusy)
          Stack({alignContent:Alignment.TopStart}) {
            ForEach([this.canvasBackground.mode],(_mode:string)=>{
              Column({space:12}) {
                if(this.canvasBackground.mode==='solid') {
                  Row({space:8}) {
                    Scroll() {
                      Row({space:8}) {
                        ForEach(['#FFFFFF','#F1EEE6','#E9E5DF','#E2E8E2','#E3E9EF','#292B2B'],(color:string)=>{
                          Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}).width(40).height(40).backgroundColor(color)
                            .border({width:this.canvasBackground.color.toUpperCase()===color?2:.5,color:this.canvasBackground.color.toUpperCase()===color?this.appText():AppDesign.border(this.appDark)})
                            .accessibilityText('背景色 '+color).onClick(()=>this.setBackgroundColor(color,this.backgroundColorKey()))
                        },(color:string)=>color)
                      }.padding(2)
                    }.layoutWeight(1).scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
                    ColorSetting({label:'背景颜色',compact:true,color:this.canvasBackground.color,canReset:false,sourceKey:this.backgroundColorKey(),appDark:this.appDark,
                      onPick:(color:string,key:string)=>this.setBackgroundColor(color,key),onFallback:()=>this.chooseBackgroundColor()}).width(52)
                  }.width('100%')
                }
                if(this.canvasBackground.mode==='smart'||this.canvasBackground.mode==='blend'||this.canvasBackground.mode==='preset') {
                  if(this.canvasBackground.mode!=='preset') {
                    Button(this.backgroundBusy?'正在取色':'重新取色',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
                      .height(44).width('100%').fontColor(this.appText()).backgroundColor(this.appSurface()).enabled(!this.backgroundBusy).onClick(()=>this.refreshBackground(true))
                  }
                  if(this.canvasBackground.mode!=='smart') {
                    Text('柔色预设').fontSize(13).fontColor(this.appMuted()).width('100%')
                    Row({space:8}) {
                      ForEach(['雾沙','庭院','海盐'],(name:string,index:number)=>{
                        Button(name,{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).layoutWeight(1).height(44).fontSize(13)
                          .fontColor(this.appText()).backgroundColor(this.appSurface()).enabled(!this.backgroundBusy).onClick(()=>this.setBackgroundPreset(index))
                      },(name:string)=>name)
                    }.width('100%')
                  }
                }
                if(this.canvasBackground.mode==='photo') {
                  Button(this.backgroundBusy?'正在导入':'更换照片',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL})
                    .height(44).width('100%').fontColor(this.appText()).backgroundColor(this.appSurface()).enabled(!this.backgroundBusy).onClick(()=>this.pickBackgroundPhoto())
                  if(this.canvasBackground.photo.length>0||this.canvasBackground.src.length>0) {
                    Row({space:8}) {
                      if(this.canvasBackground.photo.length>0) {
                        Button('裁剪与位置',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).layoutWeight(1).height(44).fontSize(13)
                          .fontColor(this.appText()).backgroundColor(this.appSurface()).enabled(!this.backgroundBusy).onClick(()=>this.openBackgroundCrop(this.canvasBackground.photo))
                      }
                      if(this.canvasBackground.src.length>0) {
                        Button(this.enhancingBackground?'正在处理':'提升清晰度',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).layoutWeight(1).height(44).fontSize(13)
                          .fontColor(this.appText()).backgroundColor(this.appSurface()).enabled(!this.backgroundBusy&&!this.enhancingBackground&&!this.enhancingSubject).onClick(()=>this.enhancePhoto(false))
                      }
                    }.width('100%')
                  }
                }
              }.width('100%').transition(settingsContentSwap())
            },(mode:string)=>mode)
          }.width('100%')
          }
        }.width('100%').padding(14).borderRadius(AppDesign.sectionRadius).backgroundColor(this.appControl())
        if(this.backgroundContentStage>=2){BackgroundFrameSettings({style:this.canvasBackground.frameStyle,material:this.canvasBackground.frameMaterial,appDark:this.appDark,
          onStyle:(style:string)=>{const bg=normalizeBackground(this.canvasBackground);bg.frameStyle=style;this.applyBackground(bg);},
          onMaterial:(material:string)=>{const bg=normalizeBackground(this.canvasBackground);bg.frameMaterial=material;this.applyBackground(bg);}})
          .width('100%')}
      }.width('100%').constraintSize({maxWidth:640}).padding({top:8,left:4,right:4,bottom:12})
    }.width('100%').height('100%').align(Alignment.Top).scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring).fadingEdge(true,{fadingEdgeLength:LengthMetrics.vp(12)})
  }
  private shareCards: FridgeCard[] = [];
  private shareSingle: boolean = false;
  private shareOpaque: boolean = false;
  private shareWidth: number = 344;
  private shareHeight: number = 344;
  private shareX: number = 0;
  private shareY: number = 0;
  private shareTick: number = 0;
  private shareBackground: CanvasBackground = new CanvasBackground();
  private shareCanvasHeight: number = 344;
  @Builder
  shareScene() {
    Column() {
      Stack({ alignContent: Alignment.TopStart }) {
        if (!this.shareSingle) { CanvasBackdrop({ snapshot:true, sceneBackground: this.shareBackground,showFrame:false }).width('100%').height('100%').zIndex(-1000000) }
        ForEach(depthRenderCards(this.shareCards).filter((card:FridgeCard)=>this.shareSingle||!card.hidden), (card: FridgeCard) => {
          CardFace({ snapshot:true, offscreen:true, card: card, scaleFactor: 1, tick: this.shareTick, widget: true })
            .width(card.w).height(card.h)
            .position({ x: this.shareSingle ? this.shareX : card.x, y: this.shareSingle ? this.shareY : card.y * this.shareCanvasHeight / BOARD_H })
            .rotate({ angle: card.rot, centerX: 0, centerY: '100%' }).zIndex(card.z)
        }, (card: FridgeCard) => card.id)
        if(!this.shareSingle&&this.shareBackground.frameStyle!=='none'){CanvasFrame({snapshot:true,square:true,material:this.shareBackground.frameMaterial,style:this.shareBackground.frameStyle}).width('100%').height('100%').zIndex(100000)}
      }.width(this.shareWidth).height(this.shareCanvasHeight).backgroundColor(this.shareOpaque ? Color.White : Color.Transparent).clip(true)
      if (!this.shareSingle) {
        ShareImageFooter()
      }
    }.width(this.shareWidth).height(this.shareHeight)
  }
  private templateError(prefix:string,error:Error):void {
    if(/cancel/i.test(error.message??''))return;
    console.warn('Template operation failed: '+error.name+' '+error.message);
    this.getUIContext().getPromptAction().showToast({message:prefix+'：'+(error.message??'请重试'),duration:3500});
  }
  private shareCanvasById(id:string):void {
    // Let the native context menu release focus before opening the share choices.
    setTimeout(()=>{if(this.alive&&!this.editing&&!this.canvasChanging)this.shareMenu(false,id);},220);
  }
  private async shareMenu(single: boolean, canvasId: string = ''): Promise<void> {
    if(this.sharing || this.context === null)return;
    const id=single?this.selectedId:'';
    this.sharing=true;
    try { const source=await this.store.canvasSnapshot(canvasId||this.store.state.canvasId);
      if(single && !source.cards.some((card:FridgeCard)=>card.id===id))return;
      const anchor=single?'shareCard':this.galleryVisible?'shareCanvas_'+source.canvasId:'shareCanvas';
      const choice=await this.navChoice(single?'卡片作品':'画布作品',[single?'分享可编辑卡片':'分享可编辑画布',single?'分享卡片图片':'分享展示图'],anchor);
      if(choice<0)return;
      const displayed=await projectCurrentPet(source,this.context,this.petProfile);
      if(choice===1){await this.shareArtwork(single,displayed,id);return;}
      const path=await taskpool.execute(new taskpool.Task(exportTemplate,JSON.stringify(displayed),id,this.context.filesDir,this.context.cacheDir)) as string;
      await shareTemplateFile(this.context as common.UIAbilityContext,path,anchor);
    }catch(e){this.templateError('分享未完成',e as Error);}finally{this.sharing=false;}
  }
  private incomingTemplateChanged(): void {
    if (!this.ready || !this.alive || this.appBackgrounded || this.incomingReview || this.templateReviewOpen) return;
    if (this.incomingError) {
      this.getUIContext().getPromptAction().showToast({message:this.incomingError});
      AppStorage.setOrCreate('incomingTemplateError','');
    }
    if (!this.incomingUri) return;
    if (this.editing || this.viewing) {
      if (this.incomingDeferred !== this.incomingUri) {
        this.incomingDeferred = this.incomingUri;
        this.getUIContext().getPromptAction().showToast({message:'已收到作品，返回画布后可导入'});
      }
      return;
    }
    if (this.busy || this.sharing || this.arriving || this.canvasChanging) {
      if(this.incomingTimer<0)this.incomingTimer=setTimeout(()=>{this.incomingTimer=-1;this.incomingTemplateChanged();},250); return;
    }
    const uri = this.incomingUri;
    this.incomingReview = true;
    AppStorage.setOrCreate('incomingTemplateUri','');
    this.reviewTemplate(uri).finally(()=>{this.incomingReview=false;this.incomingTemplateChanged();});
  }
  private async pickTemplate():Promise<void>{
    if(this.context===null)return;const options=new picker.DocumentSelectOptions();options.maxSelectNumber=1;options.fileSuffixFilters=['桌面作品|.fridge'];
    try{const uris=await new picker.DocumentViewPicker(this.context).select(options);if(uris.length>0)await this.reviewTemplate(uris[0]);}catch(e){this.templateError('导入未完成',e as Error);}
  }
  private async reviewTemplate(uri:string):Promise<void>{
    if(this.templateReviewOpen)return;
    try{const summary=JSON.parse(await taskpool.execute(new taskpool.Task(inspectTemplate,uri)) as string) as TemplateSummary;
      assertCanvasCapacity(summary.kind==='canvas'?0:this.store.state.cards.length,summary.count);
      if(!this.alive){if(this.context)removeStagedTemplate(uri,this.context.cacheDir);return;}
      this.templateReviewOpen=true;
      const finish=():void=>{if(this.context)removeStagedTemplate(uri,this.context.cacheDir);this.templateReviewOpen=false;this.incomingTemplateChanged();};
      this.getUIContext().showAlertDialog({cancel:finish,title:summary.kind==='card'?'导入卡片':'导入画布',message:summary.count+' 张卡片'+(summary.images>0?' · '+summary.images+' 张图片':'')+'\n'+(summary.kind==='canvas'?'将导入为新画布，课表与纪念日可在导入后填写。':'将添加到“'+this.canvasName+'”。'),primaryButton:{value:'取消',action:finish},secondaryButton:{value:summary.kind==='canvas'?'导入新画布':'添加到画布',action:()=>{this.importTemplate(uri,summary.kind).finally(finish);}}});
    }catch(e){if(this.context)removeStagedTemplate(uri,this.context.cacheDir);this.templateReviewOpen=false;this.templateError('无法导入',e as Error);}
  }
  private async importTemplate(uri:string,kind:string):Promise<void>{
    if(this.context===null || this.busy || this.sharing || this.canvasChanging)return;
    try{this.busy=true;const available=kind==='canvas'?CANVAS_CARD_LIMIT:Math.max(0,CANVAS_CARD_LIMIT-this.store.state.cards.length);
      const state=normalizeState(JSON.parse(await taskpool.execute(new taskpool.Task(materializeTemplateUri,uri,this.context.filesDir,available)) as string) as FridgeState);
      const cards=importedCards(state,()=>this.store.newId());
      if(cards.some((c:FridgeCard)=>c.capability?.k==='timetable')) {
        const saved=await this.store.savedTimetable();
        if(saved)for(const card of cards)if(card.capability?.k==='timetable')card.capability=useSavedTimetable(card.capability,saved);
      }
      if(kind==='canvas') {
        await this.store.save(false); this.backgroundGeneration++; const targetAspect=this.galleryVisible?state.canvasAspect:this.canvasAspect; fitImportedCanvas(cards,state.canvasAspect,targetAspect);remapSceneSchedules(state,cards,()=>this.store.newId(),targetAspect); state.cards=cards; state.canvasAspect=targetAspect;
        const id=this.store.createCanvas('导入的画布',state); this.busy=false; await this.chooseCanvas(id); return;
      }
      if(kind==='card'&&cards.length===1){cards[0].x=Math.max(0,(BOARD_W-cards[0].w)/2);cards[0].y=Math.max(0,(BOARD_H-cards[0].h)/2);}
      this.beginCanvasEdit();cards.forEach((c:FridgeCard)=>this.clamp(c));this.store.addCards(cards.slice().sort((a:FridgeCard,b:FridgeCard)=>a.z-b.z));this.finishCanvasEdit();this.render();this.persist(true);this.scheduleBackground();this.refreshCapabilities();
      if(cards.length>0){this.boardOpacity=1;this.startupCardCount=-1;this.setGalleryPage(false);this.select(cards[0].id);}
    }catch(e){this.templateError('导入未完成',e as Error);}finally{this.busy=false;}
  }
  private async shareArtwork(single: boolean, source: FridgeState, cardId: string): Promise<void> {
    if (this.context === null || this.heroActive || this.arriving) return;
    try {
      const formatIndex = single ? await this.navChoice('分享卡片图片',['透明 PNG','实色底 JPG'],'shareCard') : 0;
      if(formatIndex<0)return;
      this.sharing = true; this.shareSingle = single; this.shareOpaque = !single || formatIndex === 1; this.shareTick = Date.now(); this.shareBackground = normalizeBackground(JSON.parse(JSON.stringify(source.background)) as CanvasBackground);
      const card = source.cards.find((item:FridgeCard)=>item.id===cardId)??null; if (single && card === null) return;
      const artwork=single?[card!]:source.cards;
      // Export may load a detached persisted canvas, which intentionally has no
      // host-derived paths. Prepare the same relief off-thread before snapshot.
      const relief=JSON.parse(await taskpool.execute(new taskpool.Task(prepareSceneRelief,JSON.stringify(artwork))) as string) as Record<string,string>;
      this.shareCards=artwork.map((item:FridgeCard)=>{const copy=cardViewSnapshot(item);copy.reliefSrc=relief[item.id]??item.reliefSrc;return cardRenderSnapshot(copy);}).sort((a:FridgeCard,b:FridgeCard)=>a.z-b.z);
      if (single) {
        const a = card!.rot * Math.PI / 180, c = Math.cos(a), s = Math.sin(a), w = card!.w, h = card!.h;
        const xs = [0,h*s,w*c+h*s,w*c], ys = [h,h-h*c,h+w*s-h*c,h+w*s];
        this.shareX = 24-Math.min(...xs); this.shareY = 24-Math.min(...ys);
        this.shareWidth = Math.max(...xs)-Math.min(...xs)+48; this.shareHeight = Math.max(...ys)-Math.min(...ys)+48;
      } else { this.shareWidth = BOARD_W; this.shareHeight = BOARD_W/source.canvasAspect; }
      this.shareCanvasHeight = this.shareHeight;
      if (!single) this.shareHeight += 38;
      const scale = Math.min(3, 1280/this.getUIContext().vp2px(Math.max(this.shareWidth,this.shareHeight)));
      const pixel = await this.getUIContext().getComponentSnapshot().createFromBuilder(() => { this.shareScene(); }, 350, true, { scale: scale, waitUntilRenderFinished: true });
      try { await sharePixelMap(this.context as common.UIAbilityContext, pixel, single && this.shareOpaque, single ? 'shareCard' : this.galleryVisible ? 'shareCanvas_'+source.canvasId : 'shareCanvas'); }
      finally { await pixel.release(); }
    } catch (e) {
      // Action-menu cancellation has no message; actual export errors are actionable.

      this.templateError('图片分享未完成',e as Error);
    } finally { this.sharing = false; }
  }
  @Builder
  detail() {
    Column({ space: 20 }) {
      HdsNavigation() {
      Scroll(this.detailScroller) {
        Column({ space: 20 }) {
          Text(this.preview.capability?.title || capabilityDescriptor(this.preview.capability?.k??'none').detail).fontSize(20).fontColor(this.appText()).fontWeight(FontWeight.Medium)
          if(this.preview.capability!==null) {
            Text(capabilityDescriptor(this.preview.capability!.k).source).fontSize(12).fontColor(this.appMuted()).width('100%')
          }
          if(this.preview.capability!==null && ['agenda'].includes(this.preview.capability!.k)) {
            CapabilityDetails({cap:this.preview.capability!,appDark:this.appDark,tick:this.tick,onUpdate:(next:CapBlock)=>this.updateExtraCapability(this.preview.id,next)})
          } else if(this.preview.capability?.k==='timetable') {
            WeekTimetable({cap:this.preview.capability!,appDark:this.appDark,editable:false,heightLimit:Math.max(200,this.screenHeight-220)})
          } else {
            CardFace({card:this.preview,scaleFactor:this.editorScale(),tick:cardCapabilityRenderTick(this.preview,this.tick)})
              .rotate({angle:this.preview.rot,centerX:0,centerY:'100%'}).width(this.preview.w*this.editorScale()).height(this.preview.h*this.editorScale()).margin({top:24,bottom:24})
          }
          if (this.preview.capability?.k === 'calendar') {
            Row({ space: 12 }) {
              Button('上月', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontSize(14).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.calendarAction('previousMonth'))
              Button('本月', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontSize(14).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.calendarAction('currentMonth'))
              Button('下月', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontSize(14).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.calendarAction('nextMonth'))
            }
          }

        }.width('100%').padding({ bottom: 24 })
      }.width('100%').height('100%').align(Alignment.Top).padding({ top: 76, left: 24, right: 24, bottom: this.safeBottom + 8 })
      }.titleMode(HdsNavigationTitleMode.MINI)
        .titleBar({
          content: {
            backIcon: { label: '关闭', type: TextStyleMode.NORMAL, action: () => { this.viewing = false; this.selectedId = ''; this.incomingTemplateChanged(); } },
            menu: { maxCount: 1, value: [
              { content: { label: '编辑卡片', type: TextStyleMode.NORMAL, action: () => { const id = this.selectedId; this.viewing = false; this.openEditor(id); } } }
            ] }
          },
          style: {
            blurStrategy: BlurStrategy.ADAPTIVE, thermoCtrl: true,
            scrollEffectOpts: { enableScrollEffect: true, scrollEffectType: ScrollEffectType.IMMERSIVE_GRADIENT_BLUR },
            scrollEffectStyle: { backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: 0, blurRadius: 16 },
              contentStyle: { menuStyle: {backgroundColor:this.appSurface(),textColor:this.appText(),iconColor:this.appText()}, backIconStyle: {backgroundColor:this.appSurface(),textColor:this.appText(),iconColor:this.appText()} } },
            systemMaterialEffect: { materialType: hdsMaterial.MaterialType.IMMERSIVE, materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE },
            originalStyle: { backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: 0, blurRadius: 16 },
              contentStyle: { menuStyle: {backgroundColor:this.appSurface(),textColor:this.appText(),iconColor:this.appText()}, backIconStyle: {backgroundColor:this.appSurface(),textColor:this.appText(),iconColor:this.appText()} } }
          }
        })
        .bindToScrollable([this.detailScroller]).hideBackButton(false).hideToolBar(true).mode(NavigationMode.Stack).width('100%').height('100%').backgroundColor(Color.Transparent)
    }.width('100%').height('100%').padding({ top: this.safeTop + 4 })
      .backgroundColor(this.appSurface()).zIndex(160000)
  }
  @Builder
  editor() {
    Column() {
      HdsNavigation() {
        Column() {
          if (this.editorLandscape()) {
            Row() {
              this.editorStage()
              this.editorSectionSheet()
            }.width('100%').layoutWeight(1)
          } else {this.editorStage()}
        }.width('100%').height('100%').padding({ top: EDITOR_NAV_INSET }).backgroundColor(Color.Transparent)
      }.titleMode(HdsNavigationTitleMode.MINI)
        .titleBar({
          content: {
            backIcon: { icon:new SymbolGlyphModifier($r('sys.symbol.arrow_left')).fontSize(20).fontColor([this.appText()]),label:'返回画布',type:IconStyleMode.NORMAL,isEnabled:!this.heroActive,action:()=>this.closeEditor() },
            menu: { maxCount: 4, value: [
              { content: { icon: new SymbolGlyphModifier($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontColor([this.appText()]), label: '分享卡片', type: IconStyleMode.NORMAL, componentId: 'shareCard', isEnabled: !this.sharing && !this.heroActive, action: () => this.shareMenu(true) } },
              { content: { icon:new SymbolGlyphModifier($r('sys.symbol.arrow_counterclockwise')).fontColor([this.appText()]),label:'撤销',type:IconStyleMode.NORMAL,isEnabled:this.undoAvailable&&!this.heroActive,action:()=>this.restoreHistory(false) } },
              { content: { icon:new SymbolGlyphModifier($r('sys.symbol.arrow_clockwise')).fontColor([this.appText()]),label:'重做',type:IconStyleMode.NORMAL,isEnabled:this.redoAvailable&&!this.heroActive,action:()=>this.restoreHistory(true) } },
              { content: { label: '完成', type: TextStyleMode.NORMAL, isEnabled: !this.heroActive, action: () => this.closeEditor() } }
            ] }
          },
          style: navigationChrome(this.appDark, true)
        })
        .bindSheet(this.capabilityPickerOpen||this.readingComparisonOpen,this.editorTaskSheet,{height:this.taskSheetHeight(true),detents:[this.taskSheetHeight(true)],preferType:this.screenWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:this.tabletSheetWidth(680),showClose:true,dragBar:true,backgroundColor:sheetBackground(this.appDark),blurStyle:BlurStyle.NONE,onDisappear:()=>{this.capabilityPickerOpen=false;this.readingComparisonOpen=false;}})
        .id('editorNativeChrome').bindToScrollable([this.scroller]).hideBackButton(false).hideToolBar(true).mode(NavigationMode.Stack).width('100%').height('100%').backgroundColor(Color.Transparent)
    }.width('100%').height('100%').padding({ top: this.safeTop + EDITOR_SAFE_GAP }).opacity(this.editorOpacity)
      .hitTestBehavior(!this.editing || this.heroActive ? HitTestMode.None : HitTestMode.Default)
      .visibility(this.editing ? Visibility.Visible : Visibility.Hidden)
      .accessibilityLevel(this.editing ? 'yes' : 'no-hide-descendants')
  }
  private finishNavMenu(index:number):void {
    const resolve=this.navMenuResolve;this.navMenuResolve=null;this.navMenuOpen=false;if(resolve)resolve(index);
  }
  private navChoice(title:string,labels:string[],anchor:string):Promise<number> {
    if(this.navMenuResolve)return Promise.resolve(-1);
    this.navMenuResult=-1;
    this.navMenuX=this.screenWidth-72;this.navMenuY=this.safeTop+64;
    try {
      const rect=this.getUIContext().getComponentUtils().getRectangleById(anchor);
      if(rect.size.width>0){this.navMenuX=Math.min(this.screenWidth-16,this.getUIContext().px2vp(rect.windowOffset.x+rect.size.width));this.navMenuY=this.getUIContext().px2vp(rect.windowOffset.y+rect.size.height)+4;}
    }catch(_){}
    return new Promise<number>((resolve)=>{
      this.navMenuResolve=resolve;this.navMenuItems=labels.map((value:string,index:number):MenuElement=>({value:value,action:()=>{this.navMenuResult=index;this.navMenuOpen=false;}}));this.navMenuOpen=true;
    });
  }
  private async showAddMenu():Promise<void> {
    const id=this.selectedId,index=await this.navChoice('添加到卡片',this.preview.capability===null?['文字','本地图片 / GIF','形状','能力']:['文字','本地图片 / GIF','形状'],'editorLayerAdd');
    if(index>=0&&this.alive&&this.editing&&!this.heroActive&&id===this.selectedId){if(index===3)this.chooseCapability();else this.addElement(['text','image','shape'][index]);}
  }
  @Builder
  editorStage() {
    // The native sheet covers the lower stage. Do not pre-clip the layer strip
    // at its straight top edge: its rounded corners reveal the content behind it.
    Row({space:12}) {
      this.canvasEditor()
      this.editorLayers()
    }.width(this.editorWorkspace().stageW).height(this.editorWorkspace().body).alignItems(VerticalAlign.Top).clip(this.editorLandscape())
  }
  @Builder
  editorLayers() {
    Scroll() {Column({space:8}) {this.layerEntries()}.width('100%').padding({top:8,bottom:8,right:4})}
      .id('editorLayerStrip').width(this.editorWorkspace().layersW).height(this.previewPaneHeight()+(this.editorLandscape()?0:64)).scrollable(ScrollDirection.Vertical).align(Alignment.Top).scrollBar(BarState.Off).edgeEffect(EdgeEffect.Spring).fadingEdge(true,{fadingEdgeLength:LengthMetrics.vp(10)})
  }
  private capabilityHasEditableData():boolean {return cardCapabilities(this.preview).some(cap=>['countdown','anniversary','worldclock','agenda','timetable','album',WEATHER_KIND].includes(cap.k));}
  private editorTools():string[] {
    if(this.preview.template)return this.capabilityHasEditableData()?['模板','数据']:['模板'];
    return this.preview.capability?.k==='album'?['样式','封面与资料']:this.layerId==='capability'?(this.capabilityHasEditableData()?['样式','位置','颜色','数据']:['样式','位置','颜色']):this.layerId.length?(this.elementPreview.kind==='image'?['图片','位置']:['外观','位置','颜色']):['形状','底色'];
  }
  private openEditorSection(index:number):void {
    if(this.heroActive||this.editorSection===index)return;this.editorSection=index;this.editorSheetTab=0;if(index===1&&this.preview.template)this.templateDataIndex=this.templateSourceIndices()[0]??0;this.scroller.scrollTo({xOffset:0,yOffset:0});
  }
  private dismissEditorSheet(action:DismissSheetAction):void {
    if(action.reason===DismissReason.PRESS_BACK){this.editorSheetOpen=false;action.dismiss();if(this.heroActive)this.editorBackPending=true;else this.closeEditor();}else this.expandEditor(false);
  }
  private editorSheetHeightChanged(height:number):void {
    if(!this.editing||this.heroActive||this.editorLandscape())return;
    // The native sheet owns gesture, velocity and settling. Follow its actual height,
    // including spring-back, rather than starting another animation on every frame.
    const next=Math.max(0,this.getUIContext().px2vp(height)-this.safeBottom);
    if(Math.abs(next-this.editorSheetHeightVp)>.25)this.editorSheetHeightVp=next;
  }
  private expandEditor(value:boolean):void {if(this.heroActive)return;this.editorExpanded=value;}
  @Builder
  editorInspector() {
    // Native SegmentButton is inexpensive to select, but changing its button count forces a synchronous layout flush.
    Stack() {ForEach([String(this.editorTools().length)],(toolsKey:string)=>{
      SettingsSegmented({labels:this.editorTools(),selectedIndex:this.editorSection,appDark:this.appDark,onSelect:(index:number)=>this.openEditorSection(index)})
    },(toolsKey:string)=>toolsKey)}.width('100%').height(48)
  }
  private editorSheetHeight():number {return Math.min(520,Math.max(300,this.screenHeight*.52),this.screenHeight-this.safeTop-80);}
  private sectionTabs():string[] {return this.dataPreview()?.k==='album'?['封面库','资料','轮换']:this.dataPreview()?.k==='timetable'?['显示','课表','校历']:[];}
  @Builder
  editorSectionSheet() {
    Column({space:10}) {
      if(this.editorContentStage>=1){this.editorInspector()}
      if(this.editorContentStage>=1&&this.sectionTabs().length>0 && (this.preview.template&&this.editorSection===1 || this.preview.capability?.k==='album'&&this.editorSection===1 || this.layerId==='capability'&&this.editorSection===3)) {SettingsSegmented({labels:this.sectionTabs(),selectedIndex:this.editorSheetTab,appDark:this.appDark,onSelect:(i:number)=>{this.editorSheetTab=i;this.scroller.scrollTo({xOffset:0,yOffset:0});}})}
      Scroll(this.scroller) {
        Stack({alignContent:Alignment.TopStart}) {if(this.editorContentStage>=2){ForEach([this.layerId+':'+this.editorSection+':'+this.editorSheetTab+':'+this.templateDataIndex],(sectionKey:string)=>{Column({space:16}) {
          if(this.preview.capability?.k==='album') {
            if(this.editorSection===0) {this.albumStyleChoices()}
            else {Column() {this.capabilityDataPanel()}.width('100%').padding(16).backgroundColor(this.appSurface()).borderRadius(20)}
          } else if(this.layerId==='capability'&&this.preview.capability!==null) {
            if(this.editorSection===0) {this.capabilityStyleChoices()}
            else if(this.editorSection===1) {this.layerLayoutContents()}
            else if(this.editorSection===2) {Column() {this.colorRow('内容颜色','ink')}.width('100%').padding(16).backgroundColor(this.appSurface()).borderRadius(20)}
            else {Column() {this.capabilityDataPanel()}.width('100%').padding(16).backgroundColor(this.appSurface()).borderRadius(20)}
          } else if(this.layerId.length>0) {
            if(this.editorSection===0) {this.elementFields()}
            else if(this.editorSection===1) {this.layerLayoutContents()}
            else if(this.elementPreview.kind==='image') {Text('照片保留原始颜色').fontSize(14).fontColor(this.appMuted())}
            else {this.colorRow('元素颜色','element')}
          } else {
            if(this.editorSection===0) {this.appearancePanel()}
            else {this.baseColorPanel()}
          }
        }.width('100%').padding({bottom:24}).transition(settingsContentSwap())},(sectionKey:string)=>sectionKey)}}.width('100%')
      }.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
        // Share the native sheet gesture: expand first upwards; scroll to the top first downwards.
        .nestedScroll({scrollForward:this.editorLandscape()?NestedScrollMode.SELF_ONLY:NestedScrollMode.PARENT_FIRST,scrollBackward:this.editorLandscape()?NestedScrollMode.SELF_ONLY:NestedScrollMode.SELF_FIRST})
    }.width(this.editorLandscape()?this.editorWorkspace().panelW:this.screenWidth)
      .height(this.editorLandscape()?this.editorWorkspace().body:'100%')
      // The native sheet paints/clips its entire surface, including grabber and bottom safe area.
      // A second rounded background here would create a rectangular seam below the grabber.
      .padding({left:12,right:12,top:8,bottom:4}).backgroundColor(this.editorLandscape()?this.appSurface():Color.Transparent)
      .borderRadius(this.editorLandscape()?AppDesign.sectionRadius:0).clip(true)
  }
  @Builder
  albumStyleChoices() {
    EditorVisualChoices({card:this.preview,mode:'album',selected:this.preview.capability?.albumPresentation??'cover',appDark:this.appDark,onChoose:(key:string)=>{const cap=this.current()?.capability;if(cap){const next=JSON.parse(JSON.stringify(cap)) as CapBlock;next.albumPresentation=key;this.updateExtraCapability(this.preview.id,next);}}})

  }
  @Builder
  capabilityStyleChoices() {
    EditorVisualChoices({card:this.preview,selected:this.preview.capability?.readingBlend??'',appDark:this.appDark,onChoose:(key:string)=>this.chooseReadingComposition(key)})
    Text('表面材质').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
    EditorVisualChoices({card:this.preview,mode:'material',selected:this.preview.capability?.readingMaterial??'paper',appDark:this.appDark,onChoose:(key:string)=>{const cap=this.current()?.capability;if(cap){cap.readingMaterial=key;this.change();}}})
    Row({space:12}) {
      Text('材质透明度').fontSize(14).fontColor(this.appText())
      Slider({value:(1-(this.preview.capability?.readingOpacity??1))*100,min:0,max:100,step:1}).layoutWeight(1).selectedColor(AppDesign.selected(this.appDark))
        .onChange((value:number,mode:SliderChangeMode)=>{const cap=this.current()?.capability;if(cap){cap.readingOpacity=1-value/100;this.continuousChange(mode);}})
      Text(Math.round((1-(this.preview.capability?.readingOpacity??1))*100)+'%').fontSize(13).fontColor(this.appMuted()).width(40).textAlign(TextAlign.End)
    }.width('100%')
    if(this.preview.capability?.readingBlend==='sticker') {
      Text('贴合方式').fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
      SettingsSegmented({labels:['左侧','右侧'],selectedIndex:this.preview.capability.readingEdge==='right'?1:0,appDark:this.appDark,onSelect:(i:number)=>this.setCapabilityAttachment(i===0?'left':'right',this.preview.capability?.readingOutside===true)})
      SettingsSegmented({labels:['内贴合','外贴合'],selectedIndex:this.preview.capability.readingOutside?1:0,appDark:this.appDark,onSelect:(i:number)=>this.setCapabilityAttachment(this.preview.capability?.readingEdge||'left',i===1)})
    }
    if(this.preview.capability?.readingBlend==='tag') {HookPlacement({hookLocation:this.preview.capability.readingHook??.2,appDark:this.appDark,onChoose:(p:number)=>{const cap=this.current()?.capability;if(cap){cap.readingHook=p;this.change();}}})}

    Column() {this.capabilityPanel()}.width('100%').padding(16).backgroundColor(this.appSurface()).borderRadius(20)
  }
  private setCapabilityAttachment(side:string,outer:boolean):void {
    const c=this.current();if(!c?.capability)return;c.capability.readingEdge=side;c.capability.readingOutside=outer;
    const a=edgeAttachment(c,c.capBox,side,outer);c.capBox.x=a.box.x;c.capBox.y=a.box.y;c.capBox.rot=0;this.change();
  }
  @Builder
  paperPresets() {
    Scroll() {Row({space:8}) {
      ForEach(THEMES,(theme:string)=>{
        Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL}) {}.width(44).height(44).backgroundColor(materialColors(theme,'','')[0]).border({width:this.preview.material===theme&&!this.preview.paper?2:.5,color:this.preview.material===theme&&!this.preview.paper?this.appText():AppDesign.border(this.appDark)})
          .accessibilityText(['白色','米色','牛皮纸','绿色','蓝色','粉色','黑色'][THEMES.indexOf(theme)]).onClick(()=>{const card=this.current();if(card){card.material=theme;card.paper='';this.change();}})
      },(theme:string)=>theme)
    }}.layoutWeight(1).height(48).scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off).align(Alignment.Start)
  }
  private editorCanvasHeight(): number { return this.previewViewport().height; }
  private selectionGeometry(): SelectionHandles {
    return selectionHandles(this.touchBox(this.layerId), this.preview.w * this.editorScale(), this.preview.h * this.editorScale(),
      this.editingAngle(), this.editorViewportWidth(), this.editorCanvasHeight(), this.previewViewport().left, this.previewViewport().top);
  }
  @Builder
  canvasEditor() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column().width('100%').height('100%').backgroundColor(Color.Transparent).onClick(() => this.chooseLayer(''))

      Stack({ alignContent: Alignment.TopStart }) {
        ForEach(this.preview.elements.filter((el: CanvasElement) => !this.preview.template && this.preview.capability?.k!=='album' && el.behindCapability && this.settingsTab === 0), (el: CanvasElement) => { this.layerTouch(el.id) }, (el: CanvasElement) => el.id)
        if (!this.preview.template && this.settingsTab === 1 && this.preview.capability !== null && this.preview.capability.k!=='album') { this.layerTouch('capability') }
        ForEach(this.preview.elements.filter((el: CanvasElement) => !this.preview.template && this.preview.capability?.k!=='album' && !el.behindCapability && this.settingsTab === 1), (el: CanvasElement) => { this.layerTouch(el.id) }, (el: CanvasElement) => el.id)
      }.width(this.preview.w * this.editorScale()).height(this.preview.h * this.editorScale())
        .rotate({ angle: this.editingAngle(), centerX: 0, centerY: '100%' })
        .position({ x: this.previewViewport().left, y: this.previewViewport().top })

      if (!this.preview.template && this.preview.capability?.k!=='album' && this.layerId.length > 0 && (this.layerId!=='capability'||this.preview.capability!==null)  ) {
        EditorLayerHandles({attachmentCard:this.layerId==='capability'?this.preview:null,motion:this.layerMotion,targetId:this.layerId,box:this.boxPreview,factor:this.layerId==='capability'?1:subjectSurfaceFactor(this.preview),
          contentW:this.preview.w*this.editorScale(),contentH:this.preview.h*this.editorScale(),angle:this.editingAngle(),viewportWidth:this.editorViewportWidth(),viewportHeight:this.editorCanvasHeight(),
          left:this.previewViewport().left,top:this.previewViewport().top,appDark:this.appDark,onStart:(e)=>this.startTransform(this.layerId,e),onResize:(e)=>this.resizeElement(e),onRotate:(e)=>this.rotateElement(e),onEnd:()=>this.flushPreview(),onCancel:()=>this.cancelTransform()})
      }

    }.width(this.editorViewportWidth()).height(this.editorCanvasHeight())

  }
  private elementTouchBox(element: CanvasElement): ElementBox {
    const f = subjectSurfaceFactor(this.preview), inset = (1 - f) / 2;
    const box = new ElementBox(); box.x = inset + element.x * f; box.y = inset + element.y * f;
    box.w = element.w * f; box.h = element.h * f; box.rot = element.rot; return box;
  }
  private finishLayerDrag(cancelled: boolean = false): void {
    if (cancelled) { const box = this.currentBox(); if (box !== null) { box.x = this.layerStartX; box.y = this.layerStartY; } if(this.layerId==='capability'&&this.current()!==null)this.current()!.capFree=this.layerFreeStart; }
    if(!cancelled&&this.layerId==='capability'&&this.current()?.capability)this.current()!.capability!.readingEdge=this.layerMotion.edge;
    this.syncFields(); this.change(); this.layerMotion.clear(); this.layerDrag = ''; this.layerDX = 0; this.layerDY = 0; this.gestureGroup = '';
  }
  private beginFinger(e: GestureEvent, degrees: number): void {
    if (this.saveTimer >= 0) clearTimeout(this.saveTimer); this.saveTimer = -1;
    this.gestureGroup = 'gesture_' + Date.now();
    const point = e.fingerList[0]; this.hasGlobalFinger = point !== undefined;
    const angle = degrees * Math.PI / 180;
    this.fingerStartX = (point?.displayX ?? 0) - (e.offsetX * Math.cos(angle) - e.offsetY * Math.sin(angle));
    this.fingerStartY = (point?.displayY ?? 0) - (e.offsetX * Math.sin(angle) + e.offsetY * Math.cos(angle));
    this.fingerLastX = 0; this.fingerLastY = 0;
  }
  private fingerOffset(e: GestureEvent): ShapePoint {
    const point = e.fingerList[0];
    if (this.hasGlobalFinger && point !== undefined) {
      this.fingerLastX = point.displayX - this.fingerStartX; this.fingerLastY = point.displayY - this.fingerStartY;
    }
    return { x: this.hasGlobalFinger ? this.fingerLastX : e.offsetX, y: this.hasGlobalFinger ? this.fingerLastY : e.offsetY };
  }
  private startTransform(id: string, e: GestureEvent): void {
    this.layerId = id; this.beginFinger(e, 0);
    const card = this.current();
    this.layerFreeStart=card?.capFree??false;
    if (id === 'capability' && card !== null) {card.capBox = JSON.parse(JSON.stringify(capabilityPlacement(card))) as ElementBox;card.capFree=true;}
    const box = this.currentBox(); if (box === null) return;
    this.resizeStart = JSON.parse(JSON.stringify(box)) as ElementBox;
    this.rotateStart = box.rot;
    this.layerDrag=id;this.layerMotion.edge=id==='capability'?(card?.capability?.readingEdge??''):'';this.layerMotion.update(id,box);
    const geometry = this.selectionGeometry();
    this.rotationVector = { x: geometry.rotate.x - geometry.pivot.x, y: geometry.rotate.y - geometry.pivot.y };
  }
  private resizeElement(e: GestureEvent): void {
    const box = this.currentBox(); if (box === null) return;
    const f = this.layerId === 'capability' ? 1 : subjectSurfaceFactor(this.preview);
    const w = this.preview.w * this.editorScale() * f, h = this.preview.h * this.editorScale() * f;
    const angle = (this.editingAngle() + this.resizeStart.rot) * Math.PI / 180;
    const offset = this.fingerOffset(e);
    const dx = offset.x * Math.cos(angle) + offset.y * Math.sin(angle);
    const dy = -offset.x * Math.sin(angle) + offset.y * Math.cos(angle);
    let nextW = this.resizeStart.w + dx / w, nextH = this.resizeStart.h + dy / h;
    if (this.currentElement()?.kind === 'image') {
      const factor = Math.max(.05, (nextW / this.resizeStart.w + nextH / this.resizeStart.h) / 2);
      nextW = this.resizeStart.w * factor; nextH = this.resizeStart.h * factor;
    }
    const min = this.layerId==='capability'?cardCapabilityMinimum(this.preview,true,Math.max(0,nextW)*this.preview.w):new ElementBox();
    const minW = this.layerId === 'capability' ? min.w / this.preview.w : .04;
    const minH = this.layerId === 'capability' ? min.h / this.preview.h : .04;
    if (this.currentElement()?.kind === 'image') {
      const minFactor = Math.max(.04 / this.resizeStart.w, .04 / this.resizeStart.h);
      const factor = Math.max(minFactor, Math.min(nextW / this.resizeStart.w, (1 - this.resizeStart.x) / this.resizeStart.w, (1 - this.resizeStart.y) / this.resizeStart.h));
      box.w = this.resizeStart.w * factor; box.h = this.resizeStart.h * factor;
    } else if(this.layerId==='capability') {
      const limit=isReadingComposition(this.preview.capability?.readingBlend??'')?3:1;
      box.w=Math.min(limit,Math.max(minW,nextW));box.h=Math.min(limit,Math.max(minH,nextH));
    } else {
      box.w = Math.max(minW, Math.min(1 - box.x, nextW)); box.h = Math.max(minH, Math.min(1 - box.y, nextH));
    }
    // Keep the opposite corner still when resizing a rotated element.
    const local = this.resizeStart.rot * Math.PI / 180, c = Math.cos(local), sn = Math.sin(local);
    const dw = (this.resizeStart.w - box.w) * w, dh = (this.resizeStart.h - box.h) * h;
    const outside=this.layerId==='capability'&&isReadingComposition(this.preview.capability?.readingBlend??'');
    box.x = Math.max(outside?-2:0, Math.min(outside?2:1-box.w, this.resizeStart.x + (dw * (1 - c) + dh * sn) / (2 * w)));
    box.y = Math.max(outside?-2:0, Math.min(outside?2:1-box.h, this.resizeStart.y + (dh * (1 - c) - dw * sn) / (2 * h)));
    if(this.layerId==='capability'&&this.layerMotion.edge==='right')box.x=this.resizeStart.x+this.resizeStart.w-box.w;
    if(this.layerId==='capability'&&this.layerMotion.edge==='bottom')box.y=this.resizeStart.y+this.resizeStart.h-box.h;
    if(this.layerId==='capability'&&this.preview.capability?.readingBlend==='sticker'){const a=edgeAttachment(this.preview,box,this.preview.capability.readingEdge||'left',this.preview.capability.readingOutside===true);box.x=a.box.x;box.y=a.box.y;box.rot=0;}
    this.layerMotion.update(this.layerId,box);
  }
  private rotateElement(e: GestureEvent): void {
    if(this.layerId==='capability'&&this.preview.capability?.readingBlend==='sticker')return;
    const live = this.currentBox(); if (live === null) return;
    const offset = this.fingerOffset(e);
    let delta = Math.atan2(this.rotationVector.y + offset.y, this.rotationVector.x + offset.x) - Math.atan2(this.rotationVector.y, this.rotationVector.x);
    if (delta > Math.PI) delta -= 2 * Math.PI; if (delta < -Math.PI) delta += 2 * Math.PI;
    const value = this.rotateStart + delta * 180 / Math.PI;
    live.rot = Math.abs(value - Math.round(value / 15) * 15) < 3 ? Math.round(value / 15) * 15 : value;
    if(this.layerId==='capability'&&Math.abs(live.rot)>3)this.layerMotion.edge='';
    this.layerMotion.update(this.layerId,live);
  }
  private moveElement(e: GestureEvent): void {
    const live = this.currentBox(); if (live === null) return;
    const f = this.layerId === 'capability' ? 1 : subjectSurfaceFactor(this.preview);
    const width = this.preview.w * this.editorScale() * f, height = this.preview.h * this.editorScale() * f;
    const angle = this.editingAngle() * Math.PI / 180;
    const offset = this.fingerOffset(e);
    const dx = offset.x * Math.cos(angle) + offset.y * Math.sin(angle), dy = -offset.x * Math.sin(angle) + offset.y * Math.cos(angle);
    const previous=new ElementBox();previous.x=live.x;previous.y=live.y;previous.w=live.w;previous.h=live.h;
    const free=this.layerId==='capability'&&isReadingComposition(this.preview.capability?.readingBlend??'');
    live.x = Math.max(free?-2:0, Math.min(free?2:1-live.w, this.layerStartX + dx / width));
    live.y = Math.max(free?-2:0, Math.min(free?2:1-live.h, this.layerStartY + dy / height));
    const centerX = (1 - live.w) / 2, centerY = (1 - live.h) / 2;
    if (this.layerId !== 'capability' && Math.abs(live.x - centerX) * width < 5) live.x = centerX;
    if (this.layerId !== 'capability' && Math.abs(live.y - centerY) * height < 5) live.y = centerY;
    if(this.layerId==='capability'){
      if(this.preview.capability?.readingBlend==='sticker'){
        const attached=edgeAttachment(this.preview,live,this.preview.capability.readingEdge||'left',this.preview.capability.readingOutside===true);live.x=attached.box.x;live.y=attached.box.y;live.rot=0;this.layerMotion.edge=attached.side;
      }else{const fitted=constrainCapabilityDrag(this.preview,live,previous);live.x=fitted.x;live.y=fitted.y;}
    }
    this.layerMotion.update(this.layerId,live);
  }
  private cancelTransform(): void {
    const box = this.currentBox(); if (box !== null) { box.x = this.resizeStart.x; box.y = this.resizeStart.y; box.w = this.resizeStart.w; box.h = this.resizeStart.h; box.rot = this.resizeStart.rot; }
    if(this.layerId==='capability'&&this.current()!==null)this.current()!.capFree=this.layerFreeStart;
    this.layerMotion.edge=this.current()?.capability?.readingEdge??'';this.flushPreview();
  }
  private touchBox(id: string): ElementBox {
    if (id === 'capability') {const b=capabilityPlacement(this.preview),c=this.preview;return c.capability?.readingBlend==='sticker'?edgeAttachment(c,b,c.capability.readingEdge||'left',c.capability.readingOutside===true).box:b;}
    return this.elementTouchBox(this.preview.elements.find((el: CanvasElement) => el.id === id) ?? new CanvasElement());
  }
  @Builder
  layerTouch(id: string) {
    EditorLayerTarget({attachmentCard:id==='capability'?this.preview:null,motion:this.layerMotion,targetId:id,box:id==='capability'?capabilityPlacement(this.preview):this.preview.elements.find((el)=>el.id===id)??new ElementBox(),
      factor:id==='capability'?1:subjectSurfaceFactor(this.preview),selected:this.layerId===id,
      onSelect:()=>{this.layerId=id;this.syncFields();},onStart:(e)=>{
        this.layerId=id;this.beginFinger(e,this.editingAngle()+(this.currentBox()?.rot??0));this.layerDrag=id;const card=this.current();
        this.layerFreeStart=card?.capFree??false;
        if(id==='capability'&&card!==null){card.capBox=JSON.parse(JSON.stringify(capabilityPlacement(card))) as ElementBox;card.capFree=true;}
        const live=this.currentBox();this.layerStartX=live?.x??0;this.layerStartY=live?.y??0;if(live){this.layerMotion.edge=id==='capability'?(card?.capability?.readingEdge??''):'';this.layerMotion.update(id,live);}this.syncFields();
      },onUpdate:(e)=>this.moveElement(e),onEnd:(e)=>{this.moveElement(e);this.finishLayerDrag();},onCancel:()=>this.finishLayerDrag(true)})
  }

  private chooseLayer(id: string): void {
    if(this.layerId===id)return;
    this.scroller.scrollTo({ xOffset: 0, yOffset: 0 });
    // Each inserted inspector/content node owns its native TransitionEffect.
    // An outer animateTo forces native SegmentButton option changes to flush the whole page synchronously.
    this.layerId=id;this.settingsTab=id==='capability'||this.layerElement(id)?.behindCapability===false?1:0;this.showLayerOptions=false;this.showBackgroundOptions=false;this.syncFields();
    this.editorSection=Math.min(this.editorSection,this.editorTools().length-1);this.editorSheetTab=0;
  }
  private layerElement(id: string): CanvasElement | null { return this.preview.elements.find((el: CanvasElement) => el.id === id) ?? null; }
  private layerTitle(id:string):string {
    if(id==='capability')return typeLabel(this.preview.capability?.k??'');
    if(id.length===0)return this.preview.template?'模板':'主体底板';
    return this.layerElement(id)?.kind==='image'?'图片':this.layerElement(id)?.kind==='shape'?'形状':'文字';
  }
  @Builder
  layerCapabilitySymbol() {
    if(this.preview.capability?.k==='battery'){SymbolGlyph($r('sys.symbol.bolt_fill')).fontSize(30).fontColor([this.appText()])}
    else if(['clock','worldclock','countdown'].includes(this.preview.capability?.k??'')){SymbolGlyph($r('sys.symbol.clock')).fontSize(30).fontColor([this.appText()])}
    else {SymbolGlyph($r('sys.symbol.calendar')).fontSize(30).fontColor([this.appText()])}
  }
  private layerBaseScale():number {return Math.min(48/this.preview.w,48/this.preview.h);}
  private layerBaseSource:FridgeCard|null=null;
  private layerBaseValue:FridgeCard=new FridgeCard();
  private layerBaseCard():FridgeCard {
    if(this.layerBaseSource===this.preview)return this.layerBaseValue;
    const card=cardStorageShell(this.preview);if(!card.template){card.capability=null;card.capBox=new ElementBox();card.elements=[];}
    this.layerBaseSource=this.preview;this.layerBaseValue=card;return card;
  }
  @Builder
  layerThumbnail(id:string) {
    Stack() {
      if(id.length===0) {
        Column() {CardFace({card:this.layerBaseCard(),scaleFactor:this.layerBaseScale(),tick:cardCapabilityRenderTick(this.preview,this.tick),hideContent:true})}
          .width(this.preview.w*this.layerBaseScale()).height(this.preview.h*this.layerBaseScale())
      } else if(id==='capability' && this.preview.capability?.k==='album' && this.preview.capability.albumCover) {
        Image(this.preview.capability.albumCover).width(48).height(48).objectFit(ImageFit.Contain).borderRadius(4).draggable(false)
      } else if(this.layerElement(id)?.kind==='image') {
        Image(this.layerElement(id)?.src??'').width(48).height(48).objectFit(ImageFit.Contain).draggable(false)
      } else if(this.layerElement(id)?.kind==='shape') {
        Column().width(40).height(this.layerElement(id)?.primitive==='line'?3:40).borderRadius(this.layerElement(id)?.primitive==='circle'?12:4).backgroundColor(this.layerElement(id)?.color||this.appText())
      } else if(id==='capability' && this.preview.capability!==null) {this.layerCapabilitySymbol()}
      else if(id.length===0) {SymbolGlyph($r('sys.symbol.plus')).fontSize(18).fontColor([this.appText()])}
      else {Text(id==='capability'?typeLabel(this.preview.capability?.k??'').slice(0,2):'A').fontSize(id==='capability'?12:18).fontWeight(FontWeight.Medium).fontColor(this.appText())}
    }.width(72).height(48).alignContent(Alignment.Center).hitTestBehavior(HitTestMode.None)
  }
  @Builder
  layerEntry(id:string) {
    Stack({alignContent:Alignment.TopStart}) {
      Button({type:ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL}) {
        Column({space:6}) {
          this.layerThumbnail(id)
          Text(this.layerTitle(id)).fontSize(12).fontColor(this.appText()).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
        }.width('100%').padding({left:6,right:6})
      }.width('100%').height(88).backgroundColor(Color.Transparent)
        .accessibilityText('选择图层 '+this.layerTitle(id)).onClick(()=>this.chooseLayer(id))
      if(id.length>0 && this.layerId===id) {
        Button({type:ButtonType.Circle,buttonStyle:ButtonStyleMode.NORMAL,role:ButtonRole.ERROR}) {
          Stack(){SymbolGlyph($r('sys.symbol.xmark')).fontSize(13).fontColor(['#FFFFFF'])}.width(24).height(24).borderRadius(12).backgroundColor('#C43A35').hitTestBehavior(HitTestMode.None)
        }.width(44).height(44).padding(0).backgroundColor(Color.Transparent).accessibilityText('删除图层 '+this.layerTitle(id)).onClick(()=>{if(this.layerId===id)this.removeElement();})
      }
    }.width(this.editorWorkspace().layersW-4).height(88).borderRadius(18)
      .backgroundColor(this.appSurface()).border({width:this.layerId===id?2:0,color:this.appDark?'#E6D3A2':'#B29A64'})
  }
  @Builder
  layerEntries() {
    if(this.preview.template){this.layerEntry('');if(this.capabilityHasEditableData()){Button('数据',{type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}).width(this.editorWorkspace().layersW-4).height(80).backgroundColor(this.appSurface()).fontColor(this.appText()).borderRadius(18).onClick(()=>this.openEditorSection(1))}}else if(this.preview.capability?.k==='album') {this.layerEntry('capability')} else {
      this.layerEntry('')
      ForEach(this.preview.elements.slice().reverse(),(el:CanvasElement)=>{this.layerEntry(el.id)},(el:CanvasElement)=>el.id)
      if(this.preview.capability!==null) {this.layerEntry('capability')}
      Button({type:ButtonType.ROUNDED_RECTANGLE,buttonStyle:ButtonStyleMode.NORMAL}) {
        Column({space:8}) {SymbolGlyph($r('sys.symbol.plus')).fontSize(24).fontColor([this.appText()]);Text('添加图层').fontSize(12).fontColor(this.appText())}.hitTestBehavior(HitTestMode.None)
      }.id('editorLayerAdd').width(this.editorWorkspace().layersW-4).height(80).padding(8).backgroundColor(this.appSurface()).borderRadius(18).onClick(()=>this.showAddMenu())
    }
  }
  @Builder
  elementFields() {
    if (this.layerId.length > 0 && this.layerId !== 'capability') {
      Column({ space: 12 }) {
        Text('元素样式').fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
        if (this.elementPreview.kind === 'text') {
          TextArea({ text: this.textValue, placeholder: '文字内容' }).height(72).fontSize(16).fontColor(this.appText()).placeholderColor(this.appMuted()).backgroundColor(this.appControl()).borderRadius(12).border({ width: .5, color: AppDesign.border(this.appDark) })
            .onChange((v: string) => { this.textValue = v; const el = this.currentElement(); if (el !== null) { el.text = v; this.change('typing_' + el.id); } })
          SettingsCounter({value:this.elementPreview.fs,onChange:(value:number)=>{const el=this.currentElement();if(el!==null&&el.fs!==value){el.fs=value;this.change();}}})
          SettingsSegmented({labels:['左对齐','居中','右对齐'],selectedIndex:Math.max(0,['left','center','right'].indexOf(this.elementPreview.align)),appDark:this.appDark,
            onSelect:(index:number)=>{const el=this.currentElement();if(el!==null){el.align=['left','center','right'][index];this.change();}}})
          Row() { Text('加粗').fontSize(14).fontColor(this.appText()); Blank()
            Toggle({ type: ToggleType.Switch, isOn: this.elementPreview.bold }).margin({ left: 8 }).selectedColor('#303030').accessibilityText('加粗文字')
              .onChange((v: boolean) => { const el = this.currentElement(); if (el !== null) { el.bold = v; this.change(); } })
          }.width('100%').height(AppDesign.controlHeight)
        } else if (this.elementPreview.kind === 'image') {
          Button('从素材库选择',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(AppDesign.controlHeight).width('100%').fontColor(this.appText()).backgroundColor(this.appControl()).onClick(()=>this.openMaterialLibrary(true))
          Button(this.busy ? '正在读取' : '选择图片或 GIF', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontSize(14).backgroundColor(this.appControl()).fontColor(this.appText()).enabled(!this.busy).onClick(() => this.pickImage())
          if(!this.elementPreview.animated&&this.elementPreview.src.length>0){
            Row(){Text('主体景深').fontSize(14).fontColor(this.appText());Blank();Toggle({type:ToggleType.Switch,isOn:this.elementPreview.depthEnabled}).enabled(!this.busy).onChange((v:boolean)=>this.setElementDepth(v))}.width('100%').height(44)
          }
        } else {
          SettingsSegmented({labels:['矩形','圆形','线条'],selectedIndex:Math.max(0,['rect','circle','line'].indexOf(this.elementPreview.primitive)),appDark:this.appDark,
            onSelect:(index:number)=>{const el=this.currentElement();if(el!==null){el.primitive=['rect','circle','line'][index];this.change();}}})
        }
      }.width('100%').padding(16).backgroundColor(this.appSurface()).borderRadius(AppDesign.sectionRadius).clip(true)
    }
  }
  private appearanceSheetHeight():number {
    return Math.min(this.preview.cutout.length>0?500:340,this.screenHeight*.78);
  }
  @Builder
  appearanceSheet() {
    Column({space:12}) {
      Text('底板形状与边缘').fontSize(20).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%').padding({right:40})
      Scroll(){this.appearancePanel()}.width('100%').layoutWeight(1).align(Alignment.Top).scrollBar(BarState.Off)
    }.width('100%').height('100%').padding(20)
  }
  @Builder
  layerLayoutSheet() {this.layerLayoutContents()}
  @Builder
  layerLayoutContents() {
    Column({space:12}) {
        if(internalDepth(this.preview)&&this.layerId.length>0&&this.currentElement()?.depthEnabled!==true){
          SettingsSegmented({labels:['主体后','主体前'],selectedIndex:this.layerId==='capability'?(this.preview.depthCapabilityFront?1:0):(this.elementPreview.depthFront?1:0),appDark:this.appDark,onSelect:(index:number)=>{const card=this.current(),el=this.currentElement();if(card){if(this.layerId==='capability')card.depthCapabilityFront=index===1;else if(el)el.depthFront=index===1;this.change();}}})
        }
        if (this.layerId !== 'capability') {
          if (this.settingsTab === 0) {
            Button('铺满底板', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).width('100%').height(AppDesign.controlHeight).fontSize(13).backgroundColor(this.appControl()).fontColor(this.appText())
              .onClick(() => { const el = this.currentElement(); if (el !== null) { el.x = 0; el.y = 0; el.w = 1; el.h = 1; el.rot = 0; this.change(); } })
          }
        }
        Flex({ wrap: FlexWrap.Wrap }) {
          Button('水平居中', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(44).margin({ right: 8, bottom: 8 }).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => { const box = this.currentBox(); if (box !== null) { box.x = (1 - box.w) / 2; this.change(); } })
          Button('垂直居中', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(44).margin({ right: 8, bottom: 8 }).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => { const box = this.currentBox(); if (box !== null) { box.y = (1 - box.h) / 2; this.change(); } })
          if (this.layerId !== 'capability') { Button('重置角度', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(44).margin({ right: 8, bottom: 8 }).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => { const box = this.currentBox(); if (box !== null) { box.rot = 0; this.change(); } }) }
        }
        if (this.layerId !== 'capability') {
          Row({ space: 8 }) {
            Button('复制元素', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).layoutWeight(1).padding({left:6,right:6}).height(AppDesign.controlHeight).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.duplicateElement())
            Button('上移一层', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).layoutWeight(1).padding({left:6,right:6}).height(AppDesign.controlHeight).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.moveElementOrder(true))
            Button('下移一层', { type: ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).layoutWeight(1).padding({left:6,right:6}).height(AppDesign.controlHeight).fontSize(12).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(() => this.moveElementOrder(false))
        }.width('100%')

        }
        Flex({ wrap: FlexWrap.Wrap }) {
          if (this.layerId.length > 0 && this.layerId !== 'capability') {
          Button(this.settingsTab === 0 ? '移到内容层' : '移到最上层', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).margin({ right: 8, bottom: 8 }).height(AppDesign.controlHeight).fontSize(13).fontColor(this.appText()).backgroundColor(this.appControl())
            .onClick(() => { const card = this.current(), el = this.currentElement(); if (card !== null && el !== null) { el.behindCapability = false; this.settingsTab = 1;  card.elements = card.elements.filter((e: CanvasElement) => e.id !== el.id).concat([el]); this.change(); } })
          Button(this.settingsTab === 1 ? '移到背景层' : '移到最下层', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).margin({ right: 8, bottom: 8 }).height(AppDesign.controlHeight).fontSize(13).fontColor(this.appText()).backgroundColor(this.appControl())
            .onClick(() => { const card = this.current(), el = this.currentElement(); if (card !== null && el !== null) {
              el.behindCapability = true; this.settingsTab = 0;  card.elements = [el].concat(card.elements.filter((e: CanvasElement) => e.id !== el.id)); this.change();
            } })
          }
        }

    }.width('100%').padding(16).backgroundColor(this.appControl()).borderRadius(20)
  }
  private chooseCapability(): void {
    this.capabilityPickerOpen=true;
  }
  @Builder
  capabilityPickerSheet() {
    CapabilityPicker({selected:this.preview.capability?.k??'none',appDark:this.appDark,onClose:()=>this.capabilityPickerOpen=false,
      onChoose:(key:string)=>{if(this.editing&&!this.heroActive)this.setCapability(key);}})
  }
  @Builder
  capabilityPanel() {
    Row({space:12}) {
      Column({space:4}) {
        Text(capabilityDescriptor(this.preview.capability?.k??'none').name).fontSize(16).fontWeight(FontWeight.Medium).fontColor(this.appText()).width('100%')
        Text(capabilityDescriptor(this.preview.capability?.k??'none').summary).fontSize(12).fontColor(this.appMuted()).width('100%')
      }.layoutWeight(1)
      Button('选择能力',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL}).height(44).fontSize(13).backgroundColor(this.appControl()).fontColor(this.appText()).onClick(()=>this.chooseCapability())
    }.width('100%')
  }
  @Builder
  capabilityDataPanel() {
    Column({space:12}) {
      if(this.templateSourceLabels().length>1){SettingsSegmented({labels:this.templateSourceLabels(),selectedIndex:Math.max(0,this.templateSourceIndices().indexOf(this.templateDataIndex)),appDark:this.appDark,onSelect:(i:number)=>{this.templateDataIndex=this.templateSourceIndices()[i]??0;this.editorSheetTab=0;this.titleValue=this.dataCapability()?.title??'';}})}

      if (this.dataPreview()?.k === 'countdown' || this.dataPreview()?.k === 'anniversary') {
        TextInput({ text: this.titleValue, placeholder: '名称' }).height(AppDesign.controlHeight).borderRadius(AppDesign.controlRadius).fontSize(16).fontColor(this.appText()).placeholderColor(this.appMuted()).backgroundColor(this.appControl())
          .onChange((v: string) => { this.titleValue = v; const cap = this.dataCapability(); if (cap !== null && cap !== undefined) { cap.title = v; this.change(); } })
        Button('日期  ' + (this.dataPreview()?.date ?? ''), { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontColor(this.appText()).backgroundColor(this.appControl()).onClick(() => this.pickDate())
      }
      if (this.dataPreview()?.k === 'worldclock') {
        TimeCapabilitySettings({cap:this.dataPreview()!,appDark:this.appDark,onUpdate:(next:CapBlock)=>this.updateExtraCapability(this.preview.id,next)})
      }

      if(this.dataPreview()?.k===WEATHER_KIND) {
        WeatherSettings({appDark:this.appDark,onChanged:()=>this.weatherChanged()})
      }
      if(this.dataPreview()!==null && ['album','battery','agenda','timetable'].includes(this.dataPreview()!.k)) {
        CapabilitySettings({useMaterialLibrary:true,onChooseAlbum:()=>this.openMaterialLibrary(false,true),section:this.dataPreview()?.k==='timetable'?['display','courses','calendar'][this.editorSheetTab]:this.dataPreview()?.k==='album'?['library','metadata','rotation'][this.editorSheetTab]:'all',tick:this.tick,cap:this.dataPreview()!,cardId:this.preview.id,appDark:this.appDark,onReuseTimetable:(id:string)=>this.reuseTimetable(id),onUpdate:(id:string,next:CapBlock)=>this.updateExtraCapability(id,next)})
      }
    }.width('100%')
  }
  private chooseReadingComposition(blend:string):void {
    const card=this.current();if(!card?.capability||!readingStyles(card.capability.k).includes(blend))return;
    card.capability.readingBlend=blend;card.capability.readingStyle='surface';card.capability.readingEdge=blend==='sticker'?(card.capability.readingEdge||'left'):'';
    card.capBox=editorReadingPlacement(card,blend);card.capFree=true;
    if(blend==='sticker'){const a=edgeAttachment(card,card.capBox,card.capability.readingEdge||'left',card.capability.readingOutside===true);card.capBox.x=a.box.x;card.capBox.y=a.box.y;card.capBox.rot=0;}
    this.change();

  }
  private arrangeCapability(anchor:string):void {
    const card=this.current();if(card===null || card.capability===null)return;
    card.capFree=false;card.capBox=capabilityPreset(card,anchor);this.change();
  }
  private cardColorKey(target: string): string { return this.preview.id + ':' + target + ':' + (target === 'element' ? this.layerId : ''); }
  private setCardColor(target: string, color: string, key: string): void {
    if (!this.alive || !this.editing || key !== this.cardColorKey(target)) return;
    const card = this.current(); if (card === null) return;
    if (target === 'element') { const element = this.currentElement(); if (element === null) return; element.color = color; }
    if (target === 'paper') card.paper = color; if (target === 'ink') card.ink = color;
    this.syncFields(); this.change();
  }
  private chooseColor(target: string): void {
    const card = this.current(); if (card === null) return;
    const element = this.currentElement(), key = this.cardColorKey(target);
    const initial = target === 'element' ? (element?.color || materialColors(card.material, card.paper, card.ink)[1]) :
      target === 'ink' && card.shape === 'subject' && card.subjectPhoto && !card.ink ? card.subjectInk : materialColors(card.material, card.paper, card.ink)[target === 'paper' ? 0 : 1];
    this.colorDialog = new CustomDialogController({ builder: ColorSelector({ initialColor: initial,
      onPick: (color: string) => this.setCardColor(target, color, key) }), customStyle: true,
      openAnimation: settingsDialogOpen(), closeAnimation: settingsDialogClose(), alignment: DialogAlignment.Center, autoCancel: true });
    this.colorDialog.open();
  }
  @Builder
  colorRow(label: string, target: string) {
    ColorSetting({ label: label, color: (target === 'element' ? this.elementColor : target === 'paper' ? this.paperValue : this.inkValue) || materialColors(this.preview.material, this.preview.paper, this.preview.ink)[target === 'paper' ? 0 : 1],
      automatic: (target === 'element' ? this.elementColor : target === 'paper' ? this.paperValue : this.inkValue).length === 0, sourceKey: this.cardColorKey(target), appDark: this.appDark,
      onPick: (color: string, key: string) => this.setCardColor(target, color, key), onFallback: () => this.chooseColor(target) })
  }
  @Builder
  baseColorPanel() {
    Column({space:12}) {
      if(this.preview.cutout.length>0) {
        if(this.preview.shape==='subject'&&this.preview.subjectPhoto){Row(){Text('主体景深').fontSize(14).fontColor(this.appText());Blank();Toggle({type:ToggleType.Switch,isOn:this.preview.subjectDepth}).onChange((v:boolean)=>{const card=this.current();if(card){card.subjectDepth=v;if(v)card.elements.forEach(el=>el.depthEnabled=false);this.change();}})}.width('100%').height(44)}
        Text('主体外观').fontSize(14).fontColor(this.appText()).width('100%')
        SettingsSegmented({labels:['只用形状','主体照片作底图'],selectedIndex:this.preview.subjectPhoto?1:0,appDark:this.appDark,
          onSelect:(index:number)=>{const card=this.current();if(card){card.subjectPhoto=index===1;this.change();}}})
      }
      if(this.preview.shape!=='subject'||!this.preview.subjectPhoto) {
        Row({space:8}) {this.paperPresets();ColorSetting({compact:true,label:'底色',color:this.paperValue||materialColors(this.preview.material,this.preview.paper,this.preview.ink)[0],automatic:!this.paperValue,canReset:false,sourceKey:this.cardColorKey('paper'),appDark:this.appDark,onPick:(color:string,key:string)=>this.setCardColor('paper',color,key),onFallback:()=>this.chooseColor('paper')}).width(48)}.width('100%')
      }
    }.width('100%').padding(12).backgroundColor(this.appSurface()).borderRadius(20)
  }
  @Builder
  appearancePanel() {
    Column({ space: 12 }) {
      EditorVisualChoices({card:this.preview,mode:'shape',selected:this.preview.shape,appDark:this.appDark,onChoose:(key:string)=>{const card=this.current();if(card){applyEditorShape(card,key);this.change();}}})
      Button(this.busy ? '正在处理照片' : '用照片主体作为形状', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).width('100%').fontSize(14)
        .fontColor(this.appText()).backgroundColor(this.appControl()).enabled(!this.busy).onClick(() => this.pickImage(true))
      if (this.preview.cutout.length > 0 && this.preview.shape !== 'subject') {
        Button('恢复主体形状', { type: ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL }).height(AppDesign.controlHeight).fontColor(this.appText()).backgroundColor(this.appControl())
          .onClick(() => { const card = this.current(); if (card !== null) { card.shape = 'subject'; card.h = card.w / card.subjectAspect; this.change(); } })
      }
      if (this.preview.cutout.length > 0) {
        Button(this.enhancingSubject?'正在提升清晰度':'提升清晰度',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(44).fontColor(this.appText()).backgroundColor(this.appControl()).enabled(!this.busy&&!this.enhancingSubject&&!this.enhancingBackground).onClick(()=>this.enhancePhoto(true))

      }
      if (this.preview.shape !== 'subject') {
      Row() {
        Text('白边').fontSize(14).fontColor(this.appText()); Blank()
        Toggle({ type: ToggleType.Switch, isOn: this.preview.frame }).selectedColor('#303030')
          .onChange((v: boolean) => { const card = this.current(); if (card !== null) { card.frame = v; this.change(); } })
      }.width('100%').height(AppDesign.controlHeight).borderRadius(AppDesign.controlRadius)
      }
    }.width('100%')
  }
}
