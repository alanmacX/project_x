/**
 * Procedural 3D weather props rendered inside PetSoftware3D's Z-buffer
 * so clouds, sun, umbrella, raindrops, snow, and moon physically wrap around
 * XiaoTie with unified PBR shading and native 2x ImageKit AA.
 */

export interface WeatherPropPbr {
  baseColorFactor?: number[];
}

export interface WeatherPropMaterial {
  name: string;
  alphaMode?: string;
  pbrMetallicRoughness: WeatherPropPbr;
  emissiveFactor?: number[];
}

export interface WeatherPropMesh {
  positions: Float32Array;
  normals: Float32Array;
  uv: Float32Array;
  indices: Uint16Array;
  material: WeatherPropMaterial;
}

export interface WeatherPropInstance {
  mesh: WeatherPropMesh;
  matrix: Float32Array;
  name: string;
}

function makeMat(r: number, g: number, b: number, emissive?: number[]): WeatherPropMaterial {
  const pbr: WeatherPropPbr = { baseColorFactor: [r, g, b, 1] };
  const mat: WeatherPropMaterial = {
    name: emissive ? 'Mat_AccentFilament' : 'Mat_WeatherProp',
    pbrMetallicRoughness: pbr,
    emissiveFactor: emissive
  };
  return mat;
}

function buildTransform(tx: number, ty: number, tz: number, sx: number, sy: number, sz: number, rz: number = 0): Float32Array {
  const c: number = Math.cos(rz);
  const s: number = Math.sin(rz);
  return new Float32Array([
    c * sx, s * sx, 0, 0,
    -s * sy, c * sy, 0, 0,
    0, 0, sz, 0,
    tx, ty, tz, 1
  ]);
}

function makeSphereMesh(rings: number, segs: number, mat: WeatherPropMaterial, ySquash: number = 1, topOnly: boolean = false): WeatherPropMesh {
  const maxTheta: number = topOnly ? Math.PI * 0.56 : Math.PI;
  const vCount: number = (rings + 1) * (segs + 1);
  const positions: Float32Array = new Float32Array(vCount * 3);
  const normals: Float32Array = new Float32Array(vCount * 3);
  const uv: Float32Array = new Float32Array(vCount * 2);
  let p: number = 0;
  let u: number = 0;
  for (let r = 0; r <= rings; r++) {
    const v: number = r / rings;
    const theta: number = v * maxTheta;
    const st: number = Math.sin(theta);
    const ct: number = Math.cos(theta);
    for (let s = 0; s <= segs; s++) {
      const uf: number = s / segs;
      const phi: number = uf * Math.PI * 2;
      const x: number = st * Math.cos(phi);
      const y: number = ct * ySquash;
      const z: number = st * Math.sin(phi);
      positions[p] = x;
      positions[p + 1] = y;
      positions[p + 2] = z;
      const ny: number = ct / ySquash;
      const inv: number = 1 / Math.hypot(x, ny, z);
      normals[p] = x * inv;
      normals[p + 1] = ny * inv;
      normals[p + 2] = z * inv;
      p += 3;
      uv[u] = uf;
      uv[u + 1] = v;
      u += 2;
    }
  }
  const indices: Uint16Array = new Uint16Array(rings * segs * 6);
  let k: number = 0;
  for (let r = 0; r < rings; r++) {
    for (let s = 0; s < segs; s++) {
      const a: number = r * (segs + 1) + s;
      const b: number = a + segs + 1;
      indices[k++] = a;
      indices[k++] = b;
      indices[k++] = a + 1;
      indices[k++] = a + 1;
      indices[k++] = b;
      indices[k++] = b + 1;
    }
  }
  return { positions, normals, uv, indices, material: mat };
}

function makeDropMesh(mat: WeatherPropMaterial): WeatherPropMesh {
  const rings: number = 12;
  const segs: number = 14;
  const vCount: number = (rings + 1) * (segs + 1);
  const positions: Float32Array = new Float32Array(vCount * 3);
  const normals: Float32Array = new Float32Array(vCount * 3);
  const uv: Float32Array = new Float32Array(vCount * 2);
  let p: number = 0;
  let u: number = 0;
  for (let r = 0; r <= rings; r++) {
    const v: number = r / rings;
    const theta: number = v * Math.PI;
    const taper: number = Math.pow(Math.sin(theta * 0.5), 0.72);
    const rad: number = Math.sin(theta) * taper;
    const y: number = Math.cos(theta) * 1.35;
    for (let s = 0; s <= segs; s++) {
      const uf: number = s / segs;
      const phi: number = uf * Math.PI * 2;
      const x: number = rad * Math.cos(phi);
      const z: number = rad * Math.sin(phi);
      positions[p] = x;
      positions[p + 1] = y;
      positions[p + 2] = z;
      const inv: number = 1 / Math.max(0.001, Math.hypot(x, y * 0.65, z));
      normals[p] = x * inv;
      normals[p + 1] = y * 0.65 * inv;
      normals[p + 2] = z * inv;
      p += 3;
      uv[u] = uf;
      uv[u + 1] = v;
      u += 2;
    }
  }
  const indices: Uint16Array = new Uint16Array(rings * segs * 6);
  let k: number = 0;
  for (let r = 0; r < rings; r++) {
    for (let s = 0; s < segs; s++) {
      const a: number = r * (segs + 1) + s;
      const b: number = a + segs + 1;
      indices[k++] = a;
      indices[k++] = b;
      indices[k++] = a + 1;
      indices[k++] = a + 1;
      indices[k++] = b;
      indices[k++] = b + 1;
    }
  }
  return { positions, normals, uv, indices, material: mat };
}

