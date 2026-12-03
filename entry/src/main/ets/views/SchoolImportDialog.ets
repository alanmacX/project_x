import { SettingsAction } from './SettingsAction';
import { webview } from '@kit.ArkWeb';
import { taskpool, util } from '@kit.ArkTS';
import { parseSchoolText } from '../model/ScheduleFiles';
import { AppDesign } from '../model/AppDesign';
import { ImportSchool, SchoolAdapter, SchoolRequest, schoolUrl, schoolSnapshot, webString } from '../model/SchoolImport';
@Component
export struct SchoolImportDialog {
  onClose:()=>void=()=>{};
  @Prop appDark:boolean=false;
  onRead:(json:string)=>void=()=>{};
  @State schools:ImportSchool[]=[];
  @State visible:ImportSchool[]=[];
  @State query:string='';
  @State adapters:SchoolAdapter[]=[];
  @State schoolName:string='';
  @State selected:SchoolAdapter|undefined=undefined;
  @State url:string='';
  @State page:string='';
  @State busy:boolean=false;
  @State progress:number=0;
  @State error:string='';
  @State message:string='';
  @State request:SchoolRequest|undefined=undefined;
  @State input:string='';
  @State ready:boolean=false;
  @State replying:boolean=false;
  @State editingUrl:boolean=false;
  @State onTimetablePage:boolean=false;
  private autoNavigated:boolean=false;
  private searchController:TextInputController=new TextInputController();
  private web:webview.WebviewController=new webview.WebviewController();
  private alive:boolean=true;
  private timer:number=-1;
  private searchTimer:number=-1;
  private token:string='';
  private elapsed:number=0;
  private failedUrl:string='';
  @State frames:string[]=[];
  @State showFrames:boolean=false;
  private async pageReady(url:string):Promise<void> {
    this.ready=this.failedUrl!==url;this.url=url;this.showFrames=false;
    const isCourseUrl=/(xskbcx|kbcx|kbxx|mycourse|timetable|schedule|coursetable|wdkb|grkb|thisSemesterCurriculum|xskb)/i.test(url);
    this.onTimetablePage=isCourseUrl;
    if(isCourseUrl&&!this.busy&&!this.error){this.message='已到达课表页，可直接点击下方「导入课程」';}
    try{
      const probeJs='(function(){'
        +'const frames=Array.from(document.querySelectorAll("iframe,frame")).map(f=>f.src).filter(s=>/^https?:/.test(s)).slice(0,12);'
        +'const hasPwd=Array.from(document.querySelectorAll("input[type=password]")).some(el=>el.offsetParent!==null);'
        +'let nav="";let clicked=false;'
        +'if(!hasPwd&&'+String(!isCourseUrl&&!this.autoNavigated)+'){'
        +'  const textRe=/^(个人课表|我的课表|学生课表|本学期课表|学期理论课表|学期课表|课表查询|个人课表查询|学生个人课表)$/;'
        +'  const urlRe=/(xskbcx|xskb|thisSemesterCurriculum|grkb|wdkb)/i;'
        +'  const nodes=Array.from(document.querySelectorAll("a,button,[onclick],[data-url]"));'
        +'  let hit=nodes.find(n=>textRe.test((n.textContent||"").trim()));'
        +'  if(!hit)hit=nodes.find(n=>urlRe.test((n.getAttribute("href")||n.getAttribute("data-url")||n.getAttribute("onclick")||"")));'
        +'  if(hit){'
        +'    const raw=hit.getAttribute("href")||hit.getAttribute("data-url")||"";'
        +'    if(raw&&!/^(javascript:|#)/i.test(raw)){try{nav=new URL(raw,location.href).href;}catch(_){}}'
        +'    if(!nav){try{hit.click();clicked=true;}catch(_){}}'
        +'  }'
        +'}'
        +'return JSON.stringify({frames,nav,clicked});'
        +'})()';
      const raw=await this.web.runJavaScript(probeJs);
      if(!this.alive||this.url!==url)return;
      const info=JSON.parse(webString(raw)) as Record<string,Object>;
      const list=info['frames'];
      this.frames=Array.isArray(list)?(list as string[]):[];
      const nav=typeof info['nav']==='string'?info['nav'] as string:'';
      const clicked=info['clicked']===true;
      if((nav||clicked)&&!this.autoNavigated&&!this.busy){
        this.autoNavigated=true;
        this.message='登录成功，已自动前往课表页…';
        if(nav&&/^https?:\/\//i.test(nav)&&nav!==url){this.web.loadUrl(nav);}
      }
    }catch(_){this.frames=[];}
  }
  private display(value:string):string {return value.replace(/拾光课程表|拾光课表|轻屿课表/g,'本 App');}
  private frame(url:string):void {this.url=url;this.showFrames=false;this.open();}
  @State limit:number=40;
  private more():void {this.limit+=40;this.filter();}
  async aboutToAppear():Promise<void> {
    try{const bytes=await this.getUIContext().getHostContext()!.resourceManager.getRawFileContent('schools/catalog.json');const schools=JSON.parse(new util.TextDecoder().decodeToString(bytes)) as ImportSchool[];if(!this.alive)return;this.schools=schools;this.filter();}catch(_){if(this.alive)this.error='学校目录读取失败，请重新打开';}
  }
  aboutToDisappear():void {this.alive=false;this.stop();if(this.searchTimer>=0)clearTimeout(this.searchTimer);}
  private filter():void {const q=this.query.trim().toLowerCase();this.visible=this.schools.filter((s)=>!q||s.name.toLowerCase().includes(q)||s.id.toLowerCase().includes(q)).slice(0,this.limit);}
  private search(v:string):void {this.query=v;this.limit=40;if(this.searchTimer>=0)clearTimeout(this.searchTimer);this.searchTimer=setTimeout(()=>{if(this.alive)this.filter();},120);}
  private resetSchool():void {this.stop();this.page='';this.editingUrl=false;this.onTimetablePage=false;this.autoNavigated=false;this.selected=undefined;this.adapters=[];this.schoolName='';this.frames=[];this.error='';this.message='';}
  private choose(s:ImportSchool|undefined):void {if(!s)return;this.searchController.stopEditing();this.schoolName=s.name;this.adapters=s.adapters;if(s.adapters.length===1)this.select(s.adapters[0]);}
  private select(a:SchoolAdapter):void {this.selected=a;this.url=a.url;this.error='';this.autoNavigated=false;this.onTimetablePage=false;if(a.url)this.open();}
  private open():void {
    try{const url=schoolUrl(this.url);this.stop();this.error='';this.failedUrl='';this.ready=false;this.editingUrl=false;if(this.page){this.web.loadUrl(url);}else{this.page=url;}this.url=url;}
    catch(e){this.error=(e as Error).message;}
  }
  private stop():void {
    if(this.timer>=0)clearTimeout(this.timer);this.timer=-1;this.busy=false;this.replying=false;this.request=undefined;this.token='';
    if(this.page)try{this.web.runJavaScript('if(window.__fridgeSchool)window.__fridgeSchool.cancel();').catch(()=>{});}catch(_){}
  }
  private back():void {if(this.busy)return;try{if(this.web.accessBackward())this.web.backward();}catch(_) {}}
  private async run():Promise<void> {
    if(this.busy||!this.selected||!this.ready)return;
    this.busy=true;this.error='';this.elapsed=0;const token='read_'+Date.now();this.token=token;
    try{
      const rm=this.getUIContext().getHostContext()!.resourceManager;
      const bridge=await rm.getRawFileContent('school-bridge.js'),script=await rm.getRawFileContent(this.selected.script);
      if(!this.alive||this.token!==token)return;
      const decoder=new util.TextDecoder();
      const source=decoder.decodeToString(script);
      const names=(source.match(/\b(?:validate|validator)[A-Za-z0-9_]+/g)??[]).filter((v,i,arr)=>arr.indexOf(v)===i);
      const register=names.map((v)=>'if(typeof '+v+'==="function")window.__fridgeSchool.validators['+JSON.stringify(v)+']='+v+';').join('');
      await this.web.runJavaScript(decoder.decodeToString(bridge).replace('__TOKEN__',JSON.stringify(token))+'\n(function(){\nconst console={log(){},info(){},warn(){},error(){},debug(){}};\n'+source+'\n'+register+'\n})();');
      if(this.alive&&this.token===token)this.poll(token);
    }catch(_){if(this.alive&&this.token===token){this.stop();this.error='未能启动教务读取，请刷新页面后重试';}}
  }
  private async poll(token:string):Promise<void> {
    if(!this.alive||this.token!==token)return;
    try {
      const data=schoolSnapshot(await this.web.runJavaScript('window.__fridgeSchool?window.__fridgeSchool.snapshot():JSON.stringify({token:""})'));
      if(!this.alive||this.token!==token)return;
      if(data.token!==token)throw new Error('页面已跳转，请在个人课表页重新读取');
      if(data.error)throw new Error(data.error);
      if(data.done){const parsed=await taskpool.execute(new taskpool.Task(parseSchoolText,JSON.stringify(data),this.schoolName)) as string;if(!this.alive||this.token!==token)return;this.stop();this.onRead(parsed);return;}
      if(data.request){if(this.request?.id!==data.request.id){this.request=data.request;this.input=data.request.value;}return;}
      if(data.message)this.message=data.message;
      if(++this.elapsed>360)throw new Error('读取超时。登录后打开个人课表；学校要求校园网时，请先连接校园网');
      this.timer=setTimeout(()=>this.poll(token),250);
    }catch(e){if(this.alive&&this.token===token){this.stop();this.error=(e as Error).message;}}
  }
  private async reply(value:string|number|boolean):Promise<void> {
    if(!this.request||this.replying)return;const token=this.token,id=this.request.id;this.replying=true;
    try {const result=webString(await this.web.runJavaScript('window.__fridgeSchool?window.__fridgeSchool.reply('+id+','+JSON.stringify(value)+'):"请求已失效"'));
      if(!this.alive||this.token!==token)return;
      if(result==='请求已失效'){this.request=undefined;this.error='';this.poll(token);return;}
      if(result){this.error=result;return;}
      this.request=undefined;this.error='';this.poll(token);
    }catch(_){if(this.alive&&this.token===token){this.stop();this.error='选择已失效，请重新读取';}}
    finally{this.replying=false;}
  }
  private urlHost():string {
    const m=this.url.match(/^https?:\/\/([^/?#]+)/i);
    return m?m[1]:this.url;
  }
  build() {
    Column({space:this.page?0:12}) {
      if(!this.page) {
        Row({space:10}) {
          SettingsAction({label:'关闭',onPress:()=>{this.searchController.stopEditing();this.stop();this.onClose();},appDark:this.appDark,isEnabled:true})
          Text(this.schoolName||'导入课程').fontSize(18).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).layoutWeight(1)
          if(this.selected||this.adapters.length>1){SettingsAction({label:'换学校',onPress:()=>this.resetSchool(),appDark:this.appDark,isEnabled:!this.busy})}
        }.width('100%')
        if(!this.selected) {
          TextInput({text:this.query,placeholder:'搜索学校全名或简称',controller:this.searchController}).id('schoolSearch').height(44).borderRadius(12).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).placeholderColor(AppDesign.muted(this.appDark)).onChange((v:string)=>this.search(v))
          List({space:8}) {
            if(this.adapters.length>1){
              ForEach(this.adapters,(a:SchoolAdapter)=>{ListItem(){SettingsAction({label:a.name,onPress:()=>this.select(a),appDark:this.appDark,isEnabled:true,fillWidth:true})}},(a:SchoolAdapter)=>a.id)
            }else{
              ForEach(this.visible,(s:ImportSchool)=>{ListItem(){
                Button({type:ButtonType.ROUNDED_RECTANGLE, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL}){Row(){Text(s.name).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).fontSize(15).fontColor(AppDesign.text(this.appDark)).layoutWeight(1).textAlign(TextAlign.Start);Text(s.id).fontSize(12).fontColor(AppDesign.muted(this.appDark))}.padding(14).width('100%')}.width('100%').backgroundColor(AppDesign.control(this.appDark)).onClick(()=>this.choose(s))
              }},(s:ImportSchool)=>s.id)
              if(this.visible.length===this.limit){ListItem(){SettingsAction({label:'显示更多学校',onPress:()=>this.more(),appDark:this.appDark,isEnabled:true,fillWidth:true})}}
              if(!this.visible.length){ListItem(){Text('未找到学校，选择通用教务并输入学校网址。').fontColor(AppDesign.muted(this.appDark)).fontSize(13)}}
              ListItem(){
                Flex({wrap:FlexWrap.Wrap}) {
                  ForEach(['qiangzhi_general','zhengfang_jiaowu','urp_jiaowu','qingguo_jiaowu','chaoxing_jiaowu'],(id:string,i:number)=>{
                    Button(['强智','正方','URP','青果','超星'][i],{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL, role:ButtonRole.NORMAL}).height(44).fontSize(14).fontColor(AppDesign.text(this.appDark)).backgroundColor(AppDesign.control(this.appDark)).margin({right:8,bottom:8}).onClick(()=>this.choose(this.schools.find((s)=>s.id===id)))
                  },(id:string)=>id)
                }.width('100%')
              }
            }
          }.id('schoolResults').width('100%').layoutWeight(1).scrollBar(BarState.Auto).clip(true)
        }else{
          Scroll(){Column({space:12}){
              TextInput({text:this.url,placeholder:'学校教务网址 https://…'}).height(48).borderRadius(12).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).placeholderColor(AppDesign.muted(this.appDark)).onChange((v:string)=>this.url=v)
            SettingsAction({label:'打开教务',onPress:()=>this.open(),appDark:this.appDark,isEnabled:true})
          }.width('100%')}.width('100%').layoutWeight(1)
        }
        if(this.error){Text(this.error).fontSize(12).fontColor('#B34735').width('100%').maxLines(3)}
      }else{
        /* Compact single-row browser bar for maximum WebView viewport */
        Row({space:6}) {
          Button({type:ButtonType.Circle, buttonStyle:ButtonStyleMode.NORMAL}){
            SymbolGlyph($r('sys.symbol.chevron_left')).fontSize(16).fontColor([AppDesign.text(this.appDark)])
          }.width(36).height(36).backgroundColor(AppDesign.control(this.appDark)).enabled(!this.busy).onClick(()=>this.back())
          if(this.editingUrl){
            TextInput({text:this.url,placeholder:'教务网址 https://…'}).height(36).fontSize(13).borderRadius(18).layoutWeight(1).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).placeholderColor(AppDesign.muted(this.appDark)).enabled(!this.busy).onChange((v:string)=>this.url=v).onSubmit(()=>this.open())
            Button('前往',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL}).height(36).fontSize(12).padding({left:12,right:12}).backgroundColor(AppDesign.selected(this.appDark)).fontColor(AppDesign.onSelected(this.appDark)).enabled(!this.busy).onClick(()=>this.open())
          }else{
            Row({space:6}){
              Text(this.schoolName||'教务系统').fontSize(13).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.appDark)).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis})
              Text(this.urlHost()).fontSize(11).fontColor(AppDesign.muted(this.appDark)).maxLines(1).textOverflow({overflow:TextOverflow.Ellipsis}).layoutWeight(1)
            }.height(36).padding({left:12,right:12}).borderRadius(18).backgroundColor(AppDesign.control(this.appDark)).layoutWeight(1).onClick(()=>{if(!this.busy)this.editingUrl=true;})
            Button('换校',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL}).height(34).fontSize(12).padding({left:10,right:10}).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).enabled(!this.busy).onClick(()=>this.resetSchool())
          }
          Button({type:ButtonType.Circle, buttonStyle:ButtonStyleMode.NORMAL}){
            SymbolGlyph($r('sys.symbol.xmark')).fontSize(15).fontColor([AppDesign.text(this.appDark)])
          }.width(36).height(36).backgroundColor(AppDesign.control(this.appDark)).onClick(()=>{this.searchController.stopEditing();this.stop();this.onClose();})
        }.width('100%').padding({left:10,right:10,top:8,bottom:6})
        if(this.showFrames&&this.frames.length){Scroll(){Column({space:6}){ForEach(this.frames,(url:string)=>{SettingsAction({label:url,onPress:()=>this.frame(url),appDark:this.appDark,fillWidth:true})},(url:string)=>url)}.width('100%').padding({left:10,right:10,bottom:6})}.constraintSize({maxHeight:112}).width('100%')}
        if(this.progress<100){Progress({value:this.progress,total:100,type:ProgressType.Linear}).width('100%').height(2)}
        Stack({alignContent:Alignment.Center}) {
          Web({src:this.page,controller:this.web,incognitoMode:true}).javaScriptAccess(true).domStorageAccess(true).zoomAccess(true).fileAccess(false)
            .onPageBegin(()=>{this.ready=false;this.failedUrl='';if(this.busy){this.stop();this.error='页面已跳转，请在个人课表页重新读取';}})
            .onPageEnd((e)=>this.pageReady(e?.url??this.url))
            .onErrorReceive((e)=>{if(e?.request.isMainFrame()){this.failedUrl=e.request.getRequestUrl();this.ready=false;this.error='教务网页未能加载，请检查网络、校园网或网址后重试';}})
            .onHttpErrorReceive((e)=>{if(e?.request.isMainFrame()){this.failedUrl=e.request.getRequestUrl();this.ready=false;this.error='教务网站暂时不可用，可检查网址、切换校园网后重新打开';}})
            .onProgressChange((e)=>{this.progress=e?.newProgress??0;})
            .onLoadIntercept((e)=>{const url=e?.data.getRequestUrl()??'';return !/^https?:\/\//i.test(url)&&url!=='about:blank';})
            .width('100%').height('100%')
          if(this.request){
            Column({space:12}) {
              Text(this.display(this.request.title)).fontSize(18).fontColor(AppDesign.text(this.appDark)).width('100%')
              Scroll(){Text(this.display(this.request.content)).fontSize(13).fontColor(AppDesign.muted(this.appDark)).width('100%')}.constraintSize({maxHeight:140}).width('100%').scrollBar(BarState.Off)
              if(this.request.kind==='prompt'){TextInput({text:this.input}).onChange((v:string)=>this.input=v).borderRadius(12).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).placeholderColor(AppDesign.muted(this.appDark))}
              if(this.request.kind==='select'){
                Scroll(){Column({space:8}){ForEach(this.request.items,(v:string,i:number)=>{SettingsAction({label:v,onPress:()=>this.reply(i),appDark:this.appDark,isEnabled:!this.replying})},(v:string,i:number)=>String(this.request?.id)+':'+i+':'+v)}.width('100%')}.constraintSize({maxHeight:200}).width('100%')
              }else{Row({space:10}){SettingsAction({label:'取消',onPress:()=>this.stop(),appDark:this.appDark,isEnabled:!this.replying});SettingsAction({label:this.request.kind==='prompt'?'确定':(this.request.value||'继续'),onPress:()=>this.reply(this.request?.kind==='prompt'?this.input:true),appDark:this.appDark,isEnabled:!this.replying})}}
            }.padding(20).width('90%').constraintSize({maxWidth:480}).borderRadius(20).backgroundColor(AppDesign.surface(this.appDark))
          }
        }.width('100%').layoutWeight(1).clip(true)
        if(this.error||this.message){
          Text(this.error||this.display(this.message)).fontSize(12).fontColor(this.error?'#B34735':AppDesign.muted(this.appDark)).maxLines(2).width('100%').padding({left:12,right:12,top:4})
        }
        Row({space:8}){
          if(this.frames.length){Button(this.showFrames?'收起子页':'子页面',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL}).height(40).fontSize(13).padding({left:12,right:12}).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).enabled(!this.busy).onClick(()=>this.showFrames=!this.showFrames)}
          if(this.busy){Button('取消',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.NORMAL}).height(40).fontSize(13).padding({left:14,right:14}).backgroundColor(AppDesign.control(this.appDark)).fontColor(AppDesign.text(this.appDark)).onClick(()=>this.stop())}
          Button(this.busy?'正在读取…':'导入课程',{type:ButtonType.Capsule, buttonStyle:ButtonStyleMode.EMPHASIZED, role:ButtonRole.NORMAL}).height(40).layoutWeight(1).fontSize(15).backgroundColor(AppDesign.selected(this.appDark)).fontColor(AppDesign.onSelected(this.appDark)).enabled(!this.busy&&this.ready).onClick(()=>this.run())
        }.width('100%').padding({left:12,right:12,top:6,bottom:8})
      }
    }.padding(this.page?0:16).width('100%').height('100%').clip(true).backgroundColor(AppDesign.surface(this.appDark))
  }
}
