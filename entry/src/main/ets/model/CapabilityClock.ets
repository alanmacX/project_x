import { CapBlock, FridgeCard } from './CardSchema';
import { WEATHER_KIND, weatherPointAt } from './WeatherData';
import { cardCapabilities } from './TemplateSources';
/** Only advance a render dependency when its visible value can change. No timer per card. */
export function capabilityRenderTick(cap:CapBlock|null,now:number):number {
  if(!cap)return 0;
  if(cap.k===WEATHER_KIND){
    const reading=cap.weatherSnapshot;
    return reading?(now>=reading.expiresAt?reading.expiresAt:weatherPointAt(reading,now).at):cap.weatherSnapshot===null?0:now;
  }
  if(['date','calendar','lunar','countdown','anniversary'].includes(cap.k)) {
    const date=new Date(now);date.setHours(0,0,0,0);return date.getTime();
  }
  if(cap.k==='album') {
    const period=(cap.albumRotationMinutes??0)*60000,start=cap.albumRotationStart??0;
    return period>0&&start>0?start+Math.floor(Math.max(0,now-start)/period)*period:0;
  }
  return ['clock','worldclock','dayprogress','yearprogress','timetable','agenda'].includes(cap.k)?now:0;
}

/** Slot renderers must share the actual wall clock when a composite has multiple time sources. */
export function cardCapabilityRenderTick(card:FridgeCard, now:number):number {
  if(card.hidden)return 0;
  const sources=card.template?.sources;
  if(!sources?.length)return capabilityRenderTick(card.capability,now);
  let tick=0;
  for(const cap of cardCapabilities(card)) {
    const next=capabilityRenderTick(cap,now);
    if(next===0)continue;
    if(next===now||tick>0&&tick!==next)return now;
    tick=next;
  }
  return tick;
}
