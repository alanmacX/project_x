import { displaySync } from '@kit.ArkGraphics2D';

export class PetFlight {
  progress: number = 0;
  rigBlend: number = 0;
  roomVisible: boolean = false;
  roomScale: number = 0.001;
  roomLift: number = -0.22;
}

export type PetReaction = 'spin' | 'shy' | 'groove';
export type PetStageTarget = 'pet' | 'lamp' | 'vinyl' | 'plant' | 'frame' | 'room';

export function easePose(value: number): number {
  const u = Math.max(0, Math.min(1, value));
  return u * u * u * (10 + u * (-15 + 6 * u));
}

function wave(t: number, period: number): number {
  return Math.sin(2 * Math.PI * t / period);
}

function envelope(t: number, duration: number, attack: number, release: number): number {
  return easePose(t / attack) * easePose((duration - t) / release);
}

export function poseRotation(pitch: number, yaw: number, roll: number): number[] {
  const x = pitch / 2, y = yaw / 2, z = roll / 2;
  const a = Math.sin(x), b = Math.sin(y), c = Math.sin(z);
  const d = Math.cos(x), e = Math.cos(y), f = Math.cos(z);
  return [a*e*f+d*b*c, d*b*f-a*e*c, d*e*c-a*b*f, d*e*f+a*b*c];
}

class Tap<T> {
  readonly kind: T;
  readonly start: number;

  constructor(kind: T, start: number) {
    this.kind = kind;
    this.start = start;
  }
}

export class PetPose {
  x: number = 0;
  y: number = 0;
  pitch: number = 0;
  yaw: number = 0;
  roll: number = 0;
  blink: number = 1;
  blinkSkew: number = 0;
  stretch: number = 0;
  follow: number = 0;
  vinyl: number = 0;
  noteBob: number = 0;
  albumBob: number = 0;
  lamp: number = 0;
  plant: number = 0;
  record: number = 0;
}

export function petFlexHat(hat: string): string {
  if (hat==='sprout') return 'Hat_Sprout';
  if (hat==='halo') return 'Hat_Halo';
  if (hat==='bunny') return 'Hat_Bunny';
  if (hat==='ribbon') return 'Hat_Ribbon';
  return '';
}

export const PET_IDLE_NAMES: string[] = ['探窗', '点头', '偏头疑问', '左右瞧', '打盹', '双眨眼', '起跳落地',
  '小摇摆', '鞠躬', '哼拍子', '仰望', '左右回弹'];

// Local hull support samples from the lower silhouette of Body_Star.
const STAR_FOOT: number[] = [
  0.2304, -0.3588, -0.3287, 0.2304, -0.3588, 0.3287, 0.2655, -0.4210, -0.2660, 0.2655, -0.4210, 0.2660,
  0.2713, -0.4457, -0.2331, 0.2713, -0.4457, 0.2331, 0.2889, -0.4004, -0.2828, 0.2889, -0.4004, 0.2828,
  0.2951, -0.4752, -0.1838, 0.2951, -0.4752, 0.1838, 0.2981, -0.5123, -0.0718, 0.2981, -0.5123, 0.0718,
  0.2991, -0.4298, -0.2500, 0.2991, -0.4298, 0.2500, 0.3013, -0.4552, -0.2168, 0.3013, -0.4552, 0.2168,
  0.3130, -0.5182, -0.0364, 0.3130, -0.5182, 0.0364, 0.3167, -0.5196, -0.0182, 0.3167, -0.5196, 0.0182,
  0.3171, -0.5020, -0.1173, 0.3171, -0.5020, 0.1173, 0.3179, -0.5200, 0.0000, 0.3183, -0.4821, -0.1664,
  0.3183, -0.4821, 0.1664, 0.3276, -0.4606, -0.1991, 0.3276, -0.4606, 0.1991, 0.3281, -0.4333, -0.2325,
  0.3281, -0.4333, 0.2325, 0.3314, -0.5062, -0.0989, 0.3314, -0.5062, 0.0989, 0.3384, -0.4865, -0.1479,
  0.3384, -0.4865, 0.1479, 0.3429, -0.5090, -0.0798, 0.3429, -0.5090, 0.0798, 0.3501, -0.4627, -0.1802,
  0.3501, -0.4627, 0.1802, 0.3518, -0.5108, -0.0603, 0.3518, -0.5108, 0.0603, 0.3552, -0.4889, -0.1285,
  0.3552, -0.4889, 0.1285, 0.3581, -0.5120, -0.0404, 0.3581, -0.5120, 0.0404, 0.3618, -0.5125, -0.0203,
  0.3618, -0.5125, 0.0203, 0.3631, -0.5127, 0.0000, 0.3691, -0.4900, -0.1083, 0.3691, -0.4900, 0.1083,
  0.3843, -0.4611, -0.1392, 0.3843, -0.4611, 0.1392, 0.3884, -0.4899, -0.0661, 0.3884, -0.4899, 0.0661,
  0.3988, -0.4891, 0.0000
];

