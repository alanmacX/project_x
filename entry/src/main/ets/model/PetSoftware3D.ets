import { beachFlagOffset, beachLidHalfAngle, PET_BEACH_CASTLE, PET_BEACH_CHEST, PET_BEACH_FLAG, PET_BEACH_OPEN, PET_BEACH_DEFAULT, PET_OUTDOOR_FAR, petWorldLightFixtures, PET_WORLD_ALL, PET_WORLD_LIGHTS, PET_WORLD_POWER, PET_WORLD_PROP, PET_WORLD_DETAIL, petWorldHas, PetWorld, PET_WORLD_NODES, petWorldNode } from './PetWorld';
import { PetPortraitPose } from './PetTemplatePerformance';
import { PET_FACE_NODES, PetFaceKind, PetFaceRig } from './PetFace';
import { util } from '@kit.ArkTS';
import { image } from '@kit.ImageKit';
import { resourceManager } from '@kit.LocalizationKit';
import { fileIo } from '@kit.CoreFileKit';
import { CAMERA_HALF_FOV, PetCameraFocus, PetCameraShot, petRoomShot, petClockSpaceShot } from './PetCamera';
import { PetEyewear, PetHat, PetSpecies, petBodyMesh } from './PetProfile';
import { PetPose, PetStageTarget, petFlexHat, petGroundY, poseRotation } from './PetPoseEngine';
import { petStateSpec } from './PetStateMachine';
import { petWeatherPropsForPose, WeatherPropInstance } from './PetWeatherProps3D';

const SIZE: number = 448;
const CLIP_NEAR: number = .1;
const CLIP_FAR: number = 30;
export const ALBUM_ART_FACTOR: number = 0.76;
const ALBUM_ART_TINT: number[] = [ALBUM_ART_FACTOR, ALBUM_ART_FACTOR, ALBUM_ART_FACTOR];
export function petNormalScale(materialId: string): number {
  return materialId === 'felt' ? .30 : (materialId === 'ceramic' ? .16 : .28);
}

const TEX_SIZE: number = 128;
const GROUND_TEX_SIZE: number = 512;
const ZERO: number[] = [0, 0, 0];
const UNIT: number[] = [1, 1, 1];
const IDENTITY_Q: number[] = [0, 0, 0, 1];
const MATERIAL_IDS: string[] = ['clay', 'felt', 'ceramic'];
// Widget portraits use an eye-level camera. The room still uses its own perspective and pose engine.
const PORTRAIT_SHOT = new PetCameraShot(0, .53, 0, 0, -.075, 16);

export const PET_VINYL_PROPS: string[] = ['Decor_MusicNote', 'Decor_AlbumFloat'];

export const PET_STAGE_OBJECTS: PetStageTarget[] = ['pet', 'lamp', 'vinyl', 'plant', 'frame', 'world-prop', 'world-detail', 'beach-castle', 'beach-chest'];

export function petStageTarget(name: string): PetStageTarget {
  if (name === 'Pet_Rig' || name.startsWith('Body_') || name.startsWith('Eye_') || name.startsWith('Face_') || name.startsWith('Hat_') || name.startsWith('Wear_')) {
    return 'pet';
  }
  if (name === 'Room_FramedPrint' || name.startsWith('Room_Print') || name === 'Room_Wood_Print' ||
    name === 'Room_FramePhoto') return 'frame';
  if (name.startsWith('Decor_Lamp')) return 'lamp';
  if (name.startsWith('Decor_Vinyl') || PET_VINYL_PROPS.includes(name)) return 'vinyl';
  if (name.startsWith('Decor_Plant')) return 'plant';
  if (name.startsWith('Room_Beach_') || name.startsWith('Room_Glasshouse_')) {
    if (name.includes('_Fixture')) return 'world-light';
    if (name.endsWith('_Prop')) return 'world-prop';
    if (name.endsWith('_Detail')) return 'world-detail';
    if (name.includes('_Castle')) return 'beach-castle';
    if (name.includes('_Chest')) return 'beach-chest';
  }
  return 'room';
}

interface PetImpulse {
  xz: number;
  y: number;
  roll: number;
}

export function petImpulse(target: PetStageTarget, spring: number): PetImpulse {
  if (target === 'pet') return { xz: 1 + 0.10 * spring, y: 1 - 0.14 * spring, roll: 0 };
  if (target === 'lamp') return { xz: 1 + 0.035 * spring, y: 1 + 0.085 * spring, roll: 0 };
  if (target === 'plant') return { xz: 1 - 0.035 * spring, y: 1 + 0.12 * spring, roll: 0.11 * spring };
  return { xz: 1, y: 1, roll: 0.22 * spring };
}

class ProjectedPetBounds {
  left: number = Infinity;
  right: number = -Infinity;
  top: number = Infinity;
  bottom: number = -Infinity;
  depth: number = Infinity;
}

export interface PetClockSpacePair {
  backdrop?: image.PixelMap;
  foreground: image.PixelMap;
}

class ClockRoomBuffers {
  readonly pixels:Uint32Array;
  readonly depth:Float32Array;
  readonly camera:Float32Array;
  readonly lights:number[][];
  constructor(pixels:Uint32Array,depth:Float32Array,camera:Float32Array,lights:number[][]){
    this.pixels=pixels;this.depth=depth;this.camera=camera;this.lights=lights;
  }
}

export interface PetRenderedPortrait {
  pixelMap: image.PixelMap;
  x: number;
  y: number;
  span: number;
}

export interface PetSoftwareState {
  species: PetSpecies;
  materialId: string;
  color: string;
  hat: PetHat;
  eyewear?: PetEyewear;
  world?:PetWorld;
  worldDecor?:number;
  beachPlay?:number;
  beachLidT?:number;
  beachFlagT?:number;
  showRoomDetails?: boolean;
  focus?: PetCameraFocus;
  showLamp: boolean;
  showPlant: boolean;
  showVinyl: boolean;
  lampOn: boolean;
  darkMode: boolean;
}

// The packaged scene uses indexed triangles, packed FLOAT attributes and
// UNSIGNED_SHORT indices. The reader deliberately supports that GLB subset.
interface BufferView { byteOffset?: number; byteLength: number; byteStride?: number; }
interface Accessor {
  bufferView: number; byteOffset?: number; count: number; type: string; componentType: number; sparse?: Object;
}
interface Attributes { POSITION: number; NORMAL: number; TEXCOORD_0: number; COLOR_0?: number; }
interface Primitive { attributes: Attributes; indices: number; material: number; mode?: number; }
interface Mesh { primitives: Primitive[]; }
interface TextureRef { index: number; }
interface MattePbr { baseColorFactor?: number[]; baseColorTexture?: TextureRef; }
interface MaterialExtensions { KHR_materials_unlit?: Object; }
interface Material { extensions?: MaterialExtensions; name: string; alphaMode?: string; pbrMetallicRoughness: MattePbr; emissiveFactor?: number[]; }
interface Transform { translation?: number[]; rotation?: number[]; scale?: number[]; }
interface Form { eyes: Record<string, Transform>; hats: Record<string, Transform>; }
interface RigExtras { forms: Record<string, Form>; }
interface StageNode extends Transform {
  name: string; mesh?: number; camera?: number; children?: number[]; matrix?: number[];
  extras?: RigExtras; hidden?: boolean;
}
interface StageScene { nodes: number[]; }
interface StageTexture { source: number; }
interface StageImage { bufferView: number; name?: string; }
interface GlbDocument {
  accessors: Accessor[]; bufferViews: BufferView[]; meshes: Mesh[]; materials: Material[];
  nodes: StageNode[]; scene?: number; scenes: StageScene[];
  textures: StageTexture[]; images: StageImage[];
}
interface RasterMesh {
  positions: Float32Array; normals: Float32Array; uv: Float32Array;
  indices: Uint16Array; material: Material; bakedColors?: Uint8Array;
}
function copyBytes(bytes: Uint8Array): ArrayBuffer {
  const buffer = new ArrayBuffer(bytes.byteLength);
  new Uint8Array(buffer).set(bytes);
  return buffer;
}

class StageGlb {
  readonly doc: GlbDocument;
  private readonly binary: ArrayBuffer;
  private readonly binStart: number;
  private readonly binLength: number;

