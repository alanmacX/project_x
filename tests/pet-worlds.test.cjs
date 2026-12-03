const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const ctx=vm.createContext({});
vm.runInContext(fs.readFileSync('previewer/shared-models.js','utf8'),ctx);
const ts=require('./helpers/typescript.cjs'),worldExports={};
vm.runInNewContext(ts.transpileModule(fs.readFileSync('entry/src/main/ets/model/PetWorld.ets','utf8'),{
 compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}
}).outputText,{exports:worldExports});
const {PET_WORLD_NODES,PET_WORLDS,petWorldNode,petWorldBackdrop,PET_WORLD_ALL,PET_WORLD_POWER,PET_OUTDOOR_FAR,petWorldLightFixtures,PET_BEACH_DEFAULT,PET_BEACH_CHEST,PET_BEACH_OPEN,BeachMotionTrack,beachLidHalfAngle,beachFlagOffset}=worldExports;
const motion=new BeachMotionTrack(400);
motion.retarget(false,100,false);
motion.retarget(true,200,true);
assert.equal(motion.sample(200),0);
assert.equal(motion.sample(400),.5);
const middle=motion.sample(430);
motion.retarget(false,430,true);
assert.equal(motion.sample(430),middle,'reversal starts from the visible frame, not a preset pose');
assert.ok(motion.sample(550)>0&&motion.sample(550)<middle);
assert.equal(motion.sample(850),0);
assert.equal(beachFlagOffset(1),0);
assert.ok(beachFlagOffset(0)<0&&beachLidHalfAngle(1)<beachLidHalfAngle(.5));
const {normalizePetProfile,petAppearanceKey}=ctx.FridgeCore.load('PetProfile');
const glb=fs.readFileSync('entry/src/main/resources/rawfile/pet3d/xiaotie_space.glb');
const len=glb.readUInt32LE(12), data=JSON.parse(glb.subarray(20,20+len).toString('utf8'));
assert.equal(normalizePetProfile({}).world,'room');
assert.equal(normalizePetProfile({world:'bad'}).world,'room');
assert.equal(normalizePetProfile({beachDecor:-1}).beachDecor,PET_WORLD_ALL);
const retained=normalizePetProfile(JSON.parse(JSON.stringify(normalizePetProfile({beachDecor:0,glasshouseDecor:PET_WORLD_POWER}))));
assert.equal(retained.beachDecor,0);
assert.equal(retained.glasshouseDecor,PET_WORLD_POWER);
assert.equal(normalizePetProfile({}).beachPlay,PET_BEACH_DEFAULT);
assert.equal(normalizePetProfile({beachPlay:255}).beachPlay,PET_BEACH_DEFAULT);
assert.equal(normalizePetProfile(JSON.parse(JSON.stringify({beachPlay:PET_BEACH_CHEST|PET_BEACH_OPEN}))).beachPlay,PET_BEACH_CHEST|PET_BEACH_OPEN);
assert.equal(petAppearanceKey(retained),petAppearanceKey(normalizePetProfile({})));
assert.equal(petAppearanceKey(normalizePetProfile({world:'glasshouse',roomLighting:'night'})),petAppearanceKey(normalizePetProfile({world:'beach'})),
  'a world choice does not invalidate the pet portraits used by widgets');