const PEBBLE_FOOT: number[] = [
  0.0000, -0.5200, 0.0000, 0.0000, -0.5125, 0.1509, 0.0000, -0.5059, 0.1990, 0.0000, -0.4840, 0.2889,
  0.0000, -0.4673, 0.3299, 0.0000, -0.4460, 0.3677, 0.0000, -0.4194, 0.4020, 0.0000, -0.3867, 0.4324,
  0.0000, -0.3483, 0.4586, 0.0556, -0.5125, 0.1425, 0.0733, -0.5059, 0.1878, 0.0896, -0.5125, 0.1278,
  0.1064, -0.4840, 0.2727, 0.1181, -0.5059, 0.1685, 0.1191, -0.5125, 0.1067, 0.1215, -0.4673, 0.3114,
  0.1355, -0.4460, 0.3471, 0.1481, -0.4194, 0.3794, 0.1517, -0.5125, 0.0655, 0.1593, -0.3867, 0.4081,
  0.1641, -0.5125, 0.0336, 0.1684, -0.5125, 0.0000, 0.1689, -0.3483, 0.4329, 0.1714, -0.4840, 0.2446,
  0.1933, -0.4966, 0.1733, 0.1958, -0.4673, 0.2793, 0.2182, -0.4460, 0.3113, 0.2279, -0.4840, 0.2043,
  0.2385, -0.4194, 0.3404, 0.2463, -0.4966, 0.1064, 0.2566, -0.3867, 0.3661, 0.2602, -0.4673, 0.2333,
  0.2666, -0.4966, 0.0545, 0.2721, -0.3483, 0.3883, 0.2734, -0.4966, 0.0000, 0.2900, -0.4460, 0.2600,
  0.2903, -0.4840, 0.1253, 0.3142, -0.4840, 0.0643, 0.3170, -0.4194, 0.2842, 0.3222, -0.4840, 0.0000,
  0.3315, -0.4673, 0.1431, 0.3410, -0.3867, 0.3057, 0.3587, -0.4673, 0.0734, 0.3617, -0.3483, 0.3243,
  0.3679, -0.4673, 0.0000, 0.3695, -0.4460, 0.1595, 0.3998, -0.4460, 0.0818, 0.4039, -0.4194, 0.1744,
  0.4101, -0.4460, 0.0000, 0.4345, -0.3867, 0.1876, 0.4371, -0.4194, 0.0894, 0.4483, -0.4194, 0.0000,
  0.4609, -0.3483, 0.1990, 0.4702, -0.3867, 0.0962, 0.4823, -0.3867, 0.0000, 0.4828, -0.3075, 0.2084,
  0.4987, -0.3483, 0.1020, 0.5115, -0.3483, 0.0000, 0.5224, -0.3075, 0.1069, 0.5359, -0.3075, 0.0000
];

// Keep the base of each form on or above the upper rug, even when tipping.
export function petGroundY(body: string, rotation: number[], desired: number, rug: boolean, wide: number = 1, tall: number = 1): number {
  const x = rotation[0], y = rotation[1], z = rotation[2], w = rotation[3];
  const a = 2*(x*y+z*w)*wide, b = (1-2*(x*x+z*z))*tall, c = 2*(y*z-x*w)*wide;
  let bottom = body==='Body_Orb' ? .52*Math.sqrt(a*a+b*b+c*c) : 0;
  if (body !== 'Body_Orb') {
    const hull=body==='Body_Star'?STAR_FOOT:PEBBLE_FOOT;
    const depth=body==='Body_Star'?-c:Math.abs(c);
    for (let i=0;i<hull.length;i+=3) {
      bottom=Math.max(bottom,Math.abs(a)*hull[i]-b*hull[i+1]+depth*hull[i+2]);
    }
    bottom += .004;
  }
  return Math.max(desired, bottom + (rug ? .030 : .002));
}

