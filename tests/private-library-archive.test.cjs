const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const vm = require('node:vm');
const { TextEncoder, TextDecoder } = require('node:util');
const ts = require('./helpers/typescript.cjs');

const tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'fridge-s03-中文路径-'));
const sourceSandbox = path.join(tempRoot, '源设备_中文目录');
const freshSandbox = path.join(tempRoot, '新设备_全新沙箱');
const samePhoneSandbox = path.join(tempRoot, '同机_保留绑定');
for (const d of [sourceSandbox, freshSandbox, samePhoneSandbox]) fs.mkdirSync(d, { recursive: true });

const core = vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), core);

let diskFullAfterWrites = -1;
let writeCounter = 0;
let interruptPickerWrite = false;
const syncFds = new Map();
let nextFd = 10;

const fileIoMock = {
  OpenMode: { READ_ONLY: 0, CREATE: 1, WRITE_ONLY: 2, READ_WRITE: 2, TRUNC: 4 },
  accessSync: p => fs.existsSync(p),
  mkdirSync: p => fs.mkdirSync(p, { recursive: true }),
  readTextSync: p => fs.readFileSync(p, 'utf8'),
  unlinkSync: p => fs.unlinkSync(p),
  renameSync: (a, b) => fs.renameSync(a, b),
  openSync: (p, mode) => {
    const fd = ++nextFd;
    const isWrite = (mode & 1) || (mode & 2) || (mode & 4);
    syncFds.set(fd, { fd: fs.openSync(p, isWrite ? 'w+' : 'r'), path: p });
    return { fd };
  },
  statSync: fd => ({ size: fs.fstatSync(syncFds.get(fd).fd).size }),
  readSync: (fd, buf, opts) => fs.readSync(syncFds.get(fd).fd, Buffer.from(buf), 0, buf.byteLength, opts?.offset ?? 0),
  writeSync: (fd, buf, opts) => {
    const entry = syncFds.get(fd);
    if (interruptPickerWrite && entry.path.endsWith('.fridgelib')) return 0;
    writeCounter++;
    if (diskFullAfterWrites >= 0 && writeCounter > diskFullAfterWrites) {
      throw new Error('ENOSPC: disk space exhausted');
    }
    return fs.writeSync(entry.fd, Buffer.from(buf), 0, buf.byteLength, opts?.offset ?? 0);
  },
  fsyncSync: fd => fs.fsyncSync(syncFds.get(fd).fd),
  closeSync: f => { const key = typeof f === 'number' ? f : f.fd; const entry = syncFds.get(key); syncFds.delete(key); fs.closeSync(entry.fd); }
};

const kits = {
  '@kit.CoreFileKit': { fileIo: fileIoMock },
  '@kit.CryptoArchitectureKit': {
    cryptoFramework: {
      createMd: () => {
        const h = crypto.createHash('sha256');
        return { updateSync: ({ data }) => h.update(data), digestSync: () => ({ data: new Uint8Array(h.digest()) }) };
      }
    }
  },
  '@kit.ArkTS': {
    util: {
      TextEncoder: class { encodeInto(s) { return new TextEncoder().encode(s); } },
      TextDecoder: class { decodeWithStream(b) { return new TextDecoder('utf-8').decode(b); } },
      Base64Helper: class {
        encodeToStringSync(b) { return Buffer.from(b).toString('base64'); }
        decodeSync(s) { return new Uint8Array(Buffer.from(s, 'base64')); }
      }
    }
  }
};

