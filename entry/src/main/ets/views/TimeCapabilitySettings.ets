import { CapBlock } from '../model/CardSchema';
import { CLOCK_CITIES, clockZone, clockCity } from '../model/TimeCapabilities';
import { SettingsSelect } from './SettingsSelect';
import { AppDesign } from '../model/AppDesign';
/** Native city selection + optional custom city nickname; shareable configuration keeps IANA time zone. */
@Component
export struct TimeCapabilitySettings {
  @Prop cap:CapBlock={k:'worldclock'};
  @Prop appDark:boolean=false;
  onUpdate:(next:CapBlock)=>void=()=>{};
  build() {
    Column({space:12}) {
      Row({space:12}) {
        Text('时区城市').fontSize(14).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
        SettingsSelect({labels:CLOCK_CITIES.map((city)=>city.value),selectedIndex:CLOCK_CITIES.findIndex((city)=>city.zone===clockZone(this.cap.zone??'')),
          valueLabel:clockCity(this.cap.zone??''),appDark:this.appDark,onSelect:(index:number)=>{if(CLOCK_CITIES[index]){const cap=JSON.parse(JSON.stringify(this.cap)) as CapBlock;const prevDefault=clockCity(cap.zone??'');cap.zone=CLOCK_CITIES[index].zone;if(!cap.city||cap.city===prevDefault)cap.city=CLOCK_CITIES[index].value;this.onUpdate(cap);}}}).layoutWeight(1)
      }.width('100%')
      TextInput({ text: this.cap.city ?? '', placeholder: '显示名称（默认：' + clockCity(this.cap.zone ?? '') + '）' })
        .height(44)
        .borderRadius(14)
        .fontSize(14)
        .fontColor(AppDesign.text(this.appDark))
        .placeholderColor(AppDesign.muted(this.appDark))
        .backgroundColor(AppDesign.control(this.appDark))
        .onChange((v: string) => {
          const next = JSON.parse(JSON.stringify(this.cap)) as CapBlock;
          next.city = v.slice(0, 60);
          this.onUpdate(next);
        })
    }.width('100%')
  }
}
