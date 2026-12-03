import { AlbumSettings } from './AlbumSettings';
import { SettingsAction } from './SettingsAction';
import { applyTimetableImport } from '../model/TimetableImport';
import { TimetableDialog } from './TimetableDialog';
import { mondayDate } from '../model/WakeUpImport';
import { CalendarRulesDialog } from './CalendarRulesDialog';
import { CapBlock, CourseItem, AgendaItem } from '../model/CardSchema';
import { timeText } from '../model/CapabilityData';
import { readCapability, hasWholeCalendarAccess } from '../model/CapabilityService';
import { importScheduleFile } from '../model/ScheduleFiles';
import { AppDesign } from '../model/AppDesign';
import { SettingsSegmented } from './SettingsSegmented';
import { settingsDialogOpen, settingsDialogClose } from '../model/SettingsMotion';
import { taskpool } from '@kit.ArkTS';
import { picker } from '@kit.CoreFileKit';
import { CourseEditor } from './CourseEditor';
import { TimetableImportSheet } from './TimetableImportSheet';
import { WeekTimetable } from './WeekTimetable';
@Component
export struct CapabilitySettings {
  @Prop @Watch('inputChanged') cap:CapBlock={k:'battery'};
  @Prop @Watch('inputChanged') cardId:string='';
  @Prop appDark:boolean=false;
  @Prop section:string='all';
  @Prop isTemplate:boolean=false;
  @Prop tick:number=0;
  @Prop useMaterialLibrary:boolean=false;
  onChooseAlbum:()=>void=()=>{};
  onUpdate:(id:string,cap:CapBlock)=>void=()=>{};
  onReuseTimetable:(id:string)=>void=()=>{};
  @StorageProp('workspaceWidth') private viewportWidth:number=390;
  @State timetableImportOpen:boolean=false;
  private timetableImportCardId:string='';
  @State busy:boolean=false;
  @State wholeCalendarAccess:boolean=false;
  @State message:string='';
  @State quickAgendaTitle:string='';
  @State quickAgendaTime:string='15:00';
  private dialog:CustomDialogController|null=null;
  private alive:boolean=true;
  private generation:number=0;
  private inputKey:string='';
  private inputChanged():void {
    const key=this.cardId+'|'+this.cap.k;
    if(key===this.inputKey)return;this.inputKey=key;this.timetableImportOpen=false;this.generation++;this.busy=false;this.message='';
  }
  aboutToAppear():void {
    this.alive=true;this.inputChanged();const context=this.getUIContext().getHostContext();
    if(context)hasWholeCalendarAccess(context).then((available:boolean)=>{if(this.alive)this.wholeCalendarAccess=available;}).catch(()=>{});
  }
  aboutToDisappear():void {this.alive=false;this.generation++;this.dialog?.close();this.dialog=null;}
  private text():string{return AppDesign.text(this.appDark);}
  private control():string{return AppDesign.control(this.appDark);}
  private copy():CapBlock {return JSON.parse(JSON.stringify(this.cap)) as CapBlock;}
  private change(next:CapBlock):void {this.generation++;this.busy=false;this.message='';this.onUpdate(this.cardId,next);}
  private async refresh():Promise<void> {
    const context=this.getUIContext().getHostContext();if(!context||this.busy)return;
    const token=++this.generation,cap=this.copy(),id=this.cardId;this.busy=true;
    try{const next=await readCapability(cap,context);if(this.alive&&token===this.generation){this.message=next.refreshState==='failed'?next.desc??'更新失败':'';this.onUpdate(id,next);}}finally{if(token===this.generation)this.busy=false;}
  }
  private async readSystemAgenda():Promise<void> {
    const context=this.getUIContext().getHostContext();if(!context||this.busy)return;
    const token=++this.generation,next=this.copy(),id=this.cardId;next.agendaSource='system';this.busy=true;
    try {const result=await readCapability(next,context);if(!this.alive||token!==this.generation)return;
      if(result.refreshState==='failed')this.message=result.desc??'系统日历尚未授权';else this.onUpdate(id,result);
    }finally{if(token===this.generation)this.busy=false;}
  }
  private pickAgendaTime():void {
    const parts=this.quickAgendaTime.split(':'),hh=Number(parts[0]??15),mm=Number(parts[1]??0);
    const sel=new Date();sel.setHours(Number.isFinite(hh)?hh:15,Number.isFinite(mm)?mm:0,0,0);
    this.getUIContext().showTimePickerDialog({
      selected: sel,
      useMilitaryTime: true,
      onAccept: (res: TimePickerResult) => {
        if (res.hour !== undefined && res.minute !== undefined) {
          this.quickAgendaTime = ('0' + res.hour).slice(-2) + ':' + ('0' + res.minute).slice(-2);
        }
      }
    });
  }
  private addQuickAgenda():void {
    const trimmed = this.quickAgendaTitle.trim();
    if (!trimmed) { this.message = '请输入待办或日程标题'; return; }
    const next = this.copy();
    const parts = this.quickAgendaTime.split(':');
    const now = new Date();
    const startDt = new Date(now.getFullYear(), now.getMonth(), now.getDate(), Number(parts[0] ?? 15), Number(parts[1] ?? 0), 0, 0);
    const startMs = startDt.getTime();
    const item: AgendaItem = {
      id: 'manual_' + Date.now() + '_' + Math.floor(Math.random() * 1000),
      title: trimmed.slice(0, 80),
      start: startMs,
      end: startMs + 3600000,
      location: '',
      allDay: false
    };
    const existing = (next.events ?? []).slice();
    existing.push(item);
    existing.sort((a: AgendaItem, b: AgendaItem): number => a.start - b.start);
    next.events = existing.slice(0, 64);
    next.agendaSource = 'imported';
    next.calendarOffset = 0;
    this.quickAgendaTitle = '';
    this.change(next);
  }
  private removeAgendaItem(itemId: string):void {
    const next = this.copy();
    next.events = (next.events ?? []).filter((e: AgendaItem): boolean => e.id !== itemId);
    next.calendarOffset = 0;
    this.change(next);
  }
  private editCourse(course?:CourseItem):void {
    const id=this.cardId;
    this.dialog=new CustomDialogController({builder:CourseEditor({course:course??{id:'',name:'',room:'',day:1,start:'08:00',end:'09:40',firstWeek:1,lastWeek:16,parity:0},appDark:this.appDark,onClose:()=>{this.dialog?.close();},onDelete:()=>{if(!this.alive||this.cardId!==id||!course)return;const next=this.copy();next.courses=(next.courses??[]).filter((c)=>c.id!==course.id);next.courseChanges=(next.courseChanges??[]).filter((c)=>c.courseId!==course.id);this.change(next);},onSave:(value:CourseItem)=>{
      if(!this.alive||this.cardId!==id)return;const next=this.copy(),courses=(next.courses??[]).filter((c)=>c.id!==value.id);courses.push(value);next.courses=courses;this.change(next);
    }}),customStyle:true,openAnimation:settingsDialogOpen(),closeAnimation:settingsDialogClose(),alignment:DialogAlignment.Center,autoCancel:true});this.dialog.open();
  }
  private calendarRules():void {
    const id=this.cardId;
    this.dialog=new CustomDialogController({builder:CalendarRulesDialog({cap:this.copy(),appDark:this.appDark,onClose:()=>{this.dialog?.close();},onSave:(cap:CapBlock)=>{
      if(this.alive&&this.cardId===id&&this.cap.k==='timetable')this.change(cap);
    }}),customStyle:true,openAnimation:settingsDialogOpen(),closeAnimation:settingsDialogClose(),autoCancel:true});this.dialog.open();
  }
  private semesterDate():void {
    const id=this.cardId,initial=new Date((this.cap.semester??'')+'T12:00:00');
    this.getUIContext().showDatePickerDialog({selected:isNaN(initial.getTime())?new Date():initial,onAccept:(v:DatePickerResult)=>{
      if(!this.alive||this.cardId!==id||this.cap.k!=='timetable'||v.year===undefined||v.month===undefined||v.day===undefined)return;
      const next=this.copy();next.semester=mondayDate(v.year+'-'+('0'+((v.month??0)+1)).slice(-2)+'-'+('0'+v.day).slice(-2));this.change(next);
    }});
  }
  private async importSchedule():Promise<void> {
    const context=this.getUIContext().getHostContext();if(!context||this.busy||this.cap.k!=='agenda')return;const token=++this.generation,id=this.cardId,cap=this.copy();this.busy=true;
    try{
      const options=new picker.DocumentSelectOptions();options.maxSelectNumber=1;options.fileSuffixFilters=['日历|.ics'];
      const files=await new picker.DocumentViewPicker(context).select(options);if(!files.length)return;
      const json=await taskpool.execute(new taskpool.Task(importScheduleFile,files[0],cap.k)) as string;
      if(!this.alive||token!==this.generation)return;
      cap.events=JSON.parse(json) as AgendaItem[];cap.agendaSource='imported';cap.updatedAt=Date.now();cap.refreshState='done';
      this.onUpdate(id,cap);this.message='已导入，请检查预览';
    }catch(e){if(this.alive)this.message=(e as Error).message;}finally{if(token===this.generation)this.busy=false;}
  }
  private importTimetable():void {this.timetableImportCardId=this.cardId;this.timetableImportOpen=true;}
  @Builder
  timetableImportSheet(){
    TimetableImportSheet({appDark:this.appDark,existingCount:(this.cap.courses??[]).length,onClose:()=>this.timetableImportOpen=false,onImport:(semester:string,courses:CourseItem[],replace:boolean,keepCalendar:boolean)=>{
      if(!this.alive||this.cardId!==this.timetableImportCardId||this.cap.k!=='timetable')return;
      this.change(applyTimetableImport(this.cap,semester,courses,replace,keepCalendar));
    }})
  }
  private showTimetable():void {
    const id=this.cardId;
    const ownerDialog=new CustomDialogController({builder:TimetableDialog({cap:this.copy(),appDark:this.appDark,onClose:()=>{ownerDialog.close();},onCourse:(c:CourseItem)=>{
      if(this.alive&&this.cardId===id)this.editCourse(c);
    }}),customStyle:true,openAnimation:settingsDialogOpen(),closeAnimation:settingsDialogClose(),autoCancel:true});
    this.dialog=ownerDialog;this.dialog.open();
  }
  @Builder
  private settingRow(label: string, value: string, action: () => void, isEnabled: boolean = true) {
    Row({ space: 8 }) {
      Text(label)
        .fontSize(14)
        .fontWeight(FontWeight.Medium)
        .fontColor(this.text())
        .layoutWeight(1)
      if (value) {
        Text(value)
          .fontSize(13)
          .fontColor(AppDesign.muted(this.appDark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(14)
        .fontColor([AppDesign.muted(this.appDark)])
    }
    .width('100%')
    .height(48)
    .padding({ left: 14, right: 12 })
    .enabled(isEnabled)
    .opacity(isEnabled ? 1 : 0.45)
    .onClick(() => action())
  }

  build() {
    Column({space:12}) {
      if(this.cap.k==='album') {AlbumSettings({useMaterialLibrary:this.useMaterialLibrary,onChooseAlbum:this.onChooseAlbum,section:this.section,showPresentation:false,tick:this.tick,cap:this.cap,cardId:this.cardId,appDark:this.appDark,onUpdate:this.onUpdate})}
      if(this.cap.k==='battery') {
        SettingsAction({label:this.busy?'更新中':'更新电量',onPress:()=>this.refresh(),appDark:this.appDark,isEnabled:!this.busy,fillWidth:true})
      }
      if(this.cap.k==='agenda') {
        Text('快捷添加今日事项').fontSize(13).fontWeight(FontWeight.Medium).fontColor(AppDesign.muted(this.appDark)).width('100%')
        Row({ space: 8 }) {
          Button(this.quickAgendaTime, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(44)
            .padding({ left: 14, right: 14 })
            .fontSize(14)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.text())
            .backgroundColor(this.control())
            .onClick(() => this.pickAgendaTime())
          TextInput({ text: this.quickAgendaTitle, placeholder: '输入待办或日程…' })
            .height(44)
            .borderRadius(14)
            .fontSize(14)
            .fontColor(this.text())
            .placeholderColor(AppDesign.muted(this.appDark))
            .backgroundColor(this.control())
            .layoutWeight(1)
            .onChange((v: string) => { this.quickAgendaTitle = v; })
            .onSubmit(() => this.addQuickAgenda())
          Button('添加', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .height(44)
            .padding({ left: 14, right: 14 })
            .fontSize(13)
            .fontColor(AppDesign.onSelected(this.appDark))
            .backgroundColor(AppDesign.selected(this.appDark))
            .onClick(() => this.addQuickAgenda())
        }.width('100%')

        if ((this.cap.events ?? []).length > 0) {
          Column({ space: 8 }) {
            ForEach((this.cap.events ?? []).slice(0, 8), (ev: AgendaItem) => {
              Row({ space: 10 }) {
                Text(ev.allDay ? '全天' : timeText(ev.start))
                  .fontSize(13)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(AppDesign.muted(this.appDark))
                  .width(46)
                Text(ev.title)
                  .fontSize(14)
                  .fontColor(this.text())
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })
                  .layoutWeight(1)
                Button('移除', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(30)
                  .padding({ left: 10, right: 10 })
                  .fontSize(12)
                  .fontColor(AppDesign.muted(this.appDark))
                  .backgroundColor(this.control())
                  .onClick(() => this.removeAgendaItem(ev.id))
              }.width('100%')
            }, (ev: AgendaItem): string => ev.id)
          }.width('100%').padding({ top: 4, bottom: 4 })
        }

        Row({ space: 8 }) {
          if (this.wholeCalendarAccess) {
            Button('同步系统日历', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
              .height(42).layoutWeight(1).fontSize(13).fontColor(this.text()).backgroundColor(this.control())
              .enabled(!this.busy).onClick(() => this.readSystemAgenda())
          }
          Button('导入 .ics 日历', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(42).layoutWeight(1).fontSize(13).fontColor(this.text()).backgroundColor(this.control())
            .enabled(!this.busy).onClick(() => this.importSchedule())
        }.width('100%')
      }
      if(this.cap.k==='timetable') {
        if(!this.isTemplate&&(this.section==='all'||this.section==='display')) {
          Text('卡片展示').fontSize(13).fontColor(AppDesign.muted(this.appDark)).width('100%')
          SettingsSegmented({labels:['下一课','每日概览'],selectedIndex:this.cap.timetableMode==='day'?1:0,appDark:this.appDark,
            onSelect:(index:number)=>{const next=this.copy();next.timetableMode=index===1?'day':'next';this.change(next);}})
        }
        if(this.section==='all'||this.section==='courses') {
          if ((this.cap.courses ?? []).length > 0) {
            Row({ space: 8 }) {
              Text('本周课表')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.text())
              Text(String((this.cap.courses ?? []).length) + ' 条安排')
                .fontSize(12)
                .fontColor(AppDesign.muted(this.appDark))
                .layoutWeight(1)
              Button('+ 添加课程', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(32)
                .padding({ left: 12, right: 12 })
                .fontSize(12)
                .fontColor(this.text())
                .backgroundColor(this.control())
                .onClick(() => this.editCourse())
            }.width('100%')
            Column() {
              WeekTimetable({
                cap: this.cap,
                appDark: this.appDark,
                heightLimit: 256,
                editable: true,
                onCourse: (c: CourseItem) => this.editCourse(c)
              })
            }
            .width('100%')
            .padding(8)
            .borderRadius(16)
            .backgroundColor(this.control())
            .clip(true)
          } else {
            Column({ space: 10 }) {
              Button('从教务系统导入课表', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED, role: ButtonRole.NORMAL })
                .height(46)
                .width('100%')
                .fontSize(15)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.onSelected(this.appDark))
                .backgroundColor(AppDesign.selected(this.appDark))
                .onClick(() => this.importTimetable())
              Row({ space: 8 }) {
                Button('复用已存课表', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.NORMAL })
                  .height(40).layoutWeight(1).fontSize(13).fontColor(this.text()).backgroundColor(this.control())
                  .enabled(!this.busy).onClick(() => this.onReuseTimetable(this.cardId))
                Button('手动添加课程', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL, role: ButtonRole.NORMAL })
                  .height(40).layoutWeight(1).fontSize(13).fontColor(this.text()).backgroundColor(this.control())
                  .onClick(() => this.editCourse())
              }.width('100%')
            }.width('100%')
          }
        }
        if(this.section==='all'||this.section==='calendar') {
          Column() {
            if ((this.cap.courses ?? []).length > 0) {
              this.settingRow('从教务重新导入', '覆盖或追加', () => this.importTimetable(), !this.busy)
              Divider().strokeWidth(0.5).color(AppDesign.border(this.appDark)).margin({ left: 14, right: 14 })
              this.settingRow('复用已存课表', '同步其他画布', () => this.onReuseTimetable(this.cardId), !this.busy)
              Divider().strokeWidth(0.5).color(AppDesign.border(this.appDark)).margin({ left: 14, right: 14 })
            }
            this.settingRow('开学第一周', this.cap.semester || '未设置', () => this.semesterDate(), !this.busy)
            Divider().strokeWidth(0.5).color(AppDesign.border(this.appDark)).margin({ left: 14, right: 14 })
            this.settingRow('假期与调课', '节假日与调休', () => this.calendarRules(), !this.busy)
          }
          .width('100%')
          .borderRadius(16)
          .backgroundColor(this.control())
          .clip(true)
        }
      }
      if(this.message || this.cap.refreshState==='failed') {Text(this.message||this.cap.desc||'更新失败，显示上次数据').fontSize(12).fontColor(AppDesign.muted(this.appDark)).width('100%')}
    }.width('100%').bindSheet($$this.timetableImportOpen,this.timetableImportSheet,{height:'100%',preferType:this.viewportWidth>=600?SheetType.CENTER:SheetType.BOTTOM,width:this.viewportWidth>=600?Math.min(1200,this.viewportWidth-32):'100%',showClose:false,dragBar:false,keyboardAvoidMode:SheetKeyboardAvoidMode.TRANSLATE_AND_RESIZE,backgroundColor:AppDesign.surface(this.appDark),onDisappear:()=>this.timetableImportOpen=false})
  }
}
