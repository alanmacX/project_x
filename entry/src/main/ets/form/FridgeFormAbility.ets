import { projectCurrentPet } from '../model/PetAppearanceHost';
import { selectWidgetCanvas } from '../model/WidgetRegistry';
import { readLocalWeather } from '../model/WeatherCache';
import { refreshLocalWeatherIfExpired } from '../model/WeatherProvider';
import { WEATHER_KIND, nextWeatherBoundary } from '../model/WeatherData';
import { cardCapabilities } from '../model/TemplateSources';
import { getLibraryPreferences, LibraryPreferences } from '../model/LibraryStorage';
import { projectCapabilityData, hasUnavailableLiveData } from '../model/CapabilityProjection';
import { widgetRefreshDigest } from '../model/WidgetRefreshDigest';
import { capabilityRenderTick } from '../model/CapabilityClock';
import { registerWidget, removeWidget, promoteWidget, widgetInstance, widgetInstances, WidgetGuard } from '../model/WidgetRegistry';
import { widgetDimension } from '../model/WidgetBinding';
import { canvasRotationEnabled } from '../model/CanvasRotation';
import { systemIsDark } from '../model/SystemAppearance';
import { resolveScheduledScene, sceneWidgetContext, dismissScene, ScheduledScene } from '../model/SceneSchedule';
import { pushWidgets } from '../model/WidgetSync';
import { widgetBoundary, scheduleWidget } from '../model/WidgetSchedule';
import { readCatalog, withScenePolicy, sceneDocumentExists, canvasKey } from '../model/CanvasLibrary';
import { FormExtensionAbility, formBindingData, formProvider } from '@kit.FormKit';
import { Want, Configuration } from '@kit.AbilityKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import preferences from '@ohos.data.preferences';
import { FridgeState, defaultState, normalizeState } from '../model/CardSchema';
import { parseCapabilityAction, applyCardWidgetAction } from '../model/CapabilityActions';
import { updateWidget } from '../model/WidgetSync';
import { PET_STORAGE_KEY, loadPetProfile, savePetProfile, interactWithPet } from '../model/PetProfile';

const STORE_NAME: string = 'fridge_store';
const KEY_STATE: string = 'fridge_state_json';

/** Local schedules are evaluated on system refresh; original documents remain unchanged. */
export default class FridgeFormAbility extends FormExtensionAbility {
  private registrationQueue: Promise<void> = Promise.resolve();
  private appearanceDark:boolean|null=null;
  onConfigurationUpdate(config:Configuration):void {
    if(config.colorMode===undefined)return;this.appearanceDark=config.colorMode===0;
    this.actionQueue=this.actionQueue.catch(()=>{}).then(async()=>{
      const prefs=await getLibraryPreferences(this.context),catalog=readCatalog(await prefs.get('fridge_canvases_json','') as string);
      if(!canvasRotationEnabled(catalog.rotation)||catalog.rotation.mode!=='theme')return;
      for(const id of Object.keys(await this.loadDims())){await this.pushForm(id);await this.scheduleForm(id);}
    }).catch((e:Error)=>hilog.warn(0,'FridgeForm','theme refresh %{public}s',e.message));
  }

  private async loadState(formId: string = ''): Promise<FridgeState> {

    const prefs = await getLibraryPreferences(this.context);
    const catalogJson = await prefs.get('fridge_canvases_json','') as string;
    const catalog = readCatalog(catalogJson),instance=await widgetInstance(this.context,formId);
    if(!instance||instance.removed)throw new Error('小组件实例尚未就绪');
    const id=instance.canvasId;
    if(!id){const empty=defaultState();empty.canvasId='';empty.canvasDimension=instance.dimension;empty.background.mode='transparent';empty.background.frameStyle='none';return empty;}
    if(!catalog.canvases.some(c=>c.id===id))throw new Error('绑定画布已不存在，已保留桌面内容');
    const json=await prefs.get(canvasKey(id),'') as string;
    if(!json)throw new Error('绑定画布无法读取，已保留桌面内容');
    const source=JSON.parse(json) as FridgeState;
    if(!Array.isArray(source.cards)||source.canvasDimension!==instance.dimension)throw new Error('绑定画布尺寸不符，已保留桌面内容');
    return withScenePolicy(normalizeState(source),catalog,(this.appearanceDark??systemIsDark(this.context)));
  }

