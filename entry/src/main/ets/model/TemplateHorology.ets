import { TemplateMark, TemplateScene } from './TemplateSceneTypes';

function push(s: TemplateScene, kind: string, x: number, y: number, w: number, h: number, color: string, r: number = 0): TemplateMark {
    const m = new TemplateMark();
    m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color; m.r = r;
    s.marks.push(m);
    return m;
}

function pushArc(s: TemplateScene, cx: number, cy: number, r: number, start: number, sweep: number, color: string, stroke: number): TemplateMark {
    const m = push(s, 'arc', cx, cy, r * 2, r * 2, color, r);
    m.start = start; m.sweep = sweep; m.stroke = stroke;
    return m;
}

/** Authentic Apple Watch 2-stage rounded-pill lume hands + 3-ring machined center pinion with cast shadows. */
export function drawAppleWatchHands(
    s: TemplateScene, cx: number, cy: number, hour: number, minute: number,
    chassis: string, lume: string, jewel: string, scale: number = 1
): void {
    const seg = (deg: number, r0: number, r1: number, width: number, col: string, blur: number = 0, sy: number = 0): void => {
        const rad = deg * Math.PI / 180;
        const m = push(s, 'line', cx + Math.sin(rad) * r0, cy - Math.cos(rad) * r0, cx + Math.sin(rad) * r1, cy - Math.cos(rad) * r1, col);
        m.stroke = width;
        if (blur > 0) {
            m.shadowBlur = blur;
            m.shadowY = sy;
            m.shadowColor = '#00000070';
        }
    };
    const degH = (hour % 12) * 30 + minute / 2, degM = minute * 6;
    // Hour hand: thin stem + wider rounded capsule blade + inset Super-LumiNova pill
    seg(degH, 0, 16 * scale, 2.6 * scale, chassis, 3.5 * scale, 1.8 * scale);
    seg(degH, 14.5 * scale, 60 * scale, 8.2 * scale, chassis, 5.5 * scale, 2.6 * scale);
    seg(degH, 18.2 * scale, 56.3 * scale, 4.0 * scale, lume);
    // Minute hand: thin stem + long rounded capsule blade + inset Super-LumiNova pill
    seg(degM, 0, 16 * scale, 2.4 * scale, chassis, 3.5 * scale, 1.8 * scale);
    seg(degM, 14.5 * scale, 95 * scale, 6.6 * scale, chassis, 6.5 * scale, 3.2 * scale);
    seg(degM, 18.2 * scale, 91.3 * scale, 3.0 * scale, lume);
    // 3-part machined pinion
    const boss = push(s, 'circle', cx - 5.4 * scale, cy - 5.4 * scale, 10.8 * scale, 10.8 * scale, chassis);
    boss.shadowBlur = 3 * scale; boss.shadowY = 1.2 * scale; boss.shadowColor = '#00000066';
    push(s, 'circle', cx - 3.4 * scale, cy - 3.4 * scale, 6.8 * scale, 6.8 * scale, jewel);
    push(s, 'circle', cx - 1.4 * scale, cy - 1.4 * scale, 2.8 * scale, 2.8 * scale, '#0B0D12');
}

function mapDuoCmd(cmd: string, ox: number, oy: number, sx: number, sy: number): string {
    let axis = 0;
    return cmd.replace(/[MLQCZ]|-?\d+(?:\.\d+)?/g, (tok: string): string => {
        if (/^[MLQCZ]$/.test(tok)) { axis = 0; return tok; }
        const v = Number(tok);
        const mapped = axis % 2 === 0 ? ox + v * sx : oy + v * sy;
        axis++;
        return String(Math.round(mapped * 100) / 100);
    });
}

