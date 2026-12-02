// Render the same 3D portraits as HarmonyOS for the local timetable study.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const sharp = require('sharp');
const ts = require('typescript');
const project = path.resolve(__dirname, '..');
const models = path.join(project, 'entry/src/main/ets/model');
const raw = path.join(project, 'entry/src/main/resources/rawfile');
const dest = path.join(project, 'design/pet-timetable/study');
const image = {
  PixelMapFormat: { RGBA_8888: 0 },
  AlphaType: { PREMUL: 0 },
  createPixelMapSync(bytes) { return Buffer.from(bytes); },
  createImageSource(bytes) {
    return {
      async createPixelMap({ desiredSize: { width, height } }) {
        const rgba = await sharp(Buffer.from(bytes)).resize(width, height).ensureAlpha().raw().toBuffer();
        return { readPixelsToBufferSync: out => new Uint8Array(out).set(rgba), release() {} };
      },
      release() {}
    };
  }
};
const modules = new Map([
  ['@kit.ImageKit', { image }],
  ['@kit.ArkTS', { util: { TextDecoder: { create: () => ({ decodeToString: data => new TextDecoder().decode(data) }) } } }]
]);
function load(id) {
  if (modules.has(id)) return modules.get(id);
  if (id.startsWith('@kit.')) return {};
  const file = path.join(models, id + '.ets');
  const result = {};
  modules.set(id, result);
  const js = ts.transpileModule(fs.readFileSync(file, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText;
  vm.runInThisContext('(function(exports, require) {' + js + '\n})', { filename: file })(result, load);
  return result;
}
(async () => {
  const { PetSoftware3D } = load('./PetSoftware3D');
  const mascot = { species: 'star-puff', materialId: 'felt', color: '#A5AD93', hat: 'bunny', eyewear: 'blush-star',
    showLamp: false, showPlant: false, showVinyl: false, lampOn: false, darkMode: false };
  const renderer = await PetSoftware3D.load({ getRawFileContentSync: name => fs.readFileSync(path.join(raw, name)) });
  const size = 320;
  for (const pose of ['rest', 'peek', 'cheer']) {
    const { pixelMap } = renderer.portrait(mascot, size, pose);
    const target = path.join(dest, pose + '.webp');
    await sharp(pixelMap, { raw: { width: size, height: size, channels: 4 } }).webp({ quality: 89 }).toFile(target);
    console.log(target);
  }
  const labels = ['平常', '好奇', '开心', '松一口气', '犯困', '小惊讶'];
  const faces = ['calm', 'curious', 'joy', 'content', 'sleepy', 'surprised'];
  const rows = [
    ['star-puff', 'felt', '#A5AD93', 'bunny', 'blush-star'],
    ['cloud-bunny', 'clay', '#DABA91', 'sprout', 'round-glasses'],
    ['mochi-cat', 'ceramic', '#BCB0CD', 'none', 'none']
  ];
  const cells = [];
  for (const [row, [species, materialId, color, hat, eyewear]] of rows.entries()) {
    for (const [col, face] of faces.entries()) {
      const { pixelMap } = renderer.portrait({ ...mascot, species, materialId, color, hat, eyewear }, size, 'rest', face);
      const input = await sharp(pixelMap, { raw: { width: size, height: size, channels: 4 } })
        .resize(142, 142).png().toBuffer();
      cells.push({ input, left: 14 + col * 158, top: 48 + row * 148 });
    }
  }
  const captions = labels.map((label, col) => '<text x="' + (85 + col*158) + '" y="32">' + label + '</text>').join('');
  const legend = '<svg width="972" height="48"><g fill="#313A34" font-size="18" font-family="PingFang SC, sans-serif" text-anchor="middle">' +
    captions + '</g></svg>';
  const sheet = path.join(dest, 'expressions.png');
  await sharp({ create: { width: 972, height: 500, channels: 3, background: '#ECEFE5' } })
    .composite([{ input: Buffer.from(legend), top: 0, left: 0 }, ...cells]).png().toFile(sheet);
  console.log(sheet);
})().catch(error => { console.error(error); process.exitCode = 1; });
