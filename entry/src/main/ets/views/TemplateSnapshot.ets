import { layoutTemplateText, TemplateTextLayout } from '../model/TemplateTextLayout';
import { FridgeCard } from '../model/CardSchema';
import { TemplateMark, TemplateScene, cardTemplateScene } from '../model/TemplateScene';
import { templateArcPath, templateScaledPath } from '../model/TemplateGeometry';
import { sceneImage } from '../model/SceneImageCache';
/** Builder snapshots cannot rely on Canvas.onReady. Paint the same scene with native nodes. */
@Component
export struct TemplateSnapshot {
  @Prop card:FridgeCard=new FridgeCard();
  @Prop tick:number=0;
  @Prop scaleFactor:number=1;
  private scene:TemplateScene=new TemplateScene();
  aboutToAppear():void {this.scene=cardTemplateScene(this.card,this.tick);try{this.getUIContext().getFont().registerFont({familyName:'TemplateDigits',familySrc:$rawfile('template-digits.ttf')});}catch(_){}}
  private unit():number{return Math.min(this.card.w/this.scene.width,this.card.h/this.scene.height)*this.scaleFactor;}
  private arkColor(hex:string):string{return hex.length===9?'#'+hex.slice(7,9)+hex.slice(1,7):hex;}
  private x(m:TemplateMark):number{return (this.card.w*this.scaleFactor-this.scene.width*this.unit())/2+m.x*this.unit();}
  private y(m:TemplateMark):number{return (this.card.h*this.scaleFactor-this.scene.height*this.unit())/2+m.y*this.unit();}
  private sceneOx():number{return (this.card.w*this.scaleFactor-this.scene.width*this.unit())/2;}
  private sceneOy():number{return (this.card.h*this.scaleFactor-this.scene.height*this.unit())/2;}
  private textCache:Map<TemplateMark,TemplateTextLayout>=new Map();
  private fitted(m:TemplateMark):TemplateTextLayout{
    const cached=this.textCache.get(m);if(cached)return cached;
    const wt=m.font==='digits'?'normal':String(Math.max(100,Math.min(900,Math.round(m.weight||400))));
    const result=layoutTemplateText(m,(value:string,size:number):number=>this.getUIContext().getMeasureUtils().measureText({textContent:value,fontSize:size+'vp',fontFamily:m.font==='digits'?'TemplateDigits':m.font,fontWeight:wt})/this.getUIContext().vp2px(1));
    this.textCache.set(m,result);return result;
  }
  @Builder
  mark(m:TemplateMark){
    if(m.kind==='text'){
      Column(){ForEach(this.fitted(m).lines,(value:string)=>{Text(value).fontSize(this.fitted(m).fontSize*this.unit()+'vp').fontFamily(m.font==='digits'?'TemplateDigits':m.font).fontWeight(m.font==='digits'?FontWeight.Normal:Math.max(100,Math.min(900,Math.round(m.weight||400)))).fontColor(this.arkColor(m.color)).maxLines(1)
        .textShadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#55000000')}:undefined)
        .textAlign(m.align==='center'?TextAlign.Center:m.align==='right'?TextAlign.End:TextAlign.Start).width('100%').height(this.fitted(m).lineHeight*this.unit())},(value:string,index:number)=>String(index))}
        .width(m.w*this.unit()).height(m.h*this.unit()).clip(true).position({x:this.x(m),y:this.y(m)})
    }else if(m.kind==='image'){
      Image(sceneImage(m.src)).syncLoad(true).objectFit(m.fit==='contain'?ImageFit.Contain:ImageFit.Cover).width(m.w*this.unit()).height(m.h*this.unit()).position({x:this.x(m),y:this.y(m)}).borderRadius(m.r*this.unit()).clip(m.r>0)
    }else if(m.kind==='line'){
      Line().startPoint([m.x*this.unit(),m.y*this.unit()]).endPoint([m.w*this.unit(),m.h*this.unit()]).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#55000000')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='path'){
      Path().commands(templateScaledPath(m.path,vp2px(this.unit()))).fill(m.stroke>0?Color.Transparent:this.arkColor(m.color)).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round).strokeLineJoin(LineJoinStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#55000000')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='arc'){
      Path().commands(templateArcPath(m,vp2px(this.unit()))).fill(Color.Transparent).stroke(this.arkColor(m.color)).strokeWidth(m.stroke*this.unit()).strokeLineCap(LineCapStyle.Round)
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#55000000')}:undefined)
        .width(this.scene.width*this.unit()).height(this.scene.height*this.unit()).position({x:this.sceneOx(),y:this.sceneOy()})
    }else if(m.kind==='circle'&&!m.end&&m.stroke===0&&m.shadowBlur===0){
      Ellipse().fill(this.arkColor(m.color)).width(m.w*this.unit()).height(m.h*this.unit()).position({x:this.x(m),y:this.y(m)})
    }else{
      Column().width(m.w*this.unit()).height(m.h*this.unit()).backgroundColor(m.stroke||m.end?Color.Transparent:this.arkColor(m.color))
        .linearGradient(m.end&&!m.radial?{angle:m.color.length===9||m.end.length===9?180:135,colors:[[this.arkColor(m.color),0],[this.arkColor(m.end),1]]}:undefined)
        .radialGradient(m.end&&m.radial?{center:[m.w*m.fx*this.unit(),m.h*m.fy*this.unit()],radius:Math.max(1,Math.max(m.w,m.h)*.65*this.unit()),colors:[[this.arkColor(m.color),0],[this.arkColor(m.end),1]]}:undefined)
        .borderRadius(m.kind==='circle'?Math.max(m.w,m.h)*this.unit()/2:m.r*this.unit()).border({width:m.stroke*this.unit(),color:this.arkColor(m.color)})
        .shadow(m.shadowBlur>0?{radius:m.shadowBlur*this.unit(),offsetY:m.shadowY*this.unit(),color:this.arkColor(m.shadowColor||'#55000000')}:undefined)
        .rotate({angle:m.angle}).position({x:this.x(m),y:this.y(m)})
    }
  }
  build(){
    Stack({alignContent:Alignment.TopStart}){
      if(this.scene.surface&&!this.card.template?.fill){Column().width('100%').height('100%').backgroundColor(this.scene.background)}
      ForEach([0,1,2,3],(layer:number)=>{ForEach(this.scene.marks.filter(m=>m.layer===layer),(m:TemplateMark)=>{Stack(){this.mark(m)}.width('100%').height('100%').opacity(m.opacity)});if(layer===0&&/(paper|ledger|slips|sleeve)/.test(this.card.template?.id??'')){Image($rawfile('template-paper.webp')).syncLoad(true).width('100%').height('100%').objectFit(ImageFit.Cover).opacity(.09)}})
    }.width('100%').height('100%').clip(true).hitTestBehavior(HitTestMode.None)
  }
}