function duoContours(digit: string): string[] {
    if (digit === '0') return [
        'M 47 4 L 47 26 Q 34 26 34 40 L 34 60 Q 34 74 47 74 L 47 96 Q 8 96 8 58 L 8 42 Q 8 4 47 4 Z',
        'M 53 4 Q 92 4 92 42 L 92 58 Q 92 96 53 96 L 53 74 Q 66 74 66 60 L 66 40 Q 66 26 53 26 Z'
    ];
    if (digit === '1') return [
        'M 16 25 L 44 4 L 44 30 L 16 48 Z',
        'M 50 4 L 78 4 L 78 96 L 50 96 Z'
    ];
    if (digit === '2') return [
        'M 10 35 Q 10 4 50 4 Q 92 4 92 34 Q 92 54 54 67 L 14 67 L 54 44 Q 65 38 65 31 Q 65 24 50 24 Q 36 24 36 35 Z',
        'M 10 73 L 92 73 L 92 96 L 10 96 Z'
    ];
    if (digit === '3') return [
        'M 12 24 Q 18 4 52 4 Q 90 4 90 29 Q 90 47 64 48 L 36 48 L 36 33 L 54 33 Q 64 33 64 27 Q 64 21 50 21 Q 37 21 34 28 Z',
        'M 36 53 L 65 53 Q 92 54 92 73 Q 92 96 51 96 Q 16 96 10 75 L 34 71 Q 37 79 51 79 Q 65 79 65 72 Q 65 66 53 66 L 36 66 Z'
    ];
    if (digit === '4') return [
        'M 52 4 L 52 34 L 33 56 L 52 56 L 52 76 L 8 76 L 8 56 Z',
        'M 58 4 L 84 4 L 84 56 L 93 56 L 93 76 L 84 76 L 84 96 L 58 96 Z'
    ];
    if (digit === '5') return [
        'M 12 4 L 88 4 L 88 26 L 38 26 L 38 42 L 12 46 Z',
        'M 12 52 Q 32 42 55 42 Q 92 42 92 69 Q 92 96 50 96 Q 16 96 10 74 L 35 70 Q 39 78 51 78 Q 65 78 65 69 Q 65 60 49 60 Q 34 60 22 66 Z'
    ];
    if (digit === '6') return [
        'M 78 6 L 50 40 Q 34 58 34 68 Q 34 80 48 80 L 48 96 Q 8 96 8 63 Q 8 42 29 19 L 44 4 Z',
        'M 54 40 Q 92 40 92 68 Q 92 96 54 96 L 54 76 Q 66 76 66 68 Q 66 59 54 59 Z'
    ];
    if (digit === '7') return [
        'M 8 4 L 92 4 L 92 27 L 8 27 Z',
        'M 58 33 L 90 33 L 54 96 L 24 96 Z'
    ];
    if (digit === '8') return [
        'M 47 4 L 47 21 Q 37 21 37 26 Q 37 31 47 31 L 47 47 Q 13 47 13 26 Q 13 4 47 4 Z',
        'M 53 4 Q 87 4 87 26 Q 87 47 53 47 L 53 31 Q 63 31 63 26 Q 63 21 53 21 Z',
        'M 47 52 L 47 68 Q 35 68 35 74 Q 35 80 47 80 L 47 96 Q 8 96 8 74 Q 8 52 47 52 Z',
        'M 53 52 Q 92 52 92 74 Q 92 96 53 96 L 53 80 Q 65 80 65 74 Q 65 68 53 68 Z'
    ];
    return [
        'M 46 4 L 46 24 Q 34 24 34 32 Q 34 41 46 41 L 46 60 Q 8 60 8 32 Q 8 4 46 4 Z',
        'M 52 4 Q 92 4 92 37 Q 92 58 71 81 L 56 96 L 22 94 L 50 60 Q 66 42 66 32 Q 66 20 52 20 Z'
    ];
}

/** Sculptural Apple Watch Numerals Duo glyph: true transparent hollow neon-enamel outline or solid luminous block. */
export function drawNumeralsDuoPair(
    s: TemplateScene, pair: string, x: number, y: number, digitW: number, digitH: number, gap: number,
    color: string, _bg: string, hollow: boolean, glowColor: string = ''
): void {
    const chars: string[] = [pair.charAt(0) || '0', pair.charAt(1) || '0'];
    chars.forEach((ch: string, idx: number) => {
        const ox = x + idx * (digitW + gap), sx = digitW / 100, sy = digitH / 100;
        const paths = duoContours(ch);
        paths.forEach((raw: string) => {
            const d = mapDuoCmd(raw, ox, y, sx, sy);
            if (hollow) {
                const tint = push(s, 'path', 0, 0, 300, 300, color);
                tint.path = d; tint.opacity = 0.08;
                const outline = push(s, 'path', 0, 0, 300, 300, color);
                outline.path = d; outline.stroke = 3.2;
                if (glowColor) { outline.shadowBlur = 7; outline.shadowY = 0; outline.shadowColor = glowColor; }
            } else {
                const solid = push(s, 'path', 0, 0, 300, 300, color);
                solid.path = d;
                if (glowColor) { solid.shadowBlur = 10; solid.shadowY = 2; solid.shadowColor = glowColor; }
            }
        });
    });
}

