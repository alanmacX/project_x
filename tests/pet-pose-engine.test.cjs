const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const ts = require('./helpers/typescript.cjs');
const exportsObject = {};
const deterministicMath = Object.create(Math);
let seed = 5209;
deterministicMath.random = () => ((seed = (Math.imul(seed,1664525)+1013904223)>>>0) / 2**32);
const faces = {};
vm.runInNewContext(ts.transpileModule(fs.readFileSync('entry/src/main/ets/model/PetFace.ets','utf8'),{
  compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}
}).outputText,{exports:faces});
const source = fs.readFileSync('entry/src/main/ets/model/PetPoseEngine.ets','utf8');
vm.runInNewContext(ts.transpileModule(source,{
  compilerOptions:{module:ts.ModuleKind.CommonJS,target:ts.ScriptTarget.ES2020}
}).outputText,{exports:exportsObject,Math:deterministicMath,require:()=>({})});
const { PetPoseEngine, PET_IDLE_NAMES, petGroundY, poseRotation } = exportsObject;
const engine = new PetPoseEngine();
const seen = new Set();
let previous = -1;
const channels = ['x','y','pitch','yaw','roll'];
let lastValues, lastVel;
let transitions = 0;
let worstBoundaryVelocityJump = 0;
let squash=0, stretch=0, wink=0, follow=0;
for (let frame = 0; frame < 4400; ++frame) {
  engine.time = frame / 60;
  const pose = engine.sample(true,true);
  assert.ok(Number.isFinite(pose.y) && pose.blink >= .08 && pose.blink <= 1);
  assert.ok(pose.x >= -.23 && pose.x <= .22);
  squash=Math.min(squash,pose.stretch);stretch=Math.max(stretch,pose.stretch);
  wink=Math.max(wink,pose.blinkSkew);follow=Math.max(follow,Math.abs(pose.follow));
  const values = channels.map(key=>pose[key]);
  const velocity = lastValues && values.map((value,i)=>(value-lastValues[i])*60);
  if (engine.lastIdle >= 0 && engine.lastIdle !== previous) {
    transitions++;
    if (lastVel) worstBoundaryVelocityJump=Math.max(worstBoundaryVelocityJump,...velocity.map((v,i)=>Math.abs(v-lastVel[i])));
    previous = engine.lastIdle;
    seen.add(previous);
  }
  lastValues=values;
  lastVel=velocity;
}
assert.equal(seen.size, 12);
assert.equal(PET_IDLE_NAMES.length, 12);
assert.ok(transitions >= 12);
assert.ok(squash<-.085&&stretch>.09&&wink>.4&&follow>.022);
assert.ok(worstBoundaryVelocityJump < .55,'pose velocity jumps at clip seams: '+worstBoundaryVelocityJump);

const expressions = new Set();
for (let frame=0; frame<4400; ++frame) {
  const idle = engine.sample(true,true);
  if (idle.faceAmount > .65) expressions.add(idle.face);
  engine.time += 1/60;
}
assert.ok(expressions.has('curious') && expressions.has('sleepy') && expressions.has('content'));
const rig = new faces.PetFaceRig();
for (const [mood,nodes] of [
  ['calm',[0,1]], ['joy',[2,3]], ['sleepy',[4,5]], ['surprised',[6,7]], ['content',[0,1]], ['curious',[0,1]]
]) {
  assert.equal(rig.sample(mood,1,1,0),true);
  assert.deepEqual(Array.from(rig.slots.flatMap((shape,i)=>shape.visible?[i]:[])),nodes);
  assert.equal(rig.sample(mood,1,1,0),false,'static face should not touch any rig nodes');
}
assert.ok(rig.slots[0].y > rig.slots[1].y,'curious should read asymmetrically without rolling the head');
rig.sample('curious',1,1,0,-.65);
assert.ok(rig.slots[0].y < rig.slots[1].y,'curiosity can swap which eye is leading');
rig.sample('calm',0,1,.92);
assert.ok(rig.slots[4].visible && rig.slots[1].visible,'one eye can close without the other');
rig.sample('joy',.43,1,0,.65);
assert.ok(rig.slots[2].visible && rig.slots[1].visible,'a grin starts in one eye');
rig.sample('joy',.9,1,0);
assert.ok(rig.slots[2].visible && rig.slots[3].visible);
rig.sample('surprised',1,1,0);
assert.ok(rig.slots[6].visible && rig.slots[7].visible && !rig.slots[0].visible,'surprise uses the round solid eyes, not the default pills');
const blinkEngine = new PetPoseEngine();
for (const side of [1,-1]) {
  blinkEngine.blinkAt=5;
  blinkEngine.blinkSide=side;
  blinkEngine.time=5.052;
  let eyes=blinkEngine.sample(false,false);
  const left=eyes.blink*(1-eyes.blinkSkew), right=eyes.blink;
  assert.ok(side*(right-left)>.25,'the leading eye closes first');
  blinkEngine.time=5.198;
  eyes=blinkEngine.sample(false,false);
  assert.ok(eyes.blink>.98 && Math.abs(eyes.blinkSkew)<.02,'the blink opens again');
}
const file = fs.readFileSync('entry/src/main/resources/rawfile/pet3d/xiaotie_space.glb');
const jsonSize = file.readUInt32LE(12);
const model = JSON.parse(file.subarray(20, 20 + jsonSize));
const children = model.nodes.find(n=>n.name==='Pet_Rig').children.map(i=>model.nodes[i].name);
assert.deepEqual(children.filter(n=>n.startsWith('Eye_')||n.startsWith('Face_')).sort(),Array.from(faces.PET_FACE_NODES).sort(),'only eye meshes should be mounted on the real rig');
for (const name of ['Body_Orb','Body_Pebble','Body_Star']) {
  const node = model.nodes.find(n => n.name === name);
  const attrs = model.meshes[node.mesh].primitives[0].attributes;
  const access = model.accessors[attrs.POSITION];
  const base = 28 + jsonSize + model.bufferViews[access.bufferView].byteOffset;
  const translation = node.translation ?? [0,0,0];
  const positions = new Float32Array(file.buffer,file.byteOffset + base,access.count*3);
  for (const pitch of [-.39,-.2,0,.2,.39]) {
    for (const roll of [-.32,0,.32]) {
      for (const yaw of [-1.4,-.58,0,.58,1.4]) {
        const q = poseRotation(pitch,yaw,roll);
        const [x,y,z,w] = q;
        const a=2*(x*y+z*w), b=1-2*(x*x+z*z), c=2*(y*z-x*w);
        for(const deformation of [-.14,0,.15]){
        const tall=1+deformation, wide=1-.48*deformation;
        const ground = petGroundY(name,q,.43,true,wide,tall);
        let lowest=Infinity;
        for (let i=0;i<positions.length;i+=3) {
          lowest=Math.min(lowest,ground + a*wide*(positions[i]+translation[0]) + b*tall*(positions[i+1]+translation[1]) + c*wide*(positions[i+2]+translation[2]));
        }
        assert.ok(lowest >= .027, name+' crosses top of rug at '+[pitch,yaw,roll]+': '+lowest);
        assert.ok(lowest < .10, name+' visibly floats at '+[pitch,yaw,roll]+': '+lowest);
        }
      }
    }
  }
}
