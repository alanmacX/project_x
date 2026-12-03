export type PetWorld = 'room' | 'beach' | 'glasshouse';
export const PET_WORLDS: PetWorld[] = ['room','beach','glasshouse'];
export const PET_WORLD_LABELS: string[] = ['原来的房间','沙滩海边','林间温室'];
export const PET_WORLD_NODES: string[] = ['Room_Classic','Room_Beach_Day','Room_Beach_Night',
  'Room_Glasshouse_Day','Room_Glasshouse_Night'];
export function petWorldNode(id:PetWorld,night:boolean):string {
  return id==='room'?'Room_Classic':(id==='beach'?'Room_Beach_':'Room_Glasshouse_')+(night?'Night':'Day');
}
export function petWorldBackdrop(id:PetWorld,night:boolean):string {
  if(id==='beach')return night?'#202B43':'#F3E9D7';
  if(id==='glasshouse')return night?'#202C2D':'#E9EDDF';
  return night?'#171816':'#F6F3EB';
}

export const PET_WORLD_LIGHTS: number = 1;
export const PET_WORLD_POWER: number = 2;
export const PET_WORLD_PROP: number = 4;
export const PET_WORLD_DETAIL: number = 8;
export const PET_WORLD_ALL: number = 15;
export function normalizePetWorldDecor(flags?:number):number {
  return typeof flags==='number'&&flags>=0&&flags<=PET_WORLD_ALL&&Math.floor(flags)===flags?flags:PET_WORLD_ALL;
}
export function petWorldHas(flags:number,feature:number):boolean {return (flags&feature)!==0;}

export const PET_OUTDOOR_FAR: number = 65;
export function petWorldLightFixtures(world:PetWorld): number[] {
  return world==='beach'?[1,2]:[2,3];
}

export const PET_BEACH_CASTLE:number=1;
export const PET_BEACH_CHEST:number=2;
export const PET_BEACH_FLAG:number=4;
export const PET_BEACH_OPEN:number=8;
export const PET_BEACH_DEFAULT:number=7;
export function normalizeBeachPlay(flags?:number):number {
  return typeof flags==='number'&&flags>=0&&flags<=15&&Math.floor(flags)===flags?flags:PET_BEACH_DEFAULT;
}

export const PET_BEACH_LID_ANGLE:number=82*Math.PI/180;
export const PET_BEACH_FLAG_DROP:number=.075;
export class BeachMotionTrack {
  private from:number=0;
  private to:number=-1;
  private since:number=0;
  private duration:number;

  constructor(duration:number){this.duration=duration;}

  sample(now:number):number {
    if(this.to<0)return 0;
    const t=Math.min(1,Math.max(0,(now-this.since)/this.duration));
    return this.from+(this.to-this.from)*t*t*(3-2*t);
  }

  retarget(up:boolean,now:number,animated:boolean):void {
    const target=up?1:0;
    if(!animated || this.to<0){
      this.from=target;this.to=target;this.since=now;
    }else if(target!==this.to){
      this.from=this.sample(now);this.to=target;this.since=now;
    }
  }
}

export function beachLidHalfAngle(progress:number):number {return -PET_BEACH_LID_ANGLE*progress*.5;}
export function beachFlagOffset(progress:number):number {return (progress-1)*PET_BEACH_FLAG_DROP;}
