import { hiTraceMeter } from '@kit.PerformanceAnalysisKit';
import { BeachMotionTrack, beachFlagOffset, beachLidHalfAngle, PET_BEACH_CASTLE, PET_BEACH_CHEST, PET_BEACH_FLAG, PET_BEACH_OPEN, PET_BEACH_DEFAULT, PET_OUTDOOR_FAR, petWorldLightFixtures, PET_WORLD_ALL, PET_WORLD_LIGHTS, PET_WORLD_POWER, PET_WORLD_PROP, PET_WORLD_DETAIL, petWorldHas, PetWorld, PET_WORLD_NODES, petWorldNode } from '../model/PetWorld';
import { ALBUM_ART_FACTOR, PetSoftware3D, PetSoftwareState, petImpulse, petNormalScale, petStageTarget } from '../model/PetSoftware3D';
import { CAMERA_PITCH, CAMERA_YAW, PET_CAMERA_DURATION, PetCameraFocus, PetCameraShot, mixPetShot,
  petHomeShot, petRoomShot } from '../model/PetCamera';
import { easePose, nextPetFrame, PetFlight, PetPose, PetPoseEngine, PetReaction, PetStageTarget, petFlexHat, petGroundY, poseRotation } from '../model/PetPoseEngine';
import { PET_FACE_NODES, PetFaceRig } from '../model/PetFace';
import { petStageSwatch } from '../model/PetStagePalette';
import {
  Camera, EnvironmentBackgroundType, Geometry, Image as SceneImage, Light, LightType, MaterialType,
  MetallicRoughnessMaterial, Node, NodeType, Quaternion, RenderingPipelineType, Scene, SpotLight, Vec3, Vec4
} from '@kit.ArkGraphics3D';
import { image } from '@kit.ImageKit';
import { PetEyewear, PetHat, PetSpecies, petBodyMesh } from '../model/PetProfile';

const BODY_NAMES: string[] = ['Body_Orb', 'Body_Pebble', 'Body_Star'];
const UNIT_SCALE: Vec3 = { x: 1, y: 1, z: 1 };

class StageAnchor {
  target: PetStageTarget;
  x: number;
  y: number;
  z: number;
  halfW: number;
  halfH: number;
  constructor(target: PetStageTarget, x: number, y: number, z: number, halfW: number, halfH: number) {
    this.target = target;
    this.x = x;
    this.y = y;
    this.z = z;
    this.halfW = halfW;
    this.halfH = halfH;
  }
}

const PICK_ANCHORS: StageAnchor[] = [
  new StageAnchor('frame', -1.17, 1.2, -.01, .29, .34),
  new StageAnchor('lamp', -.97, .32, .52, .15, .34),
  new StageAnchor('plant', .92, .23, -.25, .18, .25),
  new StageAnchor('vinyl', .81, 1.49, -.79, .23, .20),
  new StageAnchor('pet', 0, .60, .16, .49, .55)
];

function impulseNode(target: PetStageTarget): string {
  if (target === 'lamp') return 'Decor_Lamp';
  if (target === 'plant') return 'Decor_Plant';
  return 'Decor_Vinyl';
}

class NativePose {
  position: Vec3;
  scale: Vec3;
  rotation: Quaternion;

  constructor(node: Node) {
    const p = node.position;
    this.position = { x: p.x, y: p.y, z: p.z };
    const s = node.scale;
    const q = node.rotation;
    this.scale = { x: s.x, y: s.y, z: s.z };
    this.rotation = { x: q.x, y: q.y, z: q.z, w: q.w };
  }
}

function linearChannel(value: number): number {
  const s: number = value / 255;
  return s <= 0.04045 ? s / 12.92 : Math.pow((s + 0.055) / 1.055, 2.4);
}

function paletteFactor(id: string): Vec4 {
  const swatch = petStageSwatch(id);
  const rgb: number = parseInt(swatch.color.slice(1), 16);
  return { x: linearChannel(rgb >> 16), y: linearChannel((rgb >> 8) & 255), z: linearChannel(rgb & 255), w: 1 };
}

function lightRotation(pitch: number, yaw: number): Quaternion {
  const x: number = pitch * Math.PI / 360;
  const y: number = yaw * Math.PI / 360;
  return { x: Math.sin(x) * Math.cos(y), y: Math.cos(x) * Math.sin(y),
    z: -Math.sin(x) * Math.sin(y), w: Math.cos(x) * Math.cos(y) };
}

@Component
export struct PetStage3D {
  @Prop @Watch('syncWorld') world:PetWorld='room';
  @Prop @Watch('syncWorldDecor') worldDecor:number=PET_WORLD_ALL;
  @Prop @Watch('syncBeachPlay') beachPlay:number=PET_BEACH_DEFAULT;
  @Prop @Watch('syncScene') species: PetSpecies = 'mochi-cat';
  @Prop @Watch('syncScene') paletteId: string = 'cream-apricot';
  @Prop @Watch('syncScene') materialId: string = 'clay';
  @Prop @Watch('syncScene') hat: PetHat = 'none';
  @Prop @Watch('syncScene') eyewear: PetEyewear = 'none';
  @Prop @Watch('syncScene') showRoomDetails: boolean = true;
  @Prop @Watch('onFocusChanged') focus: PetCameraFocus = '';
  @Prop @Watch('updateFramePhoto') framePhotoUri: string = '';
  @Prop @Watch('syncScene') showLamp: boolean = true;
  @Prop @Watch('syncScene') showPlant: boolean = true;
  @Prop @Watch('syncScene') showVinyl: boolean = true;
  @Prop @Watch('syncScene') lampOn: boolean = false;
  @Prop @Watch('syncScene') darkMode: boolean = false;
  @Prop @Watch('onActionTrigger') actionTriggerSeq: number = 0;
  @Prop actionTriggerKind: PetReaction = 'wave';
  @Prop @Watch('onStageControl') stagePaused: boolean = false;
  @Prop @Watch('onStageControl') stageFrozen: boolean = false;
  @Prop @Watch('onSharePoseChanged') sharePose: string = '';
  @Prop @Watch('onOpenChanged') expanded: boolean = false;
  @Prop originNormX: number = 0.5;
  @Prop originNormY: number = 0.5;
  @Prop originScaleRatio: number = 0.31;
  @Prop homeSize: number = 74;
  @Prop @Watch('prepareAlbum') albumCoverUris: string[] = [];
  onSpringProgress: (p: number) => void = () => {};
  onStageTap: (target: string) => void = () => {};

  @State private renderScene: Scene | null = null;
  @State private failed: boolean = false;
  @State private fallbackFrame: image.PixelMap | null = null;
  @State private fallbackRoom: boolean = false;
  @State private fallbackUnavailable: boolean = false;
  private fallbackRenderer: PetSoftware3D | null = null;
  private fallbackLoading: boolean = false;
  private fallbackTimer: number = -1;
  private fallbackDrawing: boolean = false;
  private fallbackMotionUntil:number=0;
  private fallbackDirty: boolean = false;
  private fallbackKey: string = '';
  private fallbackPhotoUri: string = '';
  private beachLid:BeachMotionTrack=new BeachMotionTrack(470);
  private beachFlag:BeachMotionTrack=new BeachMotionTrack(410);
  private movedBeachVariant:string='';
  private movedFlag:number=-1;
  private movedLid:number=-1;
  private viewportW: number = 0;
  private viewportH: number = 0;
  @State private viewportPixels: number = 0;
  private lightingTimer: number = -1;
  private nightLevel: number = -1;
  private roomLightBlend: number = -1;
  private generation: number = 0;
  private appeared: boolean = false;
  private loadStarted: boolean = false;
  private ownedScene: Scene | null = null;
  private nodes: Map<string, Node> = new Map();
  private materials: Set<MetallicRoughnessMaterial> = new Set();
  private textures: Map<string, SceneImage> = new Map();
  private materialRequested: Set<string> = new Set();
  private appliedAppearance: string = '';
  private appliedSurface: string = '';
  private appliedFraming: number = -1;
  private cameraApplied: boolean = false;
  private appliedCamX: number = 0;
  private appliedCamY: number = 0;
  private appliedCamZ: number = 0;
  private appliedCamPitch: number = 0;
  private appliedCamYaw: number = 0;
  private lightingActive: boolean = false;
  private lightingStartMs: number = 0;
  private lightingFrom: number = 0;
  private lightingTarget: number = 0;
  private boundFrameEmissive: SceneImage | null = null;
  private boundAlbumEmissive: SceneImage | null = null;
  private activeShot: PetCameraShot | null = null;
  private focusFrom: PetCameraShot = petRoomShot('');
  private focusTo: PetCameraShot = petRoomShot('');
  private focusSince: number = 0;
  private frameMaterial: MetallicRoughnessMaterial | null = null;
  private frameTexture: SceneImage | null = null;
  private defaultFrameTexture: SceneImage | null = null;
  private frameTextureUri: string = '';
  private frameRequest: number = 0;
  private lampRequested: boolean = false;
  private loadedAlbum: SceneImage | null = null;
  private loadedAlbumUri: string = '';
  private camera: Camera | null = null;
  private keyLight: Light | null = null;
  private fillLight: Light | null = null;
  private lampLight: SpotLight | null = null;
  private wallLight: SpotLight | null = null;
  private outdoorLampKey:string='';
  private windowGlass: MetallicRoughnessMaterial | null = null;
  private lampBulb: MetallicRoughnessMaterial | null = null;
  private albumMaterial: MetallicRoughnessMaterial | undefined;
  private musicNoteMaterials: MetallicRoughnessMaterial[] = [];
  private defaultAlbumArt: SceneImage | null = null;
  private preparedAlbumUri: string = '';
  private albumRequest: number = 0;
  private interactionSession: number = 0;
  private engine: PetPoseEngine = new PetPoseEngine();
  private nativeReady: boolean = false;
  private lastProgress: number = 0;
  private lastRoomProgress: number = -1;
  private faceRig: PetFaceRig = new PetFaceRig();
  private lastRigTall: number = -1;
  private lastRigBase: number = -1;
  private homeOrigin: Vec3 | undefined;
  private homeOriginViewport: string = '';
  private cachedBody: string = 'Body_Orb';
  private flexHat: Node | undefined;
  private lastHatFollow: number = 0;
  private lastRigScale: number = -1;
  private pose: PetPose = new PetPose();
  private nativePoses: Map<string, NativePose> = new Map();
  private cancelReady: () => void = () => {};
  private albumInFlight: boolean = false;
  private lastWiggles: Map<PetStageTarget, number> = new Map();