const IDLE_LENGTH: number[] = [3.55, 2.65, 3.05, 3.20, 3.75, 2.55, 3.00, 3.32, 2.85, 3.10, 3.18, 3.10];
const IDLE_BLEND: number = .68;
// Channels: lateral drift, lift, pitch, yaw, roll, eyelid closure, stretch, wink.
const IDLE_WEIGHTS: number[] = [5, 9, 1.2, 1.15, 1.5, .40, 1.3, .21];

function idleClip(kind: number, local: number, out: number[]): void {
  for (let i=0;i<8;i++) out[i]=0;
  if (kind<0) return;
  const u=Math.max(0,Math.min(1,local/IDLE_LENGTH[kind]));
  const rise=easePose((u+.075)/.27);
  const settle=easePose((u-.64)/.36);
  const lead=rise*(1-.72*settle);
  const arc=rise*(1-.82*settle);
  switch (kind) {
    case 0: // Turn toward the window, then come back far enough to meet the next motion.
      const glance=easePose((local-.21)/.38)*(1-easePose((u-.62)/.38));
      out[0]=-.125*lead; out[2]=-.18*arc; out[3]=-.36*lead-.27*glance;
      out[4]=-.15*lead; out[6]=.068*arc;
      break;
    case 1:
      const nod=envelope(local-.26,.72,.22,.35)+.55*envelope(local-1.09,.58,.16,.30);
      out[2]=.27*nod-.060*lead; out[4]=-.09*lead; out[6]=-.076*nod;
      break;
    case 2:
      out[0]=.07*lead; out[2]=-.11*arc; out[3]=.25*lead; out[4]=.31*lead;
      out[5]=.15*arc; out[6]=.075*arc; out[7]=.32*envelope(local-.56,1.05,.21,.45);
      break;
    case 3:
      out[3]=.38*arc*wave(local-.22,2.24); out[4]=-.10*arc*wave(local-.31,2.24); out[0]=.055*lead;
      break;
    case 4:
      out[2]=.175*lead+.035*wave(local,1.7)*arc;
      out[4]=.16*lead; out[5]=.91*rise*(1-settle); out[6]=-.079*arc+.017*arc*wave(local,1.25);
      break;
    case 5:
      out[2]=.08*arc; out[3]=.17*lead; out[7]=.63*envelope(local-1.37,.52,.12,.24);
      out[5]=.89*Math.max(envelope(local-.49,.28,.11,.12),envelope(local-.94,.27,.10,.12));
      break;
    case 6: {
      const load=envelope(local-.22,.79,.34,.22);
      const air=envelope(local-.79,.91,.34,.36);
      const land=envelope(local-1.60,.70,.20,.40);
      out[0]=.102*rise; out[1]=.243*air-.030*load-.022*land;
      out[6]=.12*air-.106*load-.128*land;
      out[2]=.21*load-.14*air+.16*land; out[4]=-.055*lead; out[5]=.45*land;
      break;
    }
    case 7:
      out[0]=.143*arc*wave(local,1.58); out[4]=.28*arc*wave(local-.09,1.58); out[3]=-.13*lead;
      out[1]=.043*arc*(1+wave(local,.79)); out[6]=.084*arc*wave(local-.13,.79);
      break;
    case 8:
      out[2]=.39*arc; out[0]=-.065*lead; out[5]=.67*arc; out[4]=-.08*lead; out[6]=-.069*arc;
      break;
    case 9:
      const step=envelope(local-.35,.63,.19,.28)+.77*envelope(local-1.13,.71,.23,.32);
      out[1]=.098*step; out[3]=-.135*lead; out[4]=.23*arc*wave(local-.12,1.58); out[6]=.088*step-.043*arc;
      break;
    case 10:
      out[1]=.063*arc; out[2]=-.29*lead; out[3]=.21*lead; out[4]=.09*lead; out[6]=.067*arc;
      break;
    case 11:
      out[0]=.15*arc*wave(local,1.83); out[3]=.25*arc*wave(local-.07,1.83);
      out[1]=.055*arc; out[4]=.12*lead; out[6]=.048*arc*wave(local,.91);
      break;
  }
}