/** Conical specular vinyl reflections + micro-grooves + machined S-curved Braun/Technics tonearm. */
export function drawTactileTurntable(
    s: TemplateScene, cover: string, title: string, artist: string, ink: string, accent: string, darkDeck: boolean
): void {
    // Subtle recessed platter well
    const well = push(s, 'circle', 107, 30, 160, 160, darkDeck ? '#090A0C' : '#DDD8CC');
    well.opacity = darkDeck ? 0.65 : 0.7;
    // Vinyl LP disc with physical drop shadow
    const lp = push(s, 'circle', 112, 35, 150, 150, '#121316');
    lp.shadowBlur = 12; lp.shadowY = 5; lp.shadowColor = '#00000048';
    // Opposing anisotropic specular light wedges across the lacquer grooves (cx=187, cy=110, r=74)
    const wedge1 = push(s, 'path', 0, 0, 300, 300, '#FFFFFF');
    wedge1.path = 'M 187 110 L 232 51 Q 250 68 256 91 Z'; wedge1.opacity = 0.085;
    const wedge2 = push(s, 'path', 0, 0, 300, 300, '#FFFFFF');
    wedge2.path = 'M 187 110 L 142 169 Q 124 152 118 129 Z'; wedge2.opacity = 0.085;
    const core1 = push(s, 'path', 0, 0, 300, 300, '#FFFFFF');
    core1.path = 'M 187 110 L 239 59 Q 246 67 250 77 Z'; core1.opacity = 0.11;
    // Concentric micro-grooves
    for (let i = 0; i < 13; i++) {
        const g = pushArc(s, 187, 110, 29 + i * 3.3, 0, 360, '#FFFFFF', 0.35);
        g.opacity = i % 3 === 0 ? 0.14 : 0.06;
    }
    // Pressed vinyl center label + stamper ring + chrome spindle
    push(s, 'circle', 165, 88, 44, 44, accent);
    const ring = pushArc(s, 187, 110, 14, 0, 360, '#000000', 0.6);
    ring.opacity = 0.22;
    push(s, 'circle', 183.2, 106.2, 7.6, 7.6, '#EAE6DC');
    push(s, 'circle', 185.6, 108.6, 2.8, 2.8, '#181A1D');

    // Machined gimbal & S-curved aluminum tonearm
    const gimOuter = push(s, 'circle', 250, 28, 22, 22, darkDeck ? '#2D3036' : '#D5D1C7');
    gimOuter.shadowBlur = 4; gimOuter.shadowY = 2; gimOuter.shadowColor = '#00000038';
    push(s, 'circle', 254, 32, 14, 14, '#23252A');
    const cw = push(s, 'line', 261, 39, 263, 22, darkDeck ? '#8A8E96' : '#666970');
    cw.stroke = 6.2;
    const arm = push(s, 'path', 0, 0, 300, 300, darkDeck ? '#C8CCD4' : '#8C8F96');
    arm.path = 'M 261 39 C 263 76 248 110 251 147'; arm.stroke = 2.8;
    arm.shadowBlur = 4; arm.shadowY = 2.5; arm.shadowColor = '#00000045';
    const armHi = push(s, 'path', 0, 0, 300, 300, '#FFFFFF');
    armHi.path = 'M 261 39 C 263 76 248 110 251 147'; armHi.stroke = 0.9; armHi.opacity = 0.65;
    const shell = push(s, 'line', 251, 145, 243, 161, '#25272C');
    shell.stroke = 6.2; shell.shadowBlur = 3; shell.shadowY = 2; shell.shadowColor = '#00000045';
    const cart = push(s, 'line', 245, 157, 242, 163, accent);
    cart.stroke = 2.8;
    push(s, 'circle', 258, 36, 6, 6, '#E4E2DC');
    // Glowing Braun power indicator
    const ledGlow = push(s, 'circle', 255, 181, 13, 13, accent);
    ledGlow.opacity = 0.24;
    push(s, 'circle', 258.5, 184.5, 6, 6, accent);

    // Elevated physical album sleeve (x=20, y=32, w=154, h=154, r=12)
    const cast = push(s, 'rect', 20, 32, 154, 154, darkDeck ? '#23262C' : '#E5DFD2', 12);
    cast.shadowBlur = 18; cast.shadowY = 8; cast.shadowColor = '#0000004A';
    if (cover) {
        const img = push(s, 'image', 20, 32, 154, 154, ink);
        img.src = cover; img.layer = 1; img.r = 12;
    } else {
        // Curated Blue-Note / Bauhaus minimalist sleeve art when unconfigured
        const artBg = push(s, 'rect', 20, 32, 154, 154, '#1B263B', 12);
        artBg.end = '#0D1321';
        const orb = push(s, 'rect', 42, 54, 110, 110, accent, 55);
        orb.end = '#F4D58D00'; orb.radial = true; orb.fx = 0.35; orb.fy = 0.35; orb.opacity = 0.88;
        const ringArt = pushArc(s, 97, 109, 44, 0, 360, '#F6F2E9', 0.8);
        ringArt.opacity = 0.32;
        const cap = push(s, 'text', 32, 158, 130, 18, '#F6F2E9');
        cap.text = '轻点选择封面'; cap.size = 11; cap.weight = 500; cap.align = 'center'; cap.opacity = 0.78;
    }
    const rim = push(s, 'rect', 20.5, 32.5, 153, 153, '#FFFFFF', 12);
    rim.stroke = 0.7; rim.opacity = 0.28; rim.layer = 2;

    const tMark = push(s, 'text', 22, 224, 256, 26, ink);
    tMark.text = (title || '晚间黑胶电台').trim().replace(/\s+/g, ' ');
    tMark.size = 19; tMark.weight = 600;
    const aMark = push(s, 'text', 22, 255, 256, 18, ink);
    aMark.text = (artist || '本地专辑黑胶轮播').trim().replace(/\s+/g, ' ');
    aMark.size = 12; aMark.weight = 400; aMark.opacity = 0.56;
}