  aboutToAppear(): void {
    this.failed = false;
    this.fallbackUnavailable = false;
    this.appeared = true;
    this.retargetBeachMotion(false);
    this.engine.setOpen(this.expanded);
    this.fallbackMotionUntil=this.expanded?Date.now()+900:0;
    this.onFocusChanged();
    this.onStageControl();
  }

  aboutToDisappear(): void {
    this.appeared = false;
    this.loadStarted = false;
    ++this.generation;
    this.pauseStage();
    this.releaseScene();
    clearTimeout(this.fallbackTimer);
    this.fallbackTimer = -1;
    this.fallbackLoading = false;
    this.fallbackDrawing = false;
    this.fallbackDirty = false;
    this.fallbackKey = '';
    this.fallbackPhotoUri = '';
    this.fallbackRenderer = null;
    this.fallbackFrame?.release().catch(() => {});
    this.fallbackFrame = null;
  }

  private onStageControl(): void {
    if (!this.isStageActive()) {
      this.pauseStage();
      if (this.camera) this.camera.enabled = false;
      return;
    }
    if (this.failed) {
      this.requestFallback();
      return;
    }
    if (!this.loadStarted) {
      this.loadStarted = true;
      if (!canIUse('SystemCapability.ArkUi.Graphics3D')) {
        this.failed = true;
        this.requestFallback();
        return;
      }
      this.loadScene(++this.generation);
    }
    if (this.camera && !this.camera.enabled) {
      this.camera.enabled = true;
      this.syncScene();
    }
    if (!this.canAnimate()) this.pauseStage();
    else this.startMotion();
  }

  private onOpenChanged(): void {
    this.interactionSession++;
    this.raycastPending = false;
    this.engine.setOpen(this.expanded);
    this.fallbackMotionUntil=this.expanded?Date.now()+900:0;
    this.onFocusChanged();
    if (this.failed) this.requestFallback();
    this.onStageControl();
  }

  private isStageActive(): boolean {
    return this.appeared && !this.stagePaused;
  }

  private canAnimate(): boolean {
    return this.isStageActive() && !this.stageFrozen && !this.sharePose;
  }

  private onSharePoseChanged(): void {
    if (!this.appeared) return;
    if (this.sharePose) {
      this.engine.pause();
      if (this.nativeReady) {
        this.pose = this.engine.sampleStaticState(this.sharePose as PetReaction | 'sleep');
        this.applyNativePose(this.engine.sampleFlight());
        this.ownedScene?.renderFrame?.();
      }
      return;
    }
    this.onStageControl();
  }

  private pauseStage(): void {
    this.engine.pause();
    this.retargetBeachMotion(false);
    this.lightingActive = false;
    if (this.lightingTimer >= 0) clearInterval(this.lightingTimer);
    this.lightingTimer = -1;
    if (this.fallbackTimer >= 0) clearTimeout(this.fallbackTimer);
    this.fallbackTimer = -1;
  }

  private startMotion(): void {
    if (!this.canAnimate() || !this.nativeReady) return;
    this.engine.start((): void => {
      if (!this.canAnimate()) return;
      const flight = this.engine.sampleFlight();
      if (this.nativeReady) {
        this.pose = this.engine.sample(this.showVinyl && flight.progress === 1, flight.progress === 1);
        this.applyNativePose(flight);
      }
      if (this.lastProgress !== flight.progress) {
        this.lastProgress = flight.progress;
        this.onSpringProgress(flight.progress);
      }
    });
  }

  private notifyNativeReady(): void {
    this.cancelReady();
    this.cancelReady = nextPetFrame((): void => {
      if (!this.appeared || !this.renderScene) return;
      this.nativeReady = true;
      if (this.isStageActive()) this.applyNativePose();
      this.startMotion();
    });
  }

  private releaseScene(): void {
    this.cancelReady();
    this.nativeReady = false;
    this.appliedAppearance = '';
    this.appliedSurface = '';
    this.appliedFraming = -1;
    this.cameraApplied = false;
    this.appliedCamX = 0;
    this.appliedCamY = 0;
    this.appliedCamZ = 0;
    this.appliedCamPitch = 0;
    this.appliedCamYaw = 0;
    this.lightingActive = false;
    this.boundFrameEmissive = null;
    this.boundAlbumEmissive = null;
    this.activeShot = null;
    this.frameMaterial = null;
    this.frameTexture = null;
    this.defaultFrameTexture = null;
    this.frameTextureUri = '';
    ++this.frameRequest;
    this.lampRequested = false;
    this.materialRequested.clear();
    this.loadedAlbum = null;
    this.loadedAlbumUri = '';
    this.lastRoomProgress = -1;
    this.faceRig = new PetFaceRig();
    this.lastRigTall = -1;
    this.lastRigBase = -1;
    this.homeOrigin=undefined;
    this.flexHat = undefined;
    this.lastRigScale = -1;
    this.nativePoses.clear();
    this.lastWiggles.clear();
    this.raycastPending = false;
    this.albumInFlight = false;
    this.nightLevel = -1;
    this.roomLightBlend = -1;
    const scene = this.ownedScene;
    this.ownedScene = null;
    this.renderScene = null;
    this.albumMaterial = undefined;
    this.musicNoteMaterials = [];
    this.defaultAlbumArt = null;
    this.preparedAlbumUri = '';
    ++this.albumRequest;
    this.camera = null;
    this.keyLight = null;
    this.fillLight = null;
    this.movedBeachVariant='';
    this.lampLight = null;
    this.wallLight = null;
    this.outdoorLampKey='';
    this.lampBulb = null;
    this.windowGlass = null;
    this.nodes.clear();
    this.materials.clear();
    this.textures.clear();
    scene?.destroy();
  }

  private collectNodes(node: Node): void {
    this.nodes.set(node.name, node);
    const children = node.children;
    for (let i: number = 0; i < children.count(); ++i) {
      const child = children.get(i);
      if (child) this.collectNodes(child);
    }
  }

  private async loadTexture(scene: Scene, id: string, uri: Resource): Promise<void> {
    try {
      const image = await scene.getResourceFactory().createImage({ name: 'Xiaotie_' + id, uri: uri });
      if (this.ownedScene === scene) this.textures.set(id, image);
      else image.destroy();
    } catch (_) {
      // A missing texture should not hide the room or the pet.
    }
  }

