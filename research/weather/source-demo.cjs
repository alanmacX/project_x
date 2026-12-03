/** Internal desktop spike. The loopback server is the test app's native-network stand-in. */
const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const cities = {
  hangzhou: [30.27, 120.15], shanghai: [31.23, 121.47], beijing: [39.90, 116.41],
  shenzhen: [22.54, 114.06],
};
const providers = {
  openmeteo: ([lat, lon]) => 'https://api.open-meteo.com/v1/forecast?' + new URLSearchParams({
    latitude: lat, longitude: lon, timezone: 'Asia/Shanghai', timeformat: 'unixtime',
    current: 'temperature_2m,weather_code', daily: 'temperature_2m_min,temperature_2m_max', forecast_days: 1,
  }),
  metno: ([lat, lon]) => `https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=${lat.toFixed(2)}&lon=${lon.toFixed(2)}`,
};
const recent = new Map();
const pending = new Map();
const expiryOr = (value, fallback) => Number.isFinite(Date.parse(value)) ? Date.parse(value) : fallback;

async function query(provider, city) {
  const key = `${provider}/${city}`;
  const cached = recent.get(key);
  if (cached?.expiresAt > Date.now()) return cached;
  if (pending.has(key)) return pending.get(key);
  const task = (async () => {
    const headers = {
      'User-Agent': 'FridgeMemoWeatherEvaluation/0.1 (https://github.com/alanmacX/project_x)',
      Accept: 'application/json',
    };
    if (cached?.lastModified) headers['If-Modified-Since'] = cached.lastModified;
    const res = await fetch(providers[provider](cities[city]), {
      headers, redirect: 'error', signal: AbortSignal.timeout(10_000),
    });
    if (res.status !== 304 && !res.ok) throw Error(`天气源返回 HTTP ${res.status}`);
    const fetchedAt = Date.now();
    const expiresAt = expiryOr(res.headers.get('expires'), fetchedAt + 15 * 60_000);
    let snapshot;
    if (res.status === 304 && cached) {
      snapshot = {...cached, fetchedAt, expiresAt};
    } else {
      const data = await res.json();
      let current, validAt, symbol, min = null, max = null;
      if (provider === 'openmeteo') {
        current = data.current?.temperature_2m;
        validAt = data.current?.time * 1000;
        symbol = data.current?.weather_code;
        min = data.daily?.temperature_2m_min?.[0] ?? null;
        max = data.daily?.temperature_2m_max?.[0] ?? null;
      } else {
        const rows = data.properties?.timeseries ?? [];
        const row = rows.find((r) => Date.parse(r.time) > fetchedAt - 3600_000);
        current = row?.data?.instant?.details?.air_temperature;
        validAt = Date.parse(row?.time);
        symbol = row?.data?.next_1_hours?.summary?.symbol_code;
      }
      if (!Number.isFinite(current) || !Number.isFinite(validAt) ||
          !(typeof symbol === 'string' || Number.isInteger(symbol))) throw Error('天气源未返回完整数据');
      snapshot = {provider, city, current, validAt, symbol, min, max, fetchedAt, expiresAt,
        lastModified: res.headers.get('last-modified')};
    }
    recent.set(key, snapshot);
    return snapshot;
  })();
  pending.set(key, task);
  try { return await task; } finally { pending.delete(key); }
}

const server = http.createServer(async (req, res) => {
  const url = new URL(req.url, 'http://127.0.0.1');
  function send(status, body, type = 'application/json; charset=utf-8') {
    res.writeHead(status, {'Content-Type': type, 'Cache-Control': 'no-store'});
    res.end(body);
  }
  if (req.method !== 'GET') return send(405, '{}');
  if (url.pathname === '/') return send(200, fs.readFileSync(path.join(__dirname, 'source-demo.html')), 'text/html; charset=utf-8');
  if (url.pathname !== '/weather') return send(404, '{}');
  const provider = url.searchParams.get('source'), city = url.searchParams.get('city');
  if (!Object.hasOwn(providers, provider) || !Object.hasOwn(cities, city)) return send(400, '{}');
  try {
    send(200, JSON.stringify(await query(provider, city)));
  } catch (error) {
    const message = error.name === 'TimeoutError' ? '请求超时' :
      (error.message.startsWith('天气源') ? error.message : '无法连接天气源');
    send(502, JSON.stringify({error: message}));
  }
});
server.listen(Number(process.argv[2] ?? 4179), '127.0.0.1', () => {
  console.log(`天气源 Demo：http://127.0.0.1:${server.address().port}/`);
});
