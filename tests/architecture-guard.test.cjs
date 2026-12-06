/**
 * Automated Architectural Guardrail Suite (enforced by `npm run gate`).
 * Prevents AI agents (Codex/etc.) and human contributors from re-introducing
 * the top recurring structural regressions during aggressive UI/feature iteration.
 */
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const root = path.resolve(__dirname, '..');
const read = (rel) => fs.readFileSync(path.join(root, rel), 'utf8');

// 1. Renderer Layer Parity: TemplateFace only paints non-image marks on layer 0 & layer 2.
//    Putting rect/text/line/path/arc on layer 1 or 3 makes them silently disappear in live app!
{
  const sandbox = {
    window: {}, globalThis: {}, console, Math, Date, JSON, Array, Object,
    Number, String, Boolean, RegExp, Map, Set, Error, parseInt, parseFloat, isNaN, isFinite
  };
  sandbox.window = sandbox;
  sandbox.globalThis = sandbox;
  vm.runInNewContext(read('previewer/shared-models.js'), sandbox);
  const load = sandbox.FridgeCore.load;
  const tpl = load('CardTemplate'), fac = load('TemplateFactory'), sc = load('TemplateScene'), sch = load('CardSchema');
  const tick = new Date('2026-12-03T10:15:00+08:00').getTime();
  for (const t of tpl.CARD_TEMPLATES.filter((item) => !item.retired)) {
    for (const aspect of [1, 2]) {
      const c = fac.makeTemplateCards(t.id, aspect, () => t.id, tick)[0];
      const el = new sch.CanvasElement();
      el.id = 'p'; el.kind = 'image'; el.src = 'file://a.jpg'; el.depthForeground = 'file://fg.png'; el.depthEnabled = true; el.w = 1; el.h = 1;
      c.elements = [el];
      const rendered = sc.cardTemplateScene(c, tick);
      for (const m of rendered.marks) {
        assert.ok(
          m.kind === 'image' || (m.layer !== 1 && m.layer !== 3),
          `${t.id} (${aspect === 2 ? 'wide' : 'sq'}) placed non-image mark (${m.kind}) on layer=${m.layer}; TemplateFace only renders images on layers 1 & 3.`
        );
      }
    }
  }
}

// 2. TemplateSnapshot Parity: arkColor() converts RRGGBBAA -> AARRGGBB; passing '#55000000' turns alpha into 00!
{
  const snapSrc = read('entry/src/main/ets/views/TemplateSnapshot.ets');
  assert.ok(
    !snapSrc.includes("arkColor(m.shadowColor||'#55000000')") && !snapSrc.includes("arkColor('#55000000')"),
    'TemplateSnapshot.ets must use RRGGBBAA fallback (#00000055) with arkColor(), never #55000000.'
  );
  assert.ok(
    snapSrc.includes("m.layer>0&&!m.src.startsWith('fridge-weather:')?this.petLift"),
    'TemplateSnapshot.ets must restrict petHop motion to m.layer > 0 (and exclude weather icons) so layer-0 room backdrops and weather icons never hop.'
  );
}

// 3. Single Source of Truth: CardCustomizer must consume TemplateEditorSchema (editorSchema())
//    and never regress into stale ForEach `cap` closures or unprotected wideEditor().
{
  const customizerSrc = read('entry/src/main/ets/views/CardCustomizer.ets');
  assert.ok(customizerSrc.includes("from '../model/TemplateEditorSchema'"), 'CardCustomizer.ets must import TemplateEditorSchema.');
  assert.ok(customizerSrc.includes('this.editorSchema().swatchUsesInk'), 'paletteSwatchPair must read swatchUsesInk from TemplateEditorSchema.');
  assert.ok(customizerSrc.includes('this.editorSchema().contentTabLabel'), 'contentTabLabel must read from TemplateEditorSchema.');
  assert.ok(customizerSrc.includes('this.liveCap(index, cap)'), 'CardCustomizer sheetBody must read live capability via liveCap(index, cap) to avoid stale ForEach closures.');
  assert.ok(
    customizerSrc.includes('this.viewportW >= 640 && this.viewportW >= this.viewportH * 1.1'),
    'CardCustomizer.wideEditor() must enforce minimum width >= 640 and aspect >= 1.1 for split-screen safety.'
  );
}

// 4. Index.ets State Machine Hygiene & Widget Pinning Guard
{
  const indexSrc = read('entry/src/main/ets/pages/Index.ets');
  assert.ok(indexSrc.includes('scheduleSuppressedCanvasId'), 'Index.ets must guard newly created canvases from immediate schedule hijacking.');
  assert.ok(indexSrc.includes('this.customizerOpen||this.materialLibraryOpen'), 'scheduleInteractionBusy() must block scheduled transitions while modals are open.');
  assert.ok(indexSrc.includes('if(!this.floatingHome()&&this.homeToolsOpen)this.homeToolsOpen=false'), 'onAreaChange must reset homeToolsOpen when expanding from compact to tablet width.');
  assert.ok(indexSrc.includes('private async bindPinnedForm('), 'Index.ets must support direct formId binding from AddFormMenuItem.');
  assert.ok(!indexSrc.includes("dimStr === '2x2'\n      ? formInfo"), 'pinCanvasToDesktop must handle canonical 2*2 / 2*4 dimensions, not only 2x2 / 2x4.');
}