export class PetPoseEngine {
  private sync: displaySync.DisplaySync | undefined;
  private previous: number = -1;
  private frameRate: number = 0;
  private lastDraw: number = -1;
  private time: number = 0;
  private springP: number = 0;
  private springV: number = 0;
  private springTarget: number = 0;
  private blinkAt: number = 3.5 + Math.random() * 2;
  private vinylAt: number = -Infinity;
  private nextVinyl: number = 11;
  private previousFallback: number = 0;
  private nextIdle: number = 1.25;
  private idlePhase: number = 0;
  private previousIdle: number = -1;
  private previousIdleStart: number = 0;
  private previousIdlePhase: number = 0;
  private currentIdlePose: number[] = [0,0,0,0,0,0,0,0];
  private outgoingIdlePose: number[] = [0,0,0,0,0,0,0,0];
  private probePose: number[] = [0,0,0,0,0,0,0,0];
  private probeAhead: number[] = [0,0,0,0,0,0,0,0];
  private idleWeight: number = 0;
  private lastIdleSample: number = -1;
  private delayedRoll: number = 0;
  private idleStart: number = -100;
  private idleOrder: number[] = [];
  private lastIdle: number = -1;
  private reactions: Tap<PetReaction>[] = [];
  private taps: Tap<PetStageTarget>[] = [];
  private sampledPose: PetPose = new PetPose();
  private sampledFlight: PetFlight = new PetFlight();

  start(draw: () => void): void {
    if (this.sync) return;
    const sync = displaySync.create();
    this.sync = sync;
    this.updateFrameRate();
    sync.on('frame', (info: displaySync.IntervalInfo): void => {
      if (this.sync !== sync) return;
      const restingOnHome = this.springP === 0 && this.springTarget === 0 && this.springV === 0;
      const minIntervalNs = restingOnHome ? 31000000 : 0;
      if (this.lastDraw >= 0 && minIntervalNs > 0 && (info.timestamp - this.lastDraw) < minIntervalNs) {
        return;
      }
      if (this.previous >= 0) {
        const elapsed = Math.max(0, (info.timestamp - this.previous) / 1e9);
        const dt = Math.min(0.025, elapsed);
        // Idle animation follows wall time; only the spring's integration step is clamped.
        this.time += elapsed;
        if (this.springV !== 0 || this.springP !== this.springTarget) {
          this.advanceSpring(dt);
          this.updateFrameRate();
        }
      }
      this.previous = info.timestamp;
      this.lastDraw = info.timestamp;
      draw();
    });
    sync.start();
  }

  pause(): void {
    const sync = this.sync;
    this.sync = undefined;
    this.frameRate = 0;
    this.previous = -1;
    this.lastDraw = -1;
    if (sync) {
      sync.stop();
      sync.off('frame');
    }
  }

  setOpen(open: boolean): void {
    // Changing direction changes the force, not the current position or velocity.
    this.springTarget = open ? 1 : 0;
    this.lastDraw = -1;
    this.updateFrameRate();
  }

  private updateFrameRate(): void {
    const sync = this.sync;
    const inFlight = this.springV !== 0 || this.springP !== this.springTarget;
    const rate = inFlight || this.springTarget === 1 ? 120 : 60;
    if (!sync || rate === this.frameRate) return;
    this.frameRate = rate;
    try {
      sync.setExpectedFrameRateRange({ expected: rate, min: rate === 120 ? 60 : 30, max: rate });
    } catch (_) {}
  }

  private advanceSpring(dt: number): void {
    const stiffness = 185;
    const damping = 24.5;
    const accel = stiffness * (this.springTarget - this.springP) - damping * this.springV;
    this.springV += accel * dt;
    this.springP += this.springV * dt;
    if (Math.abs(this.springTarget - this.springP) < 0.0008 && Math.abs(this.springV) < 0.002) {
      this.springP = this.springTarget;
      this.springV = 0;
    }
  }

  sampleFlight(): PetFlight {
    const f = this.sampledFlight;
    const p = Math.max(0, Math.min(1, this.springP));
    f.progress = p;
    f.rigBlend = p;
    f.roomVisible = p > 0.26;
    f.roomScale = .001; f.roomLift = -.22;
    if (f.roomVisible) {
      const u = Math.min(1, (p - 0.26) / 0.74);
      f.roomScale = Math.max(0.001, u);
      f.roomLift = -0.22 * (1 - u);
    }
    return f;
  }

  react(kind: PetReaction): void {
    if (this.reactions.length) return;
    this.reactions.push(new Tap<PetReaction>(kind, this.time));
  }

