const assert = require('node:assert/strict');
const fs = require('node:fs');
const fsp = fs.promises;
const os = require('node:os');
const path = require('node:path');
const crypto = require('node:crypto');
const vm = require('node:vm');
const { DatabaseSync } = require('node:sqlite');
const { TextEncoder } = require('node:util');
const ts = require('./helpers/typescript.cjs');

const tempRoot = fs.mkdtempSync(path.join(os.tmpdir(), 'fridge-s01-s02-'));
const filesDir = path.join(tempRoot, 'files');
const cacheDir = path.join(tempRoot, 'cache');
const dbDir = path.join(tempRoot, 'db');
const prefsDir = path.join(tempRoot, 'prefs');
for (const d of [filesDir, cacheDir, dbDir, prefsDir]) fs.mkdirSync(d, { recursive: true });

const core = vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), core);

const databases = new Map();
function wrapRdb(db) {
  const api = {
    executeSql: async (sql, args = []) => db.prepare(sql).run(...args),
    execute: async (sql, args = []) => db.prepare(sql).run(...args).changes,
    querySql: async (sql, args = []) => {
      const rows = db.prepare(sql).all(...args);
      let i = -1;
      return {
        goToFirstRow() { i = 0; return rows.length > 0; },
        goToNextRow() { return ++i < rows.length; },
        getString(c) { return String(Object.values(rows[i])[c]); },
        close() {}
      };
    }
  };
  api.createTransaction = async () => {
    db.exec('BEGIN IMMEDIATE');
    return { ...api, commit: async () => db.exec('COMMIT'), rollback: async () => db.exec('ROLLBACK') };
  };
  return api;
}

const handles = new Map();
let nextSyncFd = 1000;
const syncFiles = new Map();
const fileIoMock = {
  OpenMode: { READ_ONLY: 0, CREATE: 1, WRITE_ONLY: 2, READ_WRITE: 2, TRUNC: 4 },
  mkdir: p => fsp.mkdir(p, { recursive: true }),
  mkdirSync: p => fs.mkdirSync(p, { recursive: true }),
  open: async p => { const h = await fsp.open(p, 'w'); handles.set(h.fd, h); return { fd: h.fd }; },
  write: async (fd, val) => handles.get(fd).writeFile(val),
  fsync: async fd => handles.get(fd).sync(),
  close: async f => { const h = handles.get(f.fd); handles.delete(f.fd); await h.close(); },
  openSync: (p, mode) => {
    const fd = ++nextSyncFd;
    const flag = (mode & 4) ? 'w+' : 'r';
    syncFiles.set(fd, fs.openSync(p, flag));
    return { fd };
  },
  writeSync: (fd, buf) => fs.writeSync(syncFiles.get(fd), Buffer.from(buf)),
  fsyncSync: fd => fs.fsyncSync(syncFiles.get(fd)),
  closeSync: f => { const real = syncFiles.get(f.fd); syncFiles.delete(f.fd); fs.closeSync(real); },
  statSync: p => { const st = fs.statSync(p); return { size: st.size, mtime: Math.floor(st.mtimeMs / 1000) }; },
  rename: (a, b) => fsp.rename(a, b),
  listFile: p => fsp.readdir(p),
  listFileSync: p => fs.readdirSync(p),
  unlink: p => fsp.unlink(p),
  readText: p => fsp.readFile(p, 'utf8'),
  accessSync: p => fs.existsSync(p)
};

const kits = {
  '@kit.ArkData': {
    relationalStore: {
      SecurityLevel: { S1: 1 },
      getRdbStore: async (ctx, opts) => {
        const key = path.join(ctx.databaseDir, opts.name);
        if (!databases.has(key)) databases.set(key, new DatabaseSync(key));
        return wrapRdb(databases.get(key));
      }
    }
  },
  '@kit.CoreFileKit': { fileIo: fileIoMock },
  '@kit.CryptoArchitectureKit': {
    cryptoFramework: {
      createMd: () => {
        const h = crypto.createHash('sha256');
        return { updateSync: ({ data }) => h.update(data), digestSync: () => ({ data: new Uint8Array(h.digest()) }) };
      }
    }
  },
  '@kit.ArkTS': { util: { TextEncoder: class { encodeInto(s) { return new TextEncoder().encode(s); } } } },
  '@ohos.data.preferences': { default: { getPreferences: async () => ({ getAll: async () => ({}) }) } }
};

