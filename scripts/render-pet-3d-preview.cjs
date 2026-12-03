const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
// Requires @napi-rs/canvas on the Node module path.
const { createCanvas } = require('@napi-rs/canvas');
const ts = require('typescript');

const root = path.resolve(__dirname, '..');
const read = (file) => fs.readFileSync(path.join(root, 'entry/src/main/ets', file), 'utf8');
const painter = read('views/PetPainter.ets').replace(/^import .*$/m, '').replace('export class', 'class');
const model = read('model/PetProfile.ets').replace(/^import .*$/m, '')
  .split('export function petPaletteById')[0].replace(/\bexport /g, '');
const js = ts.transpile(model + '\n' + painter, { target: ts.ScriptTarget.ES2022 });
const stage = `
function RenderingContextSettings() {}
function CanvasRenderingContext2D() {
  const canvas = createCanvas(236, 236);
  const ctx = canvas.getContext('2d');
  ctx.width = ctx.height = 236;
  return ctx;
}
const c = sheet.getContext('2d');
c.fillStyle = '#EDF0F8';
c.fillRect(0, 0, sheet.width, sheet.height);
const label = (value, x, y, size, color, weight = 500) => {
  c.fillStyle = color;
  c.font = (weight >= 650 ? 'bold ' : '') + size + 'px Arial';
  c.fillText(value, x, y);
};
label('XIAOTIE  /  MATERIAL STUDIES', 68, 76, 43, '#1C2341', 750);
label('03 FORMS   /   05 FINISHES   /   02 CONFIGURATIONS', 70, 119, 19, '#545E7C');
const finishes = ['PORCELAIN', 'KLEIN BLUE', 'SAGE', 'OBSIDIAN', 'TERRACOTTA'];
const forms = ['01  ORB', '02  PEBBLE', '03  CUSHION'];
for (let j = 0; j < 5; j++) label(finishes[j], 209 + j * 470, 184, 19, '#545E7C', 700);
for (let i = 0; i < forms.length; i++) {
  const y = 207 + i * 275;
  label(forms[i], 55, y + 124, 19, '#384363', 700);
  for (let j = 0; j < 5; j++) {
    const x = 199 + j * 470;
    c.fillStyle = (i + j) % 2 ? '#F5F7FD' : '#FAFBFE';
    c.beginPath(); c.roundRect(x, y, 454, 258, 24); c.fill();
    for (let v = 0; v < 2; v++) {
      const p = new PetProfile();
      p.species = PET_SPECIES_LIST[i];
      if (v) {
        p.hat = ['crown', 'headphones', 'sprout', 'crown', 'headphones'][j];
        p.eyewear = (i + j) % 2 ? 'round-glasses' : 'none';
        p.held = 'sparkle';
      }
      const painter = new PetPainter();
      for (let z = 0; z < 5; z++) {
        painter.begin();
        painter.draw(z, p, PET_PALETTES[j], v ? (i % 2 ? -6 : 6) : 0, v ? -2 : 0,
          0, 'idle', false, -1);
        painter.ctx.restore();
        c.drawImage(painter.ctx.canvas, x - 4 + v * 226, y - 6);
      }
      label(v ? 'STYLED' : 'BARE', x + 83 + v * 226, y + 237, 15, '#545E7C', 650);
    }
  }
}
`;
const sheet = createCanvas(2576, 1063);
vm.runInNewContext(js + stage, { sheet, createCanvas }, { filename: 'PetPainter.preview.js' });
const output = path.join(root, 'design/builtin-pet-2026-11-27/dots_3d_preview.png');
fs.writeFileSync(output, sheet.toBuffer('image/png'));
console.log(output);
