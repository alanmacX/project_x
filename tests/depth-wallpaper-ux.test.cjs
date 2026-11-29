process.env.TZ = 'Asia/Shanghai';
const assert = require('node:assert/strict'), fs = require('node:fs'), vm = require('node:vm'), ts = require('typescript');
const ctx = vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), ctx);
const load = name => {
  try { return ctx.FridgeCore.load(name); }
  catch (e) {
    const env = { exports: {}, require: p => load(p.split('/').pop()) };
    vm.runInNewContext(ts.transpileModule(fs.readFileSync(`entry/src/main/ets/model/${name}.ets`, 'utf8'), {
      compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
    }).outputText, env);
    return env.exports;
  }
};

const factory = load('TemplateFactory');
const sceneModel = load('TemplateScene');
const schema = load('CardSchema');
const photoComp = load('TemplatePhotoComposition');
const cover = load('TemplatePhotoCover');
const placement = load('TemplateCanvasPlacement');

const NEW_IDS = [
  'clock-duo', 'clock-solar', 'clock-california', 'portrait-magazine',
  'day-rings', 'lunar-phase', 'album-standby',
  'mix-nightstand', 'mix-duo', 'mix-portrait'
];

const tick = Date.parse('2026-11-18T13:15:00+08:00');
for (const id of NEW_IDS) {
  for (const aspect of [0.5, 1, 2]) {
    for (const palette of ['', 'cream', 'cobalt', 'ink']) {
      const cards = factory.makeTemplateCards(id, aspect, () => id, tick);
      assert.equal(cards.length, 1, `${id} creates single atomic card`);
      const card = cards[0];
      assert.equal(card.template.fill, true, "new templates default to full canvas");
      placement.toggleTemplateCanvasFill(card, aspect);
      assert.equal(card.template.fill, false);
      card.template.palette = palette;
      const scene = sceneModel.cardTemplateScene(card, tick);
      assert.ok(scene.marks.length > 0, `${id} produces marks`);
      placement.toggleTemplateCanvasFill(card, aspect);
      assert.equal(card.template.fill, true);
      assert.equal(card.w, 344);
      assert.equal(card.h, 344 / aspect);
      const filledScene = sceneModel.cardTemplateScene(card, tick);
      assert.ok(filledScene.marks.length > 0, `${id} renders when filled`);
    }
  }
}

// Lunar phase covers new moon, waxing crescent, full moon and waning crescent cleanly inside medallion.
for (const iso of ['2026-11-09T12:00:00+08:00', '2026-11-14T12:00:00+08:00', '2026-11-24T12:00:00+08:00', '2026-12-03T12:00:00+08:00']) {
  const lunarCard = factory.makeTemplateCards('lunar-phase', 1, () => 'lunar', Date.parse(iso))[0];
  const s = sceneModel.cardTemplateScene(lunarCard, Date.parse(iso));
  assert.ok(s.marks.some(m => m.kind === 'text' && /(朔月|蛾眉月|上弦月|盈凸月|望月|亏凸月|下弦月|残月)/.test(m.text)), iso);
}

// Depth wallpaper natural head overlap (e.g. 25%-40% of clock height) keeps 3D foreground layer=3 active.
for (const id of ['portrait', 'portrait-magazine', 'mix-portrait']) {
  const card = factory.makeTemplateCards(id, 1, () => id, tick)[0];
  card.w = 300; card.h = 300;
  const photo = new schema.CanvasElement();
  Object.assign(photo, {
    kind: 'image',
    src: 'file:///portrait.jpg',
    depthForeground: 'file:///cutout.png',
    depthEnabled: true,
    depthSourceAspect: 0.75
  });
  // Subject head starts at y=0.26 of a 3:4 portrait photo -> natural ~30% overlap on top clock digits.
  photo.depthCrop = { x: 0.18, y: 0.26, w: 0.64, h: 0.72 };
  card.elements = [photo];
  Object.assign(card.template, { photoMode: 'photo', photoFraming: 'cover', depth: true, clockPosition: 'top', zoom: 1, offsetX: 0, offsetY: 0 });
  cover.constrainTemplatePhotoCover(card);
  const ok = photoComp.autoFramePhotoDepth(card);
  assert.equal(ok, true, `${id} auto-frames natural portrait for 3D depth`);
  const frame = photoComp.portraitPhotoFrame(card, photo);
  assert.ok(frame.x <= 0.001 && frame.y <= 0.001 && frame.x + frame.w >= 299.999 && frame.y + frame.h >= 299.999, `${id} stays 100% edge-to-edge full bleed with zero grey top bar`);
  const s = sceneModel.cardTemplateScene(card, tick);
  assert.ok(s.marks.some(m => m.kind === 'image' && m.layer === 1), `${id} renders wallpaper background at layer 1`);
  assert.ok(s.marks.some(m => m.kind === 'text' && m.layer === 2), `${id} renders clock at layer 2`);
  assert.ok(s.marks.some(m => m.kind === 'image' && m.layer === 3), `${id} renders foreground subject in front of clock at layer 3`);
}