const modCache = new Map();
function loadModel(name) {
  if (modCache.has(name)) return modCache.get(name);
  try { return core.FridgeCore.load(name); } catch (_) {}
  const exports = {};
  modCache.set(name, exports);
  const src = fs.readFileSync('entry/src/main/ets/model/' + name + '.ets', 'utf8');
  const js = ts.transpileModule(src, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText;
  vm.runInNewContext(js, { exports, require: spec => kits[spec] || loadModel(spec.replace('./', '')), setTimeout, clearTimeout, Date, console });
  return exports;
}

const storage = loadModel('LibraryStorage');
const backupMod = loadModel('LibraryBackup');
const retention = loadModel('LibraryRetention');
const recovery = loadModel('LibraryRecovery');

(async () => {
  const ctx = { filesDir, cacheDir, databaseDir: dbDir, preferencesDir: prefsDir };
  const validPhoto = path.join(filesDir, 'keep_cat.png');
  fs.writeFileSync(validPhoto, 'PNGDATA');

  const richCanvas = JSON.stringify({
    schemaVersion: 2,
    canvasId: 'c_main',
    canvasDimension: '2*4',
    canvasAspect: 2,
    background: { mode: 'solid', color: '#F0ECE1', src: '', photo: '' },
    cards: [
      {
        id: 'card_keep',
        x: 24, y: 36, w: 150, h: 120, rot: -5, z: 2,
        memento: '那天的海风',
        capability: { k: 'countdown', title: '出发', date: '2027-05-01' },
        elements: [{ id: 'el_ok', kind: 'image', src: 'file://' + validPhoto, x: 0, y: 0, w: 1, h: 1 }]
      },
      {
        id: 'card_missing_cutout',
        shape: 'subject',
        subjectDepth: true,
        cutout: 'file://' + path.join(filesDir, 'missing_cutout.png'),
        x: 180, y: 40, w: 110, h: 110, rot: 4, z: 3,
        elements: [{ id: 'el_txt', kind: 'text', text: '保留文字', x: 0.1, y: 0.2, w: 0.8, h: 0.5 }]
      }
    ]
  });
  const goodValues = {
    fridge_canvases_json: JSON.stringify({ version: 1, activeId: 'c_main', canvases: [{ id: 'c_main', name: '主力作品' }], scenes: [] }),
    fridge_canvas_c_main: richCanvas
  };

  // Seed independent fast backup + corrupt candidate
  await backupMod.writeLibraryBackup(path.join(filesDir, 'library-recovery'), { version: 1, sequence: 3, values: goodValues });
  fs.writeFileSync(path.join(filesDir, 'library-recovery', 'library_4.json'), '{truncated_bad_json');

  // S02 Test 1: Wiped/empty SQLite DB when snapshots already exist on disk MUST NOT initialize a blank library!
  await assert.rejects(storage.getLibraryPreferences(ctx), /历史备份但当前数据库为空/);
  assert.equal(storage.inspectLibraryFault(ctx).kind, 'unexpected_empty_with_backups');

  // S02 Test 2: Diagnostics export works while faulted without mutating DB
  const diagPath = await recovery.stageRecoveryDiagnosticsFile(ctx, '检测到历史备份但当前数据库为空');
  const diag = JSON.parse(fs.readFileSync(diagPath, 'utf8'));
  assert.equal(diag.format, 'fridgememo-recovery-diagnostics');
  assert(diag.fastBackups['library_3.json'], 'forensic bundle retains valid snapshot');
  assert(diag.fastBackups['library_4.json'], 'forensic bundle retains corrupt evidence');

  // S02 Test 3: Candidate discovery skips corrupt library_4.json, surfaces library_3.json with accurate missing-asset count (1)
  const candidates = await recovery.listStartupRecoveryCandidates(ctx);
  assert.equal(candidates.length, 1);
  assert.equal(candidates[0].sequence, 3);
  assert.equal(candidates[0].canvasCount, 1);
  assert.equal(candidates[0].cardCount, 2);
  assert.equal(candidates[0].missingAssets, 1);

  // S02 Test 4: Atomic startup recovery restores DB, bumps generation, and blocks stale sessions!
  const newGen = await recovery.executeStartupRecovery(ctx, candidates[0]);
  assert(newGen >= 2);
  const sessionA = await storage.getLibraryPreferences(ctx);
  assert.equal(JSON.parse(await sessionA.get('fridge_canvas_c_main', '')).cards.length, 2);

  // Create a conflict draft + a deleted work for S01 Recovery Center
  const sessionB = await storage.getLibraryPreferences(ctx);
  await sessionA.get('fridge_canvas_c_main', '');
  await sessionB.get('fridge_canvas_c_main', '');
  const updatedMain = JSON.parse(richCanvas);
  updatedMain.cards[0].memento = '最新主画布';
  await sessionA.put('fridge_canvas_c_main', JSON.stringify(updatedMain));
  await sessionA.flush();

  const conflictingMain = JSON.parse(richCanvas);
  conflictingMain.cards[0].memento = '冲突草稿里的修改';
  await sessionB.put('fridge_canvas_c_main', JSON.stringify(conflictingMain));
  await assert.rejects(sessionB.flush(), /另存冲突草稿/);

  // Another recovery bumps generation -> old sessionA write is blocked by generation gate!
  await storage.recoverLibraryFromValues(ctx, {
    ...goodValues,
    fridge_canvas_c_main: JSON.stringify(updatedMain)
  });
  await sessionA.put('some_key', 'stale_session_write');
  await assert.rejects(sessionA.flush(), /旧会话写入已拦截/);

  // Record a deleted canvas in trash
  await retention.recordDeletedWork(path.join(filesDir, 'library-trash'), 'c_deleted', '误删课表画布', 'canvas', richCanvas.replace('"c_main"', '"c_deleted"'), Date.now());

  // S01 Test: Recovery Center catalog surfaces trash + conflict draft + backup, and prepareDetachedRestoreState preserves geometry/capabilities/memento while gracefully handling missing cutout!
  const catalogItems = await recovery.loadRecoveryCatalog(ctx);
  assert(catalogItems.some(i => i.sourceKind === 'trash' && i.name === '误删课表画布'));
  const draftItem = catalogItems.find(i => i.sourceKind === 'draft');
  assert(draftItem, 'conflict draft appears in Recovery Center');
  assert.equal(draftItem.state.cards[0].memento, '冲突草稿里的修改');

  const prepared = recovery.prepareDetachedRestoreState(draftItem.stateJson);
  assert.equal(prepared.missingAssets, 1);
  assert.equal(prepared.state.cards.length, 2, 'missing cutout never drops card');
  assert.equal(prepared.state.cards[0].x, 24);
  assert.equal(prepared.state.cards[0].rot, -5);
  assert.equal(prepared.state.cards[0].capability.date, '2027-05-01');
  assert.equal(prepared.state.cards[0].elements[0].src, 'file://' + validPhoto);
  assert.equal(prepared.state.cards[1].shape, 'rect', 'missing cutout safely falls back from subject to rect');
  assert.equal(prepared.state.cards[1].elements[0].text, '保留文字');

  // Verify UI files have zero cloud sync entry
  const galleryUi = fs.readFileSync('entry/src/main/ets/views/CanvasGallery.ets', 'utf8');
  const recoveryUi = fs.readFileSync('entry/src/main/ets/views/RecoveryCenterSheet.ets', 'utf8');
  assert(galleryUi.includes('恢复作品') && !galleryUi.includes('云同步'));
  assert(recoveryUi.includes('恢复为副本') && !recoveryUi.includes('云同步'));

  console.log('PASS S01 & S02 recovery center & startup fault gate: empty-DB guard, forensic export, candidate filtering, generation lock, conflict draft, trash & missing-asset copy restore.');
})().catch(e => {
  console.error(e);
  process.exitCode = 1;
}).finally(() => {
  const code = process.exitCode || 0;
  for (const db of databases.values()) { try { db.close(); } catch (_) {} }
  fs.rmSync(tempRoot, { recursive: true, force: true });
  process.exit(code);
});