  constructor(bytes: Uint8Array) {
    this.binary = copyBytes(bytes);
    const header = new DataView(this.binary);
    if (header.byteLength < 28 || header.getUint32(0, true) !== 0x46546c67 ||
      header.getUint32(4, true) !== 2 || header.getUint32(8, true) !== header.byteLength ||
      header.getUint32(16, true) !== 0x4e4f534a) {
      throw new Error('Invalid pet GLB header');
    }
    const jsonSize = header.getUint32(12, true);
    this.binStart = 28 + jsonSize;
    if (this.binStart > header.byteLength || header.getUint32(this.binStart - 4, true) !== 0x004e4942) {
      throw new Error('Missing pet GLB BIN chunk');
    }
    this.binLength = header.getUint32(this.binStart - 8, true);
    if (this.binStart + this.binLength > header.byteLength) throw new Error('Truncated pet GLB BIN chunk');
    const json = util.TextDecoder.create('utf-8').decodeToString(new Uint8Array(this.binary, 20, jsonSize));
    this.doc = JSON.parse(json) as GlbDocument;
  }

  imageBuffer(index: number): ArrayBuffer {
    const view = this.doc.bufferViews[index];
    const start = this.viewOffset(view);
    return this.binary.slice(start, start + view.byteLength);
  }

  private viewOffset(view: BufferView): number {
    const offset = view.byteOffset ?? 0;
    if (offset < 0 || view.byteLength < 0 || offset + view.byteLength > this.binLength) {
      throw new Error('Invalid pet GLB buffer view');
    }
    return this.binStart + offset;
  }

  width(index: number): number {
    const kind = this.doc.accessors[index].type;
    if (kind === 'SCALAR') return 1;
    if (kind === 'VEC2') return 2;
    if (kind === 'VEC3') return 3;
    if (kind === 'VEC4') return 4;
    throw new Error('Unsupported pet GLB attribute type');
  }

  private accessorOffset(index: number, component: number, bytes: number): number {
    const a = this.doc.accessors[index];
    const view = this.doc.bufferViews[a.bufferView];
    const stride = this.width(index) * bytes;
    const offset = a.byteOffset ?? 0;
    const start = this.viewOffset(view) + offset;
    if (a.componentType !== component || a.sparse || (view.byteStride ?? stride) !== stride ||
      offset < 0 || a.count < 0 || start % bytes !== 0 || offset + a.count * stride > view.byteLength) {
      throw new Error('Unsupported pet GLB accessor');
    }
    return start;
  }

  floats(index: number): Float32Array {
    return new Float32Array(this.binary, this.accessorOffset(index, 5126, 4),
      this.doc.accessors[index].count * this.width(index));
  }

  colors(index: number): Uint8Array {
    return new Uint8Array(this.binary, this.accessorOffset(index,5121,1),this.doc.accessors[index].count*4);
  }

  indices(index: number): Uint16Array {
    return new Uint16Array(this.binary, this.accessorOffset(index, 5123, 2), this.doc.accessors[index].count);
  }
}

async function decodeTexture(source: image.ImageSource, size: number = TEX_SIZE): Promise<Uint8Array> {
  try {
    const map = await source.createPixelMap({
      desiredSize: { width: size, height: size }, desiredPixelFormat: image.PixelMapFormat.RGBA_8888
    });
    try {
      const rgba = new ArrayBuffer(size * size * 4);
      map.readPixelsToBufferSync(rgba);
      return new Uint8Array(rgba);
    } finally {
      await map.release();
    }
  } finally {
    await source.release();
  }
}

async function decodeStageTexture(buffer: ArrayBuffer, label: string, size: number = TEX_SIZE): Promise<Uint8Array | undefined> {
  try {
    return await decodeTexture(image.createImageSource(buffer), size);
  } catch (err) {
    console.warn('[PetSoftware3D] Texture ' + label + ': ' + String(err));
    return undefined;
  }
}

function multiply(a: Float32Array, b: Float32Array): Float32Array {
  const out = new Float32Array(16);
  for (let c = 0; c < 16; c += 4) {
    for (let r = 0; r < 4; r++) {
      out[c+r] = a[r]*b[c] + a[r+4]*b[c+1] + a[r+8]*b[c+2] + a[r+12]*b[c+3];
    }
  }
  return out;
}

function trs(t: number[], q: number[], s: number[]): Float32Array {
  const x = q[0], y = q[1], z = q[2], w = q[3];
  const a = s[0], b = s[1], c = s[2];
  return new Float32Array([
    (1-2*(y*y+z*z))*a, 2*(x*y+z*w)*a, 2*(x*z-y*w)*a, 0,
    2*(x*y-z*w)*b, (1-2*(x*x+z*z))*b, 2*(y*z+x*w)*b, 0,
    2*(x*z+y*w)*c, 2*(y*z-x*w)*c, (1-2*(x*x+y*y))*c, 0,
    t[0],t[1],t[2],1
  ]);
}

function rigidInverse(m: Float32Array): Float32Array {
  const x = m[12], y = m[13], z = m[14];
  return new Float32Array([
    m[0],m[4],m[8],0, m[1],m[5],m[9],0, m[2],m[6],m[10],0,
    -m[0]*x-m[1]*y-m[2]*z, -m[4]*x-m[5]*y-m[6]*z, -m[8]*x-m[9]*y-m[10]*z,1
  ]);
}

function packed(r: number, g: number, b: number): number {
  // HarmonyOS targets are little-endian; the ArrayBuffer bytes are RGBA.
  return (255 << 24) | (b << 16) | (g << 8) | r;
}

export class PetSoftware3D {
  private static portraitRenderer: Promise<PetSoftware3D> | undefined;
  private pixels: Uint32Array = new Uint32Array(SIZE * SIZE);
  private depth: Float32Array = new Float32Array(SIZE * SIZE);
  private clockRooms:Map<string,ClockRoomBuffers>=new Map();
  private roomPixels: Uint32Array = new Uint32Array(SIZE * SIZE);
  private roomDepth: Float32Array = new Float32Array(SIZE * SIZE);
  private readonly linear: Float32Array = new Float32Array(256);
  private readonly display: Uint32Array = new Uint32Array(4096);
  private readonly nodes: StageNode[];
  private readonly rig: number;
  private readonly roots: number[];
  private readonly named: Map<string, number> = new Map();
  private readonly roomTransforms: Map<number, Float32Array> = new Map();
  private readonly meshes: RasterMesh[][] = [];
  private readonly normalMaps: (Uint8Array | undefined)[];
  private rasterW: number = SIZE;
  private rasterH: number = SIZE;
  private normalStrength: number = 0.38;
  private readonly portraitView: Float32Array;
  private roomRendering: boolean = false;
  private worldLights: number[][]=[];
  private stagedWorld:PetWorld='room';
  private readonly projection: Float32Array;
  private readonly bulb: number[] = [0, 0, 0];
  private readonly identity: Float32Array = trs(ZERO, IDENTITY_Q, UNIT);
  private readonly textures: (Uint8Array | undefined)[];
  private readonly embedded: (Uint8Array | undefined)[];
  private vp: Float32Array = new Float32Array(16);
  private vertexData: Float32Array = new Float32Array(0);
  private tint: number[] = UNIT;
  private bodyTexture: Uint8Array | undefined;
  private bodyNormal: Uint8Array | undefined;
  private dark: boolean = false;
  private lit: boolean = false;
  private framedPhoto: Uint8Array | undefined;
  private framedPhotoUri: string = '';
  private frameRequest: number = 0;
  private roomKey: string = '';
  private clockShotOverride: PetCameraShot | undefined = undefined;
  private formKey: string = '';
  private floatingVinylBounds: ProjectedPetBounds | undefined;
  private bounds: Map<PetStageTarget, ProjectedPetBounds> = new Map();
  private worldLightBounds: Map<string, ProjectedPetBounds> = new Map();
  private pose: PetPose = new PetPose();
  private readonly faceRig: PetFaceRig = new PetFaceRig();
  private boundsOnly: boolean = false;
  private readonly restRig: number[];
  private readonly noteHome: number[];
  private readonly albumHome: number[];

  hitTest(x: number, y: number, viewportW: number, viewportH: number): PetStageTarget {
    // Mirror ImageFit.Contain, including the renderer's extreme-aspect raster cap.
    const scale = Math.min(viewportW / this.rasterW, viewportH / this.rasterH);
    const px = (x - 0.5) * viewportW / scale + this.rasterW / 2;
    const py = (y - 0.5) * viewportH / scale + this.rasterH / 2;
    let target: PetStageTarget = 'room';
    let front = Infinity;
    for (const name of PET_STAGE_OBJECTS) {
      if(this.stagedWorld!=='room'&&(name==='world-prop'||name==='world-detail'))continue;
      const b = this.bounds.get(name);
      if (b && px >= b.left && px <= b.right && py >= b.top && py <= b.bottom && b.depth < front) {
        target = name;
        front = b.depth;
      }
    }
    this.worldLightBounds.forEach((b: ProjectedPetBounds): void => {
      if (px >= b.left-3 && px <= b.right+3 && py >= b.top-3 && py <= b.bottom+3 && b.depth < front) {
        target = 'world-light';
        front = b.depth;
      }
    });
    const floating = this.floatingVinylBounds;
    if (floating && px >= floating.left && px <= floating.right && py >= floating.top &&
      py <= floating.bottom && floating.depth < front) return 'vinyl';
    return target;
  }

