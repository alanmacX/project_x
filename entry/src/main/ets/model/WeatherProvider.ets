import { http } from '@kit.NetworkKit';
import { asset } from '@kit.AssetStoreKit';
import { util } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { readLocalWeather, writeLocalWeather, publishLocalWeather, readMetCache, writeMetCache } from './WeatherCache';
import { sameWeatherConfig, weatherConfig, WeatherConfig, LocalWeather,
  parseWeatherResponse, WeatherSnapshot, HKO_ENDPOINT, WEATHER_CITIES, MET_SOURCE, MET_ENDPOINT, metRefreshAfter } from './WeatherData';

const KEY_ALIAS: string = 'fridgememo_weather_qweather_v1';
interface WeatherCredential { host:string; key:string; }
let busy:boolean=false;
function credentialQuery():asset.AssetMap {
  const query:asset.AssetMap=new Map<asset.Tag,asset.Value>();
  query.set(asset.Tag.ALIAS,new util.TextEncoder().encodeInto(KEY_ALIAS));
  return query;
}
async function readKey(host:string):Promise<string> {
  const query=credentialQuery();
  query.set(asset.Tag.RETURN_TYPE,asset.ReturnType.ALL);
  try {
    const matches=await asset.query(query);
    const data=matches[0]?.get(asset.Tag.SECRET) as Uint8Array|undefined;
    if(!data)return '';
    const raw=JSON.parse(util.TextDecoder.create('utf-8').decodeWithStream(data)) as WeatherCredential;
    return raw.host===host&&typeof raw.key==='string'?raw.key:'';
  }catch(e){
    if((e as BusinessError).code===asset.ErrorCode.NOT_FOUND)return '';
    throw new Error('读取本机 API Key 失败');
  }
}
async function saveKey(host:string,key:string):Promise<void> {
  const data=credentialQuery(), raw:WeatherCredential={host,key};
  data.set(asset.Tag.SECRET,new util.TextEncoder().encodeInto(JSON.stringify(raw)));
  data.set(asset.Tag.SYNC_TYPE,asset.SyncType.NEVER);
  data.set(asset.Tag.WRAP_TYPE,asset.WrapType.NEVER);
  data.set(asset.Tag.CONFLICT_RESOLUTION,asset.ConflictResolution.OVERWRITE);
  try { await asset.add(data); }catch(_){ throw new Error('无法保存到系统凭据库'); }
}
async function forgetKey():Promise<void> {
  try {await asset.remove(credentialQuery());}
  catch(e){if((e as BusinessError).code!==asset.ErrorCode.NOT_FOUND)throw new Error('无法清除本机 API Key');}
}
// MET Norway identifies the app, not the user. Only the manually selected city is sent.
const MET_USER_AGENT: string = 'FridgeMemo/1.2.0 (https://github.com/alanmacX/project_x/issues)';
function responseHeader(response:http.HttpResponse, name:string):string {
  const headers=response.header as Record<string,string>|undefined;
  if(!headers)return '';
  const field=Object.keys(headers).find(key=>key.toLowerCase()===name);
  const value=field?headers[field]:'';
  return typeof value==='string'?value.trim():'';
}
async function retrieveWeather(url:string,headers:Record<string,string>,redirects:number):Promise<http.HttpResponse> {
  const request=http.createHttp();
  try{
    return await request.request(url,{method:http.RequestMethod.GET,header:headers,usingCache:false,
      expectDataType:http.HttpDataType.STRING,maxLimit:256*1024,maxRedirects:redirects,connectTimeout:6000,readTimeout:8000});
  }catch(_){throw new Error('天气源连接失败，请检查网络后重试');}
  finally{request.destroy();}
}
async function loadMetForecast(context:Context, config:WeatherConfig):Promise<WeatherSnapshot> {
  const city=WEATHER_CITIES.find(item=>item.name===config.city);
  if(!city)throw new Error('请选择城市');
  const cache=await readMetCache(context,city.name);
  if(cache.snapshot&&cache.nextFetchAt>Date.now())return cache.snapshot;
  const headers:Record<string,string>={'Accept':'application/json','Accept-Encoding':'gzip, deflate','User-Agent':MET_USER_AGENT};
  if(cache.lastModified)headers['If-Modified-Since']=cache.lastModified;
  const response=await retrieveWeather(MET_ENDPOINT+'?lat='+city.lat.toFixed(2)+'&lon='+city.lon.toFixed(2),headers,3);
  const now=Date.now(),status=response.responseCode;
  if(status===429)throw new Error('天气源请求达到限额，请稍后重试');
  if(status===304&&cache.snapshot){
    // Keep the original forecast expiry. A 304 is not newly generated data.
    cache.nextFetchAt=metRefreshAfter(now,responseHeader(response,'expires'));
    await writeMetCache(context,city.name,cache);
    return cache.snapshot;
  }
  if((status!==200&&status!==203)||typeof response.result!=='string')throw new Error('天气源暂未返回可用预报');
  if(status===203)console.warn('MET Norway Locationforecast endpoint returned deprecation status 203');
  const forecast=parseWeatherResponse(config,response.result,now);
  if(!forecast)throw new Error('天气源未返回所选城市的有效预报');
  cache.snapshot=forecast;
  cache.lastModified=responseHeader(response,'last-modified');
  cache.nextFetchAt=metRefreshAfter(now,responseHeader(response,'expires'));
  await writeMetCache(context,city.name,cache);
  return forecast;
}
async function fetchWeather(config:WeatherConfig,key:string):Promise<WeatherSnapshot> {
  const city=WEATHER_CITIES.find(item=>item.name===config.city);
  if(!city)throw new Error('请选择城市');
  const url=config.source==='hko'?HKO_ENDPOINT:
    'https://'+config.host+'/weather/v1/current/'+city.lat.toFixed(2)+'/'+city.lon.toFixed(2)+'?lang=zh';
  const headers:Record<string,string>={'Accept':'application/json'};
  if(config.source==='qweather')headers['X-QW-Api-Key']=key;
  const response=await retrieveWeather(url,headers,0);
  if(response.responseCode===401||response.responseCode===403)throw new Error('天气源未授权，请核对 API Host、API Key 和账户权限');
  if(response.responseCode===429)throw new Error('天气源请求达到限额，请稍后重试');
  if(response.responseCode!==200||typeof response.result!=='string')throw new Error('天气源暂未返回可用数据');
  const parsed=parseWeatherResponse(config,response.result,Date.now());
  if(!parsed)throw new Error('天气源未返回所选地点的有效天气');
  return parsed;
}

