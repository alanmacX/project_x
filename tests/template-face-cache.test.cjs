const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');const ts=require('/Applications/DevEco-Studio.app/Contents/tools/hvigor/hvigor/node_modules/typescript');
const ctx=vm.createContext({});vm.runInContext(fs.readFileSync('previewer/shared-models.js','utf8'),ctx);const load=n=>ctx.FridgeCore.load(n),card=load('TemplateFactory').makeTemplateCards('portrait',1,()=> 'photo')[0],source=fs.readFileSync('entry/src/main/ets/views/TemplateFace.ets','utf8');let painted;const paintedLayers=[];
const methods=source.slice(source.indexOf('  private scene():'),source.indexOf('  @Builder\n  images('));
const fixture={exports:{},card,TemplateScene:load('TemplateScene').TemplateScene,cardTemplateScene:load('TemplateScene').cardTemplateScene,paintTemplate:(context,scene,_w,_h,layer)=>{painted=scene;paintedLayers.push(layer);}};
vm.runInNewContext(ts.transpileModule(`export class Fixture {card=card;tick=1793498880000;scaleFactor=1;cachedCard=null;cachedTick=-1;cachedScene=new TemplateScene();ready=true;base={};ink={};${methods}}`,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,fixture);
const face=new fixture.exports.Fixture();face.scene();card.template.palette='cobalt';face.sceneChanged();assert.equal(painted.background,'#2443A2','in-place prop updates must invalidate the scene cache before painting');
const photo=new (load('CardSchema').CanvasElement)();photo.kind='image';photo.src='file:///first.webp';card.elements=[photo];face.sceneChanged();assert.equal(face.photos(1)[0].src,'file:///first.webp');photo.src='file:///second.webp';face.sceneChanged();assert.equal(face.photos(1)[0].src,'file:///second.webp','same element object can receive a new user photo');
const frame=fs.readFileSync('entry/src/main/ets/views/CardFace.ets','utf8'),gallery=fs.readFileSync('entry/src/main/ets/views/CanvasGallery.ets','utf8'),page=fs.readFileSync('entry/src/main/ets/pages/Index.ets','utf8');assert.ok(frame.includes('if(this.offscreen){TemplateSnapshot('));assert.ok(gallery.includes('snapshot:true, offscreen:true'));assert.ok(page.includes('snapshot:true, offscreen:true, card: card, scaleFactor: 1, tick: this.shareTick'));
console.log('PASS template face cache: in-place palette/photo changes repaint; offscreen rendering is separate from live sync-load');

const baseMethods=page.slice(page.indexOf('  private layerBaseScale():'),page.indexOf('  @Builder\n  layerThumbnail('));const env={exports:{},card,FridgeCard:load('CardSchema').FridgeCard,ElementBox:load('CardSchema').ElementBox,cardStorageShell:load('CardViewSnapshot').cardStorageShell};vm.runInNewContext(ts.transpileModule(`export class Base {preview=card;${baseMethods}}`,{compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}}).outputText,env);const base=new env.exports.Base().layerBaseCard();assert.equal(base.capability.k,'clock');assert.equal(base.elements[0].src,'file:///second.webp','atomic template thumbnail must retain photo and data instead of showing an unconfigured default');

card.template.zoom=1;face.sceneChanged();const firstWidth=face.photoAt(1,0).w;card.template.zoom=.6;card.template.offsetX=.2;face.sceneChanged();assert.ok(Math.abs(face.photoAt(1,0).w/firstWidth-.6)<1e-8);assert.notEqual(face.photoAt(1,0).x,0);assert.match(source,/@State cachedScene:TemplateScene/,'live images consume an observed scene; a private cached mark leaves native position/size unchanged');
console.log('PASS same-source photo updates: native image binding reads current observed scene geometry, not retained ForEach marks');

face.inkReady=true;
paintedLayers.length=0;face.drawInk();
assert.deepEqual(paintedLayers,[2],'ink readiness does not paint the already-ready base again');
face.areaW=0;face.areaH=0;paintedLayers.length=0;
face.resized({width:card.w,height:card.h});
assert.deepEqual(paintedLayers,[],'the first nominal area does not duplicate the first Canvas paint');
face.resized({width:card.w+25,height:card.h});
face.resized({width:card.w,height:card.h});
assert.deepEqual(paintedLayers,[0,2,0,2],'real resizes repaint, including a return to nominal dimensions');