  private async loadScene(generation: number): Promise<void> {
    try {
      const scene = await Scene.load($rawfile('pet3d/xiaotie_space.glb'));
      if (generation !== this.generation) {
        scene.destroy();
        return;
      }
      this.ownedScene = scene;
      for (const clip of scene.animations) {
        clip.stop();
        clip.enabled = false;
      }
      const root = scene.root;
      if (!root) throw new Error('Missing native pet scene root');
      this.collectNodes(root);
      if (!this.nodes.has('Room_Base') || !this.nodes.has('Pet_Rig') || !this.nodes.has('Body_Orb')) {
        throw new Error('Incomplete native pet scene');
      }
      const rf = scene.getResourceFactory();
      const embedded = this.nodes.get('Camera_Isometric');
      if (embedded?.nodeType === NodeType.CAMERA) (embedded as Camera).enabled = false;
      const camera = await rf.createCamera({ name: 'Xiaotie_StudioCam' });
      if (this.ownedScene !== scene) return;
      this.camera = camera;
      camera.nearPlane = 0.1;
      camera.farPlane = 30;
      this.updateFraming();
      try {
        // The room uses projected contact masks, not a second shadow pass for every draw.
        camera.renderingPipeline = RenderingPipelineType.FORWARD;
        camera.msaa = true;
      } catch (_) {}
      camera.clearColor = { r: 0, g: 0, b: 0, a: 0 };
      try {
        camera.postProcess = { vignette: { roundness: .5, intensity: 0 }, colorFringe: { intensity: 0 } };
      } catch (_) {}
      camera.enabled = this.isStageActive();
      try {
        scene.environment.backgroundType = EnvironmentBackgroundType.BACKGROUND_NONE;
      } catch (_) {}

      const key = await rf.createLight({ name: 'Xiaotie_WarmKey' }, LightType.DIRECTIONAL);
      if (this.ownedScene !== scene) return;
      key.rotation = lightRotation(-33, -152);
      key.color = { r: 1, g: 0.91, b: 0.82, a: 1 };
      key.enabled = true;
      key.shadowEnabled = false;
      this.keyLight = key;
      const fill = await rf.createLight({ name: 'Xiaotie_Fill' }, LightType.DIRECTIONAL);
      if (this.ownedScene !== scene) return;
      fill.rotation = lightRotation(-12, -40);
      fill.color = { r: 0.86, g: 0.91, b: 1, a: 1 };
      this.fillLight = fill;
      fill.enabled = true;

      const glass = this.nodes.get('Window_Pane');
      if (glass?.nodeType === NodeType.GEOMETRY) {
        const material = (glass as Geometry).mesh.subMeshes[0]?.material;
        if (material?.materialType === MaterialType.METALLIC_ROUGHNESS) {
          this.windowGlass = material as MetallicRoughnessMaterial;
        }
      }
      const lampBulb = this.nodes.get('Lamp_Bulb');
      if (lampBulb?.nodeType === NodeType.GEOMETRY) {
        const bulbMaterial = (lampBulb as Geometry).mesh.subMeshes[0]?.material;
        if (bulbMaterial?.materialType === MaterialType.METALLIC_ROUGHNESS) {
          this.lampBulb = bulbMaterial as MetallicRoughnessMaterial;
        }
      }
      for (const name of BODY_NAMES) {
        const body = this.nodes.get(name);
        if (!body || body.nodeType !== NodeType.GEOMETRY) continue;
        for (const subMesh of (body as Geometry).mesh.subMeshes) {
          const material = subMesh.material;
          if (material.name === 'Mat_PetBody' && material.materialType === MaterialType.METALLIC_ROUGHNESS) {
            const pbr = material as MetallicRoughnessMaterial;
            this.materials.add(pbr);
            const clay = pbr.baseColor.image;
            const normal = pbr.normal.image;
            if (clay) this.textures.set('clay', clay);
            if (normal) this.textures.set('norm-clay', normal);
          }
        }
      }

      const picture = this.nodes.get('Room_FramePhoto');
      if (picture?.nodeType === NodeType.GEOMETRY) {
        const material = (picture as Geometry).mesh.subMeshes[0]?.material;
        if (material?.materialType === MaterialType.METALLIC_ROUGHNESS) {
          this.frameMaterial = material as MetallicRoughnessMaterial;
          picture.scale = UNIT_SCALE;
          this.defaultFrameTexture = this.frameMaterial.baseColor.image;
        }
      }

      const album = this.nodes.get('Decor_AlbumFloat');
      if (album?.nodeType === NodeType.GEOMETRY) {
        for (const subMesh of (album as Geometry).mesh.subMeshes) {
          const material = subMesh.material;
          if (material.name === 'Mat_AlbumArt' && material.materialType === MaterialType.METALLIC_ROUGHNESS) {
            this.albumMaterial = material as MetallicRoughnessMaterial;
            this.defaultAlbumArt = this.albumMaterial.baseColor.image;
            this.bindAlbumArt(this.defaultAlbumArt);
            break;
          }
        }
      }
      const noteNode = this.nodes.get('Decor_MusicNote');
      if (noteNode?.nodeType === NodeType.GEOMETRY) {
        for (const subMesh of (noteNode as Geometry).mesh.subMeshes) {
          const material = subMesh.material;
          if (material.materialType === MaterialType.METALLIC_ROUGHNESS) {
            this.musicNoteMaterials.push(material as MetallicRoughnessMaterial);
          }
        }
      }

      for (const name of ['Room_Base', 'Pet_Rig', 'Decor_Lamp', 'Decor_Vinyl', 'Decor_Plant',
        'Decor_MusicNote', 'Decor_AlbumFloat', 'Room_Beach_Day_CastleFlag', 'Room_Beach_Night_CastleFlag']) {
        const node = this.nodes.get(name);
        if (node) this.nativePoses.set(name, new NativePose(node));
      }
      // Set the initial room visibility before binding the scene, including when hidden.
      this.setVisible('Decor_MusicNote', false);
      this.setVisible('Decor_AlbumFloat', false);
      this.syncScene();
      this.renderScene = scene;
      this.updateFramePhoto();
      this.prepareLamp();
      this.prepareAlbum();
      this.startMotion();
    } catch (err) {
      console.error('[PetStage3D] loadScene failed: ' + String(err));
      if (generation !== this.generation) return;
      this.releaseScene();
      this.failed = true;
      this.onStageControl();
    }
  }

  private requestFallback(): void {
    if (!this.isStageActive() || this.fallbackUnavailable) return;
    if (this.fallbackDrawing) {
      this.fallbackDirty = true;
      return;
    }
    if (this.fallbackTimer >= 0) return;
    if (!this.fallbackRenderer) {
      if (!this.fallbackLoading) this.loadFallback();
      return;
    }
    this.fallbackTimer = setTimeout((): void => {
      this.fallbackTimer = -1;
      this.drawFallback();
    }, this.expanded && this.fallbackRoom ? 90 : 16);
  }

  private async loadFallback(): Promise<void> {
    const resources = this.getUIContext().getHostContext()?.resourceManager;
    if (!resources) {
      this.fallbackUnavailable = true;
      return;
    }
    this.fallbackLoading = true;
    const generation = this.generation;
    try {
      const renderer = await PetSoftware3D.load(resources);
      if (generation !== this.generation) return;
      this.fallbackRenderer = renderer;
      this.requestFallback();
    } catch (_) {
      if (generation === this.generation) this.fallbackUnavailable = true;
    } finally {
      if (generation === this.generation) this.fallbackLoading = false;
    }
  }

  private async drawFallback(): Promise<void> {
    const renderer = this.fallbackRenderer;
    const now=Date.now();
    if (!renderer || !this.isStageActive() || this.viewportW <= 0 || this.viewportH <= 0) return;
    const state: PetSoftwareState = {
      species: this.species, materialId: this.materialId, color: petStageSwatch(this.paletteId).color,
      hat: this.hat, eyewear: this.eyewear, showLamp: this.showLamp, showPlant: this.showPlant,
      showVinyl: this.showVinyl, world:this.world, worldDecor:this.worldDecor,beachPlay:this.beachPlay, beachLidT:this.beachLid.sample(now), beachFlagT:this.beachFlag.sample(now), showRoomDetails: this.showRoomDetails, focus: this.focus, lampOn: this.lampOn, darkMode: this.darkMode
    };
    const room = this.expanded;
    const key = [this.species, this.paletteId, this.materialId, this.hat, this.eyewear,
      room ? [this.viewportW, this.viewportH, this.showLamp, this.showPlant,
        this.showVinyl, this.showRoomDetails, this.lampOn, this.darkMode, this.world, this.worldDecor, this.beachPlay, this.focus, this.framePhotoUri].join(':') : 'home'].join(':');
    if (key === this.fallbackKey && !room) return;
    this.fallbackDrawing = true;
    try {
      if (room && this.fallbackPhotoUri!==this.framePhotoUri) {
        const uri=this.framePhotoUri;
        await renderer.setFramePhoto(uri);
        this.fallbackPhotoUri=uri;
      }
      if (this.fallbackRenderer !== renderer || !this.isStageActive() || this.expanded !== room || this.fallbackDirty) return;
      const previous = this.fallbackFrame;
      hiTraceMeter.startTrace('Fridge.PetStage.SoftwareFrame',0);
      try{
        this.fallbackFrame = room ? renderer.render(state, this.engine.sampleFallback(this.showVinyl), this.viewportW, this.viewportH) :
          renderer.portrait(state, 256).pixelMap;
      }finally{hiTraceMeter.finishTrace('Fridge.PetStage.SoftwareFrame',0);}
      if (previous) setTimeout((): void => { previous.release().catch(() => {}); }, 260);
      this.onSpringProgress(room ? 1 : 0);
      this.fallbackRoom = room;
      this.fallbackKey = key;
    } catch (_) {
      if (this.fallbackRenderer === renderer) {
        this.fallbackUnavailable = true;
        this.fallbackFrame = null;
      }
    } finally {
      if (this.fallbackRenderer === renderer) {
        this.fallbackDrawing = false;
        if (this.fallbackDirty || (this.expanded && !this.fallbackUnavailable && Date.now()<this.fallbackMotionUntil)) {
          this.fallbackDirty = false;
          this.requestFallback();
        }
      }
    }
  }

