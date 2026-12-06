/**
 * AppGallery Upgrade Regression Suite (1.0.0 / 1.1 / 1.2.0@419aa1bb -> 2.0).
 * Verifies zero canvas loss, zero false corruption locks, lossless legacy normalization,
 * and weather telemetry conflict-safety across all published release formats.
 */
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');
const { DatabaseSync } = require('node:sqlite');
const ts = require('./helpers/typescript.cjs');

const root = path.resolve(__dirname, '..');
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');

// Load shared models (CardSchema, CanvasLibrary, LibraryValidation) via previewer bundle
const modelSandbox = {
  window: {}, globalThis: {}, console, Math, Date, JSON, Array, Object,
  Number, String, Boolean, RegExp, Map, Set, Error, parseInt, parseFloat, isNaN, isFinite
};
modelSandbox.window = modelSandbox;
modelSandbox.globalThis = modelSandbox;
vm.runInNewContext(read('previewer/shared-models.js'), modelSandbox);
const CardSchema = modelSandbox.FridgeCore.load('CardSchema');
const CanvasLibrary = modelSandbox.FridgeCore.load('CanvasLibrary');

const validationEnv = {
  exports: {},
  require: () => ({ readCatalog: CanvasLibrary.readCatalog })
};
vm.runInNewContext(
  ts.transpileModule(read('entry/src/main/ets/model/LibraryValidation.ets'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
  }).outputText,
  validationEnv
);
const validation = validationEnv.exports;

function makeDbWrapper(db) {
  const api = {
    executeSql: async (sql, args = []) => db.prepare(sql).run(...args),
    execute: async (sql, args = []) => db.prepare(sql).run(...args).changes,
    querySql: async (sql, args = []) => {
      const rows = db.prepare(sql).all(...args);
      let i = -1;
      return {
        goToFirstRow() { i = 0; return rows.length > 0; },
        goToNextRow() { return ++i < rows.length; },
        getString(col) { return String(Object.values(rows[i])[col]); },
        close() {}
      };
    }
  };
  api.createTransaction = async () => {
    db.exec('BEGIN IMMEDIATE');
    return {
      ...api,
      commit: async () => db.exec('COMMIT'),
      rollback: async () => db.exec('ROLLBACK')
    };
  };
  return api;
}

function loadStorageProcess(databases, legacyXml) {
  const kit = {
    relationalStore: {
      SecurityLevel: { S1: 1 },
      getRdbStore: async (ctx, opts) => {
        const key = ctx.databaseDir + '/' + opts.name;
        if (!databases.has(key)) databases.set(key, new DatabaseSync(':memory:'));
        return makeDbWrapper(databases.get(key));
      }
    }
  };
  const env = {
    exports: {},
    require: (name) => {
      if (name === './LibraryBackup') return { queueLibraryBackup: () => {} };
      if (name === './LibraryValidation') return validation;
      if (name === '@kit.ArkData') return kit;
      if (name === '@kit.CoreFileKit') return { fileIo: { accessSync: () => false, listFileSync: () => [] } };
      return { default: { getPreferences: async () => ({ getAll: async () => legacyXml }) } };
    }
  };
  vm.runInNewContext(
    ts.transpileModule(read('entry/src/main/ets/model/LibraryStorage.ets'), {
      compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
    }).outputText,
    env
  );
  return env.exports;
}

