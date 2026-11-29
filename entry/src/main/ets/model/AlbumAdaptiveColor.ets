import { colorLab, labColor } from './BackgroundPalette';

export class AlbumAdaptiveScheme {
  posterBg: string = '#2855BC';
  posterInk: string = '#FFFFFF';
  accentBg: string = '#1D4ED8';
  accentInk: string = '#FFFFFF';
  lightSurface: string = '#F3F4F8';
  lightCard: string = '#FFFFFF';
  lightInk: string = '#14171F';
  lightSub: string = '#2855BC';
  darkSurface: string = '#12151E';
  darkCard: string = '#1D2230';
  darkInk: string = '#F5F7FA';
  darkSub: string = '#93C5FD';
}

function wcagInk(hex: string): string {
  const r = parseInt(hex.slice(1, 3), 16) / 255;
  const g = parseInt(hex.slice(3, 5), 16) / 255;
  const b = parseInt(hex.slice(5, 7), 16) / 255;
  const lin = (c: number): number => (c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4));
  const lum = 0.2126 * lin(r) + 0.7152 * lin(g) + 0.0722 * lin(b);
  return lum > 0.34 ? '#14161D' : '#FFFFFF';
}

/** Pure perceptual CIELAB derivation from the album's sampled swatch (zero frame-time image reads). */
export function deriveAlbumScheme(seedHex: string): AlbumAdaptiveScheme {
  const valid = /^#[0-9a-fA-F]{6}$/.test(seedHex) ? seedHex : '#2855BC';
  const lab = colorLab(valid);
  const chroma = Math.hypot(lab.a, lab.b);
  const boost = chroma > 4 ? Math.min(62, Math.max(36, chroma * 1.28)) / chroma : 0;
  const a = lab.a * boost;
  const b = lab.b * boost;

  const out = new AlbumAdaptiveScheme();
  out.posterBg = chroma > 4
    ? labColor({ l: Math.max(34, Math.min(64, lab.l)), a: a, b: b })
    : '#243B6B';
  out.posterInk = wcagInk(out.posterBg);

  out.accentBg = chroma > 4
    ? labColor({ l: Math.max(42, Math.min(70, lab.l * 1.06)), a: a * 1.08, b: b * 1.08 })
    : '#2E5BFF';
  out.accentInk = wcagInk(out.accentBg);

  out.lightSurface = labColor({ l: 93.5, a: lab.a * 0.16, b: lab.b * 0.16 });
  out.lightCard = '#FFFFFF';
  out.lightInk = '#14161D';
  out.lightSub = chroma > 6 ? labColor({ l: 38, a: a * 0.85, b: b * 0.85 }) : '#475569';

  out.darkSurface = labColor({ l: 13.5, a: lab.a * 0.22, b: lab.b * 0.22 });
  out.darkCard = labColor({ l: 21.5, a: lab.a * 0.24, b: lab.b * 0.24 });
  out.darkInk = '#F6F8FB';
  out.darkSub = chroma > 6 ? labColor({ l: 78, a: a * 0.65, b: b * 0.65 }) : '#CBD5E1';
  return out;
}