  private setVisible(name: string, visible: boolean): void {
    const node = this.nodes.get(name);
    if (node && node.visible !== visible) node.visible = visible;
  }

  private fitAccessories(body: string): void {
    // These offsets are the per-form mounting points from the GLB's Pet_Rig extras.
    const pebble: boolean = body === 'Body_Pebble';
    const star = body === 'Body_Star';
    const delta: number = pebble ? -0.1915 : (star ? .10 : 0);
    for (let side: number = -1; side <= 1; side += 2) {
      const eye = this.nodes.get(side < 0 ? 'Eye_L' : 'Eye_R');
      if (!eye) continue;
      eye.position = { x: side * 0.16, y: 0.077, z: pebble ? 0.435761 : (star ? .437 : 0.483744) };
      eye.rotation = pebble ? { x: -0.257271, y: side * 0.136616, z: side * 0.036768, w: 0.955927 } :
        { x: -0.073316, y: side * 0.157093, z: side * 0.011695, w: 0.984789 };
    }
    for (let i = 2; i < PET_FACE_NODES.length; ++i) {
      const node = this.nodes.get(PET_FACE_NODES[i]);
      if (!node) continue;
      const eye = this.nodes.get(PET_FACE_NODES[i % 2]);
      if (eye) { node.position = eye.position; node.rotation = eye.rotation; }
    }
    const starLift = star ? 0.038 : 0;
    const sprout = this.nodes.get('Hat_Sprout');
    if (sprout) sprout.position = { x: 0, y: delta + starLift + 0.014, z: 0 };
    const beret = this.nodes.get('Hat_Beret');
    if (beret) beret.position = { x: 0.018, y: 0.506 + delta + starLift, z: 0 };
    const crown = this.nodes.get('Hat_Crown');
    if (crown) crown.position = { x: 0, y: 0.520 + delta + starLift, z: 0 };
    const ribbon = this.nodes.get('Hat_Ribbon');
    if (ribbon) ribbon.position = { x: 0.18, y: 0.468 + delta + starLift, z: 0.21 };
    const halo = this.nodes.get('Hat_Halo');
    if (halo) halo.position = { x: 0, y: 0.61 + delta + starLift, z: 0 };
    const bunny = this.nodes.get('Hat_Bunny');
    if (bunny) bunny.position = { x: 0, y: 0.504 + delta + starLift, z: 0.018 };
    const headphones = this.nodes.get('Hat_Headphones');
    if (headphones) headphones.scale = { x: pebble ? 1.11 : (star ? 1.16 : 1), y: pebble ? 0.675973 : (star ? 1.17 : 1), z: 1 };

    for (const name of ['Wear_Round', 'Wear_Shades', 'Wear_Stars']) {
      const node = this.nodes.get(name);
      if (!node) continue;
      const cheeks = name === 'Wear_Stars';
      node.scale = UNIT_SCALE;
      node.position = { x: 0, y: cheeks ? -0.047 : 0.077,
        z: cheeks ? 0.449 : (pebble ? 0.485 : (star ? .474 : 0.511)) };
      node.visible = (name === 'Wear_Round' && this.eyewear === 'round-glasses') ||
        (name === 'Wear_Shades' && this.eyewear === 'shades') ||
        (name === 'Wear_Stars' && this.eyewear === 'blush-star');
    }
  }

  private loadSurface(scene: Scene, id: string): void {
    if (this.textures.has(id) || this.materialRequested.has(id)) return;
    this.materialRequested.add(id);
    const color: Resource = id === 'felt' ? $rawfile('pet3d/tex_felt.jpg') :
      (id === 'ceramic' ? $rawfile('pet3d/tex_ceramic.jpg') : $rawfile('pet3d/tex_clay.jpg'));
    const normal: Resource = id === 'felt' ? $rawfile('pet3d/norm_felt.jpg') :
      (id === 'ceramic' ? $rawfile('pet3d/norm_ceramic.jpg') : $rawfile('pet3d/norm_clay.jpg'));
    Promise.all([this.loadTexture(scene, id, color), this.loadTexture(scene, 'norm-' + id, normal)])
      .then((): void => {
        if (scene !== this.ownedScene) return;
        this.materialRequested.delete(id);
        if (this.materialId === id && this.textures.has(id)) this.syncScene();
      });
  }

  private syncWorldDecor(): void {
    if(this.failed)this.requestFallback();
    else if(this.isStageActive()&&this.ownedScene)this.applyLighting(Math.max(0,this.nightLevel));
  }

  private retargetBeachMotion(animated:boolean):void {
    const now=Date.now();
    this.beachLid.retarget(petWorldHas(this.beachPlay,PET_BEACH_OPEN),now,animated);
    this.beachFlag.retarget(petWorldHas(this.beachPlay,PET_BEACH_FLAG),now,animated);
  }

  private syncBeachPlay():void {
    this.retargetBeachMotion(this.expanded&&this.world==='beach'&&this.canAnimate());
    if(this.failed){this.fallbackMotionUntil=Date.now()+1000;this.requestFallback();return;}
    if(this.isStageActive()&&this.world==='beach')this.applyBeachPlay(petWorldNode('beach',this.nightLevel>=.5));
  }

  private applyBeachPlay(variant:string):void {
    const castle=petWorldHas(this.beachPlay,PET_BEACH_CASTLE);
    const chest=petWorldHas(this.beachPlay,PET_BEACH_CHEST);
    this.setVisible(variant+'_Castle',castle);
    this.setVisible(variant+'_CastleFlag',castle);
    this.setVisible(variant+'_Chest',chest);
    this.setVisible(variant+'_ChestLid',chest);
    this.updateBeachMotion(variant);
  }

  private updateBeachMotion(variant:string):void {
    const now=Date.now();
    const flagT=this.beachFlag.sample(now),lidT=this.beachLid.sample(now);
    const newVariant=variant!==this.movedBeachVariant;
    if(newVariant||lidT!==this.movedLid){
      const lid=this.nodes.get(variant+'_ChestLid');
      if(lid){
        const angle=beachLidHalfAngle(lidT);
        lid.rotation={x:Math.sin(angle),y:0,z:0,w:Math.cos(angle)};
        this.movedLid=lidT;
      }
    }
    if(newVariant||flagT!==this.movedFlag){
      const flag=this.nodes.get(variant+'_CastleFlag');
      const base=this.nativePoses.get(variant+'_CastleFlag');
      if(flag&&base){
        flag.position={x:base.position.x,y:base.position.y+beachFlagOffset(flagT),z:base.position.z};
        this.movedFlag=flagT;
      }
    }
    this.movedBeachVariant=variant;
  }

  private syncWorld():void {
    this.retargetBeachMotion(false);
    this.onFocusChanged();
    this.syncScene();
  }

  private syncScene(): void {
    if (this.failed) this.requestFallback();
    const scene = this.ownedScene;
    if (!this.isStageActive() || !scene) return;
    const body = petBodyMesh(this.species);
    const appearance = body + ':' + this.hat + ':' + this.eyewear;
    if (appearance !== this.appliedAppearance) {
      this.appliedAppearance = appearance;
      this.cachedBody = body;
      this.flexHat=this.nodes.get(petFlexHat(this.hat));
      this.lastHatFollow=0;
      for (const name of BODY_NAMES) {
        const node = this.nodes.get(name);
        if (node) {
          node.scale = UNIT_SCALE;
          node.visible = name === body;
        }
      }
      for (const name of ['Sprout', 'Beret', 'Headphones', 'Crown', 'Ribbon', 'Halo', 'Bunny']) {
        const node = this.nodes.get('Hat_' + name);
        if (node) {
          node.scale = UNIT_SCALE;
          node.visible = name.toLowerCase() === this.hat;
        }
      }
      this.fitAccessories(body);
    }
    this.setVisible('Decor_Lamp', this.showLamp);
    this.setVisible('Decor_Plant', this.showPlant);
    this.setVisible('Decor_Vinyl', this.showVinyl);
    if (!this.showVinyl) {
      this.setVisible('Decor_MusicNote', false);
      this.setVisible('Decor_AlbumFloat', false);
    }
    this.setVisible('Room_Details', this.showRoomDetails);
    const contact = this.nodes.get('Shadow_Pet');
    if (contact) contact.position = { x: 0, y: this.world!=='room'?.0215:(this.showRoomDetails ? .0305 : .002), z: .12 };
    this.syncLighting();
    this.loadSurface(scene, this.materialId);
    const id = this.textures.has(this.materialId) && !this.materialRequested.has(this.materialId) ? this.materialId : 'clay';
    const surface = id + ':' + this.paletteId + ':' + (this.textures.has('clay') ? '1' : '0');
    if (surface !== this.appliedSurface) {
      this.appliedSurface = surface;
      const texture = this.textures.get(id);
      const normal = this.textures.get('norm-' + id) ?? this.textures.get('norm-clay');
      const factor = paletteFactor(this.paletteId);
      this.materials.forEach((material: MetallicRoughnessMaterial): void => {
        const roughness = id === 'felt' ? .93 : (id === 'ceramic' ? .49 : .61);
        const pbr = material.material;
        const pbrFactor = pbr.factor;
        pbr.factor = { x: pbrFactor.x, y: roughness, z: 0, w: pbrFactor.w };
        const base = material.baseColor;
        if (texture) base.image = texture;
        base.factor = factor;
        if (normal) {
          const relief = material.normal;
          relief.image = normal;
          relief.factor = { x: petNormalScale(id), y: 0, z: 0, w: 0 };
        }
      });
    }
    if (!this.nativeReady || !this.canAnimate()) this.applyNativePose();
  }

