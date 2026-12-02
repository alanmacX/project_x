/** Only display data crosses into the Form renderer. Configuration and credentials never do. */
export const WEATHER_KIND: string = 'weatherLocal';
export const WEATHER_STORAGE: string = 'fridgeWeatherDisplayV1';
const MINUTE: number = 60_000;
const HOUR: number = 60 * MINUTE;
export const MET_SOURCE: string = 'metno';
export const MET_ENDPOINT: string = 'https://api.met.no/weatherapi/locationforecast/2.0/compact';
export const MET_CREDIT: string = 'https://docs.api.met.no/doc/License.html';
export const MET_CACHE_MINIMUM: number = 3 * HOUR;
export const HKO_ENDPOINT: string = 'https://data.weather.gov.hk/weatherAPI/opendata/weather.php?dataType=rhrread&lang=sc';
export const HKO_CREDIT: string = 'https://data.gov.hk/sc-data/dataset/hk-hko-rss-current-weather-report';
export const QW_CREDIT: string = 'https://www.qweather.com/';
export interface WeatherCity { name:string; lat:number; lon:number; }
export const WEATHER_CITIES: WeatherCity[] = [
  {name:'北京',lat:39.90,lon:116.41},{name:'上海',lat:31.23,lon:121.47},{name:'广州',lat:23.13,lon:113.26},
  {name:'深圳',lat:22.54,lon:114.06},{name:'杭州',lat:30.27,lon:120.15},{name:'南京',lat:32.06,lon:118.80},
  {name:'成都',lat:30.57,lon:104.07},{name:'重庆',lat:29.56,lon:106.55},{name:'武汉',lat:30.59,lon:114.30},
  {name:'西安',lat:34.34,lon:108.94},{name:'长沙',lat:28.23,lon:112.94},{name:'郑州',lat:34.75,lon:113.63},
  {name:'济南',lat:36.65,lon:117.12},{name:'天津',lat:39.08,lon:117.20},{name:'合肥',lat:31.82,lon:117.23},
  {name:'福州',lat:26.08,lon:119.30},{name:'厦门',lat:24.48,lon:118.09},{name:'南昌',lat:28.68,lon:115.86},
  {name:'沈阳',lat:41.68,lon:123.43},{name:'大连',lat:38.91,lon:121.61},{name:'长春',lat:43.82,lon:125.32},
  {name:'哈尔滨',lat:45.80,lon:126.53},{name:'石家庄',lat:38.04,lon:114.51},{name:'太原',lat:37.87,lon:112.55},
  {name:'呼和浩特',lat:40.84,lon:111.75},{name:'昆明',lat:24.88,lon:102.83},{name:'贵阳',lat:26.65,lon:106.63},
  {name:'南宁',lat:22.82,lon:108.37},{name:'海口',lat:20.04,lon:110.20},{name:'兰州',lat:36.06,lon:103.83},
  {name:'银川',lat:38.49,lon:106.23},{name:'西宁',lat:36.62,lon:101.78},{name:'拉萨',lat:29.65,lon:91.14},
  {name:'乌鲁木齐',lat:43.83,lon:87.62},{name:'苏州',lat:31.30,lon:120.58},{name:'青岛',lat:36.07,lon:120.38},
  {name:'宁波',lat:29.87,lon:121.55},{name:'香港',lat:22.32,lon:114.17},{name:'澳门',lat:22.20,lon:113.55},
];
export class WeatherConfig { source:string='off'; city:string=''; host:string=''; followLocation:boolean=false; }
/** Resolve on-device to an existing city centre. Decline uncertain and out-of-range fixes. */
export function nearbyWeatherCity(lat:number,lon:number,accuracyM:number):string {
  if(!Number.isFinite(lat)||!Number.isFinite(lon)||Math.abs(lat)>90||Math.abs(lon)>180||
    !Number.isFinite(accuracyM)||accuracyM<0||accuracyM>20_000)return '';
  let nearest='', first=Infinity, second=Infinity;
  const toRad=Math.PI/180, origin=lat*toRad;
  for(const city of WEATHER_CITIES){
    const a=Math.pow(Math.sin((city.lat-lat)*toRad/2),2)+
      Math.cos(origin)*Math.cos(city.lat*toRad)*Math.pow(Math.sin((city.lon-lon)*toRad/2),2);
    const distance=12_742*Math.asin(Math.sqrt(Math.min(1,a)));
    if(distance<first){second=first;first=distance;nearest=city.name;}
    else if(distance<second)second=distance;
  }
  const uncertainty=Math.max(2,accuracyM/1000);
  return first+uncertainty<=45&&second-first>uncertainty*2?nearest:'';
}
export class WeatherPoint {
  at:number=0;
  celsius:number=0;
  condition:string='';
}
export class WeatherSnapshot {
  source:string='off';
  city:string='';
  celsius:number=0;
  condition:string='';
  attributions:string[]=[];
  forecast?:WeatherPoint[];
  observedAt:number=0;
  fetchedAt:number=0;
  expiresAt:number=0;
}
export class LocalWeather {
  config:WeatherConfig=new WeatherConfig();
  snapshot:WeatherSnapshot|null=null;
}
export function weatherHost(value:string):string {
  const host=value.trim().toLowerCase().replace(/^https:\/\//,'').replace(/\/$/,'');
  return /^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.){1,4}qweatherapi\.com$/.test(host)?host:'';
}
export function weatherConfig(raw:WeatherConfig):WeatherConfig {
  const out=new WeatherConfig();
  if(raw?.source==='hko'){out.source='hko';out.city='香港';}
  if(raw?.source===MET_SOURCE&&WEATHER_CITIES.some(city=>city.name===raw.city)){out.source=MET_SOURCE;out.city=raw.city;out.followLocation=raw.followLocation===true;}
  if(raw?.source==='qweather'&&WEATHER_CITIES.some(city=>city.name===raw.city)&&typeof raw.host==='string'&&weatherHost(raw.host)){
    out.source='qweather';out.city=raw.city;out.host=weatherHost(raw.host);
  }
  return out;
}
export function sameWeatherConfig(a:WeatherConfig,b:WeatherConfig):boolean {
  return a.source===b.source&&a.city===b.city&&a.host===b.host&&Boolean(a.followLocation)===Boolean(b.followLocation);
}
export function weatherCredit(source:string):string {
  if(source===MET_SOURCE)return 'MET Norway';
  return source==='hko'?'香港天文台 · DATA.GOV.HK':source==='qweather'?'天气服务由和风天气提供':'';
}
interface MetSummary { symbol_code?:string; }
interface MetPeriod { summary?:MetSummary; }
interface MetDetails { air_temperature?:number; }
interface MetInstant { details?:MetDetails; }
interface MetData { instant?:MetInstant; next_1_hours?:MetPeriod; next_6_hours?:MetPeriod; }
interface MetRow { time?:string; data?:MetData; }
interface MetProperties { timeseries?:MetRow[]; }
interface MetResponse { properties?:MetProperties; }
function metCondition(symbol:string):string {
  const code=symbol.split('_')[0];
  if(code.includes('thunder'))return '雷雨';
  if(code.includes('sleet'))return '雨夹雪';
  if(code.includes('snow'))return '雪';
  if(code.includes('heavyrain'))return '大雨';
  if(code.includes('lightrain'))return '小雨';
  if(code.includes('rain'))return '雨';
  if(code==='clearsky')return '晴';
  if(code==='fair'||code==='partlycloudy')return '多云';
  if(code==='cloudy')return '阴';
  return code==='fog'?'雾':'';
}
function validTemperature(value:number):boolean {
  return Number.isFinite(value)&&value>=-90&&value<=65;
}
function normalizedForecast(points:WeatherPoint[], fetchedAt:number):WeatherPoint[] {
  if(!Array.isArray(points))return [];
  const out:WeatherPoint[]=[];
  for(const point of points){
    if(out.length>=36)break;
    if(!point||!Number.isFinite(point.at)||point.at<fetchedAt-3*HOUR||point.at>fetchedAt+36*HOUR||
      (out.length>0&&point.at<=out[out.length-1].at)||!validTemperature(point.celsius)||typeof point.condition!=='string')continue;
    const clean=new WeatherPoint();clean.at=point.at;clean.celsius=point.celsius;clean.condition=point.condition.slice(0,20);
    out.push(clean);
  }
  return out;
}
export function weatherPointAt(snapshot:WeatherSnapshot, now:number):WeatherPoint {
  const points=snapshot.forecast;
  if(points?.length){
    let current=points[0];
    for(const point of points){if(point.at>now)break;current=point;}
    return current;
  }
  const point=new WeatherPoint();point.at=snapshot.observedAt;point.celsius=snapshot.celsius;point.condition=snapshot.condition;
  return point;
}
export function nextWeatherBoundary(snapshot:WeatherSnapshot|null|undefined, now:number):number {
  if(!snapshot||snapshot.expiresAt<=now)return Infinity;
  const later=snapshot.forecast?.find(point=>point.at>now)?.at??Infinity;
  return Math.min(later,snapshot.expiresAt);
}
export function metRefreshAfter(fetchedAt:number, expires:string):number {
  const deadline=Date.parse(expires);
  return Math.max(fetchedAt+MET_CACHE_MINIMUM,Number.isFinite(deadline)?deadline:0);
}
interface HkoStation { place:string; value:number; unit:string; }
interface HkoTemperature { data:HkoStation[]; recordTime:string; }
interface HkoCurrent { temperature?:HkoTemperature; icon?:number[]; }
interface QwTemperature { value:number; unit:string; }
interface QwCondition { text:string; }
interface QwMetadata { attributions?:string[]; }
interface QwCurrent { metadata?:QwMetadata; temperature?:QwTemperature; validTime?:string; condition?:QwCondition; }
function hkoCondition(code:number):string {
  if(code===50||code===77||code>=70&&code<=75)return '晴';
  if([51,52,60,76].includes(code))return '多云';
  if(code===61)return '阴';
  if([53,54].includes(code))return '骤雨';
  if(code===62)return '小雨';
  if(code===63)return '有雨';
  if(code===64)return '大雨';
  if(code===65)return '雷暴';
  return '';
}
export function decodeWeatherSnapshot(raw:WeatherSnapshot|null|undefined):WeatherSnapshot|null {
  if(!raw||!['hko','qweather',MET_SOURCE].includes(raw.source)||!WEATHER_CITIES.some(city=>city.name===raw.city)||
    (raw.source==='hko'&&raw.city!=='香港')||!validTemperature(raw.celsius)||
    !Number.isFinite(raw.observedAt)||raw.observedAt<=0||!Number.isFinite(raw.fetchedAt)||raw.fetchedAt<=0||
    raw.observedAt>raw.fetchedAt+(raw.source===MET_SOURCE?HOUR:5*MINUTE)||!Number.isFinite(raw.expiresAt)||
    typeof raw.condition!=='string')return null;
  const out=new WeatherSnapshot();
  out.source=raw.source;out.city=raw.city;out.celsius=raw.celsius;out.condition=raw.condition.slice(0,20);
  if(raw.source==='qweather'&&Array.isArray(raw.attributions))out.attributions=raw.attributions.filter(value=>typeof value==='string'&&value.length>0).slice(0,12).map(value=>value.slice(0,512));
  out.observedAt=raw.observedAt;out.fetchedAt=raw.fetchedAt;
  if(raw.source===MET_SOURCE){
    out.forecast=normalizedForecast(raw.forecast??[],raw.fetchedAt);
    if(!out.forecast.length||out.forecast[0].at>raw.fetchedAt+HOUR)return null;
    const current=weatherPointAt(out,raw.fetchedAt);
    out.observedAt=current.at;out.celsius=current.celsius;out.condition=current.condition;
    out.expiresAt=Math.min(raw.expiresAt,out.forecast[out.forecast.length-1].at+HOUR);
    return out;
  }
  out.expiresAt=Math.min(raw.expiresAt,raw.observedAt+(raw.source==='hko'?90:60)*MINUTE);
  return out;
}
export function parseWeatherResponse(config:WeatherConfig,body:string,now:number):WeatherSnapshot|null {
  const snapshot=new WeatherSnapshot();snapshot.city=config.city;snapshot.source=config.source;snapshot.fetchedAt=now;
  try {
    if(config.source==='hko'){
      const data=JSON.parse(body) as HkoCurrent;
      const station=data.temperature?.data?.find(row=>row?.place==='香港天文台'&&row.unit==='C');
      if(!station)return null;
      snapshot.celsius=station.value;snapshot.condition=hkoCondition(data.icon?.[0]??-1);
      snapshot.observedAt=Date.parse(data.temperature?.recordTime??'');
      snapshot.expiresAt=snapshot.observedAt+90*MINUTE;
    }else if(config.source===MET_SOURCE){
      const data=JSON.parse(body) as MetResponse;
      const points:WeatherPoint[]=[];
      for(const row of data.properties?.timeseries??[]){
        const temperature=row?.data?.instant?.details?.air_temperature;
        const stamp=Date.parse(row?.time??'');
        if(temperature===undefined||!validTemperature(temperature)||!Number.isFinite(stamp))continue;
        const symbol=row.data?.next_1_hours?.summary?.symbol_code??row.data?.next_6_hours?.summary?.symbol_code??'';
        const point=new WeatherPoint();point.at=stamp;point.celsius=temperature;point.condition=metCondition(symbol);
        points.push(point);
      }
      snapshot.forecast=normalizedForecast(points,now);
      if(!snapshot.forecast.length)return null;
      const current=weatherPointAt(snapshot,now);
      snapshot.observedAt=current.at;snapshot.celsius=current.celsius;snapshot.condition=current.condition;
      snapshot.expiresAt=snapshot.forecast[snapshot.forecast.length-1].at+HOUR;
    }else if(config.source==='qweather'){
      const data=JSON.parse(body) as QwCurrent;
      if(data.temperature?.unit!=='°C')return null;
      snapshot.celsius=data.temperature.value;snapshot.condition=data.condition?.text??'';
      snapshot.attributions=data.metadata?.attributions??[];
      snapshot.observedAt=Date.parse(data.validTime??'');
      snapshot.expiresAt=snapshot.observedAt+60*MINUTE;
    }else return null;
  }catch(_){return null;}
  return decodeWeatherSnapshot(snapshot);
}
export function decodeLocalWeather(json:string):LocalWeather {
  const value=new LocalWeather();
  try{
    const raw=JSON.parse(json) as LocalWeather;
    value.config=weatherConfig(raw.config);
    const snapshot=decodeWeatherSnapshot(raw.snapshot);
    if(snapshot&&snapshot.source===value.config.source&&snapshot.city===value.config.city)value.snapshot=snapshot;
  }catch(_){}
  return value;
}
export function weatherTime(stamp:number):string {
  const date=new Date(stamp+8*3600_000);
  return (date.getUTCMonth()+1)+'/'+date.getUTCDate()+' '+String(date.getUTCHours()).padStart(2,'0')+':'+String(date.getUTCMinutes()).padStart(2,'0');
}
