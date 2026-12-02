import { common, ConfigurationConstant, UIExtensionContentSession } from '@kit.AbilityKit';
import { taskpool } from '@kit.ArkTS';
import { stageIncomingTemplate, removeStagedTemplate } from '../model/IncomingTemplate';
import { inspectTemplate } from '../model/TemplateFiles';
import { TemplateSummary } from '../model/TemplatePackage';
import { AppDesign } from '../model/AppDesign';

@Entry
@Component
struct ReceiveTemplate {
  private uri: string = '';
  private session: UIExtensionContentSession | undefined = undefined;
  @StorageLink('appDark') dark: boolean = false;
  @State message: string = '正在检查作品';
  @State title: string = '收到作品';
  @State ready: boolean = false;
  @State checking: boolean = true;
  @State opening: boolean = false;
  private ownedUri: string = '';
  private alive: boolean = true;
  private transferred: boolean = false;
  private cacheDir: string = '';
  private releaseCopy(): void { if(!this.transferred && this.ownedUri) {removeStagedTemplate(this.ownedUri,this.cacheDir);this.ownedUri='';} }
  aboutToAppear(): void { const storage=this.getUIContext().getSharedLocalStorage();this.uri=storage?.get<string>('incomingUri')??'';this.session=storage?.get<UIExtensionContentSession>('session');this.alive=true;this.prepare(); }
  aboutToDisappear(): void { this.alive = false; this.releaseCopy(); }
  private async prepare(): Promise<void> {
    const context = this.getUIContext().getHostContext() as common.UIExtensionContext;
    if(context){this.cacheDir=context.cacheDir;}
    if(context)this.dark=context.config.colorMode===ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    if (!context || !this.uri) { this.checking=false;this.message = '请选择 .fridge 作品文件'; return; }
    try {
      this.ownedUri = await taskpool.execute(new taskpool.Task(stageIncomingTemplate,this.uri,context.cacheDir)) as string;
      const summary = JSON.parse(await taskpool.execute(new taskpool.Task(inspectTemplate,this.ownedUri)) as string) as TemplateSummary;
      if (!this.alive) {this.releaseCopy();return;}
      this.title = summary.kind === 'card' ? '收到卡片' : '收到画布';
      this.message = summary.count + ' 张卡片' + (summary.images > 0 ? ' · ' + summary.images + ' 张图片' : '');
      this.ready = true;
    } catch (e) { this.releaseCopy(); if (this.alive) this.message = (e as Error).message; }
    finally { if(this.alive)this.checking=false; }
  }
  private async open(): Promise<void> {
    if (!this.ready || this.opening) return;
    const context = this.getUIContext().getHostContext() as common.UIExtensionContext;
    this.opening = true; this.transferred=true;
    try {
      await context.startAbility({bundleName:context.applicationInfo.name,abilityName:'EntryAbility',parameters:{incomingTemplatePath:this.ownedUri}});
      this.session?.terminateSelf().catch(()=>{});
    } catch (_) { this.transferred=false;if(!this.alive)this.releaseCopy();this.message = '未能打开，请重试'; }
    finally { this.opening = false; }
  }
  build() {
    Column({space:12}) {
      Scroll() {
        Column({space:10}) {
          if (this.checking) {
            LoadingProgress().width(24).height(24).color(AppDesign.muted(this.dark)).accessibilityText('正在检查作品')
          }
          Text(this.title).fontSize(24).fontWeight(FontWeight.Medium).fontColor(AppDesign.text(this.dark))
            .textAlign(TextAlign.Center).accessibilityGroup(true)
          Text(this.message).fontSize(14).fontColor(AppDesign.muted(this.dark)).textAlign(TextAlign.Center)
        }.width('100%').constraintSize({maxWidth:480}).padding({left:12,right:12,top:12,bottom:12})
      }.width('100%').layoutWeight(1).align(Alignment.Center).scrollBar(BarState.Auto)
      if(this.ready) {
        Button(this.opening?'正在打开…':'在冰箱贴中打开',{type:ButtonType.Capsule,buttonStyle:ButtonStyleMode.EMPHASIZED})
          .width('100%').constraintSize({maxWidth:480,minHeight:48}).enabled(!this.opening).onClick(()=>this.open())
      }
    }.width('100%').height('100%').padding(16).backgroundColor(AppDesign.background(this.dark))
  }
}
