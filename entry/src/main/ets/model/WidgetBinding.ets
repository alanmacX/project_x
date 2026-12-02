import { projectCurrentPet } from './PetAppearanceHost';
import { PET_STORAGE_KEY } from './PetProfile';
import { getLibraryPreferences } from './LibraryStorage';
import { selectWidgetCanvas, WidgetGuard } from './WidgetRegistry';
import { readCatalog, canvasKey, CanvasEntry, withScenePolicy, sceneDocumentExists } from './CanvasLibrary';
import { normalizeState, FridgeState } from './CardSchema';
import { updateWidget } from './WidgetSync';
import { projectCapabilityData } from './CapabilityProjection';
import { resolveScheduledScene, sceneWidgetContext } from './SceneSchedule';
import { widgetBoundary, scheduleWidget } from './WidgetSchedule';
import { systemIsDark } from './SystemAppearance';
export { widgetDimension } from './WidgetRegistry';
export class BindableCanvas extends CanvasEntry {dimension:string='';aspect:number=1;cardCount:number=0;}
export async function bindingCanvases(context:Context):Promise<BindableCanvas[]>{
  const prefs=await getLibraryPreferences(context);
  const catalog=readCatalog(await prefs.get('fridge_canvases_json','') as string),items:BindableCanvas[]=[];
  for(const entry of catalog.canvases){try{
    const raw=await prefs.get(canvasKey(entry.id),'') as string;if(!raw)continue;
    const state=normalizeState(JSON.parse(raw) as FridgeState),item=new BindableCanvas();
    item.id=entry.id;item.name=entry.name;item.dimension=state.canvasDimension;item.aspect=state.canvasAspect;item.cardCount=state.cards.filter((c)=>!c.hidden).length;items.push(item);
  }catch(_){}}
  return items;
}
export async function bindWidget(context:Context,formId:string,canvasId:string,dimension:string):Promise<void>{
  const instance=await selectWidgetCanvas(context,formId,canvasId,dimension);
  const prefs=await getLibraryPreferences(context);
  const json=await prefs.get(canvasKey(canvasId),'') as string;
  if(!json)throw new Error('画布读取失败，已保留桌面内容');
  const catalog=readCatalog(await prefs.get('fridge_canvases_json','') as string);
  const base=withScenePolicy(normalizeState(JSON.parse(json) as FridgeState),catalog,systemIsDark(context));
  const now=Date.now();
  const scene=await resolveScheduledScene(base,now,async(targetId:string):Promise<FridgeState|null>=>{
    if(!sceneDocumentExists(catalog,targetId))return null;
    const targetJson=await prefs.get(canvasKey(targetId),'') as string;
    if(!targetJson)return null;
    const target=normalizeState(JSON.parse(targetJson) as FridgeState);
    return target.canvasDimension===dimension?target:null;
  });
  const projected=await projectCurrentPet(await projectCapabilityData(scene.state,context),context);
  const delivered=await updateWidget(formId,JSON.stringify(projected),dimension,sceneWidgetContext(scene),await prefs.get('fridge_render_contours_v1_'+scene.state.canvasId,'') as string,new WidgetGuard(context,instance),projected.pet?.enabled?await prefs.get(PET_STORAGE_KEY,'') as string:'');
  if(delivered===false)throw new Error('桌面绑定已更新，请重新打开');
  if(instance.kind==='desktop'){
    await scheduleWidget(prefs,formId,Math.min(widgetBoundary(base,now),widgetBoundary(scene.state,now)),now);
  }
}
