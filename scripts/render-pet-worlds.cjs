// Render native software fallback worlds from the packaged GLB.
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const sharp = require('sharp');
const ts = require('typescript');
const project = path.resolve(__dirname, '..');
const models = path.join(project, 'entry/src/main/ets/model');
const raw = path.join(project, 'entry/src/main/resources/rawfile');
const dest = process.argv[2] || path.join(project, 'output/pet-worlds');
const wide = process.argv.includes('--wide');
const viewW = wide ? 840 : 400, viewH = wide ? 360 : 460;
const cellW = wide ? 800 : 460, cellH = wide ? 343 : 529;
const image = {
  PixelMapFormat: { RGBA_8888: 0 },
  AlphaType: { PREMUL: 0 },
  createPixelMapSync(bytes,{size}) { return { pixels: Buffer.from(new Uint8Array(bytes)), ...size, release() {} }; },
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
  const { PetPose } = load('./PetPoseEngine');
  const { PET_WORLD_ALL, PET_WORLD_POWER } = load('./PetWorld');
  fs.mkdirSync(dest,{recursive:true});
  const renderer=await PetSoftware3D.load({getRawFileContentSync:name=>fs.readFileSync(path.join(raw,name))});
  const cells=[];
  for(const [row,world] of ['beach','glasshouse'].entries()){
    for(const [col,darkMode] of [false,true].entries()){
      const mode = darkMode ? 'night' : 'day';
      const color = '#EEEADF';
      const sky = await sharp(path.join(raw, 'pet3d', 'sky_'+world+'_'+mode+'.jpg'))
        .resize(cellW,cellH,{fit:'fill'}).toBuffer();
      const render=async flags=>{
        const {pixels,width,height}=renderer.render({world,worldDecor:flags,darkMode,species:'mochi-cat',
          materialId:'clay',color,hat:'none',eyewear:'none',showLamp:false,showPlant:false,showVinyl:false,lampOn:false},
          new PetPose(), viewW, viewH);
        const surface=await sharp(pixels,{raw:{width,height,channels:4,premultiplied:true}})
          .resize(cellW,cellH,{fit:'fill'}).png().toBuffer();
        return sharp(sky).composite([{input:surface}]).png().toBuffer();
      };
      const png=await render(PET_WORLD_ALL);
      fs.writeFileSync(path.join(dest,world+'-'+mode+'.png'),png);
      if(darkMode)fs.writeFileSync(path.join(dest,world+'-power-off.png'),await render(PET_WORLD_ALL ^ PET_WORLD_POWER));
      cells.push({input:png,left:col*cellW,top:row*cellH});
    }
  }
  await sharp({create:{width:cellW*2,height:cellH*2,channels:3,background:'#eee'}}).composite(cells)
    .png().toFile(path.join(dest,'worlds.png'));
})().catch(error=>{console.error(error);process.exitCode=1;});
