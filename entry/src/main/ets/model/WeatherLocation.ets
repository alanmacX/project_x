import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { geoLocationManager } from '@kit.LocationKit';
import { readLocalWeather } from './WeatherCache';
import { applyLocalWeather } from './WeatherProvider';
import { MET_SOURCE, nearbyWeatherCity, WeatherConfig, sameWeatherConfig } from './WeatherData';

const PERMISSION: Permissions = 'ohos.permission.APPROXIMATELY_LOCATION';
const CHECK_INTERVAL: number = 2 * 60_000;
let checking:boolean=false;
let lastCheck:number=0;

/** No raw location is persisted or passed to a weather provider. */
export async function resolveWeatherCity(context:common.UIAbilityContext, mayPrompt:boolean,
  isActive:()=>boolean=()=>true):Promise<string> {
  const at=abilityAccessCtrl.createAtManager();
  const granted=abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
  if(await at.checkAccessToken(context.applicationInfo.accessTokenId,PERMISSION)!==granted){
    if(!mayPrompt||!isActive())throw new Error('没有模糊定位权限，可在系统设置授权或手选城市');
    const result=await at.requestPermissionsFromUser(context,[PERMISSION]);
    if(result.authResults[0]!==granted)throw new Error('没有模糊定位权限，可在系统设置授权或手选城市');
  }
  if(!isActive())throw new Error('已离开天气设置');
  let location:geoLocationManager.Location;
  try{
    location=await geoLocationManager.getCurrentLocation({
      locatingPriority:geoLocationManager.LocatingPriority.PRIORITY_LOCATING_SPEED,locatingTimeoutMs:5000
    });
    // An unsuccessful lookup should not cause another prompt/fix on window re-focus.
  }catch(_){throw new Error('暂时无法定位，请重试或手选城市');}
  if(!isActive())throw new Error('已离开天气设置');
  lastCheck=Date.now();
  const city=nearbyWeatherCity(location.latitude,location.longitude,location.accuracy);
  if(!city)throw new Error('附近没有能可靠匹配的城市，请手选');
  return city;
}

/** Called only on App foreground reconciliation; the Form extension never uses Location Kit. */
export async function refreshWeatherLocation(context:common.UIAbilityContext,isActive:()=>boolean):Promise<boolean> {
  if(checking||!isActive()||Date.now()-lastCheck<CHECK_INTERVAL)return false;
  checking=true;
  try{
    const current=await readLocalWeather(context);
    if(!isActive()||current.config.source!==MET_SOURCE||!current.config.followLocation)return false;
    lastCheck=Date.now();
    const city=await resolveWeatherCity(context,false,isActive);
    if(!isActive()||(city===current.config.city&&current.snapshot&&current.snapshot.expiresAt>Date.now()))return false;
    const next=new WeatherConfig();next.source=MET_SOURCE;next.city=city;next.followLocation=true;
    const applied=await applyLocalWeather(context,next,'',current.config,isActive);
    return sameWeatherConfig(applied.config,next)&&(city!==current.config.city||
      applied.snapshot?.fetchedAt!==current.snapshot?.fetchedAt);
  }catch(_){return false;}
  finally{checking=false;}
}
