import { PetWorld } from './PetWorld';
export const PET_CAMERA_DURATION: number = 460;
export const CAMERA_DISTANCE: number = 6.1;
export const CAMERA_TARGET_Y: number = .55;
export const CAMERA_YAW: number = Math.atan2(2.4, 5.1);
export const CAMERA_PITCH: number = -Math.atan2(2.35, Math.hypot(2.4, 5.1));
export const CAMERA_HALF_FOV: number = 16 * Math.PI / 180;
export type PetCameraFocus = '' | 'pet' | 'room' | 'frame';

export class PetCameraShot {
  x: number;
  y: number;
  z: number;
  yaw: number;
  pitch: number;
  halfFov: number;

  constructor(x: number, y: number, z: number, yaw: number, pitch: number, angle: number) {
    this.x = x;
    this.y = y;
    this.z = z;
    this.yaw = yaw;
    this.pitch = pitch;
    this.halfFov = angle * Math.PI / 180;
  }

  eye(): number[] {
    const horizontal = CAMERA_DISTANCE * Math.cos(this.pitch);
    return [this.x + horizontal * Math.sin(this.yaw), this.y - CAMERA_DISTANCE * Math.sin(this.pitch),
      this.z + horizontal * Math.cos(this.yaw)];
  }
}

const HOME = new PetCameraShot(0, CAMERA_TARGET_Y, 0, CAMERA_YAW, CAMERA_PITCH, 16);
const ROOM = new PetCameraShot(-.01, .69, 0, CAMERA_YAW, -.31, 16.2);
const PET = new PetCameraShot(-.02, .40, .06, .26, -.22, 9.9);
const DECOR = new PetCameraShot(-.32, .48, .12, .51, -.33, 14.6);
const FRAME = new PetCameraShot(-1.17, 1.02, -.035, .81, -.13, 8.2);

const BEACH = new PetCameraShot(.02,.64,-.15,.18,-.27,17.6);
const GLASSHOUSE = new PetCameraShot(.06,.81,-.21,.19,-.24,18.1);
const CLOCK_SPACE_SQ = new PetCameraShot(-.02, .85, .04, .22, -.16, 12.4);
const CLOCK_SPACE_WIDE = new PetCameraShot(-.78, .68, .04, .22, -.16, 11.4);
const CLOCK_ROOM_SQ = new PetCameraShot(-.02, .78, .04, .22, -.16, 11.4);
const CLOCK_ROOM_WIDE = new PetCameraShot(-.52, .62, .04, .22, -.16, 10.2);
export function petHomeShot(): PetCameraShot { return HOME; }
export function petClockSpaceShot(wide: boolean, world: PetWorld = 'room'): PetCameraShot {
  if (world === 'room') return wide ? CLOCK_ROOM_WIDE : CLOCK_ROOM_SQ;
  return wide ? CLOCK_SPACE_WIDE : CLOCK_SPACE_SQ;
}

export function petRoomShot(focus: PetCameraFocus, world:PetWorld='room'): PetCameraShot {
  if (focus === 'pet') return PET;
  if(world==='beach')return BEACH;
  if(world==='glasshouse')return GLASSHOUSE;
  if (focus === 'frame') return FRAME;
  if (focus === 'room') return DECOR;
  return ROOM;
}

export function mixPetShot(from: PetCameraShot, to: PetCameraShot, amount: number): PetCameraShot {
  if (amount <= 0) return from;
  if (amount >= 1) return to;
  return new PetCameraShot(from.x + (to.x - from.x) * amount,
    from.y + (to.y - from.y) * amount, from.z + (to.z - from.z) * amount,
    from.yaw + (to.yaw - from.yaw) * amount, from.pitch + (to.pitch - from.pitch) * amount,
    (from.halfFov + (to.halfFov - from.halfFov) * amount) * 180 / Math.PI);
}