  private async loadDims():Promise<Record<string,string>>{
    const dims:Record<string,string>={};for(const item of await widgetInstances(this.context))dims[item.id]=item.dimension;return dims;
  }
  private register(formId:string,dim:string,remove:boolean=false,width:number=0,height:number=0,editFormId:string='',temporary:boolean=false):Promise<void>{
    this.registrationQueue=this.registrationQueue.catch(()=>{}).then(async()=>{
      if(remove){
        await removeWidget(this.context,formId);
        try{const receipts=await preferences.getPreferences(this.context,'fridge_widget_live');await receipts.delete('delivery_'+formId);await receipts.flush();}catch(_){}
        return;
      }
      const instance=await registerWidget(this.context,formId,dim,editFormId,temporary);
      if(!instance.ownerId&&instance.kind==='desktop'&&width>0&&height>0){
        const prefs=await getLibraryPreferences(this.context);
        let rects:Record<string,number[]>={};
        try{const parsed=JSON.parse(await prefs.get('fridge_widget_rects_json','{}') as string) as Record<string,number[]>;if(parsed&&typeof parsed==='object')rects=parsed;}catch(_){}
        rects[instance.dimension]=[width,height];await prefs.put('fridge_widget_rects_json',JSON.stringify(rects));await prefs.flush();
      }
    });return this.registrationQueue;
  }

  private async displayedScene(formId:string, preloadedBase?: FridgeState):Promise<ScheduledScene> {
    const base=preloadedBase ?? await this.loadState(formId);
    const prefs=await getLibraryPreferences(this.context);
    const catalog=readCatalog(await prefs.get('fridge_canvases_json','') as string);
    const scene=await resolveScheduledScene(base,Date.now(),async(id:string):Promise<FridgeState|null>=>{
      if(!sceneDocumentExists(catalog,id))return null;
      const json=await prefs.get(canvasKey(id),'') as string;if(!json)return null;const target=normalizeState(JSON.parse(json) as FridgeState);return target.canvasDimension===base.canvasDimension?target:null;
    });
    return scene;
  }
  private async contourCache(canvasId:string):Promise<string> {
    const prefs=await getLibraryPreferences(this.context);
    return await prefs.get('fridge_render_contours_v1_'+canvasId,'') as string;
  }
  private async pushForm(formId:string,onlyChanged:boolean=false,preloadedScene?:ScheduledScene,resetImages:boolean=false):Promise<ScheduledScene|null>{
    const started=Date.now();
    const instance=await widgetInstance(this.context,formId);if(!instance||instance.removed||!instance.canvasId)return null; // Unknown/unbound restoration cannot clear cached desktop artwork.
    const scene=preloadedScene ?? await this.displayedScene(formId);
    if(scene.state.cards.some(card=>!card.hidden&&cardCapabilities(card).some(cap=>cap.k===WEATHER_KIND)))await refreshLocalWeatherIfExpired(this.context);
    const live=await projectCapabilityData(scene.state,this.context);
    if(onlyChanged&&hasUnavailableLiveData(live)){
      // A display-only poll must not replace a newer desktop reading with an old saved value.
      hilog.warn(0,'BatteryRefresh','form=%{public}s live data unavailable; retain displayed packet',formId);return scene;
    }
    const projected=await projectCurrentPet(live,this.context),json=JSON.stringify(projected),sceneContext=sceneWidgetContext(scene);
    const now=Date.now();
    const displayTicks=projected.cards.filter(card=>!card.hidden).map(card=>cardCapabilities(card).filter(cap=>(cap.k==='album'||cap.k===WEATHER_KIND)).map(cap=>capabilityRenderTick(cap,now)));
    const petJson=projected.pet?.enabled?await (await getLibraryPreferences(this.context)).get(PET_STORAGE_KEY,'') as string:'';
    const signature=widgetRefreshDigest(JSON.stringify([instance.revision,instance.dimension,sceneContext,displayTicks,json,petJson]));

    const receipts=await preferences.getPreferences(this.context,'fridge_widget_live'),key='delivery_'+formId;
    if(onlyChanged&&await receipts.get(key,'')===signature){hilog.debug(0,'BatteryRefresh','form=%{public}s provider unchanged check=%{public}dms',formId,Date.now()-started);return scene;}
    const delivered=await updateWidget(formId,json,instance.dimension,sceneContext,await this.contourCache(scene.state.canvasId),new WidgetGuard(this.context,instance),petJson,resetImages);
    if(delivered===false)return null;
    await receipts.put(key,signature);await receipts.flush();
    for(const card of projected.cards)for(const cap of cardCapabilities(card))if(cap.k==='battery')hilog.info(0,'BatteryRefresh','form=%{public}s delivered soc=%{public}d charging=%{public}s total=%{public}dms',formId,cap.percent??-1,String(cap.charging===true),Date.now()-started);
    return scene;
  }
  private async scheduleForm(formId:string, preloadedScene?: ScheduledScene):Promise<void> {
    const base=preloadedScene ? preloadedScene.normalState : await this.loadState(formId);
    const scene=preloadedScene ?? await this.displayedScene(formId, base);
    const prefs=await getLibraryPreferences(this.context),now=Date.now();
    const weather=scene.state.cards.some(card=>!card.hidden&&cardCapabilities(card).some(cap=>cap.k===WEATHER_KIND))
      ?(await readLocalWeather(this.context)).snapshot:null;
    const weatherBoundary=nextWeatherBoundary(weather,now);
    await scheduleWidget(prefs,formId,Math.min(widgetBoundary(base,now),widgetBoundary(scene.state,now),weatherBoundary),now);
  }