  static async load(resources: resourceManager.ResourceManager): Promise<PetSoftware3D> {
    const glb = new StageGlb(resources.getRawFileContentSync('pet3d/xiaotie_space.glb'));
    const albedo = MATERIAL_IDS.map((id: string): Promise<Uint8Array | undefined> =>
      decodeStageTexture(copyBytes(resources.getRawFileContentSync('pet3d/tex_' + id + '.jpg')), id));
    const normals = MATERIAL_IDS.map((id: string): Promise<Uint8Array | undefined> =>
      decodeStageTexture(copyBytes(resources.getRawFileContentSync('pet3d/norm_' + id + '.jpg')), 'normal ' + id));
    const embeddedRequests = glb.doc.textures.map((texture: StageTexture): Promise<Uint8Array | undefined> => {
      const entry = glb.doc.images[texture.source];
      const size = entry.name?.endsWith('_ground_bake') ? GROUND_TEX_SIZE : TEX_SIZE;
      return decodeStageTexture(glb.imageBuffer(entry.bufferView), 'embedded', size);
    });
    const textures = await Promise.all(albedo);
    const embedded = await Promise.all(embeddedRequests);
    return new PetSoftware3D(glb, textures, await Promise.all(normals), embedded);
  }

  static async loadFromBuffers(glbBuf: ArrayBuffer, texBufs: ArrayBuffer[], normBufs: ArrayBuffer[]): Promise<PetSoftware3D> {
    const glb = new StageGlb(new Uint8Array(glbBuf));
    const albedo = texBufs.map((buf: ArrayBuffer, idx: number): Promise<Uint8Array | undefined> =>
      decodeStageTexture(buf, MATERIAL_IDS[idx] ?? 'mat'));
    const normals = normBufs.map((buf: ArrayBuffer, idx: number): Promise<Uint8Array | undefined> =>
      decodeStageTexture(buf, 'normal ' + (MATERIAL_IDS[idx] ?? 'mat')));
    const embeddedRequests = glb.doc.textures.map((texture: StageTexture): Promise<Uint8Array | undefined> => {
      const entry = glb.doc.images[texture.source];
      const size = entry.name?.endsWith('_ground_bake') ? GROUND_TEX_SIZE : TEX_SIZE;
      return decodeStageTexture(glb.imageBuffer(entry.bufferView), 'embedded', size);
    });
    const textures = await Promise.all(albedo);
    const embedded = await Promise.all(embeddedRequests);
    return new PetSoftware3D(glb, textures, await Promise.all(normals), embedded);
  }

  async setFramePhoto(uri: string): Promise<void> {
    if (uri === this.framedPhotoUri) return;
    const request = ++this.frameRequest;
    this.framedPhotoUri = uri;
    this.framedPhoto = undefined;
    this.roomKey = '';
    if (!uri) return;
    let file: fileIo.File | undefined;
    try {
      file = await fileIo.open(uri.slice(7), fileIo.OpenMode.READ_ONLY);
      const photo = await decodeTexture(image.createImageSource(file.fd));
      if (request === this.frameRequest) {
        this.framedPhoto = photo;
        this.roomKey = '';
      }
    } catch (_) {
      // The original print is still available.
    } finally {
      if (file) await fileIo.close(file);
    }
  }

  private constructor(glb: StageGlb, textures: (Uint8Array | undefined)[], normals: (Uint8Array | undefined)[], embedded: (Uint8Array | undefined)[]) {
    this.textures = textures;
    this.normalMaps = normals;
    this.embedded = embedded;
    const doc = glb.doc;
    this.nodes = doc.nodes;
    for (let i = 0; i < this.nodes.length; ++i) this.named.set(this.nodes[i].name, i);
    this.rig = this.nodeIndex('Pet_Rig');
    this.roots = doc.scenes[doc.scene ?? 0].nodes;
    this.restRig = this.nodes[this.rig].translation ?? ZERO;
    this.noteHome = this.node('Decor_MusicNote').translation ?? ZERO;
    this.albumHome = this.node('Decor_AlbumFloat').translation ?? ZERO;
    this.portraitView = rigidInverse(trs(PORTRAIT_SHOT.eye(), poseRotation(PORTRAIT_SHOT.pitch, PORTRAIT_SHOT.yaw, 0), UNIT));
    const f = 1 / Math.tan(CAMERA_HALF_FOV);
    this.projection = new Float32Array([f, 0, 0, 0, 0, f, 0, 0,
      0, 0, -(CLIP_FAR + CLIP_NEAR) / (CLIP_FAR - CLIP_NEAR), -1,
      0, 0, -2 * CLIP_FAR * CLIP_NEAR / (CLIP_FAR - CLIP_NEAR), 0]);
    for (const root of this.roots) {
      if (root !== this.rig) this.cacheRoomTransforms(root, this.identity);
    }
    const bulb = this.roomTransforms.get(this.nodeIndex('Lamp_Bulb'));
    if (bulb) for (let i = 0; i < 3; ++i) this.bulb[i] = bulb[12 + i];
    for (const mesh of doc.meshes) {
      const primitives: RasterMesh[] = [];
      for (const p of mesh.primitives) {
        if ((p.mode ?? 4) !== 4) throw new Error('Pet GLB requires triangles');
        primitives.push({
          positions: glb.floats(p.attributes.POSITION), normals: glb.floats(p.attributes.NORMAL),
          uv: glb.floats(p.attributes.TEXCOORD_0),
          bakedColors: p.attributes.COLOR_0 !== undefined ? glb.colors(p.attributes.COLOR_0) : undefined, indices: glb.indices(p.indices), material: doc.materials[p.material]
        });
      }
      this.meshes.push(primitives);
    }
    for (let i = 0; i < 256; ++i) {
      const x = i / 255;
      this.linear[i] = x <= 0.04045 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
    }
    for (let i = 0; i < 4096; ++i) {
      const x = i / 4095;
      this.display[i] = Math.round(255 * (x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055));
    }
  }

  private nodeIndex(name: string): number {
    const index = this.named.get(name);
    if (index === undefined) throw new Error('Missing pet GLB node: ' + name);
    return index;
  }

  private node(name: string): StageNode {
    return this.nodes[this.nodeIndex(name)];
  }

  private localMatrix(n: StageNode): Float32Array {
    return n.matrix ? new Float32Array(n.matrix) : trs(n.translation ?? ZERO, n.rotation ?? IDENTITY_Q, n.scale ?? UNIT);
  }

  private cacheRoomTransforms(index: number, parent: Float32Array): void {
    const n = this.nodes[index];
    if (PET_VINYL_PROPS.includes(n.name)) return; // Animated props are composited over the cached room.
    const model = multiply(parent, this.localMatrix(n));
    this.roomTransforms.set(index, model);
    if (n.children) for (const child of n.children) this.cacheRoomTransforms(child, model);
  }

  private fitPet(state: PetSoftwareState): void {
    const body = petBodyMesh(state.species);
    const key = body + ':' + state.hat + ':' + (state.eyewear ?? 'none');
    if (key === this.formKey) return;
    const forms = this.nodes[this.rig].extras?.forms;
    if (!forms) throw new Error('Missing pet attachment transforms');
    for (const name of Object.keys(forms)) {
      const node = this.node(name);
      node.hidden = name !== body;
      node.scale = UNIT;
    }
    const form = forms[body];
    for (const name of Object.keys(form.eyes)) this.applyTransform(this.node(name), form.eyes[name]);
    for (let i = 2; i < PET_FACE_NODES.length; ++i) this.applyTransform(this.node(PET_FACE_NODES[i]), form.eyes[PET_FACE_NODES[i % 2]]);
    for (const name of Object.keys(form.hats)) {
      const n = this.node(name);
      this.applyTransform(n, form.hats[name]);
      n.hidden = name.slice(4).toLowerCase() !== state.hat;
    }
    for (const name of ['Wear_Round', 'Wear_Shades', 'Wear_Stars']) {
      const wear = this.node(name);
      const cheeks = name === 'Wear_Stars';
      wear.translation = [0, cheeks ? -0.047 : 0.077,
        cheeks ? 0.449 : (body === 'Body_Pebble' ? 0.485 : (body === 'Body_Star' ? .474 : 0.511))];
      wear.scale = UNIT;
      wear.hidden = !((name === 'Wear_Round' && state.eyewear === 'round-glasses') ||
        (name === 'Wear_Shades' && state.eyewear === 'shades') ||
        (name === 'Wear_Stars' && state.eyewear === 'blush-star'));
    }
    this.formKey = key;
  }

