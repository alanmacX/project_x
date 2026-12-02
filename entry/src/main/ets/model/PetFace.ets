// These are solid eye shapes mounted on the 3D rig, not stickers on the picture.
export type PetFaceKind = 'calm' | 'curious' | 'joy' | 'content' | 'sleepy' | 'surprised';
export const PET_FACE_NODES: string[] = ['Eye_L', 'Eye_R', 'Face_Arch_L', 'Face_Arch_R', 'Face_Doze_L', 'Face_Doze_R', 'Face_Round_L', 'Face_Round_R'];

export class PetFaceScale {
  x: number = 0;
  y: number = 0;
  get visible(): boolean { return this.x > 0 && this.y > 0; }
}

function unit(value: number): number { return Math.max(0, Math.min(1, value)); }

export class PetFaceRig {
  slots: PetFaceScale[] = PET_FACE_NODES.map((): PetFaceScale => new PetFaceScale());
  private pose: string = '';
  private amount: number = -1;
  private blink: number = -1;
  private skew: number = -1;
  private lead: number = 0;

  sample(face: PetFaceKind, strength: number, eyelid: number, bias: number, eyeLead: number = 0): boolean {
    const a = Math.round(unit(strength) * 32) / 32;
    const blink = Math.round(eyelid * 40) / 40;
    const skew = Math.round(bias * 32) / 32;
    const lead = Math.round(eyeLead * 24) / 24;
    if (this.pose === face && this.amount === a && this.blink === blink && this.skew === skew && this.lead === lead) return false;
    this.pose = face; this.amount = a; this.blink = blink; this.skew = skew; this.lead = lead;
    for (const slot of this.slots) { slot.x = 0; slot.y = 0; }
    this.eye(0, face, a, unit(blink * (1 - skew)), lead);
    this.eye(1, face, a, blink, -lead);
    return true;
  }

  private eye(side: number, face: PetFaceKind, a: number, blink: number, lead: number): void {
    const locally = unit(a + lead * .23);
    if (face === 'joy' && locally >= .43) {
      this.set(2 + side, .66 + .41 * locally, .65 + .42 * locally);
    } else if ((face === 'sleepy' && locally >= .63) || blink < .18) {
      // Even a quick blink uses a real lid silhouette instead of turning a point into a hairline.
      this.set(4 + side, face === 'sleepy' ? .81 + .19 * locally : .72, face === 'sleepy' ? .82 : .65);
    } else if (face === 'surprised' && locally >= .50) {
      this.set(6 + side, .85 + .26 * locally, Math.max(.08, blink * (.81 + .29 * locally)));
    } else {
      let width = 1, height = 1;
      if (face === 'curious') {
        const attention = side === 0 ? .26 + .57 * lead : -.32 + .57 * lead;
        width += (side === 0 ? .12 : -.04) * a;
        height += attention * a;
      } else if (face === 'surprised') {
        width += .85 * a; height -= .36 * a; // Lead into the round shape before the peak.
      } else if (face === 'content') {
        width += .38 * a; height -= .49 * a;
      } else if (face === 'joy') {
        width += .21 * locally; height -= .66 * locally;
      } else if (face === 'sleepy') {
        width += .23 * locally; height -= .83 * locally;
      }
      this.set(side, width, Math.max(.08, blink * height));
    }
  }

  private set(index: number, x: number, y: number): void { this.slots[index].x = x; this.slots[index].y = y; }
}