  private async prepareLamp(): Promise<void> {
    const scene = this.ownedScene;
    if (!scene || this.lampRequested) return;
    this.lampRequested = true;
    try {
      const rf = scene.getResourceFactory();
      const light = await rf.createLight({ name: 'Xiaotie_ReadingLamp' }, LightType.SPOT);
      if (this.ownedScene !== scene) return;
      this.lampLight = light as SpotLight;
      light.position = { x: -0.95, y: 0.58, z: 0.50 };
      light.rotation = lightRotation(-48, -52);
      light.color = { r: 1, g: 0.74, b: 0.44, a: 1 };
      light.intensity = 0;
      light.shadowEnabled = false;
      this.lampLight.innerAngle = 0.38;
      this.lampLight.outerAngle = 1.28;
      const wall = await rf.createLight({ name: 'Xiaotie_WallAccent' }, LightType.SPOT);
      if (this.ownedScene !== scene) return;
      this.wallLight = wall as SpotLight;
      wall.position = { x: 0.35, y: 2.05, z: 0.45 };
      wall.rotation = lightRotation(-28, 165);
      wall.color = { r: 1, g: 0.86, b: 0.68, a: 1 };
      wall.intensity = 0;
      wall.shadowEnabled = false;
      this.wallLight.innerAngle = 0.58;
      this.wallLight.outerAngle = 1.38;
      this.applyLighting(Math.max(0, this.nightLevel));
      if (this.isStageActive()) scene.renderFrame?.();
    } catch (_) {
      // The switch still controls the bulb and ambient lighting on older runtimes.
    }
  }

  private syncLighting(): void {
    if (this.lightingTimer >= 0) clearInterval(this.lightingTimer);
    this.lightingTimer = -1;
    const target = this.darkMode ? 1 : 0;
    if (this.stageFrozen || this.nightLevel < 0 || this.nightLevel === target || !this.canAnimate()) {
      this.lightingActive = false;
      this.applyLighting(target);
      return;
    }
    // Drive day/night lighting interpolation synchronously inside the DisplaySync frame tick.
    this.lightingFrom = this.nightLevel;
    this.lightingTarget = target;
    this.lightingStartMs = Date.now();
    this.lightingActive = true;
  }

  private applyLighting(night: number): void {
    this.nightLevel = night;
    const blend = Math.max(0, this.roomLightBlend);
    const variant=petWorldNode(this.world,night>=.5);
    for(const id of PET_WORLD_NODES)this.setVisible(id,id===variant);
    if(this.world!=='room'&&blend>.001){
      const lights=petWorldHas(this.worldDecor,PET_WORLD_LIGHTS);
      const detail=petWorldHas(this.worldDecor,PET_WORLD_DETAIL);
      this.setVisible(variant+'_Lights',lights);
      this.setVisible(variant+'_Glow',night>=.5&&lights&&petWorldHas(this.worldDecor,PET_WORLD_POWER));
      this.setVisible(variant+'_Prop',petWorldHas(this.worldDecor,PET_WORLD_PROP));
      this.setVisible(variant+'_Detail',detail);
      const warm=this.world==='glasshouse';
      if (!warm) {
        this.applyBeachPlay(variant);
        this.setVisible(variant+'_PropShade',night<.5&&petWorldHas(this.worldDecor,PET_WORLD_PROP));
        this.setVisible(variant+'_DetailGlow',night>=.5&&detail);
      }
      this.updateOutdoorLamps(this.nodes.get('Pet_Rig')?.position);
      if(this.ownedScene)try {
        this.ownedScene.environment.indirectDiffuseFactor={x:.56-.24*night,y:.60-.22*night,z:.68-.18*night,w:1};
        this.ownedScene.environment.indirectSpecularFactor={x:.27-.09*night,y:.31-.09*night,z:.37-.08*night,w:1};
      }catch(_){}
      if(this.keyLight){
        this.keyLight.rotation=lightRotation(-39,warm?-87:-103);
        this.keyLight.color={r:1-(warm?.08:.29)*night,g:.96-.09*night,b:.87+.13*night,a:1};
        this.keyLight.intensity=2.65-1.68*night;
      }
      if(this.fillLight){
        this.fillLight.enabled=true;this.fillLight.rotation=lightRotation(-17,31);
        this.fillLight.color=warm?{r:1,g:.79,b:.56,a:1}:{r:.66,g:.82,b:1,a:1};
        this.fillLight.intensity=.52+.17*night;
      }
      return;
    }
    this.outdoorLampKey='';
    const light = this.showLamp && this.lampOn;
    const day = (1-night)*blend;
    const evening = night*blend;
    const lit = light ? evening : 0;
    this.setVisible('Baked_Daylight', blend > .80 && this.showRoomDetails && night < .5);
    this.setVisible('Baked_LampPool', blend > .80 && light && night >= .5);
    this.setVisible('Night_PhotoLight', blend > .80 && this.showRoomDetails && night >= .5);
    this.setVisible('Night_RecordLight', blend > .80 && this.showVinyl && night >= .5);
    if (this.windowGlass) {
      this.windowGlass.baseColor.factor = { x: 1 - .87 * night, y: 1 - .82 * night, z: 1 - .73 * night, w: 1 };
      this.windowGlass.emissive.factor = { x: .21*day, y: .20*day, z: .18*day, w: 1 };
    }
    const scene = this.ownedScene;
    if (scene) {
      try {
        scene.environment.indirectDiffuseFactor = { x: .63*(1-blend)+.39*day+.045*evening+.12*lit,
          y: .65*(1-blend)+.40*day+.051*evening+.08*lit,
          z: .71*(1-blend)+.42*day+.070*evening+.035*lit, w: 1 };
        scene.environment.indirectSpecularFactor = { x: .41-.21*day-.33*evening, y: .44-.23*day-.36*evening,
          z: .47-.25*day-.39*evening, w: 1 };
      } catch (_) {}
    }
    if (this.lampLight) {
      this.lampLight.color = { r: 1, g: .74, b: .44, a: 1 };
      this.lampLight.innerAngle=.38;this.lampLight.outerAngle=1.28;
      this.lampLight.position={x:-.95,y:.58,z:.50};this.lampLight.rotation=lightRotation(-48,-52);
      this.lampLight.enabled = light && blend > .06;
      this.lampLight.intensity = light ? .45 * day + 2.85 * evening : 0;
    }
    if (this.wallLight) {
      this.wallLight.color = { r: 1, g: .86, b: .68, a: 1 };
      this.wallLight.innerAngle=.58;this.wallLight.outerAngle=1.38;
      this.wallLight.position={x:.35,y:2.05,z:.45};this.wallLight.rotation=lightRotation(-28,165);
      this.wallLight.enabled = blend > .06 && (this.showVinyl || this.showRoomDetails);
      this.wallLight.intensity = .55 * day + 1.65 * evening + .45 * lit;
    }
    if (this.lampBulb) this.lampBulb.emissive.factor = light ? { x: blend, y: .61*blend, z: .26*blend, w: 1 } :
      { x: 0, y: 0, z: 0, w: 1 };
    if (this.frameMaterial) {
      const photoGlow = this.showRoomDetails ? (.16 * day + .68 * evening) : 0;
      const frameImg = this.frameMaterial.baseColor.image;
      if (frameImg !== this.boundFrameEmissive) {
        this.frameMaterial.emissive.image = frameImg;
        this.boundFrameEmissive = frameImg;
      }
      this.frameMaterial.emissive.factor = { x: photoGlow, y: photoGlow * .97, z: photoGlow * .91, w: 1 };
    }
    if (this.albumMaterial) {
      const albumGlow = this.showVinyl ? (.16 * day + .96 * evening) : 0;
      const albumImg = this.albumMaterial.baseColor.image;
      if (albumImg !== this.boundAlbumEmissive) {
        this.albumMaterial.emissive.image = albumImg;
        this.boundAlbumEmissive = albumImg;
      }
      this.albumMaterial.emissive.factor = { x: albumGlow, y: albumGlow, z: albumGlow, w: 1 };
    }
    if (this.musicNoteMaterials.length > 0) {
      const noteGlow = this.showVinyl ? (.10 * day + .88 * evening) : 0;
      for (const noteMat of this.musicNoteMaterials) {
        const c = noteMat.baseColor.factor;
        noteMat.emissive.factor = { x: noteGlow * Math.max(.45, c.x), y: noteGlow * Math.max(.45, c.y), z: noteGlow * Math.max(.45, c.z), w: 1 };
      }
    }
    if (this.keyLight) {
      const window = this.showRoomDetails ? day : .25*day;
      // The rim and cheek highlight come from the same side as the floor gobo.
      this.keyLight.rotation = lightRotation(-29 + 4*blend, 31 - 131*blend);
      this.keyLight.intensity = (1.55-.26*night)*(1-blend) + 4.55*window;
      this.keyLight.color = { r: 1-.17*night*(1-blend), g: .94-.07*night*(1-blend), b: .82+.18*night*(1-blend), a: 1 };
    }
    if (this.fillLight) {
      this.fillLight.enabled = blend > .01;
      this.fillLight.rotation = lightRotation(-6, -28);
      this.fillLight.color = { r: 1, g: .86-.10*night, b: .68-.16*night, a: 1 };
      this.fillLight.intensity = .62*day + .28*evening + .22*lit;
    }
  }

