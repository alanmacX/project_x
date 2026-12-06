const fs=require('node:fs'),vm=require('node:vm'),path=require('node:path'),ts=require('typescript'),assert=require('node:assert/strict');
const cache=new Map(),base=path.resolve('entry/src/main/ets');let fileData='',diskFailure=false;
const fakeFs={accessSync:()=>!!fileData,readTextSync:()=>fileData};
function load(file){file=path.resolve(file);if(cache.has(file))return cache.get(file);const exports={};cache.set(file,exports);const require=p=>{
 if(p==='@kit.CoreFileKit')return {fileIo:fakeFs};
 if(p.endsWith('MaterialAssets'))return {writeMaterialFile:(_,value)=>{if(diskFailure)throw Error('disk full');fileData=value;}};
 return load(path.resolve(path.dirname(file),p)+'.ets');
};vm.runInNewContext(ts.transpileModule(fs.readFileSync(file,'utf8'),{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,{exports,require});return exports;}
const model=n=>load(path.join(base,'model',n+'.ets'));
const {SpaceCollection,collectableCard}=model('SpaceCollection');
const {FridgeState,FridgeCard,normalizeState}=model('CardSchema'),{storageSnapshot}=model('StorageSnapshot'),{CanvasEditHistory,canvasEditSnapshot}=model('CanvasEditHistory');
const {packageScene,readPackage}=model('TemplatePackage');
const state=new FridgeState(),card=new FridgeCard();card.id='original';card.memento='背面：和你一起的那天';state.fridge='space';state.cards=[card];
assert.equal(normalizeState(JSON.parse(storageSnapshot(state))).cards[0].memento,card.memento);assert.equal(normalizeState(JSON.parse(storageSnapshot(state))).fridge,'space');
const pkg=readPackage(JSON.stringify(packageScene(storageSnapshot(state),'')));assert.equal(pkg.state.cards[0].memento,card.memento);assert.equal(pkg.state.fridge,'space');
const legacy=new FridgeState();legacy.cards=[new FridgeCard()];legacy.cards[0].id='legacy';assert.equal(normalizeState(JSON.parse(storageSnapshot(legacy))).cards[0].memento,undefined);assert.equal(normalizeState(legacy).fridge,'board');
const history=new CanvasEditHistory(),before=canvasEditSnapshot(state);card.memento='新的留言';history.record(before,state);history.restore(state,false);assert.equal(state.cards[0].memento,'背面：和你一起的那天');history.restore(state,true);assert.equal(state.cards[0].memento,'新的留言');
const library=new SpaceCollection();library.init({filesDir:'/local'});assert(library.save(card,'照片',1));assert(!library.save(card,'照片',1));const item=library.items[0];item.card.elements.push({id:'new',text:'edit'});assert.equal(card.elements.length,0);
const reopened=new SpaceCollection();reopened.init({filesDir:'/local'});assert.equal(reopened.items.length,1);assert.equal(reopened.items[0].card.memento,'新的留言');
const full=model('TemplateFactory').makeTemplateCards('flip',1,()=> 'full')[0];assert.equal(full.template.fill,true);const single=collectableCard(full,1);assert.equal(single.template.fill,false);assert.equal(full.template.fill,true);assert.equal(single.groupId,'');
const html=new FridgeCard();html.html={version:1,html:'<b>original</b>',previewElementId:'p'};html.subjectBorder=false;const copied=collectableCard(html,1);assert.equal(copied.html.html,html.html.html);assert.equal(copied.subjectBorder,false);copied.html.html='changed';assert.equal(html.html.html,'<b>original</b>');
const stored=fileData;diskFailure=true;assert.throws(()=>reopened.save(full,'翻页',1));assert.equal(reopened.items.length,1);assert.equal(fileData,stored);assert.throws(()=>reopened.remove(reopened.items[0].id));assert.equal(reopened.items.length,1);diskFailure=false;
reopened.remove(reopened.items[0].id);const empty=new SpaceCollection();empty.init({filesDir:'/local'});assert.equal(empty.items.length,0);assert.equal(card.memento,'新的留言');
fileData='{broken';assert.throws(()=>new SpaceCollection().init({filesDir:'/local'}));assert.equal(fileData,'{broken');
console.log('PASS space materials: legacy/space persistence, portable inscriptions, undo/redo, detached copies, deduplication, full-template release, HTML metadata, reload, removal, corrupt file and disk-full preservation');

(async()=>{
 const files=new Map(),descriptors=new Map(),paths=[];let nextFd=0,failWrite=false;
 const target='/local/material-library.json';
 const fileIo={
  OpenMode:{CREATE:1,READ_WRITE:2,TRUNC:4},
  async open(path){paths.push(path);files.set(path,'');const fd=++nextFd;descriptors.set(fd,path);return {fd};},
  async write(fd,value){await new Promise(resolve=>setImmediate(resolve));if(failWrite)throw Error('disk full');files.set(descriptors.get(fd),value);},
  async fsync(){},async close(file){descriptors.delete(file.fd);},
  async rename(from,to){if(!files.has(from))throw Error('missing staging file');files.set(to,files.get(from));files.delete(from);},
  async unlink(name){files.delete(name);},
  accessSync:name=>files.has(name),readText:async name=>files.get(name),
 };
 const assetsEnv={exports:{},require:name=>name==='@kit.CoreFileKit'?{fileIo}:name==='./AlbumRotation'?{albumLibrary:cap=>cap.albumItems}:name==='./CardSchema'?{ElementBox:class{}}:name==='./PetTemplatePerformance'?model('PetTemplatePerformance'):{}};
 const source=fs.readFileSync(path.join(base,'model/MaterialAssets.ets'),'utf8').replace(/^@Concurrent\s*$/gm,'');
 vm.runInNewContext(ts.transpileModule(source,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,assetsEnv);
 const assets=assetsEnv.exports,lib=new assets.MaterialAssets();
 assert.equal(await assets.readExistingMaterials('/local'),null,'reading the room never creates a missing material library');
 const item={id:'cover',cover:'file:///cover.jpg',background:'file:///sleeve.jpg',title:'Album',artist:'Artist',tint:'#FFFFFF'};
 assert.equal(lib.rememberAlbums({k:'album',albumItems:[item]},false),true);
 assert.equal(lib.rememberAlbums({k:'album',albumItems:[item]},false),false,'reopening an unchanged album does not enqueue a write');
 await Promise.all([assets.writeMaterialFileAsync(target,'[{"id":"a"}]'),assets.writeMaterialFileAsync(target,'[{"id":"b"}]')]);
 assert.equal(new Set(paths).size,2,'overlapping writers never share a staging file');
 assert.equal(JSON.stringify(await assets.readExistingMaterials('/local')),'[{"id":"b"}]');
 failWrite=true;await assert.rejects(assets.writeMaterialFileAsync(target,'[]'),/disk full/);
 assert.equal(files.get(target),'[{"id":"b"}]','a failed replacement leaves the last complete index intact');
 assert.equal(files.size,1);assert.equal(descriptors.size,0);
 failWrite=false;
 files.set(target,JSON.stringify([
   {id:'portrait',original:'file:///pet_portrait_v9_lookback_mochi-cat_clay.png'},
   {id:'room',original:'file:///pet_clock_bg_v8_room_d_s.png'},
   {id:'user',original:'file:///my-pet.png'},{id:'user2',original:'file:///second.png'}
 ]));
 const reopened=new assets.MaterialAssets();await reopened.init({filesDir:'/local'});
 assert.deepEqual(Array.from(reopened.items,item=>item.id),['user','user2'],'older generated files are hidden, user photos remain');
 await reopened.removeMany(['user','user2']);
 const again=new assets.MaterialAssets();await again.init({filesDir:'/local'});
 assert.equal(again.items.length,0,'batch removal survives reopening without deleting photo files');
 assert.equal(again.remember({src:'file:///my-pet.png',text:''},false),false,'an open canvas cannot re-add a removed photo');
 assert.equal(again.remember({src:'file:///imported.png',text:'pet-room-foreground'},false),false);
 console.log('PASS material index: read-only room lookup, no-op album recognition, independent staging and failed-write preservation.');
})().catch(error=>{console.error(error);process.exitCode=1;});
