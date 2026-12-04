import { isPetTemplate } from '../model/CardTemplate';
import { prepareTemplateDigits, preparePetCourseFont, prepareAlbumNewsFont } from '../model/TemplateFont';
import { layoutTemplateText, TemplateTextLayout } from '../model/TemplateTextLayout';
import { CapBlock, FridgeCard } from '../model/CardSchema';
import { TemplateMark, TemplateScene, cardTemplateScene } from '../model/TemplateScene';
import { templateArcPath, templateScaledPath } from '../model/TemplateGeometry';
import { sceneImage } from '../model/SceneImageCache';
import { WEATHER_KIND, WeatherSnapshot, decodeWeatherSnapshot } from '../model/WeatherData';
/** Builder snapshots cannot rely on Canvas.onReady. Paint the same scene with native nodes. */
@Component
export struct TemplateSnapshot {
  @Prop @Watch('syncScene') card:FridgeCard=new FridgeCard();
  @Prop @Watch('syncScene') tick:number=0;
  @Prop scaleFactor:number=1;
  @Prop @Watch('playPetHop') petHop: number = 0;
  @StorageProp('fridgeWeatherDisplayV1') @Watch('syncScene') private cachedWeather:string='';
  @State private petLift: number = 0;
  @State private petShiftX: number = 0;
  @State private petTilt: number = 0;
  @State private petStretch: number = 1;
  private petMotionGeneration: number = 0;
  @State scene:TemplateScene=new TemplateScene();
  private digitsRegistered:boolean=false;
  private textCache:Map<TemplateMark,TemplateTextLayout>=new Map();
  aboutToAppear():void {
    this.digitsRegistered=prepareTemplateDigits(this.getUIContext());
    if(this.card.template?.id==='pet-timetable')preparePetCourseFont(this.getUIContext());
    if(this.card.template?.id==='album-ink')prepareAlbumNewsFont(this.getUIContext());
    this.syncScene();
    this.playPetHop();
  }
  aboutToDisappear(): void {
    this.petMotionGeneration++;
    this.petLift=0;this.petShiftX=0;this.petTilt=0;this.petStretch=1;
  }
  private playPetHop(): void {
    if(this.petHop===0||!isPetTemplate(this.card.template?.id??''))return;
    const generation=++this.petMotionGeneration;
    this.petLift=0;this.petShiftX=0;this.petTilt=0;this.petStretch=1;
    const move: number = this.petHop % 5;
    const settle = (dur: number = 220): void => {
      if(generation!==this.petMotionGeneration)return;
      animateTo({duration:dur,curve:Curve.EaseInOut},()=>{
        this.petLift=0;this.petShiftX=0;this.petTilt=0;this.petStretch=1;
      });
    };
    if (move === 0) {
      // Double hop: high spring bounce + playful mini follow-up hop
      animateTo({duration:135,curve:Curve.EaseOut,onFinish:()=>{
        if(generation!==this.petMotionGeneration)return;
        animateTo({duration:145,curve:Curve.EaseInOut,onFinish:()=>{
          if(generation!==this.petMotionGeneration)return;
          animateTo({duration:110,curve:Curve.EaseOut,onFinish:()=>settle(160)},()=>{
            this.petLift=-.065;this.petShiftX=0;this.petTilt=-6;this.petStretch=1.05;
          });
        }},()=>{
          this.petLift=.015;this.petShiftX=0;this.petTilt=2;this.petStretch=.93;
        });
      }},()=>{
        this.petLift=-.13;this.petShiftX=0;this.petTilt=8;this.petStretch=1.08;
      });
    } else if (move === 1) {
      // Happy wiggle: joyful left-right sway
      animateTo({duration:110,curve:Curve.EaseOut,onFinish:()=>{
        if(generation!==this.petMotionGeneration)return;
        animateTo({duration:140,curve:Curve.EaseInOut,onFinish:()=>{
          if(generation!==this.petMotionGeneration)return;
          animateTo({duration:120,curve:Curve.EaseInOut,onFinish:()=>settle(150)},()=>{
            this.petLift=-.04;this.petShiftX=-.035;this.petTilt=-8;this.petStretch=1.03;
          });
        }},()=>{
          this.petLift=-.05;this.petShiftX=.045;this.petTilt=12;this.petStretch=1.04;
        });
      }},()=>{
        this.petLift=-.04;this.petShiftX=-.045;this.petTilt=-12;this.petStretch=1.04;
      });
    } else if (move === 2) {
      // Squish & boing: cute compress down then elastic pop up
      animateTo({duration:100,curve:Curve.EaseIn,onFinish:()=>{
        if(generation!==this.petMotionGeneration)return;
        animateTo({duration:150,curve:Curve.EaseOut,onFinish:()=>settle(230)},()=>{
          this.petLift=-.14;this.petShiftX=0;this.petTilt=(this.petHop%2===0?-7:7);this.petStretch=1.12;
        });
      }},()=>{
        this.petLift=.035;this.petShiftX=0;this.petTilt=0;this.petStretch=.84;
      });
    } else if (move === 3) {
      // Curious peek: lean sideways & tilt head, then bounce back
      const dir: number = this.petHop % 2 === 0 ? 1 : -1;
      animateTo({duration:160,curve:Curve.EaseOut,onFinish:()=>{
        if(generation!==this.petMotionGeneration)return;
        animateTo({duration:150,curve:Curve.EaseInOut,onFinish:()=>settle(170)},()=>{
          this.petLift=-.03;this.petShiftX=-dir*.025;this.petTilt=-dir*5;this.petStretch=1.02;
        });
      }},()=>{
        this.petLift=-.05;this.petShiftX=dir*.065;this.petTilt=dir*13;this.petStretch=1.04;
      });
    } else {
      // Excited cheer: big buoyant leap with joyful tilt flip
      animateTo({duration:140,curve:Curve.EaseOut,onFinish:()=>{
        if(generation!==this.petMotionGeneration)return;
        animateTo({duration:130,curve:Curve.EaseInOut,onFinish:()=>settle(210)},()=>{
          this.petLift=-.11;this.petShiftX=.03;this.petTilt=13;this.petStretch=1.07;
        });
      }},()=>{
        this.petLift=-.15;this.petShiftX=-.03;this.petTilt=-13;this.petStretch=1.10;
      });
    }
  }
  private decodedWeatherKey:string='';
  private decodedWeather:WeatherSnapshot|null=null;
  private cardForScene():FridgeCard {
    if(this.card.capability?.k!==WEATHER_KIND||this.card.capability.weatherSnapshot||!this.cachedWeather)return this.card;
    if(this.decodedWeatherKey!==this.cachedWeather){
      this.decodedWeatherKey=this.cachedWeather;
      try { this.decodedWeather=decodeWeatherSnapshot(JSON.parse(this.cachedWeather) as WeatherSnapshot); }
      catch (_) { this.decodedWeather=null; }
    }
    if(!this.decodedWeather)return this.card;
    const copy = new FridgeCard();
    copy.id = this.card.id; copy.w = this.card.w; copy.h = this.card.h;
    copy.template = this.card.template; copy.elements = this.card.elements;
    copy.material = this.card.material; copy.paper = this.card.paper; copy.ink = this.card.ink;
    const capCopy: CapBlock = { k: this.card.capability.k, weatherSnapshot: this.decodedWeather };
    copy.capability = capCopy;
    return copy;
  }
  private syncScene():void {
    if(this.card.template?.id==='pet-timetable')preparePetCourseFont(this.getUIContext());
    if(this.card.template?.id==='album-ink')prepareAlbumNewsFont(this.getUIContext());
    this.textCache.clear();
    this.scene=cardTemplateScene(this.cardForScene(),this.tick);
  }
  private unit():number{return Math.min(this.card.w/this.scene.width,this.card.h/this.scene.height)*this.scaleFactor;}
  private arkColor(hex:string):string{return hex.length===9?'#'+hex.slice(7,9)+hex.slice(1,7):hex;}
  private x(m:TemplateMark):number{return (this.card.w*this.scaleFactor-this.scene.width*this.unit())/2+m.x*this.unit();}
  private y(m:TemplateMark):number{return (this.card.h*this.scaleFactor-this.scene.height*this.unit())/2+m.y*this.unit();}
  private rectX(m:TemplateMark):number{const bleed=m.kind==='rect'&&m.r<=0&&m.stroke<=0&&!m.angle&&m.x<=0.5;return bleed?0:this.x(m);}
  private rectY(m:TemplateMark):number{const bleed=m.kind==='rect'&&m.r<=0&&m.stroke<=0&&!m.angle&&m.y<=0.5;return bleed?0:this.y(m);}
  private rectW(m:TemplateMark):number{
    if(m.kind!=='rect'||m.r>0||m.stroke>0||m.angle)return m.w*this.unit();
    const left=m.x<=0.5?0:this.x(m),right=m.x+m.w>=this.scene.width-0.5?this.card.w*this.scaleFactor:this.x(m)+m.w*this.unit();
    return Math.max(0,right-left);
  }
  private rectH(m:TemplateMark):number{
    if(m.kind!=='rect'||m.r>0||m.stroke>0||m.angle)return m.h*this.unit();
    const top=m.y<=0.5?0:this.y(m),bottom=m.y+m.h>=this.scene.height-0.5?this.card.h*this.scaleFactor:this.y(m)+m.h*this.unit();
    return Math.max(0,bottom-top);
  }
  private sceneOx():number{return (this.card.w*this.scaleFactor-this.scene.width*this.unit())/2;}
  private sceneOy():number{return (this.card.h*this.scaleFactor-this.scene.height*this.unit())/2;}
  private estimateWidth(value:string,size:number,digits:boolean):number{
    let total=0;
    for(let i=0;i<value.length;i++){
      const code=value.charCodeAt(i);
      if(code===32)total+=size*(digits?.26:.32);
      else if(code>255)total+=size*(digits?.95:1);
      else if(code===58||code===46||code===183)total+=size*.3;
      else total+=size*(digits?.5:.58);
    }
    return total;
  }
  private fitted(m:TemplateMark):TemplateTextLayout{
    const cached=this.textCache.get(m);if(cached)return cached;
    const wt=m.font==='digits'?(this.digitsRegistered?'normal':String(Math.max(600,Math.min(900,Math.round(m.weight||700))))):String(Math.max(100,Math.min(900,Math.round(m.weight||400))));
    const fam=m.font==='digits'?(this.digitsRegistered?'TemplateDigits':'HarmonyOS Sans Condensed'):m.font;
    const result=layoutTemplateText(m,(value:string,size:number):number=>{
      try{return this.getUIContext().getMeasureUtils().measureText({textContent:value,fontSize:size+'vp',fontFamily:fam,fontWeight:wt})/this.getUIContext().vp2px(1);}
      catch(_){return this.estimateWidth(value,size,m.font==='digits');}
    });
    this.textCache.set(m,result);return result;
  }
  private markKey(layer:number,idx:number,m:TemplateMark):string{
    return String(layer)+'_'+String(idx)+'_'+m.kind+'_'+String(m.x)+'_'+String(m.y)+'_'+String(m.w)+'_'+String(m.h)+'_'+String(m.r)+'_'+String(m.clipX)+'_'+String(m.clipY)+'_'+String(m.clipW)+'_'+String(m.clipH)+'_'+String(m.start)+'_'+String(m.sweep)+'_'+String(m.stroke)+'_'+m.color+'_'+m.end+'_'+String(m.opacity)+'_'+String(m.angle)+'_'+m.text+'_'+m.src+'_'+m.fit+'_'+String(this.scaleFactor);
  }
  @Builder
  mark(m:TemplateMark){
    if(m.kind==='text'){
      Column(){ForEach(this.fitted(m).lines,(value:string)=>{Text(value).fontSize(this.fitted(m).fontSize*this.unit()+'vp').fontFamily(m.font==='digits'?(this.digitsRegistered?'TemplateDigits':'HarmonyOS Sans Condensed'):m.font).fontWeight(m.font==='digits'?(this.digitsRegistered?FontWeight.Normal:Math.max(600,Math.min(900,Math.round(m.weight||700)))):Math.max(100,Math.min(900,Math.round(m.weight||400)))).fontColor(this.arkColor(m.color)).maxLines(1)
        .textShadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#00000055')}:undefined)
        .textAlign(m.align==='center'?TextAlign.Center:m.align==='right'?TextAlign.End:TextAlign.Start).width('100%').height(this.fitted(m).lineHeight*this.unit())},(value:string,index:number)=>String(index)+'_'+value+'_'+m.color+'_'+String(this.scaleFactor))}
        .width(m.w*this.unit()).height(m.h*this.unit()).clip(true).rotate({angle:m.angle}).position({x:this.x(m),y:this.y(m)})
    }else if(m.kind==='image'){
      Image(sceneImage(m.src)).syncLoad(true).objectFit(m.fit==='contain'?ImageFit.Contain:ImageFit.Cover)
        .width(m.fit==='cover-host'?'100%':m.w*this.unit())
        .height(m.fit==='cover-host'?'100%':m.h*this.unit())
        .position(m.fit==='cover-host'?{x:0,y:0}:{x:this.x(m),y:this.y(m)})
        .translate({x:m.layer>0&&!m.src.startsWith('fridge-weather:')?this.petShiftX*m.w*this.unit():0,y:m.layer>0&&!m.src.startsWith('fridge-weather:')?this.petLift*m.h*this.unit():0})
        .scale({x:m.layer>0&&!m.src.startsWith('fridge-weather:')?2-this.petStretch:1,y:m.layer>0&&!m.src.startsWith('fridge-weather:')?this.petStretch:1})
        .rotate({angle:m.angle+(m.layer>0&&!m.src.startsWith('fridge-weather:')?this.petTilt:0)}).borderRadius(m.r*this.unit()).clip(m.r>0)
    }else if(m.kind==='line'){
      Line().startPoint([m.x*this.unit(),m.y*this.unit()]).endPoint([m.w*this.unit(),m.h*this.unit()]).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#00000055')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='path'){
      Path().commands(templateScaledPath(m.path,vp2px(this.unit()))).fill(m.stroke>0?Color.Transparent:this.arkColor(m.color)).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#00000055')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='arc'){
      Path().commands(templateArcPath(m,vp2px(this.unit()))).fill(Color.Transparent).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#00000055')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='circle'&&!m.end&&m.stroke===0&&m.shadowBlur===0){
      Ellipse().fill(this.arkColor(m.color)).width(m.w*this.unit()).height(m.h*this.unit()).rotate({angle:m.angle}).position({x:this.x(m),y:this.y(m)})
    }else{
      Column().width(this.rectW(m)).height(this.rectH(m)).backgroundColor(m.stroke||m.end?Color.Transparent:this.arkColor(m.color))
        .linearGradient(m.end&&!m.radial?{angle:m.color.length===9||m.end.length===9?180:135,colors:[[this.arkColor(m.color),0],[this.arkColor(m.end),1]]}:undefined)
        .radialGradient(m.end&&m.radial?{center:[(this.x(m)-this.rectX(m))+m.w*m.fx*this.unit(),(this.y(m)-this.rectY(m))+m.h*m.fy*this.unit()],radius:Math.max(1,Math.max(m.w,m.h)*.65*this.unit()),colors:[[this.arkColor(m.color),0],[this.arkColor(m.end),1]]}:undefined)
        .borderRadius(m.kind==='circle'?Math.max(m.w,m.h)*this.unit()/2:m.r*this.unit()).border({width:m.stroke*this.unit(),color:this.arkColor(m.color)})
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#00000055')}:undefined)
        .rotate({angle:m.angle}).position({x:this.rectX(m),y:this.rectY(m)})
    }
  }
  build(){
    Stack({alignContent:Alignment.TopStart}){
      if(this.scene.surface&&!this.card.template?.fill){Column().width('100%').height('100%').backgroundColor(this.scene.background)}
      ForEach([0,1,2,3],(layer:number)=>{ForEach(this.scene.marks.filter((m)=>m.layer===layer),(m:TemplateMark)=>{
        if(m.clipW>0&&m.clipH>0){
          Stack({alignContent:Alignment.TopStart}){
            Stack({alignContent:Alignment.TopStart}){this.mark(m)}
              .width(this.card.w*this.scaleFactor).height(this.card.h*this.scaleFactor)
              .position({x:-(this.sceneOx()+m.clipX*this.unit()),y:-(this.sceneOy()+m.clipY*this.unit())})
          }.width(m.clipW*this.unit()).height(m.clipH*this.unit()).clip(true)
            .position({x:this.sceneOx()+m.clipX*this.unit(),y:this.sceneOy()+m.clipY*this.unit()}).opacity(m.opacity)
        }else{
          Stack({alignContent:Alignment.TopStart}){this.mark(m)}.width('100%').height('100%').opacity(m.opacity)
        }
      },(m:TemplateMark,idx:number):string=>this.markKey(layer,idx,m));if(layer===0&&/(paper|ledger|slips|sleeve$|receipt)/.test(this.card.template?.id??'')){Image($rawfile('template-paper.webp')).syncLoad(true).width('100%').height('100%').objectFit(ImageFit.Cover).opacity(.09)}},(layer:number):string=>String(layer)+'_'+String(this.scaleFactor))
    }.width('100%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
  }
}
