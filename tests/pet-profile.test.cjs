const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require('./helpers/typescript.cjs');

const source = fs.readFileSync('entry/src/main/ets/model/PetProfile.ets', 'utf8');
const exportsObject = {};
vm.runInNewContext(ts.transpileModule(source, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
}).outputText, { exports: exportsObject });

(async () => {
  const { PET_STORAGE_KEY, loadPetProfile, savePetProfile } = exportsObject;
  let saved = JSON.stringify({ species: 'shiba-bun', name: '橘子', paletteId: 'cocoa-toast', affection: 84 });
  let flushes = 0;
  const prefs = {
    async get(key) { assert.equal(key, PET_STORAGE_KEY); return saved; },
    async put(key, value) { assert.equal(key, PET_STORAGE_KEY); saved = value; },
    async flush() { ++flushes; }
  };

  const legacy = await loadPetProfile(prefs);
  assert.equal(legacy.species, 'mochi-cat');
  assert.equal(legacy.paletteId, 'cocoa-toast');
  assert.equal(legacy.name, '橘子');
  assert.equal(legacy.affection, 84);
  assert.equal(legacy.lampVisible, true);
  assert.equal(legacy.roomDetailsVisible, true);
  assert.equal(legacy.lampOn, false);
  assert.equal(legacy.framePhotoId, '');
  assert.equal(exportsObject.normalizePetProfile({ framePhotoId: '../../../unrelated' }).framePhotoId, '');

  Object.assign(legacy, {
    species: 'cloud-bunny', hat: 'ribbon', eyewear: 'round-glasses',
    lampVisible: false, lampOn: true, plantVisible: false, vinylVisible: false, roomDetailsVisible: false,
    framePhotoId: '1795934000000-246135'
  });
  await savePetProfile(prefs, legacy);
  const restored = await loadPetProfile(prefs);
  for (const key of ['species', 'hat', 'eyewear', 'lampVisible', 'lampOn', 'plantVisible', 'vinylVisible', 'roomDetailsVisible', 'framePhotoId']) {
    assert.equal(restored[key], legacy[key], key);
  }
  assert.equal(restored.lampConfigured, true, 'legacy lamp-on preference is retained');
  assert.equal(legacy.lampConfigured, false, 'legacy default follows room lighting');
  assert.equal(flushes, 1);
  assert.deepEqual(Array.from(restored.framePhotoIds), [restored.framePhotoId]);
  assert.equal(restored.frameShuffle, false);

  Object.assign(restored, {
    species: 'star-puff', hat: 'bunny', materialId: 'felt', roomLighting: 'night',
    lampOn: false, lampConfigured: true
  });
  await savePetProfile(prefs, restored);
  const night = await loadPetProfile(prefs);
  for (const key of ['species', 'hat', 'materialId', 'roomLighting', 'lampOn', 'lampConfigured']) {
    assert.equal(night[key], restored[key], key);
  }
  const first = night.framePhotoId;
  const second = '1795934000001-246136';
  Object.assign(night, { framePhotoIds: [first, '../../other', second, second], frameShuffle: true });
  await savePetProfile(prefs, night);
  const album = await loadPetProfile(prefs);
  assert.deepEqual(Array.from(album.framePhotoIds), [first, second]);
  assert.equal(album.frameShuffle, true);
  assert.equal(exportsObject.petBodyMesh(night.species), 'Body_Star');
  assert.equal(exportsObject.normalizePetProfile({ hat: 'halo', roomLighting: 'day' }).hat, 'halo');
})().catch((error) => { console.error(error); process.exitCode = 1; });
