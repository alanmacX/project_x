const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm'),ts=require('typescript');
const models=vm.createContext({});vm.runInContext(fs.readFileSync('previewer/shared-models.js','utf8'),models);
const source=fs.readFileSync('entry/src/main/ets/pages/Index.ets','utf8');
const creation=source.slice(source.indexOf('  private async createTemplate('),source.indexOf('  private dataCapability(',source.indexOf('  private async createTemplate(')));
const close=source.slice(source.indexOf('  private closeLocalPanel()'),source.indexOf('  private finishMaterialLibraryClose()'));
const finish=source.slice(source.indexOf('  private finishCustomizer('),source.indexOf('  @Builder\n  materialLibraryPage()'));
const scheduling=source.slice(source.indexOf('  private scheduleForegroundRefresh():'),source.indexOf('  private syncSchedules():'));
const timers=new Map();let sequence=0,id=0;
const load=n=>models.FridgeCore.load(n);
const env={exports:{},Date,placeAddedTemplate:load('TemplateFillPolicy').placeAddedTemplate,isPetTemplate:load('CardTemplate').isPetTemplate,FridgeCard:load('CardSchema').FridgeCard,cardRenderSnapshot:load('CardViewSnapshot').cardRenderSnapshot,cardViewSnapshot:load('CardViewSnapshot').cardViewSnapshot,normalizeBackground:load('CardSchema').normalizeBackground,recordPetBondEvent:profile=>profile,cardCapabilities:models.FridgeCore.load('TemplateSources').cardCapabilities,makeTemplateCards:models.FridgeCore.load('TemplateFactory').makeTemplateCards,setTimeout:(fn,delay)=>{assert.ok(delay<60000);timers.set(++sequence,fn);return sequence;},clearTimeout:key=>timers.delete(key)};
const fixture=`export class Host {
 alive=true;busy=false;canvasAspect=2;pageVisible=true;appWindowFocused=true;appBackgrounded=false;foregroundGeneration=0;foregroundRefreshTimer=-1;heroActive=false;arriving=false;deletionId='';activeBoardId='';layerDrag='';gestureGroup='';tick=0;reads=0;
 canvasBackground={mode:'solid',color:'#fff'};customizerFromCanvas=false;stagedTemplateCards=[];selectedId='';
 store={state:{canvasId:'qa',cards:[]},newId:()=>nextId(),addCards:(cards)=>{this.store.state.cards.push(...cards);},
   findCard:id=>this.store.state.cards.find(c=>c.id===id)};
 beginCanvasEdit(){}
 canAddCards(){return true;}clamp(){}select(id){this.selectedId=id;}change(){}syncFields(){}templateCanvasBackground(){}
 openCustomizer(){this.customizationCanvas=this.store.state.canvasId;this.customizationCard=this.stagedTemplateCards[0].id;this.customizerOpen=true;}
 render(){}
 cancelForegroundRefresh(){this.foregroundGeneration++;if(this.foregroundRefreshTimer>=0)clearTimeout(this.foregroundRefreshTimer);this.foregroundRefreshTimer=-1;}
 foregroundSchedules(){this.reads++;for(const c of this.store.state.cards)for(const cap of cardCapabilities(c))if(cap.k==='battery')cap.percent=78;}
 refreshCapabilities(){if(!this.heroActive)this.foregroundSchedules();}
 getUIContext(){return {getPromptAction:()=>({showToast:({message})=>{throw Error('unexpected creation failure: '+message);}})};}
 ${creation}${close}${finish}${scheduling}}
`;
vm.runInNewContext(ts.transpileModule(fixture,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,{...env,nextId:()=>String(++id)});
function flush(){assert.ok(timers.size);const [key,fn]=timers.entries().next().value;timers.delete(key);fn();}
(async()=>{
 const host=new env.exports.Host();
 await host.createTemplate('mix-modular');
 assert.equal(host.customizerOpen,true);
 assert.equal(host.stagedTemplateCards.length,1);
 assert.equal(host.store.state.cards.length,0,'preview must not replace the saved canvas');
 assert.equal(host.reads,0);
 assert.equal(timers.size,0,'preview cannot trigger a refresh for an uncommitted card');
 host.closeLocalPanel();
 assert.equal(host.stagedTemplateCards.length,0);
 assert.equal(host.store.state.cards.length,0);
 await host.createTemplate('mix-modular');
 host.heroActive=true;
 host.finishCustomizer(host.preview);
 assert.equal(host.store.state.cards.length,1);
 assert.equal(host.reads,0);
 assert.equal(timers.size,1,'first refresh must survive committing during a transition');
 flush();assert.equal(host.reads,0);assert.equal(timers.size,1);
 host.heroActive=false;flush();assert.equal(host.reads,1);
 assert.equal(load('TemplateSources').cardCapabilities(host.store.state.cards[0]).find(c=>c.k==='battery').percent,78);
 assert.equal(timers.size,0);
 const before=JSON.stringify(host.store.state.cards[0]);
 await host.createTemplate('flip');
 assert.equal(host.preview.template.fill,false,'the second template starts as a free layer');
 assert.equal(JSON.stringify(host.store.state.cards[0]),before,'preview does not mutate the old template');
 host.finishCustomizer(host.preview);
 assert.equal(host.store.state.cards.length,2);
 assert.equal(JSON.stringify(host.store.state.cards[0]),before,'finishing a second template does not drop or rewrite the first');
 console.log('PASS staged template: cancel leaves canvas untouched; first provider read survives confirmed commit and transition.');
})().catch(e=>{console.error(e);process.exitCode=1;});
