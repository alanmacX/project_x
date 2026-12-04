import { WeatherSnapshot, decodeWeatherSnapshot, weatherTime, weatherCredit, weatherPointAt, WeatherPoint, MET_SOURCE } from '../model/WeatherData';

@Component
struct WeatherCaption {
  @Prop text:string='';
  @Prop ink:string='#262824';
  @Prop captionSize:number=12;
  build(){
    Text(this.text).fontSize(this.captionSize).lineHeight(1.22*this.captionSize).fontColor(this.ink).opacity(.76).maxLines(1)
      .minFontSize(this.captionSize*.75).maxFontSize(this.captionSize).width('100%')
      .textAlign(TextAlign.Center).textOverflow({overflow:TextOverflow.Ellipsis})
  }
}

@Component
export struct WeatherCapability {
  @Prop snapshot:WeatherSnapshot|null=null;
  @Prop widget:boolean=false;
  @Prop tick:number=0;
  @Prop ink:string='#262824';
  @Prop unit:number=1;
  @Prop widthValue:number=120;
  @Prop compact:boolean=true;
  @StorageProp('fridgeWeatherDisplayV1') @Watch('refreshReading') private cached:string='';
  @State private hostReading:WeatherSnapshot|null=null;
  aboutToAppear():void {this.refreshReading();}
  private refreshReading():void {
    if(this.widget)return;
    try {this.hostReading=this.cached?decodeWeatherSnapshot(JSON.parse(this.cached) as WeatherSnapshot):null;}
    catch(_){this.hostReading=null;}
  }
  private reading():WeatherSnapshot|null {return this.widget?this.snapshot:(this.snapshot??this.hostReading);}
  private point():WeatherPoint|null {
    const snapshot=this.reading();
    return snapshot?weatherPointAt(snapshot,this.tick||Date.now()):null;
  }
  private temperature():string {
    const point=this.point();
    return point?String(Math.round(point.celsius))+'°C':'—';
  }
  private condition():string {
    const reading=this.reading();
    return (reading && reading.expiresAt<=(this.tick||Date.now())?'已过期 · ':'')+(this.point()?.condition||'无天气状况');
  }
  private captionTime():string {
    const point=this.point();
    return point?(this.reading()?.source===MET_SOURCE?'预报 ':'')+weatherTime(point.at):'';
  }
  build(){
    Column({space:2*this.unit}) {
      WeatherCaption({text:this.reading()?.city??'天气',ink:this.ink,captionSize:12*this.unit})
      Text(this.temperature()).fontSize(Math.min((this.compact?40:57)*this.unit,this.widthValue/3.15))
        .lineHeight((this.compact?45:64)*this.unit).fontWeight(FontWeight.Medium).fontColor(this.ink).maxLines(1)
      if(this.reading()){
        WeatherCaption({text:this.condition(),ink:this.ink,captionSize:12*this.unit})
      }else{
        WeatherCaption({text:'未获取天气',ink:this.ink,captionSize:11*this.unit})
      }
    }.width('100%').alignItems(HorizontalAlign.Center)
  }
}
