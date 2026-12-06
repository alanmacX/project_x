import { PetProfile, PetAction, PetPalette, PetSpecies } from '../model/PetProfile';

const TAU: number = Math.PI * 2;

// Geometry and materials use a 100-unit stage; the preview runs this same painter.
export class PetPainter {
  readonly ctx: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));

  begin(): boolean {
    const c = this.ctx;
    const side: number = Math.min(c.width, c.height);
    if (side <= 0) return false;
    c.clearRect(0, 0, c.width, c.height);
    c.save();
    c.translate((c.width - side) / 2, (c.height - side) / 2);
    c.scale(side / 100, side / 100);
    c.lineCap = 'round';
    return true;
  }

  private oval(x: number, y: number, rx: number, ry: number, angle: number = 0): void {
    this.ctx.beginPath();
    this.ctx.ellipse(x, y, rx, ry, angle, 0, TAU);
  }

  private fill(color: string): void {
    this.ctx.fillStyle = color;
    this.ctx.fill();
  }

  private stroke(color: string, width: number): void {
    this.ctx.strokeStyle = color;
    this.ctx.lineWidth = width;
    this.ctx.stroke();
  }

  private glow(x: number, y: number, rx: number, ry: number, color: string, clear: string): void {
    const c: CanvasRenderingContext2D = this.ctx;
    c.save();
    c.translate(x, y);
    c.scale(rx, ry);
    const g: CanvasGradient = c.createRadialGradient(0, 0, 0, 0, 0, 1);
    g.addColorStop(0, color);
    g.addColorStop(1, clear);
    c.fillStyle = g;
    c.fillRect(-1, -1, 2, 2);
    c.restore();
  }

  private silhouette(species: PetSpecies): void {
    const c: CanvasRenderingContext2D = this.ctx;
    c.beginPath();
    if (species === 'mochi-cat') {
      this.oval(50, 46, 30, 30);
    } else if (species === 'cloud-bunny') {
      c.moveTo(50, 23);
      c.bezierCurveTo(75, 23, 84, 28, 84, 46);
      c.bezierCurveTo(84, 64, 75, 70, 50, 70);
      c.bezierCurveTo(25, 70, 16, 64, 16, 46);
      c.bezierCurveTo(16, 28, 25, 23, 50, 23);
    } else {
      c.moveTo(50, 17);
      c.bezierCurveTo(75, 17, 80, 22, 80, 47);
      c.bezierCurveTo(80, 72, 75, 77, 50, 77);
      c.bezierCurveTo(25, 77, 20, 72, 20, 47);
      c.bezierCurveTo(20, 22, 25, 17, 50, 17);
    }
    c.closePath();
  }

  private top(species: PetSpecies): number {
    if (species === 'cloud-bunny') return 23;
    return species === 'matcha-frog' ? 19 : 16;
  }

  private shadow(p: PetPalette): void {
    this.glow(50, 83, 37, 9, this.alpha(p.body, 0.58), this.alpha(p.body, 0));
    this.glow(50, 83, 24, 3.8, 'rgba(40,48,88,0.31)', 'rgba(40,48,88,0)');
    this.glow(50, 82.8, 17, 1.7, 'rgba(46,44,72,0.23)', 'rgba(46,44,72,0)');
  }

  private alpha(hex: string, a: number): string {
    const n: number = parseInt(hex.slice(1), 16);
    return 'rgba(' + (n >> 16) + ',' + ((n >> 8) & 255) + ',' + (n & 255) + ',' + a + ')';
  }

  private shade(p: PetPalette): string {
    if (p.id === 'cream-apricot') return '#C5A3C7';
    if (p.id === 'taro-milk') return '#2824A0';
    if (p.id === 'matcha-oat') return '#21645F';
    if (p.id === 'sesame-latte') return '#231C49';
    return '#A93664';
  }

  private bounce(p: PetPalette): string {
    if (p.id === 'cream-apricot') return '#FFE9DE';
    if (p.id === 'matcha-oat') return '#B5FFD6';
    if (p.id === 'cocoa-toast') return '#FFB886';
    return '#9BBCFF';
  }

  private fillGradient(g: CanvasGradient): void {
    this.ctx.fillStyle = g;
    this.ctx.fill();
  }

  private strokeGradient(g: CanvasGradient, width: number): void {
    this.ctx.strokeStyle = g;
    this.ctx.lineWidth = width;
    this.ctx.stroke();
  }

  private body(species: PetSpecies, p: PetPalette): void {
    const c = this.ctx;
    const porcelain: boolean = p.id === 'cream-apricot';
    const bevel: CanvasGradient = c.createLinearGradient(26, 19, 70, 74);
    bevel.addColorStop(0, '#FFFFFF');
    bevel.addColorStop(0.28, p.cheek);
    bevel.addColorStop(0.72, this.shade(p));
    bevel.addColorStop(0.92, this.bounce(p));
    bevel.addColorStop(1, this.shade(p));
    this.silhouette(species);
    this.fillGradient(bevel);

    c.save();
    c.translate(50, 45.5);
    const inset: number = species === 'mochi-cat' ? 0.974 : 0.942;
    c.scale(inset, inset);
    c.translate(-50, -46);
    this.silhouette(species);
    const coat: CanvasGradient = c.createRadialGradient(35, 25, 2, 39, 34, 54);
    coat.addColorStop(0, porcelain ? '#FFFFFF' : p.cheek);
    coat.addColorStop(0.41, porcelain ? '#FFF9F1' : p.body);
    coat.addColorStop(0.64, p.body);
    coat.addColorStop(0.88, this.shade(p));
    coat.addColorStop(1, p.id === 'cream-apricot' ? '#AC82B5' : this.shade(p));
    this.fillGradient(coat);
    c.clip();
    c.save();
    c.translate(66, 67);
    c.rotate(-0.48);
    this.glow(0, 0, 23, 8, this.alpha(this.bounce(p), 0.93), this.alpha(this.bounce(p), 0));
    c.restore();

    c.save();
    c.translate(36, 28);
    c.rotate(-0.53);
    this.glow(0, 0, 15, 8, 'rgba(255,255,255,0.84)', 'rgba(255,255,255,0)');
    this.glow(-0.6, -0.9, 8, 2.8,
      'rgba(255,255,255,0.94)', 'rgba(255,255,255,0)');
    c.restore();
    if (species === 'matcha-frog') {
      this.glow(71, 25, 8, 4, 'rgba(255,255,255,0.69)', 'rgba(255,255,255,0)');
    }
    c.restore();
  }

  private pill(x: number, y: number, w: number, h: number): void {
    const c = this.ctx;
    c.beginPath();
    c.moveTo(x - w, y - h + w);
    c.arc(x, y - h + w, w, Math.PI, TAU);
    c.lineTo(x + w, y + h - w);
    c.arc(x, y + h - w, w, 0, Math.PI);
    c.closePath();
  }

  private face(p: PetPalette, action: PetAction, blink: boolean): void {
    const c = this.ctx;
    const glass: boolean = p.id === 'cream-apricot';
    const y: number = action === 'sleep' ? 48 : 46;
    for (let i: number = 0; i < 2; i++) {
      const x: number = i === 0 ? 41.5 : 58.5;
      this.glow(x + 0.7, y + 4.8, 6.3, 4.6, this.alpha(this.shade(p), 0.66), this.alpha(this.shade(p), 0));
      if (blink || action === 'sleep' || action === 'happy') {
        c.beginPath();
        c.moveTo(x - 3, y);
        c.quadraticCurveTo(x, action === 'happy' && !blink ? y - 5 : y + 1, x + 3, y);
        this.stroke(glass ? '#302943' : '#F4FAFF', 1.6);
        continue;
      }
      if (!glass) this.glow(x, y, 7, 9, 'rgba(225,250,255,0.44)', 'rgba(225,250,255,0)');
      const socket: CanvasGradient = c.createLinearGradient(x, y - 6, x, y + 6);
      socket.addColorStop(0, glass ? '#8D7C9A' : this.alpha(p.cheek, 0.36));
      socket.addColorStop(1, glass ? '#FFFFFF' : this.alpha(this.shade(p), 0.44));
      this.pill(x, y, 4.15, 6.35);
      this.fillGradient(socket);
      const eye: CanvasGradient = c.createLinearGradient(x - 2.5, y - 5, x + 2, y + 5);
      eye.addColorStop(0, glass ? '#6C648A' : '#FFFFFF');
      eye.addColorStop(0.49, glass ? '#211D34' : '#F8FEFF');
      eye.addColorStop(1, glass ? '#504574' : '#C8E2FF');
      this.pill(x, y, 3.35, 5.45);
      this.fillGradient(eye);
      this.oval(x - 1, y - 2.9, 1.12, 0.64, -0.35);
      this.fill('#FFFFFF');
    }
  }

  // The ends are shared by both halves; depth translation fades to zero at the joins.
  private orbitPath(y: number, width: number, height: number, front: boolean,
    dx: number, dy: number): void {
    const c = this.ctx;
    c.beginPath();
    for (let i: number = 0; i <= 48; i++) {
      const a: number = (front ? 0 : Math.PI) + Math.PI * i / 48;
      const cross: number = Math.cos(a);
      const depth: number = Math.sin(a);
      const x: number = 50 + width * cross + dx * Math.abs(depth);
      const py: number = y - width * cross * 0.26 + height * depth + dy * Math.abs(depth);
      if (i === 0) c.moveTo(x, py);
      else c.lineTo(x, py);
    }
  }

  private orbit(species: PetSpecies, p: PetPalette, front: boolean, dx: number, dy: number, crown: boolean): void {
    const c = this.ctx;
    const y: number = crown ? 55 : 69;
    const w: number = crown ? 42 : 37;
    const h: number = crown ? 13 : 6.5;
    if (front) {
      c.save();
      this.silhouette(species);
      c.clip();
      this.orbitPath(y + 1.8, w, h, true, dx, dy);
      this.stroke('rgba(32,26,62,0.19)', crown ? 2.4 : 0.8);
      c.restore();
    }
    this.orbitPath(y, w, h, front, dx, dy);
    const metal: CanvasGradient = c.createLinearGradient(13, y + 5, 87, y - 9);
    metal.addColorStop(0, this.alpha(this.shade(p), crown ? 0.9 : 0.32));
    metal.addColorStop(0.32, this.alpha(this.bounce(p), crown ? 1 : 0.75));
    metal.addColorStop(0.6, this.alpha('#FFFFFF', crown ? 1 : 0.74));
    metal.addColorStop(1, this.alpha(p.cheek, crown ? 1 : 0.38));
    this.strokeGradient(metal, crown ? 1.8 : 0.77);
  }

  private cupEdge(species: PetSpecies): number {
    return species === 'cloud-bunny' ? 16 : 19;
  }

  private headphoneBack(species: PetSpecies, x: number, y: number): void {
    const c = this.ctx;
    const t: number = this.top(species);
    c.beginPath();
    const edge: number = this.cupEdge(species);
    // Attach the band ends to the front cups; its crown still moves with the rear plane.
    const joinX: number = 1.5 * x;
    const joinY: number = 41 + 1.5 * y;
    c.moveTo(edge + joinX, joinY);
    c.bezierCurveTo(edge - 3, t - 21, 103 - edge, t - 21, 100 - edge + joinX, joinY);
    this.stroke('#232438', 4.8);
    this.stroke('#676D85', 1.25);
  }

  private accessories(profile: PetProfile, p: PetPalette): void {
    const c = this.ctx;
    if (profile.hat === 'headphones') {
      const edge: number = this.cupEdge(profile.species);
      for (let i: number = 0; i < 2; i++) {
        const x: number = i === 0 ? edge : 100 - edge;
        this.glow(x + (i === 0 ? 3 : -3), 54, 9, 13, 'rgba(31,21,54,0.38)', 'rgba(31,21,54,0)');
        this.pill(x, 49, 5.6, 10);
        const cup: CanvasGradient = c.createLinearGradient(x - 4, 41, x + 5, 56);
        cup.addColorStop(0, '#757C93');
        cup.addColorStop(0.4, '#383D51');
        cup.addColorStop(1, '#1F2132');
        this.fillGradient(cup);
        this.pill(x - 0.4, 49, 3.45, 7.3);
        this.stroke('#7B8298', 0.55);
      }
    } else if (profile.hat === 'sprout' || profile.hat === 'ribbon' || profile.hat === 'beret') {
      const y: number = this.top(profile.species) - 4;
      const sprout: boolean = profile.hat === 'sprout';
      this.oval(52, y, profile.hat === 'beret' ? 12 : 7, 3.3, -0.42);
      const leaf: CanvasGradient = c.createLinearGradient(47, y - 5, 56, y + 3);
      leaf.addColorStop(0, sprout ? '#E1FFC8' : p.cheek);
      leaf.addColorStop(1, sprout ? '#25836C' : this.shade(p));
      this.fillGradient(leaf);
    }
    if (profile.eyewear === 'round-glasses' || profile.eyewear === 'shades') {
      const dark: boolean = profile.eyewear === 'shades';
      for (let i: number = 0; i < 2; i++) {
        const x: number = i === 0 ? 40.5 : 59.5;
        if(dark){
          const outer=i===0?-1:1;
          c.beginPath();
          c.moveTo(x+outer*9.3,42);
          c.quadraticCurveTo(x+outer*10,53,x+outer*2,53);
          c.quadraticCurveTo(x-outer*7.5,54,x-outer*8,45);
          c.quadraticCurveTo(x-outer*8,42,x+outer*9.3,42);
          c.closePath();
          this.fill('#252129');
          this.stroke('#3E3335',1.2);
          c.beginPath();c.moveTo(x-5,46);c.lineTo(x+3,44);this.stroke('#9B8587',.85);
          continue;
        }
        this.oval(x, 46, 8.3, 8.3);
        this.fill('rgba(213,235,255,0.12)');
        const titanium: CanvasGradient = c.createLinearGradient(x - 6, 40, x + 6, 52);
        titanium.addColorStop(0, '#FFFFFF');
        titanium.addColorStop(0.46, '#73798E');
        titanium.addColorStop(1, '#CFDFEF');
        this.strokeGradient(titanium, 0.91);
        c.beginPath();
        c.moveTo(x - 5, 46);
        c.lineTo(x + 1, 40.6);
        this.stroke('rgba(255,255,255,0.71)', 1.15);
      }
      c.beginPath();
      c.moveTo(48.8, 45);
      c.quadraticCurveTo(50, 43.7, 51.2, 45);
      this.stroke(dark?'#3E3335':'#8E96AC',dark?1.6:1);
    } else if (profile.eyewear === 'blush-star') {
      this.glow(65, 55, 6, 4, this.alpha(p.cheek, 0.9), this.alpha(p.cheek, 0));
      this.oval(65, 54, 1.3, 0.75, -0.4);
      this.fill('#FFFFFF');
    }
    if (profile.held !== 'none') {
      this.glow(84.5, 70, 6.5, 6.5, this.alpha(p.cheek, 0.57), this.alpha(p.cheek, 0));
      this.oval(83, 68, 3.8, 3.8);
      const bead: CanvasGradient = c.createLinearGradient(81, 65, 85, 71);
      bead.addColorStop(0, '#FFFFFF');
      bead.addColorStop(0.56, p.cheek);
      bead.addColorStop(1, this.shade(p));
      this.fillGradient(bead);
    }
  }

  draw(layer: number, profile: PetProfile, p: PetPalette, x: number, y: number,
    lift: number, action: PetAction, blink: boolean, pulse: number): void {
    const c = this.ctx;
    if (layer === 0) {
      this.shadow(p);
      return;
    }
    c.translate(0, lift);
    const crown: boolean = profile.hat === 'crown';
    if (layer === 1) {
      this.orbit(profile.species, p, false, -0.35 * x, -0.35 * y, crown);
      c.translate(-0.35 * x, 1.6 - 0.35 * y);
      if (profile.hat === 'headphones') this.headphoneBack(profile.species, x, y);
      this.silhouette(profile.species);
      const shell: CanvasGradient = c.createLinearGradient(20, 22, 78, 76);
      shell.addColorStop(0, p.cheek);
      shell.addColorStop(0.64, this.shade(p));
      shell.addColorStop(1, this.bounce(p));
      this.fillGradient(shell);
    } else if (layer === 2) {
      this.body(profile.species, p);
    } else if (layer === 3) {
      c.translate(0.75 * x, 0.65 * y);
      this.face(p, action, blink);
    } else {
      this.orbit(profile.species, p, true, 1.15 * x, 1.15 * y, crown);
      if (pulse >= 0) {
        c.globalAlpha = (1 - pulse) * 0.85;
        this.oval(50, 48, 33 + pulse * 14, 31 + pulse * 13);
        this.stroke(this.shade(p), 0.85);
        this.oval(50, 47.4, 33 + pulse * 14, 31 + pulse * 13);
        this.stroke('#FFFFFF', 0.65);
        c.globalAlpha = 1;
      }
      c.translate(1.15 * x, 1.15 * y);
      this.accessories(profile, p);
    }
  }
}
