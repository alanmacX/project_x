const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const { DatabaseSync } = require('node:sqlite');
const ts = require('./helpers/typescript.cjs');

function transpileRun(source, globals = {}) {
  const env = { exports: {}, ...globals };
  vm.runInNewContext(
    ts.transpileModule(source, {
      compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 }
    }).outputText,
    env
  );
  return env.exports;
}

(async () => {
  // 1. LibraryStorage: background volatile telemetry writes (battery & system agenda)
  // must NOT trigger false optimistic-lock conflicts when saving user artwork edits,
  // while genuine concurrent artwork changes still preserve durable conflict drafts.
  const databases = new Map();
  const validation = transpileRun(fs.readFileSync('entry/src/main/ets/model/LibraryValidation.ets', 'utf8'), {
    require: () => ({
      readCatalog: json => {
        const c = JSON.parse(json);
        return { ...c, scenes: c.scenes ?? [] };
      }
    })
  });
  function wrapper(db) {
    const api = {
      executeSql: async (sql, args = []) => db.prepare(sql).run(...args),
      execute: async (sql, args = []) => db.prepare(sql).run(...args).changes,
      querySql: async (sql, args = []) => {
        const rows = db.prepare(sql).all(...args);
        let i = -1;
        return {
          goToFirstRow() { i = 0; return rows.length > 0; },
          goToNextRow() { return ++i < rows.length; },
          getString(col) { return Object.values(rows[i])[col]; },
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
  const initialCanvas = {
    canvasId: 'c1',
    cards: [
      {
        id: 'bat1',
        paper: '#F4F1EA',
        capability: { k: 'battery', percent: 82, charging: false, chargeState: 'unplugged', updatedAt: 1000 },
        template: {
          id: 'mix-desk',
          sources: [{ k: 'agenda', agendaSource: 'system', events: [{ title: 'Morning' }], updatedAt: 1000 }]
        }
      }
    ]
  };
  const legacy = {
    fridge_canvases_json: JSON.stringify({ version: 1, canvases: [{ id: 'c1', name: 'Main' }] }),
    fridge_canvas_c1: JSON.stringify(initialCanvas)
  };
  const storageSource = fs.readFileSync('entry/src/main/ets/model/LibraryStorage.ets', 'utf8');
  function loadStorageProcess() {
    return transpileRun(storageSource, {
      require: name => {
        if (name === './LibraryBackup') return { queueLibraryBackup: () => {} };
        if (name === './LibraryValidation') return validation;
        if (name === '@kit.ArkData') {
          return {
            relationalStore: {
              SecurityLevel: { S1: 1 },
              getRdbStore: async (ctx, opts) => {
                const k = ctx.databaseDir + '/' + opts.name;
                if (!databases.has(k)) databases.set(k, new DatabaseSync(':memory:'));
                return wrapper(databases.get(k));
              }
            }
          };
        }
        if (name === '@kit.CoreFileKit') return { fileIo: { accessSync: () => false } };
        return { default: { getPreferences: async () => ({ getAll: async () => legacy }) } };
      }
    });
  }

  const ctx = { databaseDir: '/telemetry-lock', preferencesDir: '/prefs' };
  const appProc = loadStorageProcess();
  const formProc = loadStorageProcess();
  const editor = await appProc.getLibraryPreferences(ctx);
  const formSession = await formProc.getLibraryPreferences(ctx);

  await editor.get('fridge_canvas_c1', '');
  await formSession.get('fridge_canvas_c1', '');

  // FormExtension updates volatile battery + system agenda telemetry in background
  const telemetryUpdated = JSON.parse(JSON.stringify(initialCanvas));
  telemetryUpdated.cards[0].capability.percent = 67;
  telemetryUpdated.cards[0].capability.charging = true;
  telemetryUpdated.cards[0].capability.chargeState = 'charging';
  telemetryUpdated.cards[0].capability.updatedAt = 9000;
  telemetryUpdated.cards[0].template.sources[0].events = [{ title: 'Afternoon Standup' }];
  telemetryUpdated.cards[0].template.sources[0].updatedAt = 9000;
  await formSession.put('fridge_canvas_c1', JSON.stringify(telemetryUpdated));
  await formSession.flush();

  // Foreground user saves paper color edit — must NOT fail with false conflict!
  const userEdited = JSON.parse(JSON.stringify(initialCanvas));
  userEdited.cards[0].paper = '#2443A2';
  await editor.put('fridge_canvas_c1', JSON.stringify(userEdited));
  await editor.flush();
  assert.equal(JSON.parse(await formSession.get('fridge_canvas_c1', '')).cards[0].paper, '#2443A2');

  // Genuine concurrent creative edit MUST still reject and preserve conflict draft
  const editorA = await appProc.getLibraryPreferences(ctx);
  const editorB = await formProc.getLibraryPreferences(ctx);
  await editorA.get('fridge_canvas_c1', '');
  await editorB.get('fridge_canvas_c1', '');
  const editA = JSON.parse(JSON.stringify(userEdited));
  editA.cards[0].paper = '#111111';
  await editorA.put('fridge_canvas_c1', JSON.stringify(editA));
  await editorA.flush();
  const editB = JSON.parse(JSON.stringify(userEdited));
  editB.cards[0].paper = '#999999';
  await editorB.put('fridge_canvas_c1', JSON.stringify(editB));
  await assert.rejects(editorB.flush(), /其他操作更新/);

  // 2. WidgetBinding.bindWidget (S07): projects live capabilities, resolves scheduled scene, and schedules desktop refresh
  const calls = [];
  const bindingMod = transpileRun(fs.readFileSync('entry/src/main/ets/model/WidgetBinding.ets', 'utf8'), {
    require: name => {
      if (name === './LibraryStorage') {
        return {
          getLibraryPreferences: async () => ({
            get: async key => {
              if (key === 'fridge_canvases_json') return JSON.stringify({ version: 1, canvases: [{ id: 'c1', name: 'Main' }], scenes: [] });
              if (key === 'fridge_canvas_c1') return JSON.stringify({ canvasId: 'c1', canvasDimension: '4*4', canvasAspect: 1, cards: [{ id: 'k1' }] });
              if (key === 'fridge_render_contours_v1_c1') return 'contours-c1';
              return '';
            }
          })
        };
      }
      if (name === './WidgetRegistry') {
        return {
          widgetDimension: () => '4*4',
          selectWidgetCanvas: async (_c, formId, canvasId, dim) => ({ formId, canvasId, dimension: dim, kind: 'desktop' }),
          WidgetGuard: class { constructor(_c, inst) { this.inst = inst; } }
        };
      }
      if (name === './CanvasLibrary') {
        return {
          CanvasEntry: class {},
          canvasKey: id => 'fridge_canvas_' + id,
          readCatalog: json => JSON.parse(json),
          sceneDocumentExists: () => false,
          withScenePolicy: state => { calls.push('withScenePolicy'); return { ...state, policyApplied: true }; }
        };
      }
      if (name === './CardSchema') return { normalizeState: s => s };
      if (name === './SceneSchedule') {
        return {
          resolveScheduledScene: async state => { calls.push('resolveScheduledScene'); return { state, ruleId: 'r1' }; },
          sceneWidgetContext: scene => JSON.stringify({ ruleId: scene.ruleId })
        };
      }
      if (name === './CapabilityProjection') {
        return {
          projectCapabilityData: async state => { calls.push('projectCapabilityData'); return { ...state, projected: true }; }
        };
      }
      if (name === './WidgetSync') {
        return {
          updateWidget: async (formId, json, dim, contextStr, contours) => {
            calls.push({ op: 'updateWidget', formId, projected: JSON.parse(json).projected, dim, contextStr, contours });
          }
        };
      }
      if (name === './WidgetSchedule') {
        return {
          widgetBoundary: () => 60000,
          scheduleWidget: async (_prefs, formId, boundary) => { calls.push({ op: 'scheduleWidget', formId, boundary }); }
        };
      }
      if (name === './PetAppearanceHost') return { projectCurrentPet: async state => state };
      if (name === './PetProfile') return { PET_STORAGE_KEY: 'pet-profile' };
      if (name === './SystemAppearance') return { systemIsDark: () => false };
      throw new Error('Unexpected import: ' + name);
    }
  });
  await bindingMod.bindWidget({}, 'form-42', 'c1', '4*4');
  assert.deepEqual(calls.slice(0, 3), ['withScenePolicy', 'resolveScheduledScene', 'projectCapabilityData']);
  assert.equal(calls[3].op, 'updateWidget');
  assert.equal(calls[3].projected, true);
  assert.equal(calls[3].contours, 'contours-c1');
  assert.equal(calls[4].op, 'scheduleWidget');
  assert.equal(calls[4].formId, 'form-42');

  // 3. CanvasGallery (U04): empty flag updates galleryPlacementKey so '+ 空画布' badge stays reactive
  const galleryMod = transpileRun(fs.readFileSync('entry/src/main/ets/model/CanvasGallery.ets', 'utf8'));
  const item = new galleryMod.GalleryItem();
  item.id = 'empty-check';
  item.loaded = true;
  item.empty = true;
  const placement = galleryMod.galleryLayout([item], '', 390, {})[0];
  const emptyKey = galleryMod.galleryPlacementKey(placement);
  placement.item.empty = false;
  assert.notEqual(galleryMod.galleryPlacementKey(placement), emptyKey, 'empty-to-populated transition invalidates gallery placement key');

  // 4. ContourRegistry: bounded LRU eviction keeps session contour map <= 256 entries
  const coreCtx = vm.createContext({});
  vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), coreCtx);
  const contourMod = transpileRun(fs.readFileSync('entry/src/main/ets/model/ContourRegistry.ets', 'utf8'), {
    require: name => {
      if (name === './ContourGeometry') return coreCtx.FridgeCore.load('ContourGeometry');
      if (name === './CardSchema') return coreCtx.FridgeCore.load('CardSchema');
      throw new Error('Unexpected import: ' + name);
    }
  });
  const { FridgeCard } = coreCtx.FridgeCore.load('CardSchema');
  const sampleLoop = [[{ x: 0.1, y: 0.1 }, { x: 0.9, y: 0.1 }, { x: 0.5, y: 0.9 }]];
  const registeredCards = [];
  for (let i = 0; i < 280; i++) {
    const c = new FridgeCard();
    c.id = 'card_' + i;
    c.cutout = 'file:///cut_' + i + '.png';
    c.subjectVersion = 4;
    c.outline = sampleLoop;
    c.renderContourKey = contourMod.registerRenderContour(c, true);
    c.outline = [];
    registeredCards.push(c);
  }
  assert.equal(contourMod.cardOutline(registeredCards[0]).length, 0, 'oldest entry beyond 256 cap is evicted');
  assert.equal(contourMod.cardOutline(registeredCards[279]).length, 1, 'recent entry within 256 cap remains cached');

  // 5. Interactive desktop template actions: clock-bezel & anniversary-ritual round-trip
  const factory = coreCtx.FridgeCore.load('TemplateFactory');
  const tActions = coreCtx.FridgeCore.load('TemplateActions');
  const capActions = transpileRun(fs.readFileSync('entry/src/main/ets/model/CapabilityActions.ets', 'utf8'), {
    require: name => {
      if (name === './CardSchema') return coreCtx.FridgeCore.load('CardSchema');
      if (name === './TemplateActions') return tActions;
      throw new Error('Unexpected import: ' + name);
    }
  });
  const fixedNow = Date.parse('2026-11-25T18:30:00+08:00');
  const bezelCard = factory.makeTemplateCards('clock-bezel', 1, () => 'b1', fixedNow)[0];
  assert.equal(tActions.templateActionZones(bezelCard).length, 1);
  assert.equal(capActions.parseCapabilityAction(JSON.stringify({ cardId: 'b1', operation: 'bezelLap' })).operation, 'bezelLap');
  assert.equal(capActions.applyCardWidgetAction(bezelCard, 'bezelLap', fixedNow), true);
  assert.equal(bezelCard.capability.bezelRound, 3);
  assert.equal(bezelCard.capability.bezelProgress, 0.82);
  assert.equal(capActions.applyCardWidgetAction(bezelCard, 'bezelPreset', fixedNow), true);
  assert.equal(bezelCard.capability.bezelMinutes, 45);

  const ritualCard = factory.makeTemplateCards('anniversary-ritual', 1, () => 'r1', fixedNow)[0];
  assert.equal(tActions.templateActionZones(ritualCard).length, 1);
  assert.equal(capActions.applyCardWidgetAction(ritualCard, 'ritualStamp', fixedNow), true);
  assert.deepEqual(Array.from(ritualCard.capability.ritualDates), ['2026-11-25']);
  assert.equal(ritualCard.capability.ritualStampedAt, '18:30');
  assert.equal(capActions.applyCardWidgetAction(ritualCard, 'ritualStamp', fixedNow), true);
  assert.equal(ritualCard.capability.ritualDates.length, 0);
  const widgetFormSrc = fs.readFileSync('entry/src/main/ets/widget/pages/FridgeWidgetCard.ets', 'utf8');
  assert.match(widgetFormSrc, /\.zIndex\(-200000\)\.hitTestBehavior\(HitTestMode\.None\)/, 'Form backdrop Stack must sit below fill=true template cards (z=-100000)');

  console.log('PASS QA stability regressions: telemetry-safe optimistic lock, S07 bindWidget projection, U04 empty-canvas key, bounded contour LRU, and desktop template micro-actions.');
})().catch(err => {
  console.error(err);
  process.exitCode = 1;
});