  private updateOutdoorLamps(pet?:Vec3):void {
    if (!this.lampLight || !this.wallLight) return;
    const power=this.expanded&&this.roomLightBlend>.90&&this.nightLevel>=.5&&
      petWorldHas(this.worldDecor,PET_WORLD_LIGHTS)&&petWorldHas(this.worldDecor,PET_WORLD_POWER);
    if (!power || !pet) {
      if (this.lampLight.enabled) this.lampLight.enabled=false;
      if (this.wallLight.enabled) this.wallLight.enabled=false;
      this.outdoorLampKey='';
      return;
    }
    // The scenery uses glTF unlit bakes. Only the character receives these
    // two inexpensive, shadowless lights, using the closest pair of fixtures.
    const key=this.world+':'+Math.round(pet.x*32)+':'+Math.round(pet.y*32)+':'+Math.round(pet.z*32);
    if (key===this.outdoorLampKey) return;
    this.outdoorLampKey=key;
    const ids=petWorldLightFixtures(this.world);
    const variant=petWorldNode(this.world,true);
    this.aimOutdoorLamp(this.lampLight,this.nodes.get(variant+'_Fixture'+ids[0].toString()),pet,true);
    this.aimOutdoorLamp(this.wallLight,this.nodes.get(variant+'_Fixture'+ids[1].toString()),pet,false);
  }

  private aimOutdoorLamp(light:SpotLight,fixture:Node|undefined,pet:Vec3,primary:boolean):void {
    if (!fixture) {light.enabled=false;return;}
    const pos=fixture.position;
    const dx=pet.x-pos.x,dy=pet.y+.44-pos.y,dz=pet.z-pos.z;
    const deg=180/Math.PI;
    light.position=pos;
    light.rotation=lightRotation(Math.atan2(dy,Math.hypot(dx,dz))*deg,Math.atan2(-dx,-dz)*deg);
    light.color={r:1,g:primary?.60:.73,b:primary?.28:.37,a:1};
    light.intensity=primary?1.55:1.27;
    light.innerAngle=.42;
    light.outerAngle=1.28;
    light.enabled=true;
  }

  private onActionTrigger(): void {
    if(this.actionTriggerSeq<=0)return;
    this.engine.triggerReaction(this.actionTriggerKind);
    if(this.failed){this.fallbackMotionUntil=Date.now()+2800;this.requestFallback();}

  }

  private onFocusChanged(): void {
    this.focusFrom = this.sampleFocus();
    this.focusTo = petRoomShot(this.expanded ? this.focus : '',this.world);
    this.focusSince = Date.now();
    if (this.failed) this.requestFallback();
  }

  private sampleFocus(): PetCameraShot {
    const t = easePose((Date.now() - this.focusSince) / PET_CAMERA_DURATION);
    return mixPetShot(this.focusFrom, this.focusTo, t);
  }

  private updateFraming(blend: number = this.engine.sampleFlight().rigBlend): void {
    const camera = this.camera;
    if (!camera) return;
    const aspect = this.viewportW > 0 && this.viewportH > 0 ? this.viewportW / this.viewportH : 1;
    const far = this.expanded && this.world !== 'room' ? PET_OUTDOOR_FAR : 30;
    if (camera.farPlane!==far) camera.farPlane=far;
    const shot = mixPetShot(petHomeShot(), this.sampleFocus(), blend);
    this.activeShot = shot;
    const eye = shot.eye();
    if (!this.cameraApplied || Math.abs(eye[0] - this.appliedCamX) > 1e-5 || Math.abs(eye[1] - this.appliedCamY) > 1e-5 ||
      Math.abs(eye[2] - this.appliedCamZ) > 1e-5 || Math.abs(shot.pitch - this.appliedCamPitch) > 1e-5 ||
      Math.abs(shot.yaw - this.appliedCamYaw) > 1e-5) {
      this.cameraApplied = true;
      this.appliedCamX = eye[0];
      this.appliedCamY = eye[1];
      this.appliedCamZ = eye[2];
      this.appliedCamPitch = shot.pitch;
      this.appliedCamYaw = shot.yaw;
      camera.position = { x: eye[0], y: eye[1], z: eye[2] };
      camera.rotation = this.asQuaternion(poseRotation(shot.pitch, shot.yaw, 0));
    }
    const fov = 2 * Math.atan(Math.tan(shot.halfFov) / Math.min(1, aspect));
    if (Math.abs(fov - this.appliedFraming) > 1e-5) {
      this.appliedFraming = fov;
      camera.fov = fov;
    }
  }

  private async updateFramePhoto(): Promise<void> {
    if (this.failed) {
      this.requestFallback();
      return;
    }
    const scene = this.ownedScene;
    const material = this.frameMaterial;
    const uri = this.framePhotoUri;
    if (!scene || !material || uri === this.frameTextureUri) return;
    const request = ++this.frameRequest;
    let texture: SceneImage | null = null;
    if (uri) {
      try {
        texture = await scene.getResourceFactory().createImage({name: 'Xiaotie_FramedPhoto_' + request, uri: uri});
      } catch (_) {
        // Keep the original print if the selected file can no longer be decoded.
      }
    }
    if (this.ownedScene !== scene || request !== this.frameRequest || uri !== this.framePhotoUri) {
      texture?.destroy();
      return;
    }
    const nextImage = texture ?? this.defaultFrameTexture;
    material.baseColor.image = nextImage;
    material.baseColor.factor = { x: 1, y: 1, z: 1, w: 1 };
    material.emissive.image = nextImage;
    this.frameTexture?.destroy();
    this.frameTexture = texture;
    this.frameTextureUri = uri;
    if (this.isStageActive()) scene.renderFrame?.();
  }

  private unprojectOrigin(camera: Camera, rest: Vec3): Vec3 {
    const aspect = this.viewportW > 0 && this.viewportH > 0 ? this.viewportW / this.viewportH : 1;
    const tanHalf = Math.tan(camera.fov / 2);
    const eye = camera.position;
    const shot = this.activeShot ?? petHomeShot();
    const sinYaw = Math.sin(shot.yaw), cosYaw = Math.cos(shot.yaw);
    const sinPitch = Math.sin(shot.pitch), cosPitch = Math.cos(shot.pitch);
    // Camera backward, right and up axes; intersect the screen ray with the
    // camera-facing plane through the authored Pet_Rig pivot.
    const bx = sinYaw * cosPitch, by = -sinPitch, bz = cosYaw * cosPitch;
    const depth = (eye.x - rest.x) * bx + (eye.y - rest.y) * by + (eye.z - rest.z) * bz;
    const x = (2 * this.originNormX - 1) * aspect * tanHalf * depth;
    const y = (1 - 2 * this.originNormY) * tanHalf * depth;
    return {
      x: eye.x - depth * bx + x * cosYaw + y * sinYaw * sinPitch,
      y: eye.y - depth * by + y * cosPitch,
      z: eye.z - depth * bz - x * sinYaw + y * cosYaw * sinPitch
    };
  }