  private applyTransform(node: StageNode, t: Transform): void {
    if (t.translation) node.translation = t.translation;
    if (t.rotation) node.rotation = t.rotation;
    if (t.scale) node.scale = t.scale;
  }

  private drawTree(index: number, parent: Float32Array, inherited: PetStageTarget = 'room',
    transformed: boolean = false, movingBounds?: ProjectedPetBounds): void {
    const n = this.nodes[index];
    if (n.hidden) return;
    const target = inherited === 'room' ? petStageTarget(n.name) : inherited;
    const wiggle = n.name === 'Decor_Lamp' ? this.pose.lamp : (n.name === 'Decor_Plant' ? this.pose.plant :
      (n.name === 'Decor_Vinyl' ? this.pose.record : 0));
    const animatingRoot = wiggle !== 0;
    const movedBeachProp=n.name.endsWith('_ChestLid')||n.name.endsWith('_CastleFlag');
    let model = (!transformed && !animatingRoot && !movedBeachProp && n.name !== 'Shadow_Pet' && n.name !== 'Room_FramePhoto' ? this.roomTransforms.get(index) : undefined) ??
      multiply(parent, this.localMatrix(n));
    if (animatingRoot) {
      const impulse = petImpulse(target, wiggle);
      model = multiply(model, trs(ZERO, poseRotation(0, 0, impulse.roll), [impulse.xz, impulse.y, impulse.xz]));
    }
    const fixture = target === 'world-light';
    let bounds = movingBounds ?? (fixture ? this.worldLightBounds.get(n.name) : this.bounds.get(target));
    if (!bounds && target !== 'room') {
      bounds = new ProjectedPetBounds();
      if (fixture) this.worldLightBounds.set(n.name, bounds);
      else this.bounds.set(target, bounds);
    }
    if (n.mesh !== undefined) {
      for (const mesh of this.meshes[n.mesh]) {
        this.raster(mesh, model, n.name, 1, bounds);
      }
    }
    if (n.children) {
      for (const child of n.children) this.drawTree(child, model, target, transformed || animatingRoot, movingBounds);
    }
  }

  private setViewport(viewportW: number, viewportH: number, exactSize: boolean = false): void {
    if (!(viewportW > 0 && viewportH > 0)) return;
    let w: number;
    let h: number;
    if (exactSize) {
      w = Math.max(64, Math.min(1024, Math.round(viewportW)));
      h = Math.max(64, Math.min(1024, Math.round(viewportH)));
    } else {
      // Keep the short axis at the original resolution and bound memory on extreme viewports.
      const aspect = viewportW / viewportH;
      w = Math.round(SIZE * Math.min(3, Math.max(1, aspect)));
      h = Math.round(SIZE * Math.min(3, Math.max(1, 1 / aspect)));
    }
    if (w === this.rasterW && h === this.rasterH && this.roomPixels.length === w * h) return;
    this.rasterW = w;
    this.rasterH = h;
    this.pixels = new Uint32Array(w * h);
    this.depth = new Float32Array(w * h);
    this.roomPixels = new Uint32Array(w * h);
    this.roomDepth = new Float32Array(w * h);
    this.roomKey = '';
  }

  private renderRoomStage(state: PetSoftwareState, pose: PetPose, viewportW: number, viewportH: number,
    exactSize: boolean = false, skipRoomCache: boolean = false, backdropKey:string=''): void {
    this.roomRendering = true;
    this.stagedWorld=state.world??'room';
    this.setViewport(viewportW, viewportH, exactSize);
    this.configurePet(state, pose);
    this.nodes[this.rig].translation = [this.restRig[0] + pose.x, petGroundY(petBodyMesh(state.species), this.nodes[this.rig].rotation ?? IDENTITY_Q, this.restRig[1]+pose.y-.034+pose.stretch*.53,state.showRoomDetails!==false,1-.48*pose.stretch,1+pose.stretch), this.restRig[2]];
    this.dark = state.darkMode;
    this.lit = this.stagedWorld==='room'&&state.showLamp && state.lampOn;
    const movingDecor = pose.lamp !== 0 || pose.plant !== 0 || pose.record !== 0;
    this.bounds.delete('pet');
    const flags=state.worldDecor??PET_WORLD_ALL;
    const beachPlay=state.beachPlay??PET_BEACH_DEFAULT;
    const lidT=state.beachLidT??(petWorldHas(beachPlay,PET_BEACH_OPEN)?1:0);
    const flagT=state.beachFlagT??(petWorldHas(beachPlay,PET_BEACH_FLAG)?1:0);
    const roomKey = [this.stagedWorld,flags.toString(),beachPlay.toString(),Math.round(lidT*100).toString(),
      Math.round(flagT*100).toString(),this.dark.toString(), state.showLamp.toString(), state.showPlant.toString(),
      (state.showRoomDetails !== false).toString(), state.showVinyl.toString(), this.lit.toString(), state.focus ?? ''].join(':');
    const prepared=backdropKey?this.clockRooms.get(backdropKey):undefined;
    if(prepared){
      this.vp=prepared.camera;
      this.worldLights=prepared.lights;
      this.pixels.set(prepared.pixels);
      this.depth.set(prepared.depth);
      this.roomKey='';
      return;
    }
    if (skipRoomCache || movingDecor || this.roomKey !== roomKey) {
      this.bounds.delete('lamp');
      this.bounds.delete('plant');
      this.bounds.delete('vinyl');
      this.bounds.delete('frame');
      this.bounds.delete('world-prop');
      this.bounds.delete('world-detail');
      this.bounds.delete('beach-castle');
      this.bounds.delete('beach-chest');
      this.worldLightBounds.clear();
      const variant=petWorldNode(this.stagedWorld,this.dark);
      for(const id of PET_WORLD_NODES)this.node(id).hidden=id!==variant;
      this.worldLights=[];
      if(this.stagedWorld!=='room'){
        const lights=petWorldHas(flags,PET_WORLD_LIGHTS);
        this.node(variant+'_Lights').hidden=!lights;
        this.node(variant+'_Prop').hidden=!petWorldHas(flags,PET_WORLD_PROP);
        this.node(variant+'_Detail').hidden=!petWorldHas(flags,PET_WORLD_DETAIL);
        if(this.stagedWorld==='beach'){
          const castle=petWorldHas(beachPlay,PET_BEACH_CASTLE);
          const chest=petWorldHas(beachPlay,PET_BEACH_CHEST);
          this.node(variant+'_Castle').hidden=!castle;
          const flag=this.node(variant+'_CastleFlag');
          flag.hidden=!castle;
          const flagBase=this.roomTransforms.get(this.nodeIndex(variant+'_CastleFlag'));
          if(flagBase)flag.translation=[flagBase[12],flagBase[13]+beachFlagOffset(flagT),flagBase[14]];
          this.node(variant+'_Chest').hidden=!chest;
          const lid=this.node(variant+'_ChestLid');
          lid.hidden=!chest;
          const angle=beachLidHalfAngle(lidT);
          lid.rotation=[Math.sin(angle),0,0,Math.cos(angle)];
          if(this.dark)this.node(variant+'_DetailGlow').hidden=!petWorldHas(flags,PET_WORLD_DETAIL);
          else this.node(variant+'_PropShade').hidden=!petWorldHas(flags,PET_WORLD_PROP);
        }
        if(this.dark){
          const power=lights&&petWorldHas(flags,PET_WORLD_POWER);
          this.node(variant+'_Glow').hidden=!power;
          if(power)for(const i of petWorldLightFixtures(this.stagedWorld)){
            const position=this.node(variant+'_Fixture'+i.toString()).translation;
            if(position)this.worldLights.push(position);
          }
        }
      }
      for (const name of PET_VINYL_PROPS) this.node(name).hidden = true;
      this.node('Decor_Lamp').hidden = !state.showLamp;
      this.node('Decor_Plant').hidden = !state.showPlant;
      this.node('Decor_Vinyl').hidden = !state.showVinyl;
      this.node('Room_Details').hidden = state.showRoomDetails === false;
      this.node('Baked_Daylight').hidden = this.dark || state.showRoomDetails === false;
      this.node('Baked_LampPool').hidden = !this.dark || !this.lit;
      this.node('Night_PhotoLight').hidden = !this.dark || state.showRoomDetails === false;
      this.node('Night_RecordLight').hidden = !this.dark || !state.showVinyl;
      this.node('Shadow_Pet').translation = [0, this.stagedWorld!=='room'?.0215:(state.showRoomDetails !== false ? .0305 : .002), .12];
      const projection = new Float32Array(this.projection);
      if(this.stagedWorld!=='room'){
        projection[10]=-(PET_OUTDOOR_FAR+CLIP_NEAR)/(PET_OUTDOOR_FAR-CLIP_NEAR);
        projection[14]=-2*PET_OUTDOOR_FAR*CLIP_NEAR/(PET_OUTDOOR_FAR-CLIP_NEAR);
      }
      const shortEdge = Math.min(this.rasterW, this.rasterH);
      const shot = this.clockShotOverride ?? petRoomShot(state.focus??'',this.stagedWorld);
      const roomZoom = Math.tan(CAMERA_HALF_FOV) / Math.tan(shot.halfFov);
      projection[0] *= roomZoom * shortEdge / this.rasterW;
      projection[5] *= roomZoom * shortEdge / this.rasterH;
      this.vp = multiply(projection, rigidInverse(trs(shot.eye(), poseRotation(shot.pitch, shot.yaw, 0), UNIT)));
      this.pixels.fill(0);
      this.depth.fill(Infinity);
      for (const root of this.roots) if (root !== this.rig) this.drawTree(root, this.identity);
      if(backdropKey){
        if(this.clockRooms.size>=4){
          const first=this.clockRooms.keys().next();
          if(!first.done)this.clockRooms.delete(first.value);
        }
        this.clockRooms.set(backdropKey,new ClockRoomBuffers(this.pixels.slice(),this.depth.slice(),this.vp,this.worldLights));
      }
      if (skipRoomCache || movingDecor) {
        this.roomKey = '';
      } else {
        this.roomPixels.set(this.pixels);
        this.roomDepth.set(this.depth);
        this.roomKey = roomKey;
      }
    } else {
      this.pixels.set(this.roomPixels);
      this.depth.set(this.roomDepth);
    }
  }