  tap(target: PetStageTarget): void {
    if (target === 'lamp' || target === 'vinyl' || target === 'plant') {
      if (this.taps.length >= 6) this.taps.shift();
      this.taps.push(new Tap<PetStageTarget>(target, this.time));
    }
    if (target === 'vinyl' && this.time - this.vinylAt >= 5.6) this.startVinyl();
  }

  private startVinyl(): void {
    this.vinylAt = this.time;
    this.nextVinyl = this.time + 11;
  }

  sampleFallback(showVinyl: boolean): PetPose {
    const now = Date.now();
    if (this.previousFallback > 0) this.time += Math.min(.21, (now - this.previousFallback) / 1000);
    this.previousFallback = now;
    return this.sample(showVinyl, true);
  }

  private matchIdle(t:number): void {
    if (!this.idleOrder.length) {
      for (let i=0;i<PET_IDLE_NAMES.length;i++) this.idleOrder.push(i);
      // Give the shortlist a small variation without letting randomness override pose match.
      for (let i=this.idleOrder.length-1;i>0;i--) {
        const j=Math.floor(Math.random()*(i+1)), old=this.idleOrder[i];
        this.idleOrder[i]=this.idleOrder[j]; this.idleOrder[j]=old;
      }
    }
    const step=.10;
    const past=t-this.idleStart+this.idlePhase;
    idleClip(this.lastIdle,past,this.outgoingIdlePose);
    idleClip(this.lastIdle,past+step,this.currentIdlePose);
    let best=0, phase=0, error=Infinity;
    for (let i=0;i<this.idleOrder.length;i++) {
      const kind=this.idleOrder[i];
      if (kind===this.lastIdle && this.idleOrder.length>1) continue;
      // Jumps must keep their full wind-up; double blinks keep their initial glance.
      const phases=kind===6||kind===5?1:3;
      for (let k=0;k<phases;k++) {
        const targetPhase=k*.14;
        idleClip(kind,targetPhase,this.probePose);
        idleClip(kind,targetPhase+step,this.probeAhead);
        let cost=i*.001+k*.0008;
        for (let channel=0;channel<8;channel++) {
          const distance=this.probePose[channel]-this.outgoingIdlePose[channel];
          const speed=(this.probeAhead[channel]-this.probePose[channel])-
            (this.currentIdlePose[channel]-this.outgoingIdlePose[channel]);
          cost+=IDLE_WEIGHTS[channel]*(distance*distance+2.6*speed*speed);
        }
        if (cost<error) { error=cost; best=i; phase=targetPhase; }
      }
    }
    this.previousIdle=this.lastIdle;
    this.previousIdleStart=this.idleStart;
    this.previousIdlePhase=this.idlePhase;
    this.lastIdle=this.idleOrder.splice(best,1)[0];
    this.idleStart=t;
    this.idlePhase=phase;
    this.nextIdle=t+IDLE_LENGTH[this.lastIdle]-phase-.26+Math.random()*.24;
  }

  private sampleIdle(p: PetPose, t: number, active: boolean): void {
    const dt=this.lastIdleSample<0?0:Math.max(0,Math.min(.21,t-this.lastIdleSample));
    this.lastIdleSample=t;
    const target=active?1:0;
    this.idleWeight+=(target-this.idleWeight)*(1-Math.exp(-dt*8));
    if (!active&&this.idleWeight<.004) {
      this.idleWeight=0; this.lastIdle=-1; this.previousIdle=-1; this.nextIdle=t+1.25;
      return;
    }
    if (active&&t>=this.nextIdle&&this.reactions.length===0) this.matchIdle(t);
    const age=t-this.idleStart;
    const mix=easePose(age/IDLE_BLEND);
    idleClip(this.lastIdle,age+this.idlePhase,this.currentIdlePose);
    if (mix<1) idleClip(this.previousIdle,t-this.previousIdleStart+this.previousIdlePhase,this.outgoingIdlePose);
    else for (let i=0;i<8;i++) this.outgoingIdlePose[i]=0;
    let reaction=0;
    if (this.reactions.length>0) reaction=envelope(t-this.reactions[0].start,1.35,.24,.43);
    const alpha=this.idleWeight*(1-.86*reaction)*(1-.25*p.vinyl);
    for (let i=0;i<8;i++) this.currentIdlePose[i]=alpha*
      (this.outgoingIdlePose[i]*(1-mix)+this.currentIdlePose[i]*mix);
    const motion=this.currentIdlePose;
    p.x+=motion[0]; p.y+=motion[1]; p.pitch+=motion[2]; p.yaw+=motion[3]; p.roll+=motion[4];
    p.blink*=1-motion[5];
    p.stretch+=motion[6];
    p.blinkSkew=motion[7];
  }