/** Foreground only: explicit refresh, or city change after location opt-in. */
export async function applyLocalWeather(context:Context, raw:WeatherConfig, inputKey:string, expected?:WeatherConfig, isActive:()=>boolean=()=>true):Promise<LocalWeather> {
  if(busy)throw new Error('正在更新天气，请稍等');
  busy=true;
  try{
    const config=weatherConfig(raw), previous=await readLocalWeather(context), key=inputKey.trim();
    if(!isActive()||(expected&&!sameWeatherConfig(expected,previous.config)))return previous;
    if(raw.source!=='off'&&config.source==='off')throw new Error(raw.source==='qweather'?'请检查城市和和风 API Host':'请选择城市');
    const next=new LocalWeather();next.config=config;
    if(config.source==='off')await forgetKey();
    else if(config.source===MET_SOURCE&&config.city===previous.config.city&&previous.config.source===MET_SOURCE&&
      previous.config.followLocation&&!config.followLocation){
      // A user must be able to stop location tracking without a network connection.
      next.snapshot=previous.snapshot;
    }else {
      if(config.source!==MET_SOURCE&&!key&&sameWeatherConfig(config,previous.config)&&previous.snapshot&&
        previous.snapshot.expiresAt>Date.now()&&Date.now()-previous.snapshot.fetchedAt<10*60_000)return previous;
      let auth='';
      if(config.source==='qweather'){
        if(key&&!/^[A-Za-z0-9_-]{8,128}$/.test(key))throw new Error('请输入有效的和风 API Key');
        auth=key||await readKey(config.host);
        if(!auth)throw new Error('请填写你自己的和风 API Key');
      }
      next.snapshot=config.source===MET_SOURCE?await loadMetForecast(context,config):await fetchWeather(config,auth);
      // Don't replace a newer reading with a delayed response from the same source.
      if(sameWeatherConfig(config,previous.config)&&previous.snapshot&&previous.snapshot.observedAt>next.snapshot.observedAt)
        next.snapshot=previous.snapshot;
      if(!isActive())return previous;
      if(config.source==='qweather'&&key)await saveKey(config.host,key);
    }
    try {await writeLocalWeather(context,next);}
    catch(_){throw new Error('无法保存本机天气设置');}
    publishLocalWeather(next.snapshot);
    return next;
  }finally{busy=false;}
}

/** Background-safe refresh for FormExtensionAbility: fetches only when expired and preserves cached snapshot on failure. */
export async function refreshLocalWeatherIfExpired(context:Context, now:number=Date.now()):Promise<LocalWeather> {
  const current=await readLocalWeather(context);
  if(current.config.source==='off')return current;
  if(current.snapshot&&current.snapshot.expiresAt>now)return current;
  if(current.snapshot&&now-current.snapshot.fetchedAt<30*60_000)return current;
  try {return await applyLocalWeather(context,current.config,'');}
  catch(_) {return current;}
}
