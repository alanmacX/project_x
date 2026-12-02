const assert=require('node:assert/strict');
const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path');
const ts=require('./helpers/typescript.cjs');
let now=Date.parse('2026-12-02T15:30:00Z');
const context={filesDir:'/local',applicationInfo:{accessTokenId:7}};
class Clock extends Date { static now(){return now;} }
const hko={temperature:{data:[{place:'京士柏',value:23,unit:'C'},{place:'香港天文台',value:24,unit:'C'}],recordTime:'2026-12-02T23:00:00+08:00'},icon:[76]};
const qw={validTime:'2026-12-02T15:29Z',temperature:{value:0,unit:'°C'},condition:{text:'阴'},metadata:{attributions:['https://developer.qweather.com/attribution.html']}};
const requests=[],display=new Map(),disk=new Map(),secrets=new Map(),modules=new Map();
let response=hko,fail=false,responseCode=200,responseHeaders={};
let permission=false, prompted=0, fixes=0, cancelFix=null;
let position={latitude:30.2819,longitude:120.1641,accuracy:5_000};
const fileIo={OpenMode:{CREATE:1,WRITE_ONLY:2,TRUNC:4},readText:async file=>{if(!disk.has(file))throw Error('missing');return disk.get(file).toString();},
 open:async file=>{disk.set(file,Buffer.alloc(0));return {fd:file};},write:async(fd,buf)=>{const part=Buffer.from(buf).subarray(0,32);disk.set(fd,Buffer.concat([disk.get(fd),part]));return part.length;},
 close:async()=>{},fsync:async()=>{},rename:async(from,to)=>{disk.set(to,disk.get(from));disk.delete(from);}};
const asset={Tag:{ALIAS:1,SECRET:2,RETURN_TYPE:3,SYNC_TYPE:4,CONFLICT_RESOLUTION:5,WRAP_TYPE:6},ReturnType:{ALL:0},
 ErrorCode:{NOT_FOUND:24000002},SyncType:{NEVER:0},ConflictResolution:{OVERWRITE:0},WrapType:{NEVER:0},
 add:async data=>secrets.set(String(data.get(1)),data),query:async data=>[secrets.get(String(data.get(1)))],
 remove:async data=>{if(!secrets.delete(String(data.get(1))))throw {code:24000002};}};
const kits={'@kit.CoreFileKit':{fileIo},'@kit.ArkTS':{util:{TextEncoder:class{encodeInto(s){return new TextEncoder().encode(s)}},
 TextDecoder:{create:()=>({decodeWithStream:x=>new TextDecoder().decode(x)})}}},'@kit.AssetStoreKit':{asset},
 '@kit.NetworkKit':{http:{RequestMethod:{GET:'GET'},HttpDataType:{STRING:1},createHttp:()=>({
  async request(url,options){requests.push({url,options});if(fail)throw Error('offline');return {responseCode,header:responseHeaders,result:responseCode===304?'':JSON.stringify(response)};},
  destroy(){},
 })}},'@kit.BasicServicesKit':{},'@kit.AbilityKit':{abilityAccessCtrl:{GrantStatus:{PERMISSION_GRANTED:0},
 createAtManager:()=>({checkAccessToken:async()=>permission?0:-1,requestPermissionsFromUser:async(_context,requested)=>{
  assert.deepEqual(Array.from(requested),['ohos.permission.APPROXIMATELY_LOCATION']);prompted++;return {authResults:[permission?0:-1]};
 }})}},'@kit.CalendarKit':{},'@kit.LocationKit':{geoLocationManager:{LocatingPriority:{PRIORITY_LOCATING_SPEED:1},
 getCurrentLocation:async()=>{fixes++;cancelFix?.();return position;}}}};
