import { FridgeCard } from '../model/CardSchema';
import { CardFace } from './CardFace';
import { AppDesign } from '../model/AppDesign';

@Component
export struct SpaceObjectSheet {
  card:FridgeCard=new FridgeCard();
  name:string='';
  dark:boolean=false;
  viewportWidth:number=390;
  onClose:()=>void=()=>{};
  onSave:(value:string)=>void=()=>{};
  onCollect:()=>void=()=>{};
  onEdit:()=>void=()=>{};
  @State back:boolean=false;
  @State angle:number=0;
  @State note:string='';
  @State turning:boolean=false;
  private alive:boolean=false;
  private savedNote:string='';
  aboutToAppear():void{this.alive=true;this.note=this.card.memento??'';this.savedNote=this.note;}
  aboutToDisappear():void{this.saveNote();this.alive=false;}
  private saveNote():void{if(this.note!==this.savedNote){this.onSave(this.note);this.savedNote=this.note;}}
  private flip():void{
    if(this.turning)return;this.turning=true;
    this.getUIContext().animateTo({duration:150,curve:Curve.EaseIn,onFinish:()=>{
      if(!this.alive)return;this.back=!this.back;this.angle=-90;
      this.getUIContext().animateTo({duration:210,curve:Curve.EaseOut,onFinish:()=>this.turning=false},()=>this.angle=0);
    }},()=>this.angle=90);
  }
  private faceScale():number{return Math.min((this.viewportWidth-96)/this.card.w,260/this.card.h);}
  build(){
    Column({space:20}){
      Row(){
        Button('放回',{buttonStyle:ButtonStyleMode.NORMAL}).backgroundColor(Color.Transparent).fontColor(AppDesign.text(this.dark)).onClick(()=>this.onClose())
        Text(this.name).fontSize(18).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.dark)).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).layoutWeight(1).textAlign(TextAlign.Center)
        Button(this.back?'保存':'背面',{buttonStyle:ButtonStyleMode.NORMAL}).backgroundColor(Color.Transparent).fontColor(AppDesign.text(this.dark)).enabled(!this.turning).onClick(()=>{if(this.back)this.saveNote();this.flip();})
      }.width('100%').height(48)
      Stack(){
        if(this.back){
          Column({space:12}){
            Text('背面留言').fontSize(14).fontColor('#6B685F').width('100%')
            TextArea({text:this.note,placeholder:'写下这件东西的小故事…'}).maxLength(2000).fontSize(17).fontColor('#37372F').backgroundColor(Color.Transparent).padding(0).layoutWeight(1).onChange(value=>this.note=value)
          }.padding(22).width('100%').height('100%').backgroundColor('#FAF7ED').borderRadius(8)
            .shadow({radius:15,color:'#22000000',offsetY:8})
        }else{
          CardFace({card:this.card,scaleFactor:this.faceScale(),tick:Date.now()}).width(this.card.w*this.faceScale()).height(this.card.h*this.faceScale())
        }
      }.width(this.viewportWidth-72).height(282).rotate({y:1,angle:this.angle,perspective:800})
      if(this.back){
        Button('保存留言',{type:ButtonType.Capsule}).height(48).width('100%').backgroundColor(AppDesign.text(this.dark)).fontColor(AppDesign.background(this.dark)).onClick(()=>{this.saveNote();this.flip();})
      }else{
        Row({space:12}){
          Button('存入素材库',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.NORMAL}).height(48).layoutWeight(1).backgroundColor(AppDesign.control(this.dark)).fontColor(AppDesign.text(this.dark)).onClick(()=>this.onCollect())
          Button('编辑外观',{type:ButtonType.Capsule}).height(48).layoutWeight(1).backgroundColor(AppDesign.text(this.dark)).fontColor(AppDesign.background(this.dark)).onClick(()=>this.onEdit())
        }.width('100%')
      }
    }.width('100%').padding({left:20,right:20,top:12,bottom:32})
  }
}