  onAddForm(want: Want): formBindingData.FormBindingData {
    const id = (want.parameters?.['ohos.extra.param.key.form_identity'] ?? '') as string;
    const value = want.parameters?.['ohos.extra.param.key.form_dimension'];
    const dim=widgetDimension(value);
    const width = Number(want.parameters?.['ohos.extra.param.key.form_width'] ?? 0), height = Number(want.parameters?.['ohos.extra.param.key.form_height'] ?? 0);
    const editFormId=want.parameters?.['ohos.extra.param.key.edit_form_id'];
    const isTemp = want.parameters?.['ohos.extra.param.key.form_temporary'] === true;
    this.register(id,dim,false,width,height,typeof editFormId==='string'?editFormId:'',isTemp).then(async()=>{
      let selectedCanvas = typeof want.parameters?.['canvasId'] === 'string' ? (want.parameters['canvasId'] as string) : '';
      if (!selectedCanvas) {
        try {
          const prefs = await getLibraryPreferences(this.context);
          const rawPin = await prefs.get('fridge_pending_pin_v1', '') as string;
          if (rawPin) {
            const pin = JSON.parse(rawPin) as Record<string, Object>;
            const pinId = typeof pin['canvasId'] === 'string' ? (pin['canvasId'] as string) : '';
            const pinDim = typeof pin['dimension'] === 'string' ? (pin['dimension'] as string) : '';
            const pinAt = typeof pin['at'] === 'number' ? (pin['at'] as number) : 0;
            if (pinId && pinDim === dim && Date.now() - pinAt <= 120000) {
              selectedCanvas = pinId;
              if (!isTemp) {
                await prefs.put('fridge_pending_pin_v1', '');
                await prefs.flush();
              }
            }
          }
        } catch (_) {}
      }
      if(selectedCanvas)await selectWidgetCanvas(this.context,id,selectedCanvas,dim);
      const scene=await this.pushForm(id,false,undefined,true);
      await this.scheduleForm(id,scene??undefined);
    }).catch((e: Error) => {
      hilog.error(0x0000, 'FridgeForm', 'add %{public}s', e.message);
    });
    // An onAdd callback may also restore an existing widget after a package update.
    // Return no empty scene fields: they would erase its last artwork before async storage loads.
    const initial:Record<string,Object>={'formId':id};return formBindingData.createFormBindingData(initial);
  }