// 5. Gallery Direct Pin-to-Desktop (`AddFormMenuItem`)
{
  const gallerySrc = read('entry/src/main/ets/views/CanvasGallery.ets');
  assert.ok(gallerySrc.includes('AddFormMenuItem('), 'CanvasGallery.ets must expose AddFormMenuItem for 1-tap desktop pinning.');
  assert.ok(gallerySrc.includes('this.onPinForm('), 'CanvasGallery.ets must forward exact formId callback via onPinForm.');
}

// 6. School Import Bridge Idempotency & Anti-Double-Tap Lock
{
  const dialogSrc = read('entry/src/main/ets/views/SchoolImportDialog.ets');
  assert.ok(dialogSrc.includes('this.replying'), 'SchoolImportDialog.ets must guard reply() with a replying lock.');
  const bridgeSrc = read('entry/src/main/resources/rawfile/school-bridge.js').replace('__TOKEN__', JSON.stringify('guard_tok'));
  const win = { addEventListener() {}, removeEventListener() {} };
  win.window = win;
  vm.runInNewContext(bridgeSrc, win);
  win.shiguangBridgePromise.showSingleSelection('选择', ['A', 'B'], 0);
  assert.equal(win.__fridgeSchool.reply(1, 0), '');
  assert.equal(win.__fridgeSchool.reply(1, 0), '', 'school-bridge.js reply(id) must be idempotent on duplicate taps.');
}

// 7. Anti-Regression Guards: Home Flicker, Reactive Tile Positioning, PetStage3D Pipeline, Memory & Correctness
{
  const gallerySrc = read('entry/src/main/ets/views/CanvasGallery.ets');
  assert.ok(gallerySrc.includes('struct GalleryTile') && gallerySrc.includes('@Observed') && gallerySrc.includes('@ObjectLink'),
    'CanvasGallery must isolate tiles in @Component struct GalleryTile with @Observed/@ObjectLink so stable ID keys never freeze layout positions.');
  assert.ok(gallerySrc.includes('(tile:GalleryTileState)=>tile.id'), 'CanvasGallery ForEach must key strictly by stable tile.id.');
  assert.ok(gallerySrc.includes('returnAnimating'), 'CanvasGallery must defer offscreen preview snapshots while return-to-home animation is running.');

  const petStageSrc = read('entry/src/main/ets/views/PetStage3D.ets');
  assert.ok(petStageSrc.includes('!this.cameraApplied'), 'PetStage3D.updateFraming must guard initial camera placement with an explicit boolean instead of NaN arithmetic.');
  const scaleBody = petStageSrc.slice(petStageSrc.indexOf('private stageRenderScale()'), petStageSrc.indexOf('build()'));
  assert.ok(!scaleBody.includes('this.expanded'), 'PetStage3D.stageRenderScale must not toggle on expanded (avoids 23ms UI-thread Vulkan swapchain rebuild on PetSpace open/close).');

  const petOverlaySrc = read('entry/src/main/ets/views/PetSpaceOverlay.ets');
  assert.ok(petOverlaySrc.includes('navigationChrome(this.stageDark(), false, false)'),
    'PetSpaceOverlay non-scrolling 3D header must keep native IMMERSIVE buttons while disabling scroll gradient blur snapshots.');

  const boardCardSrc = read('entry/src/main/ets/views/BoardCard.ets');
  const copyCardBody = boardCardSrc.slice(boardCardSrc.indexOf('private copyCard()'), boardCardSrc.indexOf('private handleKey:'));
  for (const field of ['memento', 'html', 'hidden', 'capFree', 'subjectDepth', 'depthCapabilityFront', 'depthGroup', 'reliefSrc']) {
    assert.ok(copyCardBody.includes('copy.' + field), `BoardCard.copyCard() must preserve FridgeCard.${field}.`);
  }

  const petCacheSrc = read('entry/src/main/ets/model/PetThumbnailCache.ets');
  assert.ok(petCacheSrc.includes('scheduleAssetPackEviction') && !petCacheSrc.includes('EMPTY_ASSET_PACK'),
    'PetThumbnailCache must evict idle main-thread raw buffers without sending empty buffers across SequenceRunner worker threads.');

  const previewTimeBody = gallerySrc.slice(gallerySrc.indexOf('private previewTimeChanged()'), gallerySrc.indexOf('private reload()'));
  assert.ok(previewTimeBody.includes('this.prepareReturn(id)') && !previewTimeBody.includes('if(this.documents.has(id)){this.requestPreview(id);return;}'),
    'CanvasGallery.previewTimeChanged must re-run prepareReturn(id) so PetSpace/live-data updates re-project gallery thumbnails.');

  const widgetCardSrc = read('entry/src/main/ets/widget/pages/FridgeWidgetCard.ets');
  assert.ok(widgetCardSrc.includes('lastPetTick') && widgetCardSrc.includes('4000'),
    'FridgeWidgetCard must throttle passive petPhase updates instead of rebuilding the desktop Form every 1 second.');

  const indexSrc = read('entry/src/main/ets/pages/Index.ets');
  assert.ok(indexSrc.includes('this.refreshLiveData(false)'), 'Index clockPulse must not unconditionally push desktop widgets every minute when no live capability changed.');
}

console.log('PASS architecture guard: layer parity, snapshot shadows/hop, TemplateEditorSchema, Index state machine, AddFormMenuItem, school-bridge & 120Hz/anti-flicker invariants.');