  render(state: PetSoftwareState, pose: PetPose, viewportW: number = SIZE, viewportH: number = SIZE): image.PixelMap {
    this.renderRoomStage(state, pose, viewportW, viewportH, false, false);
    this.floatingVinylBounds = undefined;
    if (this.stagedWorld==='room'&&state.showVinyl && pose.vinyl > 0) {
      const movingBounds = new ProjectedPetBounds();
      this.floatingVinylBounds = movingBounds;
      const note = this.node('Decor_MusicNote'), album = this.node('Decor_AlbumFloat');
      note.translation = [this.noteHome[0], this.noteHome[1] + pose.noteBob, this.noteHome[2]];
      album.translation = [this.albumHome[0] - 0.45 * pose.vinyl, this.albumHome[1] + pose.albumBob,
        this.albumHome[2] + 0.65 * pose.vinyl];
      album.rotation = poseRotation(0, 0.34 * pose.vinyl, -0.14 * pose.vinyl);
      note.scale = [pose.vinyl, pose.vinyl, pose.vinyl];
      album.scale = note.scale;
      const room = this.roomTransforms.get(this.nodeIndex('Room_Base')) ?? this.identity;
      for (const name of PET_VINYL_PROPS) {
        const index = this.nodeIndex(name);
        const prop = this.nodes[index];
        // Avoid degenerate, scale-zero geometry at the resting pose.
        if ((prop.scale?.[0] ?? 0) <= 0.001) continue;
        prop.hidden = false;
        this.drawTree(index, room, 'vinyl', true, movingBounds);
        prop.hidden = true;
      }
    }
    this.drawTree(this.rig, this.identity);
    return this.pixelMap();
  }

  private configurePet(state: PetSoftwareState, pose: PetPose): void {
    this.pose = pose;
    this.normalStrength = petNormalScale(state.materialId);
    this.fitPet(state);
    if (this.faceRig.sample(pose.face, pose.faceAmount, pose.blink, pose.blinkSkew, pose.eyeLead)) {
      for (let i = 0; i < PET_FACE_NODES.length; ++i) {
        const slot = this.faceRig.slots[i], node = this.node(PET_FACE_NODES[i]);
        node.hidden = !slot.visible;
        if (slot.visible) node.scale = [slot.x, slot.y, 1];
      }
    }
    const rgb = parseInt(state.color.slice(1), 16);
    this.tint = [this.linear[(rgb >> 16) & 255], this.linear[(rgb >> 8) & 255], this.linear[rgb & 255]];
    this.bodyTexture = this.textures[MATERIAL_IDS.indexOf(state.materialId)] ?? this.textures[0] ?? this.embedded[0];
    this.bodyNormal = this.normalMaps[MATERIAL_IDS.indexOf(state.materialId)] ?? this.normalMaps[0];
    const rig = this.nodes[this.rig];
    rig.translation = [this.restRig[0] + pose.x, this.restRig[1] + pose.y, this.restRig[2]];
    rig.rotation = poseRotation(pose.pitch, pose.yaw, pose.roll);
    rig.scale = [1-.48*pose.stretch,1+pose.stretch,1-.48*pose.stretch];
    const accessory=petFlexHat(state.hat);
    if (accessory) this.node(accessory).rotation=poseRotation(0,0,pose.follow);
  }

  static async renderPortrait(resources: resourceManager.ResourceManager, state: PetSoftwareState,
    size: number = 192): Promise<image.PixelMap> {
    return (await PetSoftware3D.renderFramedPortrait(resources, state, size)).pixelMap;
  }

  static async renderFramedPortrait(resources: resourceManager.ResourceManager, state: PetSoftwareState,
    size: number = 192, performance: PetPortraitPose = 'rest'): Promise<PetRenderedPortrait> {
    if (!PetSoftware3D.portraitRenderer) {
      PetSoftware3D.portraitRenderer = PetSoftware3D.load(resources).catch((err: Error): PetSoftware3D => {
        PetSoftware3D.portraitRenderer = undefined;
        throw err;
      });
    }
    const renderer = await PetSoftware3D.portraitRenderer;
    return renderer.portrait(state, size, performance);
  }

  static async renderFramedPortraitFromBuffers(glbBuf: ArrayBuffer, texBufs: ArrayBuffer[], normBufs: ArrayBuffer[],
    state: PetSoftwareState, size: number = 192, performance: PetPortraitPose = 'rest'): Promise<PetRenderedPortrait> {
    if (!PetSoftware3D.portraitRenderer) {
      PetSoftware3D.portraitRenderer = PetSoftware3D.loadFromBuffers(glbBuf, texBufs, normBufs).catch((err: Error): PetSoftware3D => {
        PetSoftware3D.portraitRenderer = undefined;
        throw err;
      });
    }
    const renderer = await PetSoftware3D.portraitRenderer;
    return renderer.portrait(state, size, performance);
  }

  static async renderClockSpacePairFromBuffers(glbBuf: ArrayBuffer, texBufs: ArrayBuffer[], normBufs: ArrayBuffer[],
    state: PetSoftwareState, viewportW: number = 384, viewportH: number = 384,
    fallbackRgb?: number[], skyPixels?: Uint8Array, skyStride: number = 0, backdropKey:string='', includeBackdrop:boolean=true): Promise<PetClockSpacePair> {
    if (!PetSoftware3D.portraitRenderer) {
      PetSoftware3D.portraitRenderer = PetSoftware3D.loadFromBuffers(glbBuf, texBufs, normBufs).catch((err: Error): PetSoftware3D => {
        PetSoftware3D.portraitRenderer = undefined;
        throw err;
      });
    }
    const renderer = await PetSoftware3D.portraitRenderer;
    return renderer.clockSpacePair(state, viewportW, viewportH, fallbackRgb, skyPixels, skyStride,backdropKey,includeBackdrop);
  }

