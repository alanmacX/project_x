process.env.TZ='Asia/Shanghai';
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync('previewer/shared-models.js','utf8'),ctx);
const load=n=>ctx.FridgeCore.load(n),s=load('CardSchema'),t=load('CardTemplate'),f=load('TemplateFactory'),r=load('TemplateScene'),snap=load('CardViewSnapshot'),p=load('TemplatePackage'),layout=load('CanvasLayout');
const retired=['standby','clock-bezel','clock-duo','clock-solar','clock-california','date-paper','anniversary-photo','day-rings','day-dial','year-arc','battery-ring','battery-cell','battery-segments','world-dial','world-type','lunar-phase','mix-travel'];
const reviewDir='design/template-catalog-2026-12-03/';
const previous=fs.readFileSync(reviewDir+'before.tsv','utf8').trim().split('\n').slice(1).map(line=>line.split('\t'));
const removed=fs.readFileSync(reviewDir+'retired.tsv','utf8').trim().split('\n').slice(1).map(line=>line.split('\t'));
assert.equal(removed.length,29);
for(const row of removed)assert.deepEqual(row,previous[Number(row[0])-1]);
retired.push(...removed.map(row=>row[2]),'pet-countdown');
const retainedIds=previous.filter(row=>!retired.includes(row[2])).map(row=>row[2]);
const publicIds=Array.from(t.CARD_TEMPLATES,template=>template.id);
const singles=t.CARD_TEMPLATES.filter(template=>template.kind!=='ensemble');
const approvedIds=['album-sleeve-stage','album-ink'];
assert.equal(singles.length,27);assert.equal(publicIds.length,30);
assert.deepEqual(publicIds.filter(id=>!approvedIds.includes(id)),retainedIds);
assert.deepEqual(publicIds.filter(id=>approvedIds.includes(id)),approvedIds);
assert.equal(t.templateDefinition('album-ambient'),undefined);
assert.deepEqual(Array.from(t.ALL_CARD_TEMPLATES,template=>template.id).filter(id=>!publicIds.includes(id)).sort(),retired.sort());
assert.ok(t.CURATED_FEATURED_IDS.every(id=>publicIds.includes(id)));
const authoring=JSON.parse(fs.readFileSync('skills/fridge-create/references/design-contract.json','utf8')).design.cardTemplates;
assert.deepEqual(authoring.templates.map(template=>template.id),publicIds);
assert.deepEqual(authoring.compositions.map(face=>face.id).sort(),Array.from(t.CARD_TEMPLATES.filter(template=>template.kind==='ensemble'),face=>face.id).sort());
let id=0;const now=Date.parse('2026-11-01T10:08:00+08:00');
for(const item of t.ALL_CARD_TEMPLATES){
 for(const aspect of [0.3,0.9,1,2,3]){
  const cards=f.makeTemplateCards(item.id,aspect,()=>String(++id),now);assert.equal(cards.length,1);
  for(const card of cards){
   assert.ok(card.x>=0&&card.x+card.w<=344.001,item.id+' horizontal recipe fit');assert.ok(card.y/470*(344/aspect)+card.h<=344/aspect+.001,item.id+' vertical recipe fit');
   const before=JSON.stringify(card),scene=r.cardTemplateScene(card,now);assert.equal(JSON.stringify(card),before,'render must not mutate card');assert.ok(scene.marks.length>0,item.id);for(const m of scene.marks){for(const k of ['x','y','w','h','angle'])assert.ok(Number.isFinite(m[k]),item.id+' '+k);}
   const state=s.defaultState();state.cards=[card];const restored=s.normalizeState(JSON.parse(JSON.stringify(state))).cards[0];assert.equal(restored.template.id,card.template.id);
   const stored=snap.cardStorageShell(card),view=snap.cardViewSnapshot(card);assert.equal(view.template.id,card.template.id);view.template.palette='ink';assert.equal(card.template.palette,'');assert.equal(stored.template.id,card.template.id);
   const pack=p.packageScene(JSON.stringify(state),'');assert.equal(pack.version,3);assert.equal(p.readPackage(JSON.stringify(pack)).state.cards[0].template.id,card.template.id);
   const old=JSON.parse(JSON.stringify(pack));old.version=2;assert.throws(()=>p.readPackage(JSON.stringify(old)));
   card.template.fill=true;layout.clampCardGeometry(card,344,470,344/aspect);assert.equal(card.x,0);assert.equal(card.y,0);assert.equal(card.w,344);assert.equal(card.h,344/aspect);assert.ok(layout.ensureCapabilitySize(card),'full template must pass editor size gate');state.canvasAspect=aspect;assert.equal(s.normalizeState(JSON.parse(JSON.stringify(state))).cards[0].h,344/aspect,'full height must survive storage on tall canvases');
  }
 }
}
const dial=f.makeTemplateCards('dial',1,()=>String(++id),now)[0],marks=r.cardTemplateScene(dial,now).marks,rects=marks.filter(m=>m.kind==='rect');assert.equal(rects.length,2);assert.equal(marks.filter(m=>m.kind==='text').length,0);assert.equal(rects[0].angle,48);assert.equal(rects[1].angle,304);assert.ok(rects.every(m=>m.end&&m.h>m.w));
const photo=f.makeTemplateCards('portrait',1,()=>String(++id),now)[0],el=new s.CanvasElement();Object.assign(el,{kind:'image',src:'file:///photo.webp',depthForeground:'file:///subject.png',depthEnabled:true,depthSourceAspect:1});photo.elements=[el];photo.template.offsetY=.2;let scene=r.cardTemplateScene(photo,now);assert.ok(scene.marks.some(m=>m.layer===3&&m.src===el.depthForeground));photo.template.depth=false;assert.ok(!r.cardTemplateScene(photo,now).marks.some(m=>m.layer===3));
const state=s.defaultState();state.cards=[new s.FridgeCard()];assert.equal(p.packageScene(JSON.stringify(state),'').version,1);assert.equal(s.normalizeState(state).cards[0].template,undefined);
console.log('Native card templates: 30 selectable designs and 47 retired designs, 5 canvas ratios, round trips, palette axes, depth layering passed');