  onCastToNormalForm(formId:string):void{this.registrationQueue=this.registrationQueue.catch(()=>{}).then(()=>promoteWidget(this.context,formId));this.registrationQueue.catch((e:Error)=>hilog.warn(0,'FridgeForm','promote %{public}s',e.message));}
  onUpdateForm(formId: string): void {
    this.actionQueue = this.actionQueue.catch(() => {}).then(async () => {
      // Refreshes are display-only. Do not modify the source canvas or create a recovery generation.
      const scene = await this.pushForm(formId,true);
      if(scene)await this.scheduleForm(formId,scene);
    }).catch((e: Error) => hilog.error(0x0000, 'FridgeForm', 'update %{public}s', e.message));
  }

  private actionQueue: Promise<void> = Promise.resolve();
  private providerPulses:Set<string>=new Set();
  onFormEvent(formId: string, event: string): void {
    let providerPulse=false;try{providerPulse=(JSON.parse(event) as Record<string,string>).operation==='refreshProvider';}catch(_){}
    if(providerPulse){if(this.providerPulses.has(formId))return;this.providerPulses.add(formId);}
    this.actionQueue = this.actionQueue.catch(() => {}).then(async () => {
      let message:Record<string,string>|null=null;try{message=JSON.parse(event) as Record<string,string>;}catch(_){}
      if(message?.operation==='refreshProvider') {
        hilog.debug(0,'BatteryRefresh','Form received provider pulse form=%{public}s',formId);
        const scene=await this.pushForm(formId,true);if(scene)await this.scheduleForm(formId,scene);return;
      }
      if(message?.operation==='petInteract') {
        const prefs=await getLibraryPreferences(this.context);
        const current=await loadPetProfile(prefs);
        const next=interactWithPet(current, message.kind==='feed'?'feed':'pet', Date.now());
        await savePetProfile(prefs, next);
        await this.pushForm(formId, false);
        return;
      }
      if(message?.operation==='configure'){try{formProvider.openFormEditAbility('ability://WidgetConfigAbility',formId,true);}catch(e){hilog.warn(0,'FridgeForm','configure %{public}s',(e as Error).message);}return;}
      if(message?.operation==='dismissScene') {
        const base=await this.loadState(formId);
        if(dismissScene(base,message.ruleId??'',message.occurrence??'',Date.now())){if(!base.scenePolicyV2){await this.saveStateAndWidgets(base);await this.scheduleForm(formId);return;}const prefs=await getLibraryPreferences(this.context),catalog=readCatalog(await prefs.get('fridge_canvases_json','') as string);catalog.sceneRules=base.sceneRules;await prefs.put('fridge_canvases_json',JSON.stringify(catalog));await prefs.flush();await this.pushForm(formId);await this.scheduleForm(formId);}return;
      }
      const action = parseCapabilityAction(event); if (action === null) return;
      const visible=await this.displayedScene(formId),prefs=await getLibraryPreferences(this.context);
      const json=await prefs.get(canvasKey(action.cardId===visible.focusId?visible.focusSourceId||visible.state.canvasId:visible.state.canvasId),'') as string;
      let state=json?normalizeState(JSON.parse(json) as FridgeState):await this.loadState(formId),card=state.cards.find((item)=>item.id===action.cardId);
      if (card === undefined) return;
      if (!applyCardWidgetAction(card, action.operation, Date.now())) return;
      await this.saveStateAndWidgets(state,prefs);
    }).catch((e: Error) => hilog.error(0x0000, 'FridgeForm', 'action %{public}s', e.message)).finally(()=>{if(providerPulse)this.providerPulses.delete(formId);});
  }



  private async saveState(state: FridgeState,source:LibraryPreferences|undefined=undefined): Promise<void> {
    const prefs = source??await getLibraryPreferences(this.context);
    const catalogJson = await prefs.get('fridge_canvases_json','') as string;
    if (catalogJson) await prefs.put(canvasKey(state.canvasId),JSON.stringify(state));
    else await prefs.put(KEY_STATE, JSON.stringify(state)); await prefs.flush();
  }
  private async saveStateAndWidgets(state: FridgeState,source:LibraryPreferences|undefined=undefined): Promise<void> {
    await this.saveState(state,source);
    await pushWidgets(this.context,JSON.stringify(state));
  }

  onRemoveForm(formId: string): void {
    this.register(formId, '', true).catch((e: Error) => hilog.warn(0x0000, 'FridgeForm', 'remove %{public}s', e.message));
  }
}
