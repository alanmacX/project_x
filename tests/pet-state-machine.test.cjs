const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const ctx = vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js', 'utf8'), ctx);
const load = name => ctx.FridgeCore.load(name);

const sm = load('PetStateMachine');
const palette = load('PetStagePalette');
const perf = load('PetTemplatePerformance');
const factory = load('TemplateFactory');
const sceneMod = load('TemplateScene');

// 1. Unified state machine completeness & transitions
assert.equal(sm.PET_STATE_SPECS.length, 13);
for (const spec of sm.PET_STATE_SPECS) {
  assert.ok(spec.label.length > 0, spec.state + ' must have Chinese label');
  assert.ok(spec.allowedNext.length > 0, spec.state + ' must have transitions');
  assert.equal(sm.canTransitionPetState(spec.state, 'rest'), true, spec.state + ' can return to rest');
}
assert.equal(sm.transitionPetState('shiver', 'cheer'), 'rest', 'disallowed jump falls back safely to rest');
assert.equal(sm.transitionPetState('lounge', 'wave'), 'wave', 'allowed transition succeeds');

// 2. Weather -> XiaoTie 3D weather-prop state mapping across all scenarios
assert.equal(sm.resolveWeatherPetState('', NaN, 12, false).state, 'cloudsun');
assert.equal(sm.resolveWeatherPetState('雷雨', 22, 15, true).state, 'shelter');
assert.equal(sm.resolveWeatherPetState('大雨', 18, 10, true).state, 'shelter');
assert.equal(sm.resolveWeatherPetState('小雨', 16, 14, true).state, 'shelter');
assert.equal(sm.resolveWeatherPetState('雪', -2, 9, true).state, 'shiver');
assert.equal(sm.resolveWeatherPetState('多云', 3, 11, true).state, 'shiver');
assert.equal(sm.resolveWeatherPetState('晴', 29, 13, true).state, 'lounge');
assert.equal(sm.resolveWeatherPetState('晴', 18, 22, true).state, 'moon');
assert.equal(sm.resolveWeatherPetState('晴', 19, 8, true).state, 'lounge');
assert.equal(sm.resolveWeatherPetState('多云', 20, 14, true).state, 'cloudsun');
assert.equal(sm.resolveWeatherPetState('多云', 18, 3, true).state, 'moon');
assert.equal(sm.resolveWeatherPetState('阴', 17, 15, true).state, 'stretch');
assert.equal(sm.resolveWeatherPetState('雾', 14, 7, true).state, 'stretch');

// 3. pet-weather template rendering across square/wide + depth layering
assert.deepEqual(Array.from(perf.petTemplatePoses('pet-weather')), Array.from(perf.PET_WEATHER_POSES));
const now = Date.parse('2026-12-03T13:00:00+08:00');
for (const aspect of [1, 2]) {
  const card = factory.makeTemplateCards('pet-weather', aspect, () => 'pw1', now)[0];
  assert.equal(card.template.id, 'pet-weather');
  factory.applyPetTemplatePortrait(card, 'file:///pet_portrait_v8_lounge_test.png', () => 'pw-img');
  card.capability.weatherSnapshot = {
    source: 'metno',
    city: '上海',
    celsius: 26,
    condition: '晴',
    attributions: ['MET Norway'],
    observedAt: now,
    fetchedAt: now,
    expiresAt: now + 3 * 3600000
  };
  const sc = sceneMod.cardTemplateScene(card, now);
  assert.equal(sc.height, aspect === 2 ? 150 : 300);
  const digits = sc.marks.find(m => m.kind === 'text' && m.font === 'digits');
  const portrait = sc.marks.find(m => m.kind === 'image');
  assert.ok(digits && digits.text.includes('26°'));
  assert.ok(sc.marks.some(m => m.kind === 'text' && m.text.includes('上海')));
  assert.equal(portrait.layer, 3, 'pet + 3D weather defaults to foreground depth layer');
  assert.equal(digits.layer, 0, 'temperature sits behind foreground silhouette');

  card.template.petForeground = false;
  const flipped = sceneMod.cardTemplateScene(card, now);
  assert.equal(flipped.marks.find(m => m.kind === 'image').layer, 1);
  assert.equal(flipped.marks.find(m => m.kind === 'text' && m.font === 'digits').layer, 2);
}

console.log('PASS unified PetStateMachine and depth-layered 3D pet-weather template');