const modelRoot=require('node:path').resolve('entry/src/main/ets/model'),ts=require('/Applications/DevEco-Studio.app/Contents/tools/hvigor/hvigor/node_modules/typescript'),moduleCache=new Map();
function nativeLoad(name){if(moduleCache.has(name))return moduleCache.get(name).exports;const mod={exports:{}};moduleCache.set(name,mod);const code=ts.transpileModule(fs.readFileSync(modelRoot+'/'+name+'.ets','utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText;vm.runInThisContext('(function(require,module,exports){'+code+'\n})')(key=>nativeLoad(key.replace('./','')),mod,mod.exports);return mod.exports;}
const distribution=nativeLoad('CardColorDistribution'),nativeFactory=nativeLoad('TemplateFactory'),paletteCard=nativeFactory.makeTemplateCards('dial',1,()=> 'palette')[0],raster=distribution.cardColorRaster(paletteCard,new Map(),32),colors=new Set();for(let i=0;i<raster.rgba.length;i+=4)colors.add(Array.from(raster.rgba.slice(i,i+3)).join(','));assert.ok(colors.size>30,'smart background must retain gradient colors and their positions, not sample the old white card backing');
const portrait=f.makeTemplateCards('portrait',1,()=> 'portrait')[0];portrait.groupId='group';portrait.depthGroup=true;portrait.elements=[el];const companion=f.makeTemplateCards('date-paper',1,()=> 'companion')[0];companion.groupId='group';assert.equal(load('DepthComposition').depthRenderCards([portrait,companion]).length,2,'template foreground stays internal; group projection cannot duplicate the whole template');
const full=f.makeTemplateCards('dial',1,()=> 'full')[0];full.template.fill=true;p.fitImportedCanvas([full],1,2);assert.equal(full.w,344);assert.equal(full.h,172);assert.equal(full.x,0);assert.equal(full.y,0);
console.log('Native templates: responsive recipes, gradient color distribution, internal depth projection and full-canvas import adaptation passed');

const history=new (nativeLoad('CardEditHistory').CardEditHistory)(),editing=nativeFactory.makeTemplateCards('dial',1,()=> 'history')[0];history.reset(editing);editing.template.palette='cobalt';history.record(editing);assert.ok(history.canUndo(),'palette-only changes must enter undo history');assert.equal(history.undo().template.palette,'');assert.equal(history.redo().template.palette,'cobalt');editing.template.id='portrait';history.record(editing);assert.equal(history.undo().template.id,'dial');
console.log('Native templates: full-size editor gate and template-only undo/redo changes passed');

const paletteModel=nativeLoad('CompositionPalette'),combo=nativeLoad('CompositionCatalog').compositionDefinition('mix-modular').slots.map(slot=>{const c=nativeFactory.makeTemplateCards(slot.id,1,()=>String(++id),now)[0];c.groupId='legacy-face';return c;}),unrelated=nativeFactory.makeTemplateCards('standby',1,()=>String(++id),now)[0];unrelated.groupId=combo[0].groupId;unrelated.template.palette='cream';combo[1].template.palette='cream';
const peerCards=combo.concat([unrelated]),paletteHistory=new (nativeLoad('CardEditHistory').CardEditHistory)();paletteHistory.reset(combo[0],paletteModel.compositionPaletteState(combo[0],peerCards));
paletteModel.setCompositionPalette(combo[0],peerCards,'cobalt');paletteHistory.record(combo[0],'',paletteModel.compositionPaletteState(combo[0],peerCards));assert.ok(combo.every(c=>c.template.palette==='cobalt'));assert.equal(unrelated.template.palette,'cream');
peerCards[0]=paletteHistory.undo();paletteModel.restoreCompositionPalette(paletteHistory.paletteState(),peerCards);assert.deepEqual(peerCards.map(c=>c.template.palette),['','cream','','cream'],'undo restores exact per-role palettes including imported customization');
peerCards[0]=paletteHistory.redo();paletteModel.restoreCompositionPalette(paletteHistory.paletteState(),peerCards);assert.deepEqual(peerCards.map(c=>c.template.palette),['cobalt','cobalt','cobalt','cream']);
for(const c of peerCards.slice(0,3)){const model=nativeLoad('TemplateScene'),scene=model.cardTemplateScene(c,now);assert.deepEqual(Array.from(model.templateColors(c)),[scene.background,scene.ink,scene.accent]);}
console.log('PASS unified composition palettes: group switch, exact undo/redo of mixed previous palettes, matching swatches and legacy group isolation');

// Photo combinations preserve the whole source in square and wide layouts, including smart-color area.
for(const aspect of [1,2])for(const ratio of [.125,1,8]){
 const card=nativeFactory.makeTemplateCards('mix-memory',aspect,()=>String(++id),now)[0],photo=new (nativeLoad('CardSchema').CanvasElement)();photo.kind='image';photo.src='file:///photo.webp';photo.depthSourceAspect=ratio;card.elements=[photo];
 const scene=nativeLoad('TemplateScene').cardTemplateScene(card,now),image=scene.marks.find(m=>m.kind==='image');assert.equal(image.fit,'contain');assert.ok(image.x>=0&&image.y>=0&&image.x+image.w<=scene.width&&image.y+image.h<=scene.height);
 const width=ratio<1?8:64,height=ratio<1?64:64/ratio,rgba=new Uint8Array(width*height*4);for(let i=0;i<rgba.length;i+=4){rgba[i]=255;rgba[i+3]=255;}
 const raster=nativeLoad('CardColorDistribution').cardColorRaster(card,new Map([[photo.src,{width,height,rgba}]]),240),count=Array.from(raster.rgba).filter((v,i)=>i%4===0&&v===255&&raster.rgba[i+1]===0&&raster.rgba[i+2]===0).length;
 const expected=image.w*image.h/(scene.width*scene.height)*Math.min(ratio/(image.w/image.h),(image.w/image.h)/ratio),actual=count/(raster.width*raster.height);assert.ok(Math.abs(actual-expected)<.015,`contain image area ${aspect}/${ratio}: ${actual} vs ${expected}`);
 photo.depthEnabled=true;photo.depthForeground='file:///subject.png';photo.depthSourceAspect=ratio;assert.equal(nativeLoad('TemplateScene').cardTemplateScene(card,now).marks.find(m=>m.kind==='image').fit,'contain');
}
console.log('PASS photo combination fit: tall/square/wide sources in square and wide faces, complete image/subject and matching smart-color area');

// An atomic face is one undoable object, including auxiliary data and its adopted canvas background.
const atomic=nativeFactory.makeTemplateCards('mix-travel',1,()=> 'atomic-history',now)[0],atomicHistory=new (nativeLoad('CardEditHistory').CardEditHistory)();
const oldBg=nativeLoad('CardSchema').normalizeBackground({mode:'solid',color:'#FFFFFF',frameStyle:'dark',frameMaterial:'walnut'});
atomicHistory.reset(atomic,[],oldBg);const nested=nativeLoad('TemplateSources').cardCapabilities(atomic);assert.ok(nested.length>1);nested[1].title='新的目的地';atomic.template.palette='cobalt';atomic.template.fill=true;atomic.template.background='smart';
const smartBg={...oldBg,mode:'blend',color:'#001155',src:'file:///blend.webp'};atomicHistory.record(atomic,'',[],smartBg);
oldBg.color='#FF0000';smartBg.color='#00FF00';nested[1].title='后来修改';const originalAtomic=atomicHistory.undo();assert.notEqual(originalAtomic.template.sources[0].title,'新的目的地');assert.equal(atomicHistory.backgroundState().color,'#FFFFFF');assert.equal(atomicHistory.backgroundState().frameMaterial,'walnut');
const redoneAtomic=atomicHistory.redo();assert.equal(redoneAtomic.template.sources[0].title,'新的目的地');assert.equal(atomicHistory.backgroundState().mode,'blend');assert.equal(atomicHistory.backgroundState().color,'#001155');assert.equal(atomicHistory.backgroundState().frameStyle,'dark');
console.log('PASS atomic face undo: nested source snapshots, full-canvas palette/smart background and unchanged frame, detached from later mutations');

// Production portrait cards never consult host globals. Form/local asset mappings survive the scene boundary.
for (const aspect of [1, 2]) for (const petId of t.PET_TEMPLATE_IDS) {
 const card=f.makeTemplateCards(petId,aspect,()=>String(++id),now)[0];
 const zones=load('TemplateActions');
 const empty=r.cardTemplateScene(card,now);
 assert.equal(zones.petTemplateActionZone(card),null);
 assert.equal(empty.height,aspect===2?150:300);
 assert.ok(!empty.marks.some(m=>m.kind==='image'),'no fake URI in a missing-portrait scene');
 if (petId==='pet-battery') card.capability.percent=72;
 for (const src of ['file:///pet.png','memory://mappedPet']) {
  f.applyPetTemplatePortrait(card,src,()=>String(++id));
  const scene=r.cardTemplateScene(card,now), mark=scene.marks.find(m=>m.kind==='image');
  assert.equal(mark.src,src);assert.equal(mark.fit,'contain');
  const zone=zones.petTemplateActionZone(card);
  assert.equal(zone.operation,'petTemplateHop');
  assert.ok(zone.xPct>0&&zone.yPct>0&&zone.xPct+zone.wPct<100&&zone.yPct+zone.hPct<=100);
  assert.ok(zone.yPct>mark.y/scene.height*100,'clock-side transparent silhouette pixels do not consume taps');
  assert.ok(!scene.marks.some(m=>m.kind==='circle'),'no decorative ring or ground disc behind the stored pet portrait');
  if (petId==='pet-depth-clock') {
   const digits=scene.marks.find(m=>m.kind==='text'&&m.font==='digits');
   assert.equal(mark.layer,3,'pet silhouette is the foreground, not a side illustration');
   assert.ok(digits.layer<mark.layer && mark.x<digits.x+digits.w && mark.x+mark.w>digits.x);
   assert.ok(mark.y>=digits.y+digits.size*.4 && mark.y<=digits.y+digits.size*.65,
      'the silhouette crosses the lower numerals while leaving the upper digits clear');
   card.template.depth=false;
   assert.equal(r.cardTemplateScene(card,now).marks.find(m=>m.kind==='image').layer,3,
      'legacy photo depth flag must not disable the built-in pet layer');
   card.template.petForeground=false;
   const storedSelection=snap.cardStorageShell(card);
   assert.equal(t.copyCardTemplate(storedSelection.template).petForeground,false);
   const doc=s.defaultState();doc.cards=[{...card,elements:[]}];
   assert.equal(p.readPackage(JSON.stringify(p.packageScene(JSON.stringify(doc),''))).state.cards[0].template.petForeground,false);
   const frontTime=r.cardTemplateScene(card,now).marks;
   assert.equal(frontTime.find(m=>m.kind==='image').layer,1);
   assert.equal(frontTime.find(m=>m.kind==='text'&&m.font==='digits').layer,2);
   card.template.petForeground=undefined;
  }
  for (const m of scene.marks) {
   if (m.kind==='arc') assert.ok(m.x-m.r>=0&&m.x+m.r<=scene.width&&m.y-m.r>=0&&m.y+m.r<=scene.height);
   else assert.ok(m.x>=0&&m.y>=0&&(m.kind==='line'?m.w:m.x+m.w)<=scene.width&&(m.kind==='line'?m.h:m.y+m.h)<=scene.height,petId+' fits '+aspect);
  }
 }
 const values=()=>r.cardTemplateScene(card,now).marks.filter(m=>m.kind==='text').map(m=>m.text);
 if (petId==='pet-battery') {
  card.capability.percent=-1;
  assert.ok(values().includes('等待电量'));
  for (const n of [0,1,100]) {card.capability.percent=n;assert.ok(values().some(value=>value.includes(n+'%')));}
 } else if (petId==='pet-countdown') {
  assert.ok(values().includes('还没设日期'));
  card.capability.title='小贴生日';
  for (const [day,label] of [['2026-10-31','就是昨天'],['2026-11-01','就是今天'],['2026-11-02','明天就到']]) {
   card.capability.date=day;assert.ok(values().includes(label));assert.ok(values().includes('小贴生日'));
  }
 }
}
const performance=load('PetTemplatePerformance');
const poses=['peek','cheer','lookback'].map(pose=>({pose,src:'memory://'+pose}));
for (const aspect of [1,2]) {
 const battery=f.makeTemplateCards('pet-battery',aspect,()=> 'battery-actor',now)[0];
 f.applyPetTemplatePortrait(battery,'memory://normal',()=> 'base-battery');
 f.applyPetPoseAssets(battery,poses,()=>String(++id));
 const batteryGeometry=load('BatteryPresentation'),actions=load('TemplateActions');
 for (const percent of [-1,0,1,25,50,72,99,100,Infinity]) {
  battery.capability.percent=percent;
  const scene=r.cardTemplateScene(battery,now), ring=scene.marks.filter(m=>m.kind==='arc');
  const actor=scene.marks.find(m=>m.kind==='image'), zone=actions.petTemplateActionZone(battery,now);
  const hasLevel=Number.isFinite(percent)&&percent>=0;
  assert.equal(ring.length,2,'the only groove is the 288° capability arc, with a recessed edge');
  const ribbons=scene.marks.filter(m=>m.kind==='path');
  assert.equal(ribbons.length,hasLevel&&percent>0?(percent>3?3:2):0);
  if(ribbons.length){
   assert.ok(ribbons[0].path.endsWith(' Z'));
   assert.equal(ribbons[0].sweep,288*percent/100);
   assert.ok(batteryGeometry.batteryRibbonWidth(ribbons[0].sweep,ribbons[0].sweep,ribbons[0].w,ribbons[0].h)>ribbons[0].w);
  }
  assert.equal(ring[0].sweep,288);
  assert.ok(aspect===1?(2*ring[1].r+ring[0].stroke)/scene.width>.78:(2*ring[1].r+ring[0].stroke)/scene.height>.72);
  if(aspect===2)assert.ok(ring[1].x>scene.width/2,'wide card keeps the left side for the status');
  const value=scene.marks.find(m=>m.font==='digits');
  assert.equal(value.text,hasLevel?percent+'%':'—');
  assert.ok(value.y>ring[1].y+ring[1].r*.54&&value.y<ring[1].y+ring[1].r*.98,'the percentage lives in the bottom opening');
  assert.equal(value.x+value.w/2,ring[1].x);
  assert.ok(!scene.marks.some(m=>m.kind==='circle'));
  if(!hasLevel){assert.equal(actor,undefined);assert.equal(zone,null);continue;}
  const dial=ring[1], diameter=dial.r/.44, path=batteryGeometry.batteryRingPath(diameter,percent);
  const [px,py]=percent===0
   ? batteryGeometry.batteryRingPath(diameter,100).split(' ').slice(1,3).map(Number)
   : path.split(' ').slice(-2).map(Number);
  assert.ok(Math.abs(actor.x+actor.w/2-px-dial.x+diameter/2)<.001);
  assert.ok(Math.abs(actor.y+actor.h/2-py-dial.y+diameter/2)<.001);
  assert.equal(actor.src,'memory://normal');
  const nx=(actor.x+actor.w/2)/scene.width*100,ny=(actor.y+actor.h/2)/scene.height*100;
  assert.ok(nx>zone.xPct&&nx<zone.xPct+zone.wPct&&ny>zone.yPct&&ny<zone.yPct+zone.hPct);
 }
 function assertLockup(scene,src,reading,line) {
  const actor=scene.marks.find(m=>m.kind==='image');
  const numeral=scene.marks.find(m=>m.font==='digits');
  assert.equal(actor.src,src);
  assert.equal(numeral.text,reading);
  assert.ok(numeral.size >= 80 && actor.w >= 130);
  assert.ok(numeral.layer>actor.layer&&numeral.x+numeral.w>actor.x&&actor.x+actor.w>numeral.x);
  assert.ok(numeral.x>actor.x+actor.w*.68,'portrait center stays clear');
  assert.ok(scene.marks.some(m=>m.text===line));
  assert.ok(scene.marks.every(m=>m.kind==='image'||m.kind==='text'));
 }
 const countdown=f.makeTemplateCards('pet-countdown',aspect,()=> 'count-actor',now)[0];
 f.applyPetTemplatePortrait(countdown,'memory://normal',()=> 'base-count');
 f.applyPetPoseAssets(countdown,poses,()=>String(++id));
 const state=s.defaultState();state.cards=[countdown];
 for(const [date,pose,reading,line] of [['2026-10-28','lookback','4','天前'],['2026-11-01','cheer','0','就是今天'],['2026-11-05','peek','4','天后']]) {
  countdown.capability.date=date;
  const pack=p.packageScene(JSON.stringify(state),'');
  const expectedIndex=pack.state.cards[0].elements.findIndex(el=>el.src==='memory://'+pose);
  for(const [index,el] of pack.state.cards[0].elements.entries()){
   el.src='asset://'+index;
   pack.assets.push({key:el.src,extension:'.png',data:''});
  }
  const reopened=p.readPackage(JSON.stringify(pack)).state;
  assert.equal(performance.petPoseSource(reopened.cards[0].elements,pose),'asset://'+expectedIndex);
  for(const el of reopened.cards[0].elements)el.src=el.src.replace('asset://','file:///imported/');
  const remapped=p.importedCards(reopened,()=>String(++id))[0];
  assert.equal(remapped.capability.date,undefined,'shared template omits the sender’s date');
  remapped.capability.date=date;
  const scene=r.cardTemplateScene(remapped,now);
  assertLockup(scene,'file:///imported/'+expectedIndex,reading,line);
 }
}
const followers=load('PetAppearanceProjection'), art=new followers.PetAppearanceArtwork();
const widgetCostume='star-puff_taro-milk_felt_bunny_none';
art.portrait='file:///'+performance.petPortraitFileName(widgetCostume,'rest');
assert.equal(art.portrait,'file:///pet_portrait_v9_'+widgetCostume+'.png');
assert.equal(performance.petPortraitFileName(widgetCostume,'cheer'),'pet_portrait_v9_cheer_'+widgetCostume+'.png');
art.poses=poses.concat([{pose:'sleep',src:'memory://sleep'}]);
const profileA='file:///pet_portrait_v2_cloud-bunny_cream-apricot_clay_none_none.png';
for (const name of t.PET_TEMPLATE_IDS) {
 const original=f.makeTemplateCards(name,1,()=>name,now)[0];
 f.applyPetTemplatePortrait(original,name==='pet-depth-clock'?profileA.replace('_v2_','_'):profileA,()=>name+'-portrait');
 original.template.petAppearance=undefined; // installed by an older release
 assert.equal(followers.followsPetSpace(original),true);
 const before=JSON.stringify(original);
 const projected=followers.projectPetCard(original,art);
 assert.equal(JSON.stringify(original),before,'projection never rewrites the authored card');
 assert.equal(projected.elements[0].id,original.elements[0].id);
 assert.equal(projected.elements[0].src,art.portrait);
 assert.equal(followers.followsPetSpace(projected),true,'new portrait filenames keep legacy cards connected to Pet Space');
 assert.equal(followers.projectPetCard(projected,art),projected,'unchanged appearance keeps render identity');
 if(name==='pet-countdown')assert.equal(performance.petPoseSource(projected.elements,'lookback'),'memory://lookback');

 followers.usePetPhoto(projected);
 projected.elements[0].src='file:///my-photo.png';
 const restored=s.normalizeState({...s.defaultState(),cards:[projected]}).cards[0];
 assert.equal(restored.template.petAppearance,'photo');
 assert.equal(followers.projectPetCard(restored,art),restored);
 restored.template.petAppearance=undefined;
 assert.equal(followers.followsPetSpace(restored),false,'legacy custom photographs must not be inferred as live portraits');
 restored.template.petAppearance='space';
 assert.equal(followers.projectPetCard(restored,art).elements[0].src,art.portrait);
}
const portraitAt = (card,tick) => r.cardTemplateScene(card,tick).marks.find(mark=>mark.kind==='image')?.src;
const V5Battery = followers.projectPetCard(f.makeTemplateCards('pet-battery',1,()=> 'faces-battery',now)[0],art);
for (const [state,face] of [
 [{percent:16},'sleep'], [{percent:95,charging:true},'cheer'], [{percent:100,chargeState:'full'},'lookback'],
 [{percent:16,refreshState:'failed'},'rest'], [{percent:55},'rest']
]) {
 V5Battery.capability = {k:'battery',...state};
 assert.equal(portraitAt(V5Battery,now),face==='rest'?art.portrait:'memory://'+face);
}
const V5Clock = followers.projectPetCard(f.makeTemplateCards('pet-depth-clock',1,()=> 'faces-clock',now)[0],art);
assert.equal(portraitAt(V5Clock,new Date(2026,10,1,23,30).getTime()),'memory://sleep');
V5Clock.elements[0].depthEnabled=true; V5Clock.elements[0].depthForeground='memory://cutout';
assert.equal(portraitAt(V5Clock,new Date(2026,10,1,23,30).getTime()),'memory://cutout','custom depth foreground wins');
const ordinary=f.makeTemplateCards('dial',1,()=> 'ordinary',now)[0],unchanged=s.defaultState();unchanged.cards=[ordinary];
assert.equal(followers.projectPetState(unchanged,art),unchanged);
console.log('PASS live Pet Space appearance: all three templates, legacy portrait migration, per-card photos, no source writes');
const rail=load('PetTimetableScene'), zoneModel=load('TemplateActions');
const CourseTick=(hm)=>Date.parse('2026-12-01T'+hm+':00+08:00');
const timetable={k:'timetable',semester:'2026-08-31',courses:[
 {id:'a',name:'信息设计',day:2,start:'09:00',end:'10:15',room:'设计楼 B204',firstWeek:1,lastWeek:20,parity:0},
 {id:'b',name:'人工智能与交互设计研究',day:2,start:'10:35',end:'11:50',room:'设计楼 B107',firstWeek:1,lastWeek:20,parity:0},
 {id:'c',name:'交互原型',day:3,start:'09:30',end:'10:45',room:'实验楼 A103',firstWeek:1,lastWeek:20,parity:0}
]};
for(const aspect of [1,2]){
 const card=f.makeTemplateCards('pet-timetable',aspect,()=> 'course-pet',now)[0];
 f.applyPetTemplatePortrait(card,'memory://profile',()=> 'profile');
 f.applyPetPoseAssets(card,[{pose:'cheer',src:'memory://cheer'},{pose:'sleep',src:'memory://sleep'}],()=> 'pose');
 assert.ok(r.cardTemplateScene(card,CourseTick('09:42')).marks.some(mark=>mark.text==='还没导入课表'));
 card.capability=JSON.parse(JSON.stringify(timetable));
 for(const [time,phase,title,rear,pose] of [
  ['08:45','下一节','信息设计','人工智能与交互设计研究','cheer'],
  ['09:42','本节','信息设计','人工智能与交互设计研究','profile'],
  ['10:27','下一节','人工智能与交互设计研究','','cheer'],
  ['17:10','明日第一节','交互原型','','sleep']
 ]){
  const tick=CourseTick(time),scene=r.cardTemplateScene(card,tick),names=scene.marks.map(m=>m.text);
  assert.ok(names.includes(phase)&&names.includes(title),time+':'+names.join('|'));
  if(rear) assert.ok(names.includes(rear));
  assert.equal(scene.marks.filter(m=>m.kind==='rect'&&m.r>0).length,rear?2:1,'rear ticket needs a subsequent lesson');
  assert.ok(!names.some(n=>n.includes('分钟')));
  const mark=scene.marks.find(m=>m.kind==='image'),zone=zoneModel.petTemplateActionZone(card,tick);
  assert.equal(mark.src,'memory://'+pose);
  const x=(mark.x+mark.w/2)/scene.width*100;
  assert.ok(x>zone.xPct&&x<zone.xPct+zone.wPct);
 }
 const holiday=CourseTick('09:42')+3*86400000;
 assert.ok(r.cardTemplateScene(card,holiday).marks.some(m=>m.text==='今天无课'));
 card.capability.courseChanges=[{id:'move',courseId:'a',date:'2026-12-01',targetDate:'2026-12-01',start:'14:00',end:'15:00',room:'调课教室'}];
 assert.equal(rail.petLessonPosition(card.capability,CourseTick('09:42'),aspect===2).lesson.title,timetable.courses[1].name);
 assert.ok(r.cardTemplateScene(card,CourseTick('14:10')).marks.some(m=>m.text==='调课教室'));
 const backgrounds=new Set();
 for(const p of ['', 'cream','cobalt','ink']){
  card.template.palette=p;const scene=r.cardTemplateScene(card,CourseTick('14:10'));backgrounds.add(scene.background);
  assert.equal(s.normalizeState({...s.defaultState(),cards:[card]}).cards[0].template.palette,p);
  function luminance(hex){
   return [1,3,5].map(i=>parseInt(hex.slice(i,i+2),16)/255)
     .map(c=>c<=.04045?c/12.92:((c+.055)/1.055)**2.4)
     .reduce((v,c,i)=>v+c*[.2126,.7152,.0722][i],0);
  }
  for(const paper of scene.marks.filter(m=>m.kind==='rect'&&m.r>0).map(m=>m.color)){
   const [a,b]=[luminance(paper),luminance(scene.ink)].sort((a,b)=>b-a);
   assert.ok((a+.05)/(b+.05)>=4.5,paper+' / '+scene.ink);
  }
 }
 assert.equal(backgrounds.size,4);
}
console.log('PASS pet timetable: shared effective lessons, ticket layout/hit box, course phases, four palettes and contrast');
console.log('PASS pet scenes: both aspect ratios, missing/local/Form assets, unknown/zero/full battery and local calendar days.');

for (const aspect of [1, 2]) {
 const card=f.makeTemplateCards('pet-weather',aspect,()=> 'weather',now)[0];
 assert.ok(r.cardTemplateScene(card,now).marks.some(m=>m.text==='—'));
 const cases=[['晴',11,'sunny'],['多云',9,'cloudy'],['小雨',6,'rain'],['小雪',-2,'snow']];
 card.capability.weatherSnapshot={city:'杭州',condition:'晴',celsius:11,observedAt:now,forecast:
  cases.map(([condition,celsius],i)=>({at:now+i*3600000,condition,celsius}))};
 for(const [[condition,celsius,art],i] of cases.map((entry,i)=>[entry,i])){
  const scene=r.cardTemplateScene(card,now+i*3600000);
  assert.ok(scene.marks.some(m=>m.src==='fridge-weather:'+art));
  assert.ok(scene.marks.some(m=>m.text===String(celsius).replace('-','−')+'°'));
  assert.equal(scene.marks.some(m=>m.text==='杭州'),aspect===2);
  assert.equal(scene.marks.some(m=>m.text===condition),aspect===2);
 }
}
console.log('PASS approved pet weather: provider forecast transitions, four icon assets, sign, city/condition by aspect.');

// The approved album layouts read the same cover/metadata; rotation swaps only the active source.
const px=new Uint8Array(8*8*4);
for(let y=0;y<8;y++)for(let x=0;x<8;x++){
 const i=(y*8+x)*4;px[i]=y===0?255:0;px[i+1]=x===7?255:0;px[i+2]=y===7?255:0;px[i+3]=255;
}
const edges=Array.from(load('AlbumEdges').sampleAlbumEdges(px,8,8));
assert.equal(edges.length,16);
assert.equal(edges[0],'#ff0000');
assert.equal(edges[5],'#00ff00');
assert.equal(edges[8],'#0000ff');
assert.equal(edges[13],'#000000');
for(const template of approvedIds){
 for(const aspect of [1,2]){
  const c=f.makeTemplateCards(template,aspect,()=>template,now)[0];
  c.capability={k:'album',albumCover:'file:///first.webp',albumBackground:'file:///wash.webp',title:'Ray of Light',artist:'Madonna',readingTint:'#5f8570',albumEdges:edges};
  const scene=r.cardTemplateScene(c,now);
  const cover=scene.marks.find(m=>m.src===c.capability.albumCover);
  assert.equal(cover.fit,'contain');
  assert.equal(scene.height,aspect===2?150:300);
  assert.ok(scene.marks.some(m=>m.text==='Ray of Light'));
  assert.ok(scene.marks.some(m=>m.text==='Madonna'));
  assert.equal(cover.angle,template==='album-ink'?0:-7);
  assert.deepEqual(Array.from(s.normalizeCapability(c.capability).albumEdges),edges);
 }
}
console.log('PASS two approved album scenes: aspect availability, untouched cover geometry, metadata and cover sampling.');

for (const aspect of [1,2]) {
 const c=f.makeTemplateCards('pet-depth-clock',aspect,()=> 'room-clock',now)[0];
 assert.ok(followers.followsPetClockRoom(c),'new depth clock follows the current space');
 const prior={backdrop:'file:///old-room.png',foreground:'file:///old-actor.png'};
 followers.setPetClockRoomAssets(c,prior);
 const current=new followers.PetAppearanceArtwork();
 current.roomSquare={backdrop:'file:///day-square.png',foreground:'file:///actor-square.png'};
 current.roomWide={backdrop:'file:///night-wide.png',foreground:'file:///actor-wide.png'};
 const saved=JSON.stringify(c);
 const projected=followers.projectPetCard(c,current);
 const expected=aspect===2?current.roomWide:current.roomSquare;
 assert.equal(JSON.stringify(c),saved,'live room projection does not mutate persisted works');
 assert.equal(followers.projectPetCard(projected,current),projected);
 for (const front of [true,false]) for (const ink of ['', '#141820', '#BBBBBB']) {
  projected.template.petForeground=front;projected.ink=ink;
  const scene=r.cardTemplateScene(projected,now);
  const bg=scene.marks.find(m=>m.src===expected.backdrop);
  const fg=scene.marks.find(m=>m.src===expected.foreground);
  const time=scene.marks.find(m=>m.kind==='text'&&/^\d{2}:\d{2}$/.test(m.text));
  assert.equal(bg.layer,0);
  assert.equal(bg.fit,'cover-host');
  assert.equal(fg.layer,1);
  assert.equal(fg.fit,'cover-host','both environment passes use the same viewport geometry');
  assert.equal(time.layer,front?0:2);
  const copies=scene.marks.filter(m=>m.kind==='text'&&m.text===time.text);
  assert.equal(copies.length,1,'single clean time mark without hard horizontal clip seam');
  assert.equal(time.font,'sans-serif');
  assert.ok(time.shadowBlur>0);
  assert.ok(!scene.marks.some(m=>m.kind==='rect'),'bound time has no background plate');
  if(aspect===2) assert.ok(time.x+time.w>175,'wide time extends into the portrait zone');
 }
 const empty=new followers.PetAppearanceArtwork();
 assert.equal(followers.projectPetCard(c,empty),c,'failed room update keeps the last good pair');
 followers.usePetPhoto(projected);
 assert.ok(!followers.followsPetClockRoom(projected));
 assert.ok(!projected.elements.some(followers.isPetClockRoomElement));
}
console.log('PASS bound room clock: per-aspect live projection, last-good fallback, traditional digits and depth layers.');