let sunCoreMesh: WeatherPropMesh | null = null;
let sunRayMesh: WeatherPropMesh | null = null;
let cloudMesh: WeatherPropMesh | null = null;
let rainCloudMesh: WeatherPropMesh | null = null;
let umbrellaCanopyMesh: WeatherPropMesh | null = null;
let umbrellaHandleMesh: WeatherPropMesh | null = null;
let dropMesh: WeatherPropMesh | null = null;
let snowMesh: WeatherPropMesh | null = null;
let moonMesh: WeatherPropMesh | null = null;

function ensureMeshes(): void {
  if (sunCoreMesh) return;
  sunCoreMesh = makeSphereMesh(14, 20, makeMat(1.0, 0.72, 0.16, [0.42, 0.25, 0.03]));
  sunRayMesh = makeSphereMesh(8, 12, makeMat(1.0, 0.80, 0.26, [0.30, 0.19, 0.03]), 2.2);
  cloudMesh = makeSphereMesh(14, 18, makeMat(0.96, 0.97, 0.99, [0.06, 0.06, 0.07]));
  rainCloudMesh = makeSphereMesh(14, 18, makeMat(0.64, 0.72, 0.82, [0.04, 0.05, 0.07]));
  umbrellaCanopyMesh = makeSphereMesh(14, 22, makeMat(0.95, 0.76, 0.24, [0.10, 0.07, 0.01]), 0.62, true);
  umbrellaHandleMesh = makeSphereMesh(10, 12, makeMat(0.45, 0.34, 0.26), 1.0);
  dropMesh = makeDropMesh(makeMat(0.32, 0.68, 0.96, [0.08, 0.18, 0.28]));
  snowMesh = makeSphereMesh(10, 14, makeMat(0.92, 0.97, 1.0, [0.14, 0.17, 0.22]));
  moonMesh = makeSphereMesh(14, 20, makeMat(1.0, 0.86, 0.42, [0.36, 0.27, 0.08]));
}

function pushCloud(out: WeatherPropInstance[], mesh: WeatherPropMesh, cx: number, cy: number, cz: number, scale: number, prefix: string): void {
  const puffs: number[][] = [
    [0, 0.05, 0, 0.24, 0.21, 0.20],
    [-0.19, -0.02, 0.02, 0.18, 0.16, 0.16],
    [0.20, -0.03, 0.01, 0.19, 0.16, 0.16],
    [-0.08, 0.12, -0.03, 0.17, 0.15, 0.15],
    [0.10, 0.10, -0.02, 0.16, 0.15, 0.15]
  ];
  for (let i = 0; i < puffs.length; i++) {
    const p = puffs[i];
    out.push({
      mesh,
      matrix: buildTransform(cx + p[0] * scale, cy + p[1] * scale, cz + p[2] * scale, p[3] * scale, p[4] * scale, p[5] * scale),
      name: prefix + '_' + String(i)
    });
  }
}

/**
 * Returns 3D weather companion meshes placed in XiaoTie's rig coordinate space.
 * Only weather-specific poses receive 3D weather props; standard poses (rest/cheer/peek)
 * stay pure XiaoTie so existing countdown/battery/clock/timetable portraits remain crisp.
 */
