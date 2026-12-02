import { FridgeCard } from './CardSchema';
import { cardCapabilities } from './TemplateSources';

/** Native Form timer cadence; local time readouts do not wake the provider. */
export function widgetProviderPeriod(cards:FridgeCard[]):number {
  let period=Infinity;
  for(const card of cards) {
    if(card.hidden)continue;
    for(const cap of cardCapabilities(card)){
    if(cap.k==='battery')return 2000;
    if(cap.k==='agenda'&&cap.agendaSource==='system')period=15*60000;
    }
  }
  return Number.isFinite(period)?period:0;
}