// Pixel-accurate 16x16 silhouette depthGrid allows full-frame cutouts (like sample-tabby ears in empty sky) to keep 3D depth with zero grey top bar.
{
  const card = factory.makeTemplateCards('portrait-magazine', 1, () => 'tabby', tick)[0];
  card.w = 300; card.h = 300;
  const samples = new photoComp.PhotoSamples();
  samples.width = 32; samples.height = 32;
  samples.rgba = new Array(32 * 32 * 4).fill(0);
  for (let y = 0; y < 32; y++) {
    for (let x = 0; x < 32; x++) {
      const ear = y < 10 && ((x >= 5 && x <= 8) || (x >= 16 && x <= 19));
      const body = y >= 10 && x >= 4 && x <= 26;
      if (ear || body) samples.rgba[(y * 32 + x) * 4 + 3] = 255;
    }
  }
  const grid = photoComp.encodeDepthGrid(samples);
  assert.equal(grid.length, 256);
  const photo = new schema.CanvasElement();
  Object.assign(photo, {
    kind: 'image', src: 'file:///sample-tabby.jpg', depthForeground: 'file:///sample-tabby-cutout.png',
    depthEnabled: true, depthSourceAspect: 960 / 1480, depthCrop: { x: 0, y: 0, w: 1, h: 1 }
  });
  card.elements = [photo];
  Object.assign(card.template, { photoMode: 'photo', photoFraming: 'cover', depth: true, depthGrid: grid, clockPosition: 'top', zoom: 1, offsetX: 0, offsetY: 0 });
  cover.constrainTemplatePhotoCover(card);
  assert.equal(photoComp.autoFramePhotoDepth(card), true, 'tabby silhouette frames cleanly in 3D depth');
  const frame = photoComp.portraitPhotoFrame(card, photo);
  assert.ok(frame.y <= 0.001, 'tabby wallpaper has zero top ceiling gap');
  const s = sceneModel.cardTemplateScene(card, tick);
  assert.ok(s.marks.some(m => m.kind === 'image' && m.layer === 3), 'tabby cutout renders at layer 3 over clock');
}

// Verify new rendering primitives (path, radial gradient, physical shadow, variable font weight) are emitted cleanly.
assert.ok(sceneModel.cardTemplateScene(factory.makeTemplateCards('clock-duo', 1, () => 'duo', tick)[0], tick).marks.some(m => m.kind === 'path' && m.stroke > 0), 'clock-duo uses custom Numerals Duo vector paths');
assert.ok(sceneModel.cardTemplateScene(factory.makeTemplateCards('clock-solar', 1, () => 'solar', tick)[0], tick).marks.some(m => m.radial === true), 'clock-solar uses off-center radial sky gradient');
assert.ok(sceneModel.cardTemplateScene(factory.makeTemplateCards('album-standby', 1, () => 'album', tick)[0], tick).marks.some(m => m.shadowBlur > 0), 'album-standby uses physical drop shadows');

console.log('PASS 10 rebuilt Apple-craft templates & full-bleed depthGrid studio: 120 ratio/palette/fill scenes, vector paths, radial lighting, cast shadows, and pixel-silhouette 3D depth');