  private applyNativePose(flight: PetFlight = this.engine.sampleFlight()): void {
    if (this.lightingActive) {
      const t = Math.min(1, (Date.now() - this.lightingStartMs) / 260);
      const nextNight = this.lightingFrom + (this.lightingTarget - this.lightingFrom) * t * t * (3 - 2 * t);
      if (t >= 1) this.lightingActive = false;
      this.applyLighting(nextNight);
    }
    if(this.world==='beach')this.updateBeachMotion(petWorldNode('beach',this.nightLevel>=.5));
    this.updateFraming(flight.rigBlend);
    const lightBlend = Math.round(easePose((flight.progress-.15)/.76)*16)/16;
    if (lightBlend !== this.roomLightBlend) {
      this.roomLightBlend = lightBlend;
      this.applyLighting(Math.max(0,this.nightLevel));
    }

    const p = this.pose;
    const rig = this.nodes.get('Pet_Rig');
    const base = this.nativePoses.get('Pet_Rig');
    if (rig && base) {
      const rest = base.position;
      const blend = flight.rigBlend;
      const camera = this.camera;
      let origin=rest;
      if (blend<1 && camera) {
        if (blend===0 && this.activeShot===petHomeShot()) {
          const viewport=this.viewportW+':'+this.viewportH+':'+this.originNormX+':'+this.originNormY;
          if (!this.homeOrigin || viewport!==this.homeOriginViewport) {
            this.homeOrigin=this.unprojectOrigin(camera,rest);
            this.homeOriginViewport=viewport;
          }
          origin=this.homeOrigin;
        } else origin=this.unprojectOrigin(camera,rest);
      }
      const idleBlend = 0.25 + 0.75 * blend;
      // Arc above the widening floor during the retained gallery-to-room flight.
      const lift = .73 * Math.sin(Math.PI * blend);
      const facing = 1 - blend;
      const bank = Math.sin(Math.PI * blend);
      let homeYaw = CAMERA_YAW;
      if (facing > .0001 && camera) {
        const aspect = this.viewportW > 0 && this.viewportH > 0 ? this.viewportW / this.viewportH : 1;
        homeYaw += Math.atan2((1 - 2*this.originNormX)*aspect*Math.tan(camera.fov/2), 1);
      }
      const q=poseRotation(CAMERA_PITCH*.72*facing + p.pitch*blend, homeYaw*facing + p.yaw*idleBlend,
        .08*facing + p.roll*idleBlend + .09*bank);
      const shape=p.stretch*blend;
      const wide=Math.round((1-.48*shape)*1000)/1000;
      const tall=Math.round((1+shape)*1000)/1000;
      const desired=rest.y-.034+p.y+shape*.53;
      const ground=blend>0?petGroundY(this.cachedBody,q,desired,this.showRoomDetails,wide,tall):desired;
      rig.position = {
        x: origin.x+(rest.x-origin.x)*blend+p.x*idleBlend,
        y: origin.y+(ground-origin.y)*blend+p.y*.25*facing+lift,
        z: origin.z+(rest.z-origin.z)*blend
      };
      if(this.world!=='room'&&this.nightLevel>=.5) this.updateOutdoorLamps(rig.position);
      const scale=this.originScaleRatio+(1-this.originScaleRatio)*blend;
      if (this.lastRigBase!==scale || this.lastRigScale!==wide || this.lastRigTall!==tall) {
        this.lastRigScale=wide; this.lastRigTall=tall; this.lastRigBase=scale;
        rig.scale={x:base.scale.x*scale*wide,y:base.scale.y*scale*tall,z:base.scale.z*scale*wide};
      }
      rig.rotation=this.asQuaternion(q);
      const follow=Math.round(p.follow*blend*500)/500;
      if (this.flexHat && follow!==this.lastHatFollow) {
        this.lastHatFollow=follow;
        this.flexHat.rotation=this.asQuaternion(poseRotation(0,0,follow));
      }
    }
    const room = this.nodes.get('Room_Base');
    const roomBase = this.nativePoses.get('Room_Base');
    if (room && roomBase && this.lastRoomProgress !== flight.progress) {
      this.lastRoomProgress = flight.progress;
      if (room.visible !== flight.roomVisible) room.visible = flight.roomVisible;
      if (flight.roomVisible) {
        const scale = flight.roomScale, s = roomBase.scale, r = roomBase.position;
        room.scale = { x: s.x * scale, y: s.y * scale, z: s.z * scale };
        room.position = { x: r.x, y: r.y + flight.roomLift, z: r.z };
      }
    }
    this.applyFace(p);
    if (!flight.roomVisible && !this.albumInFlight) {
      if (this.isStageActive()) this.ownedScene?.renderFrame?.();
      return;
    }
    const vinyl = this.showVinyl ? p.vinyl : 0;
    if (vinyl > 0 || this.albumInFlight) {
      this.applyVinylProp('Decor_MusicNote', vinyl, 0, p.noteBob, 0);
      this.applyVinylProp('Decor_AlbumFloat', vinyl, -0.45 * vinyl, p.albumBob, 0.65 * vinyl);
    }
    if (vinyl > 0 && !this.albumInFlight) {
      const cover = this.loadedAlbumUri === this.preparedAlbumUri ? this.loadedAlbum : null;
      this.bindAlbumArt(cover ?? this.defaultAlbumArt);
      if (!this.preparedAlbumUri) this.prepareAlbum();
    } else if (vinyl === 0 && this.albumInFlight) {
      this.albumInFlight = false;
      this.bindAlbumArt(this.defaultAlbumArt);
      this.prepareAlbum();
    }
    this.albumInFlight = vinyl > 0;
    this.applyWiggle('lamp', p.lamp);
    this.applyWiggle('plant', p.plant);
    this.applyWiggle('vinyl', p.record);
    this.ownedScene?.renderFrame?.();
  }

  private asQuaternion(q: number[]): Quaternion {
    return { x: q[0], y: q[1], z: q[2], w: q[3] };
  }

  private applyFace(pose: PetPose): void {
    if (!this.faceRig.sample(pose.face, pose.faceAmount, pose.blink, pose.blinkSkew, pose.eyeLead)) return;
    for (let i = 0; i < PET_FACE_NODES.length; ++i) {
      const node = this.nodes.get(PET_FACE_NODES[i]), slot = this.faceRig.slots[i];
      if (!node) continue;
      if (node.visible !== slot.visible) node.visible = slot.visible;
      if (slot.visible) node.scale = { x: slot.x, y: slot.y, z: 1 };
    }
  }

  private applyVinylProp(name: string, scale: number, x: number, y: number, z: number): void {
    const node = this.nodes.get(name), base = this.nativePoses.get(name)?.position;
    if (!node || !base) return;
    const visible = scale > 0.001;
    if (node.visible !== visible) node.visible = visible;
    if (!visible) return;
    node.scale = { x: scale, y: scale, z: scale };
    node.position = { x: base.x + x, y: base.y + y, z: base.z + z };
    if (name === 'Decor_AlbumFloat') node.rotation = this.asQuaternion(poseRotation(0, 0.34 * scale, -0.14 * scale));
  }

  private applyWiggle(target: PetStageTarget, wiggle: number): void {
    if ((this.lastWiggles.get(target) ?? 0) === wiggle) return;
    this.lastWiggles.set(target, wiggle);
    const name = impulseNode(target);
    const node = this.nodes.get(name), base = this.nativePoses.get(name);
    if (!node || !base) return;
    const impulse = petImpulse(target, wiggle);
    node.scale = { x: base.scale.x * impulse.xz, y: base.scale.y * impulse.y, z: base.scale.z * impulse.xz };
    const q = base.rotation, a = Math.sin(impulse.roll / 2), b = Math.cos(impulse.roll / 2);
    node.rotation = { x: q.x * b + q.y * a, y: q.y * b - q.x * a, z: q.z * b + q.w * a, w: q.w * b - q.z * a };
  }

  private targetVisible(target: PetStageTarget): boolean {
    if(this.world!=='room') {
      if (target==='world-light') return petWorldHas(this.worldDecor,PET_WORLD_LIGHTS);
      if (target==='world-prop') return false; // scenery meshes may cover the whole ground
      if (target==='world-detail') return false;
      if (target==='beach-castle') return this.world==='beach'&&petWorldHas(this.beachPlay,PET_BEACH_CASTLE);
      if (target==='beach-chest') return this.world==='beach'&&petWorldHas(this.beachPlay,PET_BEACH_CHEST);
      return target==='pet'||target==='room';
    }
    if (target === 'lamp') return this.showLamp;
    if (target === 'vinyl') return this.showVinyl;
    if (target === 'plant') return this.showPlant;
    if (target === 'frame') return this.showRoomDetails;
    return true;
  }

  private fixtureHit(x:number,y:number): boolean {
    if (this.world==='room'||!this.targetVisible('world-light')) return false;
    const variant=petWorldNode(this.world,this.nightLevel>=.5);
    const anchors:StageAnchor[]=[];
    for (let i=0;i<(this.world==='beach'?4:5);i++) {
      const node=this.nodes.get(variant+'_Fixture'+i.toString());
      if (node) {
        const pos=node.position;
        anchors.push(new StageAnchor('world-light',pos.x,pos.y-.04,pos.z,this.world==='beach'?.068:.125,.14));
      }
    }
    return this.projectedHit(x,y,anchors)==='world-light';
  }

  private beachPlayHit(x:number,y:number):PetStageTarget {
    if(this.world!=='beach')return 'room';
    const variant=petWorldNode('beach',this.nightLevel>=.5);
    const anchors:StageAnchor[]=[];
    const castle=this.nodes.get(variant+'_Castle')?.position;
    const chest=this.nodes.get(variant+'_Chest')?.position;
    if(castle)anchors.push(new StageAnchor('beach-castle',castle.x,castle.y+.04,castle.z,.29,.29));
    if(chest)anchors.push(new StageAnchor('beach-chest',chest.x,chest.y+.065,chest.z,.25,.29));
    return this.projectedHit(x,y,anchors);
  }

  private fallbackHit(x: number, y: number): PetStageTarget {
    return this.projectedHit(x,y,PICK_ANCHORS);
  }

