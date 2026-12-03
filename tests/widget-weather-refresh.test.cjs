/**
 * Automated gate for background desktop widget weather refresh & unified capability projection.
 * Verifies:
 *   1. Unexpired cache triggers ZERO network fetches
 *   2. Expired cache past 30-min cooldown triggers background fetch and returns fresh snapshot
 *   3. Network failure preserves last cached snapshot (never blanks out desktop widget)
 *   4. Both standalone and composition template.sources weather cards are detected
 */
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require('./helpers/typescript.cjs');

const wpSource = fs.readFileSync('entry/src/main/ets/model/WeatherProvider.ets', 'utf8');
const fnStart = wpSource.indexOf('export async function refreshLocalWeatherIfExpired');
assert.ok(fnStart > 0, 'refreshLocalWeatherIfExpired must be exported from WeatherProvider.ets');
const fnBody = wpSource.slice(fnStart);

let readResult = null;
let applyCalls = 0;
let applyImpl = async () => readResult;

const env = {
  exports: {},
  readLocalWeather: async () => readResult,
  applyLocalWeather: async (...args) => { applyCalls++; return await applyImpl(...args); }
};
vm.runInNewContext(
  ts.transpileModule(fnBody, { compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2020 } }).outputText,
  env
);
const { refreshLocalWeatherIfExpired } = env.exports;

const cpSource = fs.readFileSync('entry/src/main/ets/model/CapabilityProjection.ets', 'utf8');
const faSource = fs.readFileSync('entry/src/main/ets/form/FridgeFormAbility.ets', 'utf8');

(async () => {
  const now = 1_800_000_000_000;

  // 1. Source off -> 0 fetches
  applyCalls = 0;
  readResult = { config: { source: 'off' }, snapshot: null };
  await refreshLocalWeatherIfExpired({}, now);
  assert.equal(applyCalls, 0, 'source=off must not fetch');

  // 2. Unexpired cache -> 0 fetches
  applyCalls = 0;
  readResult = { config: { source: 'metno', city: '上海' }, snapshot: { celsius: 22, fetchedAt: now - 3600_000, expiresAt: now + 3600_000 } };
  const freshCached = await refreshLocalWeatherIfExpired({}, now);
  assert.equal(applyCalls, 0, 'unexpired snapshot must not fetch');
  assert.equal(freshCached.snapshot.celsius, 22);

  // 3. Expired cache within 30-min cooldown -> 0 fetches
  applyCalls = 0;
  readResult = { config: { source: 'metno', city: '上海' }, snapshot: { celsius: 22, fetchedAt: now - 10 * 60_000, expiresAt: now - 1000 } };
  await refreshLocalWeatherIfExpired({}, now);
  assert.equal(applyCalls, 0, '30-min cooldown must protect battery/quota');

  // 4. Expired cache past cooldown -> fetches fresh weather
  applyCalls = 0;
  const updated = { config: { source: 'metno', city: '上海' }, snapshot: { celsius: 25, fetchedAt: now, expiresAt: now + 3 * 3600_000 } };
  readResult = { config: { source: 'metno', city: '上海' }, snapshot: { celsius: 22, fetchedAt: now - 2 * 3600_000, expiresAt: now - 1000 } };
  applyImpl = async () => updated;
  const refreshed = await refreshLocalWeatherIfExpired({}, now);
  assert.equal(applyCalls, 1, 'expired snapshot past cooldown must fetch');
  assert.equal(refreshed.snapshot.celsius, 25);

  // 5. Network failure -> preserves last cached snapshot
  applyCalls = 0;
  applyImpl = async () => { throw new Error('network offline'); };
  const fallback = await refreshLocalWeatherIfExpired({}, now);
  assert.equal(applyCalls, 1);
  assert.equal(fallback.snapshot.celsius, 22, 'offline failure must preserve last cached weather');

  // 6. Static wiring checks: FormExtensionAbility enables allowWeatherFetch & uses cardCapabilities
  assert.ok(cpSource.includes('cardCapabilities(card).some(cap=>cap.k===WEATHER_KIND)'), 'CapabilityProjection must inspect all cardCapabilities');
  assert.ok(faSource.includes('projectCapabilityData(scene.state,this.context,true)'), 'FridgeFormAbility.pushForm must enable background weather refresh');
  assert.ok(faSource.includes('cardCapabilities(card).some(cap=>cap.k===WEATHER_KIND)'), 'FridgeFormAbility.scheduleForm must inspect all cardCapabilities');

  console.log('PASS widget weather refresh: unexpired skip, cooldown guard, expired auto-fetch, offline fallback, unified cardCapabilities.');
})().catch((e) => { console.error(e); process.exitCode = 1; });