  static async renderClockSpacePair(resources: resourceManager.ResourceManager, state: PetSoftwareState,
    viewportW: number = 384, viewportH: number = 384,
    fallbackRgb?: number[], skyPixels?: Uint8Array, skyStride: number = 0, backdropKey:string='', includeBackdrop:boolean=true): Promise<PetClockSpacePair> {
    if (!PetSoftware3D.portraitRenderer) {
      PetSoftware3D.portraitRenderer = PetSoftware3D.load(resources).catch((err: Error): PetSoftware3D => {
        PetSoftware3D.portraitRenderer = undefined;
        throw err;
      });
    }
    const renderer = await PetSoftware3D.portraitRenderer;
    return renderer.clockSpacePair(state, viewportW, viewportH, fallbackRgb, skyPixels, skyStride,backdropKey,includeBackdrop);
  }

  clockSpacePair(state: PetSoftwareState, viewportW: number = 384, viewportH: number = 384,
    fallbackRgb?: number[], skyPixels?: Uint8Array, skyStride: number = 0, backdropKey:string='', includeBackdrop:boolean=true): PetClockSpacePair {
    this.roomKey = '';
    const pose = new PetPose();
    pose.face = 'calm';
    pose.faceAmount = 0;
    const wide = viewportW / Math.max(1, viewportH) >= 1.5;
    this.clockShotOverride = petClockSpaceShot(wide, state.world ?? 'room');
    try {
      // Single room pass directly at exact target size (no discarded full PixelMap or double pet draw).
      this.renderRoomStage(state, pose, viewportW, viewportH, true, true, backdropKey);
      if (includeBackdrop && fallbackRgb && fallbackRgb.length >= 3) {
        const bytes = new Uint8Array(this.pixels.buffer);
        const w = this.rasterW, h = this.rasterH;
        const fr = fallbackRgb[0], fg = fallbackRgb[1], fb = fallbackRgb[2];
        const hasSky = skyPixels !== undefined && skyStride > 0 && skyPixels.length >= h * skyStride;
        for (let y = 0; y < h; y++) {
          let row = y * w * 4;
          let skyRow = y * skyStride;
          for (let x = 0; x < w; x++, row += 4, skyRow += 4) {
            const a = bytes[row + 3];
            if (a === 255) continue;
            if (a === 0) {
              bytes[row] = hasSky ? skyPixels![skyRow] : fr;
              bytes[row + 1] = hasSky ? skyPixels![skyRow + 1] : fg;
              bytes[row + 2] = hasSky ? skyPixels![skyRow + 2] : fb;
              bytes[row + 3] = 255;
            } else {
              const inv = 255 - a;
              const ur = hasSky ? skyPixels![skyRow] : fr;
              const ug = hasSky ? skyPixels![skyRow + 1] : fg;
              const ub = hasSky ? skyPixels![skyRow + 2] : fb;
              const r = bytes[row] + ((inv * ur + 127) >> 8);
              const g = bytes[row + 1] + ((inv * ug + 127) >> 8);
              const b = bytes[row + 2] + ((inv * ub + 127) >> 8);
              bytes[row] = r > 255 ? 255 : r;
              bytes[row + 1] = g > 255 ? 255 : g;
              bytes[row + 2] = b > 255 ? 255 : b;
              bytes[row + 3] = 255;
            }
          }
        }
      }
      const backdrop = includeBackdrop ? this.pixelMap(fallbackRgb ? image.AlphaType.OPAQUE : image.AlphaType.PREMUL) : undefined;
      // Foreground: exact same close-up camera & depth buffer, rendering ONLY XiaoTie on transparent pixels.
      this.pixels.fill(0);
      this.drawTree(this.rig, this.identity);
      const foreground = this.pixelMap(image.AlphaType.PREMUL);
      return { backdrop: backdrop, foreground: foreground };
    } finally {
      this.clockShotOverride = undefined;
      this.roomKey = '';
    }
  }

  portrait(state: PetSoftwareState, size: number, performance: PetPortraitPose = 'rest', expression?: PetFaceKind): PetRenderedPortrait {
    this.roomKey = '';
    // Force setViewport to rebuild room buffers even if the next room is square.
    this.roomPixels = new Uint32Array(0);
    this.roomDepth = new Float32Array(0);
    const pose = new PetPose();
    // Keep all silhouettes upright. Read portrait framing & expression from unified PetStateMachine.
    const spec = petStateSpec(performance);
    pose.pitch = spec.portraitPitch;
    pose.yaw = spec.portraitYaw;
    pose.roll = spec.portraitRoll;
    pose.stretch = spec.portraitStretch;
    pose.face = spec.face;
    if (expression) pose.face = expression;
    pose.faceAmount = pose.face === 'calm' ? 0 : 1;
    this.configurePet(state, pose);
    this.bounds.clear();
    this.roomRendering = false;
    this.rasterW = size;
    this.rasterH = size;
    this.pixels = new Uint32Array(size * size);
    this.depth = new Float32Array(size * size);
    this.depth.fill(Infinity);
    const projection = new Float32Array(this.projection);
    const view = this.portraitView;
    this.vp = multiply(projection, view);
    const weatherProps: WeatherPropInstance[] = petWeatherPropsForPose(performance, this.restRig[1]);
    this.boundsOnly = true;
    this.drawTree(this.rig, this.identity);
    const petBounds = this.bounds.get('pet');
    for (const wp of weatherProps) {
      this.raster(wp.mesh as RasterMesh, wp.matrix, wp.name, 1, petBounds);
    }
    this.boundsOnly = false;
    const bounds = this.bounds.get('pet');
    if (!bounds) throw new Error('Missing pet portrait bounds');
    const x = (bounds.left + bounds.right) / (2 * size) - 0.5;
    const y = (bounds.top + bounds.bottom) / (2 * size) - 0.5;
    const span = Math.max(bounds.right - bounds.left, bounds.bottom - bounds.top) / (size * 0.92);
    if (!(span > 0) || !Number.isFinite(span)) throw new Error('Invalid pet portrait bounds');
    projection[0] /= span;
    projection[5] /= span;
    projection[8] = 2 * x / span;
    projection[9] = -2 * y / span;
    this.vp = multiply(projection, view);
    this.bounds.clear();
    this.drawTree(this.rig, this.identity);
    for (const wp of weatherProps) {
      this.raster(wp.mesh as RasterMesh, wp.matrix, wp.name, 1, undefined);
    }
    return { pixelMap: this.pixelMap(), x: x, y: y, span: span };
  }

  private pixelMap(alphaType: image.AlphaType = image.AlphaType.PREMUL): image.PixelMap {
    const frame = image.createPixelMapSync(this.pixels.buffer, {
      size: { width: this.rasterW, height: this.rasterH }, srcPixelFormat: image.PixelMapFormat.RGBA_8888,
      pixelFormat: image.PixelMapFormat.RGBA_8888, alphaType: alphaType
    });
    if (!frame) throw new Error('Unable to create pet PixelMap');
    return frame;
  }

  private encode(x: number): number {
    return this.display[Math.min(4095, Math.max(0, (x * 4095 + 0.5) | 0))];
  }