export function petWeatherPropsForPose(pose: string, rigY: number): WeatherPropInstance[] {
  if (pose !== 'lounge' && pose !== 'wave' && pose !== 'shelter' && pose !== 'shiver' && pose !== 'stretch' && pose !== 'cloudsun' && pose !== 'moon') {
    return [];
  }
  ensureMeshes();
  const out: WeatherPropInstance[] = [];
  if (pose === 'lounge' || pose === 'wave') {
    // 3D golden sun floating top-right, gently warming XiaoTie
    const sx: number = 0.54;
    const sy: number = rigY + 0.60;
    const sz: number = -0.14;
    out.push({ mesh: sunCoreMesh!, matrix: buildTransform(sx, sy, sz, 0.24, 0.24, 0.24), name: 'Weather_SunCore' });
    for (let i = 0; i < 8; i++) {
      const ang: number = i * Math.PI / 4;
      const rx: number = sx + Math.cos(ang) * 0.34;
      const ry: number = sy + Math.sin(ang) * 0.34;
      out.push({ mesh: sunRayMesh!, matrix: buildTransform(rx, ry, sz, 0.036, 0.036, 0.036, ang - Math.PI / 2), name: 'Weather_SunRay_' + String(i) });
    }
  } else if (pose === 'cloudsun') {
    // 3D golden sun peeking behind a puffy 3D cumulus cloud beside XiaoTie
    const sx: number = 0.56;
    const sy: number = rigY + 0.66;
    out.push({ mesh: sunCoreMesh!, matrix: buildTransform(sx, sy, -0.26, 0.22, 0.22, 0.22), name: 'Weather_PartSun' });
    pushCloud(out, cloudMesh!, 0.36, rigY + 0.52, -0.10, 1.02, 'Weather_PartCloud');
  } else if (pose === 'moon') {
    // 3D glowing warm moon + floating 3D star orbs accompanying sleeping XiaoTie
    const mx: number = 0.52;
    const my: number = rigY + 0.62;
    out.push({ mesh: moonMesh!, matrix: buildTransform(mx, my, -0.12, 0.24, 0.24, 0.22), name: 'Weather_Moon' });
    out.push({ mesh: sunRayMesh!, matrix: buildTransform(-0.52, rigY + 0.58, 0.08, 0.048, 0.048, 0.048, 0), name: 'Weather_Star_0' });
    out.push({ mesh: sunRayMesh!, matrix: buildTransform(-0.52, rigY + 0.58, 0.08, 0.048, 0.048, 0.048, Math.PI / 2), name: 'Weather_Star_0b' });
    out.push({ mesh: sunRayMesh!, matrix: buildTransform(0.10, rigY + 0.78, -0.06, 0.036, 0.036, 0.036, 0), name: 'Weather_Star_1' });
    out.push({ mesh: sunRayMesh!, matrix: buildTransform(0.10, rigY + 0.78, -0.06, 0.036, 0.036, 0.036, Math.PI / 2), name: 'Weather_Star_1b' });
    pushCloud(out, rainCloudMesh!, -0.46, rigY + 0.34, -0.24, 0.72, 'Weather_NightCloud');
  } else if (pose === 'shelter') {
    // 3D tactile umbrella sheltering XiaoTie + glossy 3D raindrops beside it
    const uy: number = rigY + 0.50;
    out.push({ mesh: umbrellaCanopyMesh!, matrix: buildTransform(0.02, uy, 0.04, 0.66, 0.66, 0.66, -0.08), name: 'Weather_UmbrellaTop' });
    out.push({ mesh: umbrellaHandleMesh!, matrix: buildTransform(0.06, uy + 0.40, 0.04, 0.04, 0.07, 0.04, -0.08), name: 'Weather_UmbrellaTip' });
    out.push({ mesh: umbrellaHandleMesh!, matrix: buildTransform(0.32, rigY + 0.14, 0.18, 0.032, 0.38, 0.032, -0.12), name: 'Weather_UmbrellaShaft' });
    out.push({ mesh: dropMesh!, matrix: buildTransform(-0.58, rigY + 0.46, 0.12, 0.062, 0.062, 0.062, 0.16), name: 'Weather_Drop_0' });
    out.push({ mesh: dropMesh!, matrix: buildTransform(0.62, rigY + 0.32, 0.14, 0.056, 0.056, 0.056, 0.16), name: 'Weather_Drop_1' });
    out.push({ mesh: dropMesh!, matrix: buildTransform(-0.48, rigY + 0.08, 0.24, 0.048, 0.048, 0.048, 0.16), name: 'Weather_Drop_2' });
  } else if (pose === 'shiver') {
    // 3D snow cloud + floating 3D snow orbs wrapping in front & behind XiaoTie
    pushCloud(out, rainCloudMesh!, -0.44, rigY + 0.66, -0.14, 0.92, 'Weather_SnowCloud');
    out.push({ mesh: snowMesh!, matrix: buildTransform(-0.56, rigY + 0.22, 0.22, 0.068, 0.068, 0.068), name: 'Weather_Snow_0' });
    out.push({ mesh: snowMesh!, matrix: buildTransform(0.52, rigY + 0.48, 0.16, 0.074, 0.074, 0.074), name: 'Weather_Snow_1' });
    out.push({ mesh: snowMesh!, matrix: buildTransform(0.46, rigY + 0.06, 0.26, 0.056, 0.056, 0.056), name: 'Weather_Snow_2' });
    out.push({ mesh: snowMesh!, matrix: buildTransform(-0.28, rigY + 0.42, -0.26, 0.052, 0.052, 0.052), name: 'Weather_Snow_3' });
  } else if (pose === 'stretch') {
    // 3D puffy cumulus cloud gently cradling behind/beside XiaoTie
    pushCloud(out, cloudMesh!, 0.46, rigY + 0.54, -0.22, 1.05, 'Weather_Cloud');
    pushCloud(out, cloudMesh!, -0.48, rigY + 0.40, -0.26, 0.72, 'Weather_CloudB');
  }
  return out;
}
