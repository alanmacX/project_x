const assert = require('node:assert/strict');
const fs = require('node:fs');
const fsp = fs.promises;
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const vm = require('node:vm');
const { TextEncoder } = require('node:util');
const ts = require('./helpers/typescript.cjs');

const tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'fridge-retention-'));
const handles = new Map();
let failList = false;

const core = vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), core);

function loadModel(name, extraMocks = {}) {
  const source = fs.readFileSync('entry/src/main/ets/model/' + name + '.ets', 'utf8');
  const code = ts.transpileModule(source, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText;
  const env = {
    exports: {},
    require: spec => {
      if (extraMocks[spec]) return extraMocks[spec];
      if (spec.startsWith('./')) {
        const dep = spec.slice(2);
        try { return core.FridgeCore.load(dep); } catch (_) { return loadModel(dep, extraMocks); }
      }
      throw new Error('Unexpected import ' + spec);
    }
  };
  vm.runInNewContext(code, env);
  return env.exports;
}

const fileIoMock = {
  OpenMode: { CREATE: 1, WRITE_ONLY: 2, TRUNC: 4 },
  mkdir: async p => fsp.mkdir(p, { recursive: true }),
  open: async p => { const h = await fsp.open(p, 'w'); handles.set(h.fd, h); return { fd: h.fd }; },
  write: async (fd, val) => handles.get(fd).writeFile(val),
  fsync: async fd => handles.get(fd).sync(),
  close: async f => { const h = handles.get(f.fd); handles.delete(f.fd); await h.close(); },
  rename: (a, b) => fsp.rename(a, b),
  listFile: async p => { if (failList) throw new Error('IO scan failure'); return fsp.readdir(p); },
  unlink: p => fsp.unlink(p),
  readText: p => fsp.readFile(p, 'utf8'),
  accessSync: p => fs.existsSync(p)
};

const mocks = {
  '@kit.CoreFileKit': { fileIo: fileIoMock },
  '@kit.CryptoArchitectureKit': {
    cryptoFramework: {
      createMd: () => {
        const h = crypto.createHash('sha256');
        return { updateSync: ({ data }) => h.update(data), digestSync: () => ({ data: new Uint8Array(h.digest()) }) };
      }
    }
  },
  '@kit.ArkTS': { util: { TextEncoder: class { encodeInto(s) { return new TextEncoder().encode(s); } } } }
};

const retention = loadModel('LibraryRetention', mocks);

function makeValues(seq, imgUri) {
  return {
    fridge_canvases_json: JSON.stringify({ version: 1, activeId: 'c1', canvases: [{ id: 'c1', name: '画布 ' + seq }], scenes: [] }),
    fridge_canvas_c1: JSON.stringify({
      canvasId: 'c1',
      canvasDimension: '4*4',
      canvasAspect: 1,
      background: { mode: 'solid', color: '#FFFFFF', src: '', photo: '' },
      cards: [{ id: 'card_' + seq, x: 10, y: 20, w: 120, h: 120, rot: 0, z: 1, elements: imgUri ? [{ id: 'e1', kind: 'image', src: imgUri, x: 0, y: 0, w: 1, h: 1 }] : [] }]
    })
  };
}

(async () => {
  const cpDir = path.join(tempRoot, 'library-recovery-checkpoints');
  const trashDir = path.join(tempRoot, 'library-trash');
  const baseNow = 1790000000000;

  // 1. Time-stratified retention across days, hours, and 15-min rapid bursts
  await retention.writeTimeCheckpoint(cpDir, { version: 1, sequence: 1, values: makeValues(1, 'file:///old_day.png') }, baseNow - 3 * 86400000);
  await retention.writeTimeCheckpoint(cpDir, { version: 1, sequence: 2, values: makeValues(2, 'file:///yesterday.png') }, baseNow - 86400000);
  await retention.writeTimeCheckpoint(cpDir, { version: 1, sequence: 3, values: makeValues(3, 'file:///hours_ago.png') }, baseNow - 4 * 3600000);
  // Rapid burst of 8 edits within the same 15-minute window must NOT evict multi-day / multi-hour checkpoints!
  for (let i = 4; i <= 11; i++) {
    await retention.writeTimeCheckpoint(cpDir, { version: 1, sequence: i, values: makeValues(i, 'file:///burst_' + i + '.png') }, baseNow - (12 - i) * 1000);
  }
  fs.writeFileSync(path.join(cpDir, 'checkpoint_9999999999999_99.json'), '{corrupt');
  const checkpoints = await retention.listValidCheckpoints(cpDir);
  assert.equal(checkpoints[0].sequence, 11, 'newest burst checkpoint retained');
  assert(checkpoints.some(c => c.sequence === 1), '3-day-old checkpoint survived 8 rapid commits');
  assert(checkpoints.some(c => c.sequence === 2), 'yesterday checkpoint survived 8 rapid commits');
  assert(checkpoints.some(c => c.sequence === 3), '4-hour-old checkpoint survived 8 rapid commits');
  assert.equal(checkpoints.length, 4, 'same-bucket rapid commits collapsed to one representative');

  // 2. Deleted works trash & recovery integrity
  const deletedState = makeValues(99, 'file:///deleted_shared.png').fridge_canvas_c1;
  await retention.recordDeletedWork(trashDir, 'c1', '纪念相册', 'canvas', deletedState, baseNow);
  fs.writeFileSync(path.join(trashDir, 'trash_1790000000001_bad.json'), 'partial');
  const trashList = await retention.listDeletedWorks(trashDir);
  assert.equal(trashList.length, 1);
  assert.equal(trashList[0].name, '纪念相册');
  assert.equal(JSON.parse(trashList[0].stateJson).cards[0].elements[0].src, 'file:///deleted_shared.png');

  // 3. Reference-aware asset scanner covers active, checkpoints, trash, drafts, materials & aborts on scan failure
  fs.writeFileSync(path.join(tempRoot, 'material-library.json'), JSON.stringify([{ original: 'file:///reusable_mat.jpg', subject: 'file:///reusable_cut.png', tones: ['file:///tone1.png'] }]));
  const draftPayload = JSON.stringify({ fridge_canvas_c2: JSON.stringify(makeValues(50, 'file:///draft_only.png').fridge_canvas_c1.replace('"c1"', '"c2"')) });
  const liveDraft = core.FridgeCore.load('CardSchema').normalizeState(JSON.parse(makeValues(77, 'file:///live_editing.png').fridge_canvas_c1));
  const scan = await retention.scanReferencedAssets(tempRoot, makeValues(20, 'file:///active.png'), [draftPayload], [liveDraft]);
  assert.equal(scan.complete, true);
  for (const expected of [
    'file:///active.png',
    'file:///old_day.png',
    'file:///deleted_shared.png',
    'file:///draft_only.png',
    'file:///reusable_mat.jpg',
    'file:///reusable_cut.png',
    'file:///tone1.png',
    'file:///live_editing.png'
  ]) {
    assert(scan.paths.has(expected), 'protected asset retained: ' + expected);
  }

  failList = true;
  const abortedScan = await retention.scanReferencedAssets(tempRoot, makeValues(20, 'file:///active.png'), []);
  assert.equal(abortedScan.complete, false, 'IO failure during reference scan must halt original asset GC');
  failList = false;

  await retention.removeDeletedWork(trashDir, trashList[0].trashId);
  assert.equal((await retention.listDeletedWorks(trashDir)).length, 0);

  console.log('PASS S04 retention & trash: stratified 15m/2h/1d checkpoints, burst collapse, corrupt tolerance, deleted-work trash, and reference-safe asset protection.');
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
}).finally(() => {
  fs.rmSync(tempRoot, { recursive: true, force: true });
});