  private raster(mesh: RasterMesh, m: Float32Array, name: string, yScale: number, bounds: ProjectedPetBounds | undefined): void {
    const positions = mesh.positions, normals = mesh.normals, uv = mesh.uv;
    const ix = mesh.indices, mat = mesh.material, pbr = mat.pbrMetallicRoughness;
    const body = mat.name === 'Mat_PetBody';
    const floor = name.startsWith('Floor_Board_');
    const haze=mat.name.startsWith('Mat_PetWorldHaze_');
    const bakedGround = haze||mat.name.startsWith('Mat_PetWorldBake_');
    const unlit=mat.extensions?.KHR_materials_unlit!==undefined;
    const bakedColors=mesh.bakedColors;
    const actorLight=this.roomRendering&&this.worldLights.length>0&&petStageTarget(name)==='pet';
    const pathPool = mat.name.startsWith('Mat_PetWorldPool_');
    const tint = body ? this.tint : (mat.name === 'Mat_AlbumArt' ? ALBUM_ART_TINT : (pbr.baseColorFactor ?? UNIT));
    const embedded = this.embedded[pbr.baseColorTexture?.index ?? -1];
    const texture = body ? this.bodyTexture : (mat.name === 'Mat_FramedPhoto' ? (this.framedPhoto ?? embedded) : embedded);
    const emission = (mat.name === 'Mat_WindowGlass' ? this.roomRendering && !this.dark : (mat.name.startsWith('Mat_PetWorldGlow_')||mat.name==='Mat_AccentFilament'||this.lit)) ? (mat.emissiveFactor ?? ZERO) : ZERO;
    const er = emission[0], eg = emission[1], eb = emission[2];
    const darkGlass = this.dark && mat.name === 'Mat_WindowGlass';
    const tr = tint[0] * (darkGlass ? .22 : 1), tg = tint[1] * (darkGlass ? .31 : 1),
      tb = tint[2] * (darkGlass ? .46 : 1);
    const p = multiply(this.vp, m);
    // Inverse transpose (up to a common determinant), including scaled hats.
    const a = m[0], b = m[1], c = m[2], d = m[4], e = m[5], f = m[6], g = m[8], h = m[9], k = m[10];
    const nx0=e*k-f*h, nx1=f*g-d*k, nx2=d*h-e*g;
    const ny0=h*c-k*b, ny1=k*a-g*c, ny2=g*b-h*a;
    const nz0=b*f-c*e, nz1=c*d-a*f, nz2=a*e-b*d;
    const lx = this.bulb[0], ly = this.bulb[1], lz = this.bulb[2];
    const halfW = this.rasterW / 2, halfH = this.rasterH / 2;
    const depth = this.depth, pixels = this.pixels, linear = this.linear;
    const texSize = bakedGround ? GROUND_TEX_SIZE : TEX_SIZE;
    const texMax = texSize - 1;
    const bakedFill = bakedGround ? (mat.emissiveFactor?.[0] ?? 0) : 0;
    const normalMap = body ? this.bodyNormal : undefined;
    const outdoor=this.roomRendering&&this.stagedWorld!=='room';
    const ambient = outdoor?(this.dark?.37:.46):this.dark ? (this.lit ? .14 : .05) : (this.roomRendering ? .29 : .39);
    const key = outdoor?(this.dark?.53:1.70):this.dark ? (this.lit ? .15 : .03) : (this.roomRendering ? 2.35 : 1.32);
    const sunX = this.roomRendering && !this.dark ? -.84 : -.39;
    const sunY = this.roomRendering && !this.dark ? .46 : .79;
    const sunZ = this.roomRendering && !this.dark ? -.28 : .47;
    const keyGreen = this.dark ? (outdoor?.90:.72) : .94;
    const keyBlue = this.dark ? (outdoor?1:.51) : .81;
    const stride = 16;
    const scratch = positions.length / 3 * stride;
    if (this.vertexData.length < scratch + 2 * stride) this.vertexData = new Float32Array(scratch + 2 * stride);
    const v = this.vertexData;
    for (let i=0,j=0,u=0; i<positions.length; i+=3,j+=stride,u+=2) {
      const x=positions[i], y=positions[i+1]*yScale, z=positions[i+2];
      const wx=a*x+d*y+g*z+m[12], wy=b*x+e*y+h*z+m[13], wz=c*x+f*y+k*z+m[14];
      const clipW = p[3]*x+p[7]*y+p[11]*z+p[15];
      const invW = 1 / (Math.abs(clipW) > 1e-10 ? clipW : 1e-10);
      v[j+14] = clipW;
      v[j+15]=haze&&bakedColors?bakedColors[(i/3)*4+3]/255:1;
      v[j]=(1+(p[0]*x+p[4]*y+p[8]*z+p[12])*invW)*halfW;
      v[j+1]=(1-(p[1]*x+p[5]*y+p[9]*z+p[13])*invW)*halfH;
      v[j+2]=(p[2]*x+p[6]*y+p[10]*z+p[14])*invW;
      if (bounds && clipW >= CLIP_NEAR) {
        bounds.left = Math.min(bounds.left, v[j]);
        bounds.right = Math.max(bounds.right, v[j]);
        bounds.top = Math.min(bounds.top, v[j+1]);
        bounds.bottom = Math.max(bounds.bottom, v[j+1]);
        bounds.depth = Math.min(bounds.depth, v[j+2]);
      }
      if (this.boundsOnly) continue;
      v[j+3]=uv[u]*texMax; v[j+4]=uv[u+1]*texMax;
      if(unlit){
        const vi=(i/3)*4;
        v[j+5]=tr*(bakedColors?bakedColors[vi]/255:1);
        v[j+6]=tg*(bakedColors?bakedColors[vi+1]/255:1);
        v[j+7]=tb*(bakedColors?bakedColors[vi+2]/255:1);
        v[j+11]=0; v[j+12]=1; v[j+13]=0;
      }else{
        let nx=normals[i], ny=normals[i+1]/yScale, nz=normals[i+2];
        const sx=nx0*nx+ny0*ny+nz0*nz, sy=nx1*nx+ny1*ny+nz1*nz, sz=nx2*nx+ny2*ny+nz2*nz;
        const length = 1 / Math.sqrt(Math.max(1e-20, sx*sx + sy*sy + sz*sz));
        nx=sx*length; ny=sy*length; nz=sz*length;
        const hemi=0.5+0.5*ny, nd=sunX*nx+sunY*ny+sunZ*nz;
        const diffuse=Math.max(nd,0);
        const ao=1-0.14*(1-hemi)*Math.max(0,Math.min(1,(0.55-wy)/0.52));
        let point=0;
        if (this.lit && !floor) {
          const dx=lx-wx, dy=ly-wy, dz=lz-wz, dist=dx*dx+dy*dy+dz*dz;
          point=Math.max(0,(nx*dx+ny*dy+nz*dz)/Math.sqrt(Math.max(0.001,dist)))/(1+5*dist);
        }
        let red=0,green=0,blue=0;
        if(actorLight)for(let li=0;li<this.worldLights.length;li++){
          const src=this.worldLights[li];
          const dx=src[0]-wx,dy=src[1]-wy,dz=src[2]-wz;
          const d2=Math.max(.025,dx*dx+dy*dy+dz*dz);
          const strength=Math.max(0,(nx*dx+ny*dy+nz*dz)/Math.sqrt(d2))*(li===0?1.30:1.03)/(.48+d2);
          red+=strength; green+=strength*(li===0?.60:.73); blue+=strength*(li===0?.28:.37);
        }
        v[j+5]=tr*(ao*(ambient+.13*hemi+key*diffuse+1.65*point)+red);
        v[j+6]=tg*(ao*(ambient+.15*hemi+key*keyGreen*diffuse+.91*point)+green);
        v[j+7]=tb*(ao*(ambient+.22*hemi+key*keyBlue*diffuse+.40*point)+blue);
        v[j+11]=nx; v[j+12]=ny; v[j+13]=nz;
      }
      v[j+8]=wx; v[j+9]=wy; v[j+10]=wz;
    }
    if (this.boundsOnly) return;
    // Strip off triangles behind the camera before dividing by W. In particular,
    // floorboards can straddle the camera when the wardrobe or picture is framed.
    const contour: number[] = [0, 0, 0, 0];
    for (let i=0; i<ix.length; i+=3) {
      const va=ix[i]*stride, vb=ix[i+1]*stride, vc=ix[i+2]*stride;
      let count = 3;
      contour[0]=va; contour[1]=vb; contour[2]=vc;
      if (v[va+14] < CLIP_NEAR || v[vb+14] < CLIP_NEAR || v[vc+14] < CLIP_NEAR) {
        count = 0;
        let next = scratch;
        let prev = vc;
        for (let corner=0; corner<3; ++corner) {
          const cur = ix[i+corner]*stride;
          const fromW=v[prev+14], toW=v[cur+14];
          if ((fromW >= CLIP_NEAR) !== (toW >= CLIP_NEAR)) {
            const t=(CLIP_NEAR-fromW)/(toW-fromW);
            const aWeight=(1-t)*fromW/CLIP_NEAR, bWeight=t*toW/CLIP_NEAR;
            v[next]=v[prev]*aWeight+v[cur]*bWeight;
            v[next+1]=v[prev+1]*aWeight+v[cur+1]*bWeight;
            v[next+2]=-1;
            for (let k=3;k<14;++k) v[next+k]=v[prev+k]+(v[cur+k]-v[prev+k])*t;
            v[next+14]=CLIP_NEAR;
            v[next+15]=v[prev+15]+(v[cur+15]-v[prev+15])*t;
            contour[count++]=next;
            next += stride;
          }
          if (toW >= CLIP_NEAR) contour[count++]=cur;
          prev = cur;
        }
      }
      for (let fan=1;fan+1<count;++fan) {
        const a=contour[0],b=contour[fan],c=contour[fan+1];
        const ax=v[a], ay=v[a+1], bx=v[b], by=v[b+1], cx=v[c], cy=v[c+1];
        const abx=bx-ax, aby=by-ay, acx=cx-ax, acy=cy-ay;
        const area=abx*acy-aby*acx;
        if (area >= -0.00001) continue; // glTF front faces are CCW before Y inversion.
        const minX=Math.max(0,Math.ceil(Math.min(ax,bx,cx)-0.5));
        const maxX=Math.min(this.rasterW-1,Math.floor(Math.max(ax,bx,cx)-0.5));
        const minY=Math.max(0,Math.ceil(Math.min(ay,by,cy)-0.5));
        const maxY=Math.min(this.rasterH-1,Math.floor(Math.max(ay,by,cy)-0.5));
        if (minX > maxX || minY > maxY) continue;
        // Derive the UV tangent frame from world-space edges; preserve mirrored UV handedness.
        const u1=v[b+3]-v[a+3], u2=v[c+3]-v[a+3], v1=v[b+4]-v[a+4], v2=v[c+4]-v[a+4];
        const determinant=u1*v2-u2*v1;
        const sign=determinant < 0 ? -1 : 1;
        const tx0=sign*((v[b+8]-v[a+8])*v2-(v[c+8]-v[a+8])*v1);
        const ty0=sign*((v[b+9]-v[a+9])*v2-(v[c+9]-v[a+9])*v1);
        const tz0=sign*((v[b+10]-v[a+10])*v2-(v[c+10]-v[a+10])*v1);
        const inv=1/area, du=acy*inv, dw=-aby*inv;
        const ia=1/v[a+14], ib=1/v[b+14], ic=1/v[c+14];
        for (let y=minY; y<=maxY; ++y) {
          const dx=minX+0.5-ax, dy=y+0.5-ay;
          let u=(dx*acy-dy*acx)*inv, w=(abx*dy-aby*dx)*inv;
          let offset=y*this.rasterW+minX;
          for (let x=minX; x<=maxX; ++x,++offset,u+=du,w+=dw) {
            const q=1-u-w;
            if (u < -1e-6 || w < -1e-6 || q < -1e-6) continue;
            const z=q*v[a+2]+u*v[b+2]+w*v[c+2];
            if (z >= 1 || z >= depth[offset]) continue;
            if(haze&&texture){
              const aq=q*ia,bu=u*ib,cw=w*ic,scale=1/(aq+bu+cw);
              const alpha=(aq*v[a+15]+bu*v[b+15]+cw*v[c+15])*scale;
              const tx=Math.max(0,Math.min(texMax,((aq*v[a+3]+bu*v[b+3]+cw*v[c+3])*scale+.5)|0));
              const ty=Math.max(0,Math.min(texMax,((aq*v[a+4]+bu*v[b+4]+cw*v[c+4])*scale+.5)|0));
              const i=(ty*texSize+tx)*4, old=pixels[offset], weight=1-alpha;
              pixels[offset]=(Math.round(alpha*texture[i]+weight*(old&255))|
                Math.round(alpha*texture[i+1]+weight*((old>>>8)&255))<<8|
                Math.round(alpha*texture[i+2]+weight*((old>>>16)&255))<<16|
                Math.round(alpha*255+weight*(old>>>24))<<24)>>>0;
              continue;
            }
            if (mat.alphaMode === 'BLEND' && texture) {
              const aq=pathPool?q*ia:q, bu=pathPool?u*ib:u, cw=pathPool?w*ic:w;
              const scale=pathPool?1/(aq+bu+cw):1;
              const tx=Math.max(0,Math.min(texMax,((aq*v[a+3]+bu*v[b+3]+cw*v[c+3])*scale+0.5)|0));
              const ty=Math.max(0,Math.min(texMax,((aq*v[a+4]+bu*v[b+4]+cw*v[c+4])*scale+0.5)|0));
              const ti=(ty*TEX_SIZE+tx)*4;
              const amount = texture[ti+3] / 255 * (pbr.baseColorFactor?.[3] ?? 1);
              const old = pixels[offset];
              if (amount > .005 && (old >>> 24) > 0) {
                const weight = 1 - amount;
                const baked = name.startsWith('Baked_');
                pixels[offset] = packed(((old & 255)*weight + (pathPool ? texture[ti] : (baked ? 255 : 40))*amount) | 0,
                  (((old >>> 8) & 255)*weight + (pathPool ? texture[ti+1] : (baked ? (this.dark ? 182 : 233) : 31))*amount) | 0,
                  (((old >>> 16) & 255)*weight + (pathPool ? texture[ti+2] : (baked ? (this.dark ? 103 : 178) : 24))*amount) | 0);
              }
              continue;
            }
            const glass=mat.alphaMode==='BLEND'&&!texture;
            if(!glass)depth[offset]=z;
            let r=q*v[a+5]+u*v[b+5]+w*v[c+5];
            let g=q*v[a+6]+u*v[b+6]+w*v[c+6];
            let b0=q*v[a+7]+u*v[b+7]+w*v[c+7];
            if (floor) {
              const px=q*v[a+8]+u*v[b+8]+w*v[c+8], py=q*v[a+9]+u*v[b+9]+w*v[c+9];
              const pz=q*v[a+10]+u*v[b+10]+w*v[c+10];
              const shadow=1;
              let glow=0;
              if (this.lit) {
                const d2=(lx-px)**2+(ly-py)**2+(lz-pz)**2;
                glow=Math.max(0,ly-py)/(Math.sqrt(Math.max(0.001,d2))*(1+5*d2));
              }
              r=(r+tr*2.3*glow)*shadow; g=(g+tg*1.2*glow)*shadow; b0=(b0+tb*0.43*glow)*shadow;
            }
            if (texture || normalMap) {
              // Screen-linear UVs displace the shore on the long ground plane.
              const aq=bakedGround?q*ia:q, bu=bakedGround?u*ib:u, cw=bakedGround?w*ic:w;
              const uvScale=bakedGround?1/(aq+bu+cw):1;
              const tx=Math.max(0,Math.min(texMax,((aq*v[a+3]+bu*v[b+3]+cw*v[c+3])*uvScale+0.5)|0));
              const ty=Math.max(0,Math.min(texMax,((aq*v[a+4]+bu*v[b+4]+cw*v[c+4])*uvScale+0.5)|0));
              const texel=(ty*texSize+tx)*4;
              if (normalMap && Math.abs(determinant) > 1e-6) {
                let nx=q*v[a+11]+u*v[b+11]+w*v[c+11];
                let ny=q*v[a+12]+u*v[b+12]+w*v[c+12];
                let nz=q*v[a+13]+u*v[b+13]+w*v[c+13];
                const invN=1/Math.sqrt(Math.max(1e-12,nx*nx+ny*ny+nz*nz));
                nx*=invN; ny*=invN; nz*=invN;
                const dot=nx*tx0+ny*ty0+nz*tz0;
                let tx=tx0-dot*nx, ty=ty0-dot*ny, tz=tz0-dot*nz;
                const invT=1/Math.sqrt(Math.max(1e-12,tx*tx+ty*ty+tz*tz));
                tx*=invT; ty*=invT; tz*=invT;
                const mx=(normalMap[texel]/127.5-1)*this.normalStrength;
                const my=sign*(normalMap[texel+1]/127.5-1)*this.normalStrength, mz=normalMap[texel+2]/127.5-1;
                const px=tx*mx+(ny*tz-nz*ty)*my+nx*mz;
                const py=ty*mx+(nz*tx-nx*tz)*my+ny*mz;
                const pz=tz*mx+(nx*ty-ny*tx)*my+nz*mz;
                const invP=1/Math.sqrt(Math.max(1e-12,px*px+py*py+pz*pz));
                const relief=key*(Math.max(0,(sunX*px+sunY*py+sunZ*pz)*invP)-Math.max(0,sunX*nx+sunY*ny+sunZ*nz));
                r+=tr*relief; g+=tg*keyGreen*relief; b0+=tb*keyBlue*relief;
              }
              if (texture) {
                r=(r+bakedFill)*linear[texture[texel]];
                g=(g+bakedFill)*linear[texture[texel+1]];
                b0=(b0+bakedFill)*linear[texture[texel+2]];
              }
            }
            const rr=this.encode(r+er*.35), gg=this.encode(g+eg*.35), bb=this.encode(b0+eb*.35);
            if(glass){
              const opacity=pbr.baseColorFactor?.[3]??1,old=pixels[offset],weight=1-opacity;
              const alpha=Math.round(255*opacity+(old>>>24)*weight);
              pixels[offset]=(Math.round(rr*opacity+(old&255)*weight)|
                Math.round(gg*opacity+((old>>>8)&255)*weight)<<8|
                Math.round(bb*opacity+((old>>>16)&255)*weight)<<16|alpha<<24)>>>0;
            }else pixels[offset]=packed(rr,gg,bb);
          }
        }
      }
    }
  }
}