  private projectedHit(x: number, y: number, anchors:StageAnchor[]): PetStageTarget {
    const camera = this.camera;
    const shot = this.activeShot;
    if (!camera || !shot) return 'room';
    const eye = camera.position;
    const sy = Math.sin(shot.yaw), cy = Math.cos(shot.yaw);
    const sp = Math.sin(shot.pitch), cp = Math.cos(shot.pitch);
    const tan = Math.tan(camera.fov / 2);
    const aspect = this.viewportW / this.viewportH;
    for (const anchor of anchors) {
      if (!this.targetVisible(anchor.target)) continue;
      const dx = anchor.x - eye.x, dy = anchor.y - eye.y, dz = anchor.z - eye.z;
      const depth = -(dx * sy * cp - dy * sp + dz * cy * cp);
      if (depth <= .1) continue;
      const h = depth * tan;
      const ax = .5 + (dx * cy - dz * sy) / (2 * h * aspect);
      const ay = .5 - (dx * sy * sp + dy * cp + dz * cy * sp) / (2 * h);
      if (Math.abs(x - ax) <= anchor.halfW / (2 * h * aspect) &&
        Math.abs(y - ay) <= anchor.halfH / (2 * h)) return anchor.target;
    }
    return 'room';
  }

  private async handleTap(event: ClickEvent): Promise<void> {
    if (!this.expanded || !this.canAnimate() || this.viewportW <= 0 || this.viewportH <= 0) return;
    const x = Math.max(0, Math.min(1, event.x / this.viewportW));
    const y = Math.max(0, Math.min(1, event.y / this.viewportH));
    if (this.failed && this.fallbackRenderer && this.fallbackRoom) {
      const target=this.fallbackRenderer.hitTest(x,y,this.viewportW,this.viewportH);
      if(target!=='room'&&this.targetVisible(target))this.dispatchStageTap(target);
      return;
    }
    if (!this.renderScene || this.lastProgress < 0.85 || this.focus) return;
    // The renderer raycasts AABBs. A nearby plant group can overlap a small
    // fixture, so prefer the lamp's tight projected bounds before larger props.
    if (this.nightLevel>=.5&&this.fixtureHit(x,y)) {
      this.onStageTap('world-light');
      return;
    }
    const play=this.beachPlayHit(x,y);
    if(play!=='room'){
      this.onStageTap(play);
      return;
    }
    const generation = this.generation;
    const interaction = this.interactionSession;
    let target: PetStageTarget = 'room';
    const camera = this.camera;
    if (camera&&!this.raycastPending) {
      this.raycastPending=true;
      try {
        const hits = await camera.raycast({ x: x, y: y }, {});
        if (!this.expanded || !this.canAnimate() || generation !== this.generation || interaction !== this.interactionSession || camera !== this.camera) return;
        for (const hit of hits) {
          let node: Node | null = hit.node;
          let visible = true;
          let candidate: PetStageTarget = 'room';
          while (node) {
            if (!node.visible) {
              visible = false;
              break;
            }
            if (candidate === 'room') candidate = petStageTarget(node.name);
            node = node.parent;
          }
          if (!visible || candidate === 'room' || !this.targetVisible(candidate)) continue;
          target = candidate;
          break;
        }
      } catch (_) {
        // Keep the stage interactive on runtimes without raycast support.
      }finally{this.raycastPending=false;}
      if (!this.expanded || !this.canAnimate() || generation !== this.generation || interaction !== this.interactionSession || camera !== this.camera) return;
      if (target === 'room') target = this.fallbackHit(x, y);
    }
    if(target!=='room')this.dispatchStageTap(target);
  }

  private raycastPending:boolean=false;

  private dispatchStageTap(target:PetStageTarget):void {
    this.engine.tap(target);
    if(this.failed){this.fallbackMotionUntil=Date.now()+2800;this.requestFallback();}
    this.onStageTap(target);
  }

  private prepareAlbum(): void {
    const scene = this.ownedScene;
    if (!this.expanded || !this.isStageActive() || !scene || !this.albumMaterial || this.albumCoverUris.length === 0 || this.albumInFlight) return;
    const idx = Math.floor(Math.random() * this.albumCoverUris.length);
    const uri = this.albumCoverUris[idx];
    this.preparedAlbumUri = uri;
    const request = ++this.albumRequest;
    if (uri && uri !== this.loadedAlbumUri) this.loadAlbum(scene, idx, uri, request);
  }

  private async loadAlbum(scene: Scene, idx: number, uri: string, request: number): Promise<void> {
    try {
      const rf = scene.getResourceFactory();
      const cover = await rf.createImage({ name: 'Xiaotie_Album_' + idx, uri: uri });
      if (!cover) return;
      if (this.ownedScene !== scene || !this.isStageActive() || request !== this.albumRequest) {
        cover.destroy();
        return;
      }
      this.loadedAlbum?.destroy();
      this.loadedAlbum = cover;
      this.loadedAlbumUri = uri;
      // Slow loads must not replace a sleeve the user is already looking at.
      if (request === this.albumRequest && this.albumInFlight &&
        this.pose.vinyl < 0.05 && this.albumCoverUris.includes(uri) && this.albumMaterial) {
        this.bindAlbumArt(cover);
      }
    } catch (_) {
      // An unreadable URI leaves the embedded sleeve artwork in place.
    }
  }

  private bindAlbumArt(cover: SceneImage | null): void {
    if (!this.albumMaterial) return;
    const base = this.albumMaterial.baseColor;
    base.image = cover;
    base.factor = { x: 1, y: 1, z: 1, w: 1 };
    this.albumMaterial.emissive.image = cover;
  }

  private stageRenderScale():Dimension {
    // Keep renderWidth/renderHeight steady across open/close so entering or leaving
    // PetSpace never destroys and recreates the Vulkan swapchain mid-transition.
    if(this.world==='room')return '76%';
    // Render at screen density on phones, with a bounded target on large tablets.
    const ratio = Math.sqrt(3_400_000 / Math.max(1, this.viewportPixels));
    if (ratio >= 1) return '100%';
    if (ratio >= .95) return '95%';
    if (ratio >= .90) return '90%';
    if (ratio >= .85) return '85%';
    if (ratio >= .80) return '80%';
    if (ratio >= .75) return '75%';
    if (ratio >= .70) return '70%';
    if (ratio >= .65) return '65%';
    if (ratio >= .60) return '60%';
    if (ratio >= .55) return '55%';
    if (ratio >= .50) return '50%';
    return '45%';
  }

  build() {
    Stack() {
      if (this.renderScene) {
        Component3D({ scene: this.renderScene, modelType: ModelType.TEXTURE })
          .renderWidth(this.stageRenderScale()).renderHeight(this.stageRenderScale())
          .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
          .onAppear((): void => this.notifyNativeReady())
      } else if (this.fallbackFrame) {
        if (this.fallbackRoom) {
          Image(this.fallbackFrame).objectFit(ImageFit.Contain).interpolation(ImageInterpolation.High)
            .width('100%').height('100%').hitTestBehavior(HitTestMode.None)
            .transition(TransitionEffect.OPACITY.animation({ duration: 150, curve: Curve.EaseOut }))
        } else {
          Image(this.fallbackFrame).objectFit(ImageFit.Contain).interpolation(ImageInterpolation.High)
            .width(this.homeSize).height(this.homeSize)
            .position({ x: this.originNormX * this.viewportW - this.homeSize / 2,
              y: this.originNormY * this.viewportH - this.homeSize / 2 })
            .hitTestBehavior(HitTestMode.None)
        }
      } else if (this.expanded && this.fallbackUnavailable) {
        Text('暂时无法打开小贴空间').fontSize(13).fontColor(this.darkMode ? '#A8ADB5' : '#666B73')
      } else if (this.expanded) {
        Column({ space: 10 }) {
          LoadingProgress().width(24).height(24).color('#A19584')
          Text('正在布置小贴空间…').fontSize(13).fontColor(this.darkMode ? '#A8ADB5' : '#666B73')
        }
      }
      // No gesture node is registered over the gallery while the room is closed.
      if (this.expanded && (this.renderScene || (this.fallbackRoom && this.fallbackFrame))) {
        Column()
          .width('100%').height('100%')
          .hitTestBehavior(HitTestMode.Block)
          .accessibilityLevel('no')
          .onClick((event: ClickEvent): void => { this.handleTap(event); })
      }
    }
    .width('100%').height('100%')
    .onAreaChange((_old: Area, area: Area): void => {
      this.viewportW = Number(area.width);
      this.viewportH = Number(area.height);
      const ui = this.getUIContext();
      this.viewportPixels = ui.vp2px(this.viewportW) * ui.vp2px(this.viewportH);
      if (this.isStageActive()) {
        this.updateFraming();
        this.applyNativePose();
        if (this.failed) this.requestFallback();
      }
    })
    .hitTestBehavior(this.expanded ? HitTestMode.Default : HitTestMode.None)
    .accessibilityLevel(this.expanded ? 'auto' : 'no-hide-descendants')
  }
}