const stage=data.nodes.find(node=>node.name==='Room_Base');
const nodes=stage.children.map(index=>data.nodes[index]);
assert.deepEqual(nodes.map(node=>node.name),[...PET_WORLD_NODES,'Shadow_Pet']);
assert.ok(data.nodes.find(node=>node.name==='Pet_Rig'&&node.children.length>15));
const actual=(world,dark)=>nodes.find(node=>node.name===petWorldNode(world,dark));
for(const world of PET_WORLDS){
 assert.equal(normalizePetProfile({world}).world,world);
 assert.notEqual(petWorldBackdrop(world,false),petWorldBackdrop(world,true));
 if(world==='room')continue;
 for(const dark of [false,true]){
  const scene=actual(world,dark);
  const children=scene.children.map(i=>data.nodes[i]);
  const child=suffix=>children.find(node=>node.name===scene.name+'_'+suffix);
  assert.ok(child('Prop')&&child('Detail'));
  const fixtures=child('Lights').children.map(i=>data.nodes[i]);
  assert.equal(fixtures.length,world==='beach'?4:5);
  assert.ok(fixtures.every(node=>node.name.includes('_Fixture')&&data.meshes[node.mesh].primitives.length>0));
  assert.equal(Boolean(child('Glow')),dark);
  if(dark){
   const parts=data.meshes[child('Glow').mesh].primitives;
   assert.ok(parts.some(part=>data.materials[part.material].name.startsWith('Mat_PetWorldGlow_')));
   const pool=data.materials[parts.at(-1).material];
   assert.equal(pool.alphaMode,'BLEND');
   assert.equal(data.images[data.textures[pool.pbrMetallicRoughness.baseColorTexture.index].source].mimeType,'image/png');
  }
  if(world==='beach'){
   const cliffs=children.filter(node=>node.name.includes('_ScannedCliff'));
   assert.equal(cliffs.length,3);
   assert.equal(new Set(cliffs.map(node=>node.mesh)).size,1);
   assert.ok(child(dark?'DetailGlow':'PropShade'));
  }
  assert.ok(petWorldLightFixtures(world).every(i=>fixtures[i].translation[1]>0));
  const descendants=[scene];
  for(const parent of descendants)for(const i of parent.children??[])descendants.push(data.nodes[i]);
  for(const node of descendants)for(const part of data.meshes[node.mesh]?.primitives??[]){
   assert.ok(data.materials[part.material].extensions?.KHR_materials_unlit, 'actor lamps must not relight the set');
   if(part.attributes.COLOR_0!==undefined){
    const ca=data.accessors[part.attributes.COLOR_0];
    assert.equal(ca.componentType,5121);
    assert.equal(ca.normalized,true);
    assert.equal(ca.count,data.accessors[part.attributes.POSITION].count);
   }
  }
  const visibleParts=descendants.flatMap(node=>data.meshes[node.mesh]?.primitives??[]);
  const triangles=visibleParts.reduce((count,part)=>count+data.accessors[part.indices].count/3,0);
  if(world==='beach'){
   assert.ok(['Castle','CastleFlag','Chest','ChestLid'].every(group=>child(group)?.mesh!==undefined));
   assert.ok(child('Castle').translation[2]>1&&child('Chest').translation[2]>1);
   assert.ok(child('ChestLid').translation[2]<child('Chest').translation[2],'hinge is on the back edge');
   assert.ok(child('CastleFlag').translation[1]>child('Castle').translation[1],'flag uses an independent mast pivot');
   assert.ok(visibleParts.length<=19&&triangles<12_000,'extra props stay within the smaller beach draw budget');
  }else{
   assert.ok(visibleParts.length<=16,'opaque greenery stays batched');
  }
  const mesh=data.meshes[scene.mesh];
  const ground=mesh.primitives[0];
  const plane=data.accessors[ground.attributes.POSITION];
  assert.equal(data.accessors[ground.indices].count,world==='beach'?150:120,
    'wide outer terrain keeps the dense central UV patches');
  const horizon=world==='beach'?ground:mesh.primitives.at(-1);
  if(world==='glasshouse'){
   const fade=data.materials[horizon.material];
   assert.equal(fade.alphaMode,'BLEND');
   assert.ok(data.accessors[horizon.attributes.COLOR_0].normalized);
  }
  assert.ok(plane.min[0] < -PET_OUTDOOR_FAR*1.6 && plane.max[0] > PET_OUTDOOR_FAR*1.6);
  assert.ok(data.accessors[horizon.attributes.POSITION].min[2] < -PET_OUTDOOR_FAR*1.6 && plane.max[2]>=12);
  const bake=data.materials[ground.material];
  const texture=data.textures[bake.pbrMetallicRoughness.baseColorTexture.index];
  assert.equal(data.samplers[texture.sampler].minFilter,9987);
  const bakedImage=data.images[texture.source];
  assert.equal(bakedImage.mimeType,'image/jpeg');
  const view=data.bufferViews[bakedImage.bufferView];
  const jpeg=glb.subarray(28+len+view.byteOffset,28+len+view.byteOffset+view.byteLength);
  assert.deepEqual([...jpeg.subarray(0,2)],[255,216]);
  assert.deepEqual([...jpeg.subarray(-2)],[255,217]);
  for(const part of mesh.primitives){
   const {POSITION,NORMAL,TEXCOORD_0}=part.attributes;
   const positions=data.accessors[POSITION], indices=data.accessors[part.indices];
   assert.ok(positions.count>0&&positions.count===data.accessors[NORMAL].count&&positions.count===data.accessors[TEXCOORD_0].count);
   assert.ok(indices.count%3===0&&indices.max[0]<positions.count&&indices.componentType===5123);
   assert.ok(data.bufferViews[positions.bufferView].byteOffset+positions.count*12<=data.buffers[0].byteLength);
  }

 }
}
assert.ok(glb.length-data.extras.petWorldSource.size<3_250_000,'four textured variants and shared scan stay within the asset budget');
const skies=['beach','glasshouse'].flatMap(world=>['day','night'].map(
 mode=>fs.readFileSync(`entry/src/main/resources/rawfile/pet3d/sky_${world}_${mode}.jpg`)));
assert.ok(skies.every(image=>image[0]===255&&image[1]===216));
assert.ok(skies.reduce((size,image)=>size+image.length,0)<50_000,'static backgrounds remain small');
console.log('PASS pet worlds: classic fallback, profile isolation, continuous ground, four mipmapped light bakes, independent fixtures and reusable cliff geometry');