function load(name){
 if(kits[name])return kits[name];
 if(modules.has(name))return modules.get(name);
 const exports={};modules.set(name,exports);
 const source=fs.readFileSync(path.join('entry/src/main/ets/model',name+'.ets'),'utf8').replace(/import lazy /g,'import ');
 const code=ts.transpileModule(source,{compilerOptions:{target:ts.ScriptTarget.ES2020,module:ts.ModuleKind.CommonJS}}).outputText;
 vm.runInNewContext(code,{exports,Date:Clock,AppStorage:{setOrCreate:(key,value)=>display.set(key,value)},Concurrent:()=>{},require:x=>load(x.replace(/^\.\//,''))},{filename:name+'.ets'});
 return exports;
}
(async()=>{
 const d=load('WeatherData'),schema=load('CardSchema'),{applyLocalWeather}=load('WeatherProvider'),{readLocalWeather}=load('WeatherCache');
 const {projectCapabilityData}=load('CapabilityProjection'),{prepareWidgetPayload}=load('WidgetPayload'),{capabilityRenderTick}=load('CapabilityClock');
 const off={source:'off',host:'',city:''},hk={source:'hko',host:'',city:'香港'},mainland={source:'qweather',host:'example.xy.qweatherapi.com',city:'上海'};
 assert.equal((await readLocalWeather(context)).config.source,'off');
 assert.equal(d.weatherHost(' HTTPS://EXAMPLE.XY.QWEATHERAPI.COM/ '),mainland.host);
 for(const host of ['qweatherapi.com.evil.test','qweatherapi.com','https://attacker.test@demo.qweatherapi.com','http://demo.qweatherapi.com','demo.qweatherapi.com:8123','demo.qweatherapi.com/path'])assert.equal(d.weatherHost(host),'');
 const card=new schema.FridgeCard(),scene=schema.defaultState();card.id='weather-card';card.capability={k:d.WEATHER_KIND};scene.cards=[card];
 const blank=await projectCapabilityData(scene,context);
 assert.equal(blank.cards[0].capability.weatherSnapshot,null);
 assert.equal(requests.length,0,'rendering and Form projection do not use a network');
 const hkResult=await applyLocalWeather(context,hk,'');
 assert.equal(hkResult.snapshot.celsius,24,'match HKO headquarters, not the first station');
 assert.equal(hkResult.snapshot.condition,'多云');
 assert.equal(requests[0].url,d.HKO_ENDPOINT);
 assert.equal(requests[0].options.header['X-QW-Api-Key'],undefined);
 assert.equal(requests[0].options.maxRedirects,0);
 await applyLocalWeather(context,hk,'');assert.equal(requests.length,1,'a repeat within 10 min can reuse a fresh snapshot');
 const projected=await projectCapabilityData(scene,context);
 assert.equal(card.capability.weatherSnapshot,undefined);
 const packet=await prepareWidgetPayload(JSON.stringify(projected));
 assert.equal(JSON.parse(packet.cards)[0].capability.weatherSnapshot.celsius,24);
 assert.equal(capabilityRenderTick(projected.cards[0].capability,now),hkResult.snapshot.observedAt);
 assert.equal(capabilityRenderTick(projected.cards[0].capability,hkResult.snapshot.expiresAt),hkResult.snapshot.expiresAt);
 assert.ok(!load('StorageSnapshot').storageSnapshot(projected).includes('weatherSnapshot'),'no Form readings in editable storage');
 assert.ok(!JSON.stringify(load('TemplatePackage').packageScene(JSON.stringify(projected),'')).includes('weatherSnapshot'),'no Form readings in template exports');
 fail=true;await assert.rejects(applyLocalWeather(context,mainland,'testKEY123'),/连接失败/);
 assert.equal((await readLocalWeather(context)).snapshot.source,'hko','failed switch retains active configuration and corresponding reading');
 assert.equal(secrets.size,0);
 fail=false;response=qw;
 const cn=await applyLocalWeather(context,mainland,'testKEY123');
 assert.equal(cn.snapshot.celsius,0);
 assert.equal(cn.snapshot.attributions[0],qw.metadata.attributions[0]);
 assert.equal(requests.at(-1).url,'https://example.xy.qweatherapi.com/weather/v1/current/31.23/121.47?lang=zh');
 assert.equal(requests.at(-1).options.header['X-QW-Api-Key'],'testKEY123');
 assert.equal(secrets.size,1);
 assert.ok(!JSON.stringify([...disk.values()]).includes('testKEY123'));
 assert.ok(!JSON.stringify([...display.values()]).includes('testKEY123'));
 assert.equal(d.decodeWeatherSnapshot({...cn.snapshot,observedAt:now+86400000}),null);
 assert.equal(d.decodeLocalWeather(JSON.stringify({config:mainland,snapshot:hkResult.snapshot})).snapshot,null);
 const retired=new schema.FridgeCard();retired.id='legacy';retired.capability={k:'weather',url:'https://example.test',temp:'22'};
 assert.equal(schema.normalizeState({...scene,cards:[retired]}).cards[0].capability,null);
 const count=requests.length;await applyLocalWeather(context,off,'');assert.equal(requests.length,count);assert.equal(secrets.size,0);
 assert.equal((await projectCapabilityData(scene,context)).cards[0].capability.weatherSnapshot,null);
 assert.equal(display.get(d.WEATHER_STORAGE),'');
 const met={source:d.MET_SOURCE,city:'杭州',host:'ignored'}, shenzhen={...met,city:'深圳'};
 const utcHour=Math.floor(now/3600000)*3600000;
 const points=Array.from({length:32},(_,index)=>({time:new Date(utcHour+index*3600000).toISOString(),
   data:{instant:{details:{air_temperature:12+index}},next_1_hours:{summary:{symbol_code:index===1?'rain':'clearsky_night'}}}}));
 response={properties:{timeseries:points}};
 const until=new Date(now+5*3600000).toUTCString(), lastModified=new Date(now-60000).toUTCString();
 responseHeaders={Expires:until,'Last-Modified':lastModified};
 const metResult=await applyLocalWeather(context,met,'');
 assert.equal(metResult.config.host,'','MET never needs a custom endpoint');
 const actualRequest=requests.at(-1);
 assert.equal(actualRequest.url,d.MET_ENDPOINT+'?lat=30.27&lon=120.15');
 assert.match(actualRequest.options.header['User-Agent'],/FridgeMemo/);
 assert.equal(actualRequest.options.header['X-QW-Api-Key'],undefined);
 const originalForecast=metResult.snapshot, expiry=originalForecast.expiresAt;
 const slot=utcHour+3600000;
 assert.equal(d.weatherPointAt(originalForecast,slot).condition,'雨');
 assert.equal(d.weatherPointAt(originalForecast,slot).celsius,13);
 assert.equal(d.nextWeatherBoundary(originalForecast,now),slot);
 assert.equal(capabilityRenderTick({k:d.WEATHER_KIND,weatherSnapshot:originalForecast},slot),slot);
 assert.equal(d.nextWeatherBoundary(originalForecast,expiry),Infinity);
 const metProjected=await projectCapabilityData(scene,context);
 const metPacket=JSON.parse((await prepareWidgetPayload(JSON.stringify(metProjected))).cards)[0].capability.weatherSnapshot;
 assert.equal(d.weatherPointAt(metPacket,slot).celsius,13,'Form payload can advance locally without calling the provider');
 assert.equal(card.capability.weatherSnapshot,undefined);
 const firstMetCalls=requests.length;
 now+=60*60000;
 await applyLocalWeather(context,shenzhen,'');
 assert.equal(requests.length,firstMetCalls+1,'different city uses a different cache');
 const restored=await applyLocalWeather(context,met,'');
 assert.equal(requests.length,firstMetCalls+1,'switching back reuses the original city cache');
 assert.equal(restored.snapshot.city,'杭州');
 assert.equal(restored.snapshot.fetchedAt,originalForecast.fetchedAt);
 now=originalForecast.fetchedAt+d.MET_CACHE_MINIMUM+60000;
 await applyLocalWeather(context,met,'');assert.equal(requests.length,firstMetCalls+1,'Expires can require waiting longer than three hours');
 now=Date.parse(until)+1000;responseCode=304;responseHeaders={};
 const notModified=await applyLocalWeather(context,met,'');
 assert.equal(requests.at(-1).options.header['If-Modified-Since'],lastModified);
 assert.equal(notModified.snapshot.expiresAt,expiry,'304 must not extend the forecast validity');
 const lastCount=requests.length;
 await applyLocalWeather(context,off,'');
 await applyLocalWeather(context,met,'');
 assert.equal(requests.length,lastCount,'turning off and on does not bypass the cache minimum');
 assert.equal(d.decodeLocalWeather(JSON.stringify({config:shenzhen,snapshot:originalForecast})).snapshot,null);

 const location=load('WeatherLocation');
 assert.equal(d.nearbyWeatherCity(30.27,120.15,5_000),'杭州');
 assert.equal(d.nearbyWeatherCity(22.43,114.14,5_000),'','ambiguous HK/Shenzhen coordinates do not switch');
 assert.equal(d.nearbyWeatherCity(0,0,5_000),'');
 assert.equal(d.nearbyWeatherCity(30.27,120.15,30_000),'','poor accuracy cannot override the user city');
 assert.equal(await location.refreshWeatherLocation(context,()=>true),false,'manual mode does not use Location Kit');
 assert.equal(fixes,0);assert.equal(prompted,0);
 await assert.rejects(location.resolveWeatherCity(context,true),/没有模糊定位权限/);
 assert.equal(prompted,1);assert.equal(fixes,0);
 permission=true;
 assert.equal(await location.resolveWeatherCity(context,true),'杭州');
 await applyLocalWeather(context,{...met,followLocation:true},'');
 assert.equal((await readLocalWeather(context)).config.followLocation,true);
 now+=3*60000;
 position={latitude:31.2352,longitude:121.4808,accuracy:2_000};
 responseCode=200;
 const freshHour=Math.floor(now/3600000)*3600000;
 response={properties:{timeseries:Array.from({length:20},(_,n)=>({...points[n],time:new Date(freshHour+n*3600000).toISOString()}))}};
 assert.equal(await location.refreshWeatherLocation(context,()=>true),true);
 assert.equal((await readLocalWeather(context)).config.city,'上海');
 assert.match(requests.at(-1).url,/lat=31.23&lon=121.47$/,'only the public city centre reaches MET');
 assert.ok(![...disk.values()].some(v=>v.toString().includes('31.2352')),'raw location must not persist');
 now+=3*60000;
 const callsAtShanghai=requests.length;
 assert.equal(await location.refreshWeatherLocation(context,()=>true),false);
 assert.equal(requests.length,callsAtShanghai,'same supported city with current data does not fetch');

 now+=3*60000;
 position={latitude:30.2819,longitude:120.1641,accuracy:5_000};
 let inForeground=true;cancelFix=()=>{inForeground=false;};
 const oldCount=requests.length;
 assert.equal(await location.refreshWeatherLocation(context,()=>inForeground),false,'background before the fix returns cannot start weather requests');
 assert.equal(requests.length,oldCount);cancelFix=null;
 now+=5*3600000;fail=true;
 await applyLocalWeather(context,{source:d.MET_SOURCE,city:'上海',host:'',followLocation:false},'');
 assert.equal((await readLocalWeather(context)).config.followLocation,false,'changing to manual works offline');
 assert.equal(requests.length,oldCount);
 console.log('PASS local weather: MET forecast timeline, per-city request cache and HTTP 304, HKO/QWeather, offline Form projection, expiry, privacy and opt-in foreground city switching');
})().catch(e=>{console.error(e);process.exitCode=1;});