(async () => {
  // 1. Upgrade from 1.0.0 (XML fridge_store, single canvas in fridge_state_json, schemaVersion: 1 cards)
  {
    const dbs = new Map();
    const v1State = {
      schemaVersion: 1,
      canvasId: 'canvas_main',
      canvasDimension: '4*4',
      canvasAspect: 1,
      background: { mode: 'solid', color: '#F6F2E9' },
      cards: [
        {
          id: 'legacy_v1_card',
          x: 20, y: 30, w: 180, h: 180, rot: 0, z: 1,
          material: 'cream',
          caps: [
            { k: 'clock' },
            { k: 'fetch', title: '纪念日', value: '365', unit: '天' },
            { k: 'weather', temp: '22°' },
            { k: 'parcel', parcels: [] },
            { k: 'photo', seed: 'file:///data/storage/el2/base/haps/entry/files/p1.jpg', label: '海边' }
          ],
          elements: []
        }
      ]
    };
    const legacyXml = {
      fridge_state_json: JSON.stringify(v1State),
      fridge_form_dims_json: JSON.stringify({ '1001': '4*4' }),
      fridge_form_bindings_json: JSON.stringify({ '1001': 'canvas_main' })
    };
    const storage = loadStorageProcess(dbs, legacyXml);
    const prefs = await storage.getLibraryPreferences({ databaseDir: '/v100', preferencesDir: '/p', filesDir: '/f' });
    const raw = await prefs.get('fridge_state_json', '');
    const normalized = CardSchema.normalizeState(JSON.parse(raw));
    assert.equal(normalized.canvasId, 'canvas_main');
    assert.equal(normalized.cards.length, 1);
    assert.equal(normalized.cards[0].capability.k, 'clock', 'v1 primary capability preserved');
    assert.ok(normalized.cards[0].elements.some((el) => el.text.includes('365天')), 'retired fetch cached value preserved as artwork');
    assert.ok(normalized.cards[0].elements.some((el) => el.kind === 'image' && el.src.endsWith('p1.jpg')), 'v1 photo preserved');
    assert.equal(JSON.parse(await prefs.get('fridge_form_bindings_json', '{}'))['1001'], 'canvas_main', 'v1 widget binding preserved');
  }

  // 2. Upgrade from 1.1 (5287b809, XML fridge_store, multi-canvas + missing canvasId + active fallback + timed scene)
  {
    const dbs = new Map();
    const catalog11 = {
      version: 1,
      activeId: 'c_4x4',
      canvases: [
        { id: 'c_4x4', name: '主力桌面' },
        { id: 'c_2x4', name: '宽屏课表' },
        { id: 'c_2x2', name: '倒数小卡' },
        { id: 'c_6x4', name: '平板大屏' }
      ],
      scenes: [{ id: 'scene_morning', name: '早安场景' }],
      sceneRules: [{ id: 'rule_1', name: '早安', kind: 'focus', targetId: 'scene_morning', centralOnly: true, start: 420, end: 540, days: [1, 2, 3, 4, 5], enabled: true, createdAt: 1700000000000 }],
      scenePolicyVersion: 2
    };
    // Simulate a legacy edge case: active canvas stored only in fridge_state_json, and c_2x2 missing canvasId property
    const legacyXml = {
      fridge_canvases_json: JSON.stringify(catalog11),
      fridge_state_json: JSON.stringify({ schemaVersion: 2, canvasId: 'c_4x4', canvasDimension: '4*4', canvasAspect: 1, cards: [{ id: 'k1', w: 180, h: 180, x: 20, y: 20, capability: { k: 'clock' } }] }),
      fridge_canvas_c_2x4: JSON.stringify({ schemaVersion: 2, canvasId: 'c_2x4', canvasDimension: '2*4', canvasAspect: 2, cards: [{ id: 'k2', w: 300, h: 150, x: 10, y: 10, capability: { k: 'timetable', semester: '2026-09-01', courses: [{ id: 'cs1', name: '高数', room: 'A101', day: 1, start: '08:00', end: '09:40', firstWeek: 1, lastWeek: 16, parity: 0 }] } }] }),
      fridge_canvas_c_2x2: JSON.stringify({ schemaVersion: 2, canvasDimension: '2*2', canvasAspect: 1, cards: [{ id: 'k3', w: 180, h: 180, x: 20, y: 20, capability: { k: 'countdown', title: '考研', date: '2026-12-20' } }] }),
      fridge_canvas_c_6x4: JSON.stringify({ schemaVersion: 2, canvasId: 'c_6x4', canvasDimension: '6*4', canvasAspect: 1.5, cards: [{ id: 'k4', w: 200, h: 200, x: 20, y: 20, shape: 'subject', cutout: 'file:///data/cutout.png', subjectPhoto: true, elements: [] }] }),
      fridge_canvas_scene_morning: JSON.stringify({ schemaVersion: 2, canvasId: 'scene_morning', canvasDimension: '4*4', canvasAspect: 1, cards: [{ id: 'ks1', w: 180, h: 180, x: 80, y: 80, capability: { k: 'date' } }] }),
      garbage_non_string: 42
    };
    const storage = loadStorageProcess(dbs, legacyXml);
    const prefs = await storage.getLibraryPreferences({ databaseDir: '/v110', preferencesDir: '/p', filesDir: '/f' });
    const migratedCatalog = CanvasLibrary.readCatalog(await prefs.get('fridge_canvases_json', ''));
    assert.equal(migratedCatalog.canvases.length, 4, 'all 4 canvases survived 1.1 -> 2.0 upgrade');
    assert.equal(migratedCatalog.scenes.length, 1, 'timed scene survived 1.1 -> 2.0 upgrade');
    for (const entry of migratedCatalog.canvases.concat(migratedCatalog.scenes)) {
      const json = await prefs.get('fridge_canvas_' + entry.id, '');
      assert.ok(json.length > 0, 'document exists for ' + entry.id);
      const state = CardSchema.normalizeState(JSON.parse(json));
      assert.equal(state.canvasId, entry.id, 'canvasId normalized for ' + entry.id);
      assert.equal(state.cards.length, 1, 'card intact for ' + entry.id);
    }
    const c2x4 = CardSchema.normalizeState(JSON.parse(await prefs.get('fridge_canvas_c_2x4', '')));
    assert.equal(c2x4.cards[0].capability.courses[0].name, '高数', '1.1 timetable courses preserved');
    const c6x4 = CardSchema.normalizeState(JSON.parse(await prefs.get('fridge_canvas_c_6x4', '')));
    assert.equal(c6x4.cards[0].shape, 'subject', '1.1 subject cutout shape preserved');
    assert.equal(c6x4.cards[0].cutout, 'file:///data/cutout.png', '1.1 cutout URI preserved');
  }

  // 3. Upgrade from 1.2.0 (419aa1bb, last AppGallery release — existing SQLite DB) + weather telemetry conflict safety
  {
    const dbs = new Map();
    const dbKey = '/v120/canvas_library_v1.db';
    const rawDb = new DatabaseSync(':memory:');
    rawDb.exec('CREATE TABLE library_values(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
    rawDb.exec('CREATE TABLE library_recovery(key TEXT PRIMARY KEY,value TEXT NOT NULL)');
    rawDb.exec('CREATE TABLE library_drafts(id INTEGER PRIMARY KEY AUTOINCREMENT,scope TEXT NOT NULL,payload TEXT NOT NULL,created_at INTEGER NOT NULL)');
    const catalog12 = {
      version: 1,
      activeId: 'main_120',
      canvases: [
        { id: 'main_120', name: '1.2 作品一' },
        { id: 'album_120', name: '1.2 专辑墙' },
        { id: 'weather_120', name: '1.2 天气卡' }
      ],
      scenes: [],
      sceneRules: [],
      scenePolicyVersion: 2
    };
    const main120 = {
      schemaVersion: 2, canvasId: 'main_120', canvasDimension: '4*4', canvasAspect: 1,
      background: { mode: 'smart', color: '#E9E5DF', src: 'file:///data/bg.png', palette: ['#D4C8B8', '#8F7E6A'] },
      cards: [
        { id: 'g1', groupId: 'grp1', w: 160, h: 160, x: 20, y: 20, z: 1, capability: { k: 'battery', percent: 85, charging: false } },
        { id: 'g2', groupId: 'grp1', w: 160, h: 160, x: 170, y: 20, z: 2, capability: { k: 'agenda', agendaSource: 'system', events: [{ id: 'e1', title: '开会', start: 1000, end: 2000, location: '', allDay: false }] } }
      ]
    };
    const album120 = {
      schemaVersion: 2, canvasId: 'album_120', canvasDimension: '2*4', canvasAspect: 2,
      cards: [{
        id: 'alb1', w: 300, h: 150, x: 20, y: 10, z: 1,
        capability: {
          k: 'album', albumId: 'a1', albumCover: 'file:///data/cov.jpg', albumBackground: 'file:///data/covbg.jpg',
          albumPresentation: 'row', title: 'Jay', artist: '周杰伦',
          albumItems: [{ id: 'a1', cover: 'file:///data/cov.jpg', background: 'file:///data/covbg.jpg', title: 'Jay', artist: '周杰伦' }]
        }
      }]
    };
    const weather120 = {
      schemaVersion: 2, canvasId: 'weather_120', canvasDimension: '2*2', canvasAspect: 1,
      cards: [{
        id: 'w1', w: 180, h: 180, x: 20, y: 20, z: 1,
        capability: { k: 'weatherLocal', temp: '18°', desc: '晴', updatedAt: 1000 }
      }]
    };
    const ins = rawDb.prepare('INSERT INTO library_values(key,value) VALUES(?,?)');
    ins.run('__migrated_v1', 'true');
    ins.run('__commit_sequence', '7');
    ins.run('fridge_canvases_json', JSON.stringify(JSON.stringify(catalog12)));
    ins.run('fridge_state_json', JSON.stringify(JSON.stringify(main120)));
    ins.run('fridge_canvas_main_120', JSON.stringify(JSON.stringify(main120)));
    ins.run('fridge_canvas_album_120', JSON.stringify(JSON.stringify(album120)));
    ins.run('fridge_canvas_weather_120', JSON.stringify(JSON.stringify(weather120)));
    dbs.set(dbKey, rawDb);

    const app = loadStorageProcess(dbs, {});
    const form = loadStorageProcess(dbs, {});
    const ctx = { databaseDir: '/v120', preferencesDir: '/p', filesDir: '/f' };
    const appSession = await app.getLibraryPreferences(ctx);
    const formSession = await form.getLibraryPreferences(ctx);

    const loadedCat = CanvasLibrary.readCatalog(await appSession.get('fridge_canvases_json', ''));
    assert.equal(loadedCat.canvases.length, 3, 'all 3 canvases from 1.2.0 SQLite DB survived upgrade');

    const loadedMain = CardSchema.normalizeState(JSON.parse(await appSession.get('fridge_canvas_main_120', '')));
    assert.equal(loadedMain.cards.length, 2);
    assert.equal(loadedMain.cards[0].groupId, 'grp1', '1.2.0 group preserved');
    assert.equal(loadedMain.cards[1].groupId, 'grp1', '1.2.0 group peer preserved');

    const loadedAlbum = CardSchema.normalizeState(JSON.parse(await appSession.get('fridge_canvas_album_120', '')));
    assert.equal(loadedAlbum.cards[0].capability.albumItems.length, 1, '1.2.0 album items preserved');
    assert.equal(loadedAlbum.cards[0].capability.albumPresentation, 'row', '1.2.0 album presentation preserved');

    // Simulate FormAbility updating weather telemetry while app edits the weather canvas: must NOT false-conflict
    const observedWeather = await appSession.get('fridge_canvas_weather_120', '');
    await formSession.get('fridge_canvas_weather_120', '');
    const formUpdated = JSON.parse(observedWeather);
    formUpdated.cards[0].capability.temp = '21°';
    formUpdated.cards[0].capability.desc = '多云';
    formUpdated.cards[0].capability.updatedAt = 2000;
    await formSession.put('fridge_canvas_weather_120', JSON.stringify(formUpdated));
    await formSession.flush();

    const appEdited = JSON.parse(observedWeather);
    appEdited.cards[0].x = 42;
    await appSession.put('fridge_canvas_weather_120', JSON.stringify(appEdited));
    await appSession.flush();
    assert.equal(JSON.parse(await formSession.get('fridge_canvas_weather_120', '')).cards[0].x, 42, 'weather telemetry update must not cause false save conflict');
  }

  console.log('PASS AppGallery upgrade migration: 1.0.0 XML, 1.1 multi-canvas/legacy-repair, 1.2.0 (419aa1bb) SQLite & weather telemetry conflict-safety.');
})().catch((err) => {
  console.error(err);
  process.exitCode = 1;
});
