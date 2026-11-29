import { CapBlock, CourseItem } from '../model/CardSchema';
import { AppDesign } from '../model/AppDesign';
import { WeekTimetable } from './WeekTimetable';
@CustomDialog
export struct TimetableDialog {
  controller?:CustomDialogController;
  cap:CapBlock={k:'timetable'};
  appDark:boolean=false;
  @State calendarHeight:number=260;
  onClose:()=>void=()=>{};
  onCourse:(course:CourseItem)=>void=()=>{};
  private dismissDialog():void {this.controller?.close();this.onClose();}
  build() {
    Column({space:16}) {
      Row() {
        Text('课程表').fontSize(20).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
        Button('完成',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.EMPHASIZED, role:ButtonRole.NORMAL}).height(44).fontColor(AppDesign.text(this.appDark)).backgroundColor(AppDesign.control(this.appDark)).onClick(()=>this.dismissDialog())
      }.width('100%')
      WeekTimetable({cap:this.cap,appDark:this.appDark,heightLimit:this.calendarHeight,onCourse:(c:CourseItem)=>{this.dismissDialog();this.onCourse(c);}})

    }.width('94%').height('85%').constraintSize({maxWidth:820,maxHeight:650}).padding(20).onAreaChange((_old:Area,area:Area)=>{const height=Math.max(140,Number(area.height)-200);if(Math.abs(height-this.calendarHeight)>1)this.calendarHeight=height;}).backgroundColor(AppDesign.surface(this.appDark)).borderRadius(24)
  }
}