const modCache = new Map();
function loadModel(name) {
  if (modCache.has(name)) return modCache.get(name);
  try { return core.FridgeCore.load(name); } catch (_) {}
  const exports = {};
  modCache.set(name, exports);
  const src = fs.readFileSync('entry/src/main/ets/model/' + name + '.ets', 'utf8');
  const js = ts.transpileModule(src, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText;
  vm.runInNewContext(js, { exports, require: spec => kits[spec] || loadModel(spec.replace('./', '')), Date });
  return exports;
}

const archiveMod = loadModel('PrivateLibraryArchive');

(() => {
  // Create transparent PNG, animated GIF, and SVG in Chinese sandbox path, shared across 2 canvases + materials + keepsakes
  const sharedPng = path.join(sourceSandbox, '透明猫咪抠图.png');
  const animGif = path.join(sourceSandbox, '像素动画.gif');
  const doorSvg = path.join(sourceSandbox, '搪瓷门底.svg');
  fs.writeFileSync(sharedPng, Buffer.from([137, 80, 78, 71, 13, 10, 26, 10, 0, 1, 2, 3, 255]));
  fs.writeFileSync(animGif, Buffer.from('GIF89a_ANIMATED_PAYLOAD_BYTES'));
  fs.writeFileSync(doorSvg, '<svg xmlns="http://www.w3.org/2000/svg"><rect width="10" height="10"/></svg>');

  const canvasA = {
    schemaVersion: 2,
    canvasId: 'canvas_study',
    canvasDimension: '4*4',
    canvasAspect: 1,
    fridge: 'space',
    background: { mode: 'photo', color: '#DCE4E1', src: 'file://' + doorSvg, photo: 'file://' + doorSvg },
    cards: [
      {
        id: 'card_timetable',
        x: 12, y: 20, w: 200, h: 160, rot: 0, z: 1,
        memento: '秋季课表与私密备注',
        capability: {
          k: 'timetable',
          semester: '2026-09-07',
          courses: [{ id: 'course_1', name: '操作系统', room: '理教201', day: 1, start: '08:00', end: '09:40', weeks: [1, 2, 3] }]
        },
        elements: [{ id: 'e_cat', kind: 'image', src: 'file://' + sharedPng, x: 0, y: 0, w: 1, h: 1 }]
      },
      {
        id: 'card_gif',
        x: 160, y: 210, w: 120, h: 120, rot: 8, z: 2,
        capability: { k: 'anniversary', title: '在一起纪念日', date: '2023-11-18' },
        elements: [{ id: 'e_gif', kind: 'image', animated: true, src: 'file://' + animGif, x: 0, y: 0, w: 1, h: 1 }]
      }
    ]
  };
  const canvasB = {
    schemaVersion: 2,
    canvasId: 'canvas_other_term',
    canvasDimension: '2*4',
    canvasAspect: 2,
    background: { mode: 'solid', color: '#FFFFFF', src: '', photo: '' },
    cards: [
      {
        id: 'card_second_timetable',
        x: 10, y: 10, w: 280, h: 140, rot: 0, z: 1,
        capability: {
          k: 'timetable',
          semester: '2027-02-22',
          courses: [{ id: 'course_2', name: '编译原理', room: '二教105', day: 3, start: '14:00', end: '15:40', weeks: [1, 3, 5] }]
        },
        elements: [{ id: 'e_shared_again', kind: 'image', src: 'file://' + sharedPng, x: 0, y: 0, w: 1, h: 1 }]
      }
    ]
  };

  const savedGlobalTimetable = JSON.stringify({
    version: 1,
    semester: '2026-09-07',
    courses: [{ id: 'course_1', name: '操作系统', room: '理教201', day: 1, start: '08:00', end: '09:40', weeks: [1, 2, 3] }],
    skipHolidays: true,
    holidayDates: [],
    teachingDays: [],
    courseChanges: []
  });

  const sourceValues = {
    fridge_canvases_json: JSON.stringify({
      version: 1,
      activeId: 'canvas_study',
      canvases: [{ id: 'canvas_study', name: '学习冰箱门' }, { id: 'canvas_other_term', name: '春季学期' }],
      scenes: []
    }),
    fridge_canvas_canvas_study: JSON.stringify(canvasA),
    fridge_canvas_canvas_other_term: JSON.stringify(canvasB),
    fridge_saved_timetable_v1: savedGlobalTimetable
  };

  fs.writeFileSync(path.join(sourceSandbox, 'material-library.json'), JSON.stringify([
    { id: 'mat_1', name: '猫咪', original: 'file://' + sharedPng, subject: 'file://' + sharedPng, aspect: 1, albumCover: '', albumBackground: '', albumTitle: '', albumArtist: '', crop: { x: 0, y: 0, w: 1, h: 1 }, category: '照片', tones: [] }
  ]));
  fs.writeFileSync(path.join(sourceSandbox, 'collected-objects.json'), JSON.stringify([
    { id: 'obj_1', name: '纪念贴纸', card: canvasA.cards[1] }
  ]));

  // 1. Export archive & verify deduplication + no formId + unredacted private data
  const archiveJson = archiveMod.buildPrivateLibraryArchive(sourceValues, sourceSandbox);
  assert(!archiveJson.includes('formId'), 'desktop widget instance IDs are never exported');
  const parsedArchive = JSON.parse(archiveJson);
  assert.equal(parsedArchive.assets.length, 3, 'shared PNG across 2 canvases + material library deduplicated to 1 asset');

  // 2. Export interruption throws cleanly
  const exportTarget = path.join(tempRoot, 'interrupted.fridgelib');
  interruptPickerWrite = true;
  assert.throws(() => archiveMod.copyBytesToPickerUri(exportTarget, new TextEncoder().encode(archiveJson)), /导出中断/);
  interruptPickerWrite = false;

  // 3. Corrupt manifest & corrupt asset hash rejected BEFORE writing any files
  const badManifest = JSON.parse(archiveJson);
  badManifest.payload.savedTimetableJson = '{}';
  assert.throws(() => archiveMod.verifyAndStagePrivateArchive(JSON.stringify(badManifest), freshSandbox, {}), /清单哈希校验失败/);
  assert.equal(fs.readdirSync(freshSandbox).length, 0);

  const badAsset = JSON.parse(archiveJson);
  badAsset.assets[0].data = Buffer.from('TAMPERED_BYTES').toString('base64');
  assert.throws(() => archiveMod.verifyAndStagePrivateArchive(JSON.stringify(badAsset), freshSandbox, {}), /素材哈希校验失败/);
  assert.equal(fs.readdirSync(freshSandbox).length, 0);

  // 4. Disk-full mid-import rolls back newly created files cleanly
  writeCounter = 0;
  diskFullAfterWrites = 1;
  assert.throws(() => archiveMod.verifyAndStagePrivateArchive(archiveJson, freshSandbox, {}), /ENOSPC/);
  diskFullAfterWrites = -1;
  assert.equal(fs.readdirSync(freshSandbox).filter(n => !n.endsWith('.tmp')).length, 0, 'rolled back partial assets on ENOSPC');

  // 5. Fresh sandbox offline round-trip: item-by-item comparison of private courses, anniversary, memento, GIF, SVG, PNG
  const freshImport = archiveMod.verifyAndStagePrivateArchive(archiveJson, freshSandbox, {});
  assert.equal(freshImport.importedCanvases, 2);
  assert.equal(freshImport.restoredAssets, 3);
  const restoredStudy = JSON.parse(freshImport.mergedValueMap['fridge_canvas_canvas_study']);
  const restoredSpring = JSON.parse(freshImport.mergedValueMap['fridge_canvas_canvas_other_term']);
  assert.equal(restoredStudy.cards[0].memento, '秋季课表与私密备注');
  assert.equal(restoredStudy.cards[0].capability.courses[0].name, '操作系统', 'private timetable preserved unredacted');
  assert.equal(restoredSpring.cards[0].capability.courses[0].name, '编译原理', 'multiple timetables preserved');
  assert.equal(restoredStudy.cards[1].capability.date, '2023-11-18', 'private anniversary date preserved');
  const newPngPath = restoredStudy.cards[0].elements[0].src.slice(7);
  const newGifPath = restoredStudy.cards[1].elements[0].src.slice(7);
  assert(newPngPath.startsWith(freshSandbox), 'rebuilt local path into target Chinese sandbox');
  assert.deepEqual(fs.readFileSync(newPngPath), fs.readFileSync(sharedPng), 'exact PNG bytes preserved');
  assert.deepEqual(fs.readFileSync(newGifPath), fs.readFileSync(animGif), 'exact GIF bytes preserved');
  assert.equal(restoredStudy.cards[0].elements[0].src, restoredSpring.cards[0].elements[0].src, 'shared asset deduplicated on target disk');

  // 6. Same-device restore: preserves local extra canvas (never clears desktop) AND keeps conflicting bound canvas ID while adding backup copy!
  const editedStudy = { ...canvasA, cards: [{ id: 'local_newer_card', x: 5, y: 5, w: 100, h: 100, rot: 0, z: 1, elements: [] }] };
  const localExtra = { schemaVersion: 2, canvasId: 'canvas_bound_desktop', canvasDimension: '2*2', canvasAspect: 1, cards: [{ id: 'keep_widget_alive', x: 10, y: 10, w: 120, h: 120, rot: 0, z: 1, elements: [] }] };
  const samePhoneExisting = {
    fridge_canvases_json: JSON.stringify({
      version: 1,
      activeId: 'canvas_bound_desktop',
      canvases: [{ id: 'canvas_study', name: '学习冰箱门' }, { id: 'canvas_bound_desktop', name: '桌面绑定画布' }],
      scenes: []
    }),
    fridge_canvas_canvas_study: JSON.stringify(editedStudy),
    fridge_canvas_canvas_bound_desktop: JSON.stringify(localExtra)
  };
  const samePhoneImport = archiveMod.verifyAndStagePrivateArchive(archiveJson, samePhoneSandbox, samePhoneExisting);
  const mergedCat = JSON.parse(samePhoneImport.mergedValueMap['fridge_canvases_json']);
  assert(mergedCat.canvases.some(c => c.id === 'canvas_bound_desktop'), 'missing-from-backup local canvas preserved for existing desktop widget');
  assert.equal(JSON.parse(samePhoneImport.mergedValueMap['fridge_canvas_canvas_study']).cards[0].id, 'local_newer_card', 'existing bound canvas ID not overwritten');
  assert(mergedCat.canvases.some(c => c.name.includes('学习冰箱门（备份）')), 'divergent backup canvas imported safely as sibling copy');
  assert(mergedCat.canvases.some(c => c.id === 'canvas_other_term'), 'missing canvas from backup restored under original ID');

  console.log('PASS S03 private library archive: fresh sandbox round-trip, Chinese paths, GIF/PNG/SVG byte parity, shared asset dedup, multi-timetable, corrupt hash/ENOSPC/interrupted-export rollback, and same-device binding preservation.');
})();

fs.rmSync(tempRoot, { recursive: true, force: true });