  sample(showVinyl: boolean, roomActive: boolean = false): PetPose {
    const t = this.time;
    const p = this.sampledPose;
    p.x = 0; p.pitch = 0; p.blink = 1; p.blinkSkew=0;
    p.stretch = .014*wave(t,3.6);
    p.vinyl = 0; p.noteBob = 0; p.albumBob = 0;
    p.lamp = 0; p.plant = 0; p.record = 0;
    p.y = 0.024 * (1 - Math.cos(2 * Math.PI * t / 3.6));
    p.yaw = 0.095 * wave(t, 6.4) + 0.04 * wave(t, 9.2 * Math.sqrt(2));
    p.roll = 0.045 * wave(t, 9.2) + 0.023 * wave(t, 6.4 * Math.sqrt(3));
    if (t >= this.blinkAt + 0.11) this.blinkAt = t + 3.5 + Math.random() * 1.89;
    p.blink -= 0.88 * envelope(t - this.blinkAt, 0.11, 0.055, 0.055);
    if (!showVinyl) {
      this.vinylAt = -Infinity;
      this.nextVinyl = t + 11;
    }
    if (showVinyl && t >= this.nextVinyl) this.startVinyl();
    const v = t - this.vinylAt;
    if (showVinyl && v >= 0 && v < 5.6) {
      p.vinyl = envelope(v, 5.6, 1.0, 1.15);
      const beat = wave(v, 1.45);
      p.noteBob = p.vinyl * (0.26 + 0.09 * beat);
      p.albumBob = p.vinyl * (0.18 + 0.045 * beat);
      p.x += 0.038 * p.vinyl * wave(v, 2.9);
      p.roll += 0.09 * p.vinyl * wave(v, 2.9);
      p.yaw += 0.11 * p.vinyl * wave(v, 2.9);
    }
    while (this.reactions.length && t - this.reactions[0].start >= 1.35) this.reactions.shift();
    const step=this.lastIdleSample<0 ? 0 : Math.min(.20,Math.max(0,t-this.lastIdleSample));
    this.sampleIdle(p, t, roomActive);
    for (const event of this.reactions) {
      const a = t - event.start;
      const w = envelope(a, 1.35, 0.22, 0.46);
      if (event.kind === 'spin') {
        // A full turn ends at the same orientation; the quintic makes both ends stationary.
        p.yaw += 2 * Math.PI * easePose(a / 1.35);
        p.y += 0.12 * w;
      } else if (event.kind === 'shy') {
        p.y -= 0.095 * w;
        p.pitch += 0.18 * w;
        p.yaw -= 0.21 * w;
        p.roll -= 0.135 * w;
      } else {
        p.roll += 0.19 * w * wave(a, 0.58);
        p.yaw += 0.17 * w * wave(a, 0.8);
        p.y += 0.07 * w * (0.5 + 0.5 * wave(a, 0.36));
      }
    }
    while (this.taps.length && t - this.taps[0].start >= .52) this.taps.shift();
    for (const event of this.taps) {
      const a = t - event.start;
      const w = envelope(a, 0.52, 0.055, 0.15) * Math.exp(-6 * a) * Math.cos(22 * a);
      if (event.kind === 'lamp') p.lamp += w;
      else if (event.kind === 'plant') p.plant += w;
      else p.record += w;
    }
    p.x = Math.max(-.23, Math.min(.22, p.x));
    p.blink = Math.max(.08, p.blink);
    this.delayedRoll+=(p.roll-this.delayedRoll)*(1-Math.exp(-step*13));
    p.follow=(this.delayedRoll-p.roll)*.72;
    p.stretch=Math.max(-.14,Math.min(.15,p.stretch));
    return p;
  }
}

// Return a cancellation callback for component teardown or interrupted transitions.
export function nextPetFrame(task: () => void): () => void {
  const sync = displaySync.create();
  let pending = true;
  const cancel = (): void => {
    if (!pending) return;
    pending = false;
    sync.stop();
    sync.off('frame');
  };
  sync.on('frame', (): void => {
    if (!pending) return;
    cancel();
    task();
  });
  sync.start();
  return cancel;
}
