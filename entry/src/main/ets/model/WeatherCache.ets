import { util } from '@kit.ArkTS';
import { fileIo } from '@kit.CoreFileKit';
import { decodeLocalWeather, decodeWeatherSnapshot, LocalWeather, WeatherSnapshot, WEATHER_STORAGE, WEATHER_CITIES, MET_SOURCE } from './WeatherData';

/** Read through the file, not a process-local preferences cache: the Form extension is independent. */
export async function readLocalWeather(context:Context):Promise<LocalWeather> {
  try {return decodeLocalWeather(await fileIo.readText(context.filesDir+'/local-weather-v1.json'));}
  catch(_) {return new LocalWeather();}
}

export async function writeLocalWeather(context:Context, weather:LocalWeather):Promise<void> {
  await writeWeatherFile(context.filesDir+'/local-weather-v1.json',JSON.stringify(weather));
}

async function writeWeatherFile(path:string, json:string):Promise<void> {
  const temp=path+'.tmp';
  const data=new util.TextEncoder().encodeInto(json);
  const file=await fileIo.open(temp,fileIo.OpenMode.CREATE|fileIo.OpenMode.WRITE_ONLY|fileIo.OpenMode.TRUNC);
  try {
    let offset=0;
    while(offset<data.length){
      const count=await fileIo.write(file.fd,data.slice(offset).buffer as ArrayBuffer,{offset});
      if(count<=0)throw new Error('天气设置写入未完成');
      offset+=count;
    }
    await fileIo.fsync(file.fd);
  }
  finally {await fileIo.close(file);}
  await fileIo.rename(temp,path);
}

export function publishLocalWeather(snapshot:WeatherSnapshot|null):void {
  AppStorage.setOrCreate(WEATHER_STORAGE,snapshot?JSON.stringify(snapshot):'');
}

/** One bounded record per built-in city. Keeping these across source changes
 * prevents bypassing the provider's minimum cache interval by toggling sources. */
export class MetCacheRecord {
  snapshot:WeatherSnapshot|null=null;
  nextFetchAt:number=0;
  lastModified:string='';
}
function metCachePath(context:Context, city:string):string {
  const selected=WEATHER_CITIES.find(value=>value.name===city);
  if(!selected)throw new Error('请选择城市');
  return context.filesDir+'/weather-met-v1-'+selected.lat.toFixed(2)+'_'+selected.lon.toFixed(2)+'.json';
}
export async function readMetCache(context:Context, city:string):Promise<MetCacheRecord> {
  try {
    const raw=JSON.parse(await fileIo.readText(metCachePath(context,city))) as MetCacheRecord;
    const snapshot=decodeWeatherSnapshot(raw.snapshot);
    if(!snapshot||snapshot.source!==MET_SOURCE||snapshot.city!==city)return new MetCacheRecord();
    const value=new MetCacheRecord();value.snapshot=snapshot;
    value.nextFetchAt=Number.isFinite(raw.nextFetchAt)?raw.nextFetchAt:0;
    if(typeof raw.lastModified==='string'&&raw.lastModified.length<80&&Number.isFinite(Date.parse(raw.lastModified)))
      value.lastModified=raw.lastModified;
    return value;
  }catch(_){return new MetCacheRecord();}
}
export async function writeMetCache(context:Context, city:string, record:MetCacheRecord):Promise<void> {
  await writeWeatherFile(metCachePath(context,city),JSON.stringify(record));
}
