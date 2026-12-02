import { common } from '@kit.AbilityKit';
import { AppDesign } from '../model/AppDesign';
import { WeatherConfig, LocalWeather, WEATHER_CITIES, HKO_CREDIT, QW_CREDIT, MET_CREDIT, MET_SOURCE, weatherTime, weatherCredit, weatherPointAt, WeatherSnapshot } from '../model/WeatherData';
import { readLocalWeather } from '../model/WeatherCache';
import { resolveWeatherCity } from '../model/WeatherLocation';
import { applyLocalWeather } from '../model/WeatherProvider';
import { SettingsSelect } from './SettingsSelect';
import { SettingsAction } from './SettingsAction';

const WEATHER_SOURCES: string[] = [MET_SOURCE,'hko','qweather','off'];

@Component
struct WeatherSettingsDetail {
  @Prop value:string='';
  @Prop appDark:boolean=false;
  build(){Text(this.value).fontSize(13).fontColor(AppDesign.muted(this.appDark)).width('100%')}
}

@Component
export struct WeatherSettings {
  @Prop appDark:boolean=false;
  onChanged:()=>void=()=>{};
  @State private source:number=0;
  @State private city:number=0;
  @State private followLocation:boolean=false;
  @State private host:string='';
  @State private apiKey:string='';
  @State private message:string='';
  @State private busy:boolean=false;
  @State private loaded:boolean=false;
  @State private active:LocalWeather=new LocalWeather();
  private visible:boolean=false;
  private context():common.UIAbilityContext {return this.getUIContext().getHostContext() as common.UIAbilityContext;}
  aboutToAppear():void {
    this.visible=true;
    readLocalWeather(this.context()).then(value=>{
      if(!this.visible)return;
      this.active=value;
      this.source=value.config.source==='off'?0:Math.max(0,WEATHER_SOURCES.indexOf(value.config.source));
      const found=WEATHER_CITIES.findIndex(city=>city.name===value.config.city);
      this.city=Math.max(0,found);
      this.host=value.config.host;
      this.followLocation=value.config.followLocation;
      this.loaded=true;
    });
  }
  aboutToDisappear():void {this.visible=false;this.apiKey='';}
  private async openSource(url:string):Promise<void> {
    try{await this.context().openLink(url,{appLinkingOnly:false});}
    catch(_){if(this.visible)this.message='无法打开来源网页';}
  }
  private async apply():Promise<void> {
    if(this.busy||!this.loaded)return;
    this.busy=true;this.message='';
    const config=new WeatherConfig();
    config.source=WEATHER_SOURCES[this.source];
    config.city=this.source===1?'香港':WEATHER_CITIES[this.city].name;
    config.host=this.host;
    config.followLocation=config.source===MET_SOURCE&&this.followLocation;
    const active=():boolean=>this.visible&&AppStorage.get<boolean>('appBackgrounded')!==true;
    try {
      const context=this.context();
      if(config.followLocation)config.city=await resolveWeatherCity(context,true,active);
      if(!active())return;
      const value=await applyLocalWeather(context,config,this.apiKey,undefined,active);
      if(!active())return;

      this.onChanged();
      if(!this.visible)return;
      this.active=value;
      const actual=WEATHER_CITIES.findIndex(city=>city.name===value.config.city);
      if(actual>=0)this.city=actual;
      this.apiKey='';
      this.message=config.source==='off'?'已关闭天气并清除本机凭据':config.source===MET_SOURCE?'预报已保存在本机':'已保存到本机';
    }catch(e){
      if(this.visible)this.message=(e as Error).message+'。原有设置和快照不变。';
    }finally{if(this.visible)this.busy=false;}
  }
  private readingCaption(snapshot:WeatherSnapshot):string {
    const point=weatherPointAt(snapshot,Date.now());
    return snapshot.city+' · '+Math.round(point.celsius)+'°C · '+(snapshot.source===MET_SOURCE?'预报 ':'')+weatherTime(point.at);
  }
  build(){
    Column({space:12}){
      Text('天气来源').fontSize(17).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).width('100%')
      WeatherSettingsDetail({value:'同一台设备上的天气卡片共用设置。手选城市不需要定位。',appDark:this.appDark})
      Column({space:10}){
        SettingsSelect({labels:['MET Norway · 免登录','香港天文台 · 实况','和风天气 · 高级','关闭天气'],selectedIndex:this.source,appDark:this.appDark,onSelect:(index:number)=>{this.source=index;this.apiKey='';this.message='';}})
        if(this.source===0){
          SettingsSelect({labels:['跟随当前位置',...WEATHER_CITIES.map(city=>city.name)],selectedIndex:this.followLocation?0:this.city+1,
            appDark:this.appDark,onSelect:(index:number)=>{this.followLocation=index===0;if(index>0)this.city=index-1;this.message='';}})
          if(this.followLocation){
            WeatherSettingsDetail({value:'只在打开或回到冰箱贴时用模糊定位匹配附近的支持城市。不能确认时保留原城市；不上传设备位置，不在后台定位。',appDark:this.appDark})
          }else{
            WeatherSettingsDetail({value:'只发送所选城市的中心坐标，不用账号。桌面直接使用缓存的逐时预报。',appDark:this.appDark})
          }
        }
        if(this.source===2){
          SettingsSelect({labels:WEATHER_CITIES.map(city=>city.name),selectedIndex:this.city,appDark:this.appDark,onSelect:(index:number)=>{this.city=index;this.message='';}})
        }
        if(this.source===1){
          WeatherSettingsDetail({value:'香港 · 使用香港天文台总部测站。仅提供香港天气。',appDark:this.appDark})
          SettingsAction({label:'开放数据来源与说明',appDark:this.appDark,onPress:()=>{this.openSource(HKO_CREDIT);}})
        }
        if(this.source===2){
          TextInput({text:this.host,placeholder:'和风控制台的 API Host'}).fontSize(15)
            .borderRadius(AppDesign.controlRadius).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark))
            .maxLength(253).showUnderline(false).onChange((value:string)=>{this.host=value;})
          TextInput({text:this.apiKey,placeholder:'API Key（留空使用本机已存 Key）'}).type(InputType.Password).fontSize(15)
            .borderRadius(AppDesign.controlRadius).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark))
            .maxLength(128).showPasswordIcon(false).onChange((value:string)=>{this.apiKey=value;})
          WeatherSettingsDetail({value:'所选城市的中心坐标会发送给和风天气。Key 仅存在系统凭据库；额度和计费由你的和风账号管理。',appDark:this.appDark})
          SettingsAction({label:'和风天气',appDark:this.appDark,onPress:()=>{this.openSource(QW_CREDIT);}})
        }
      }.enabled(this.loaded&&!this.busy).width('100%')
      SettingsAction({label:this.busy?'正在连接…':this.source===3?'应用关闭':this.active.config.source==='off'?'启用天气':'保存并刷新',appDark:this.appDark,
        emphasis:true,isEnabled:this.loaded&&!this.busy,onPress:()=>{this.apply();}})
      if(this.message)WeatherSettingsDetail({value:this.message,appDark:this.appDark})
      if(this.active.snapshot){
        WeatherSettingsDetail({value:this.readingCaption(this.active.snapshot!),appDark:this.appDark})
        if(this.active.snapshot?.source==='hko'){
          WeatherSettingsDetail({value:'来源及版权：香港特别行政区政府 · 香港天文台 · DATA.GOV.HK',appDark:this.appDark})
        }else if(this.active.snapshot?.source===MET_SOURCE){
          SettingsAction({label:'预报数据：MET Norway · CC BY 4.0',appDark:this.appDark,onPress:()=>{this.openSource(MET_CREDIT);}})
          WeatherSettingsDetail({value:'冰箱贴将模型预报转换为所选城市的逐时读数。',appDark:this.appDark})
        }else{
          SettingsAction({label:weatherCredit('qweather'),appDark:this.appDark,onPress:()=>{this.openSource(QW_CREDIT);}})
          ForEach(this.active.snapshot?.attributions??[],(value:string)=>{
            if(/^https:\/\/(developer|www)\.qweather\.com\/[a-zA-Z0-9._\/-]+$/.test(value)){
              Text(value).fontSize(13).fontColor(AppDesign.text(this.appDark)).width('100%')
                .decoration({type:TextDecorationType.Underline}).onClick(()=>{this.openSource(value);})
            }else{WeatherSettingsDetail({value:value,appDark:this.appDark})}
          },(value:string,index:number)=>index+':'+value)
        }
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }
}
