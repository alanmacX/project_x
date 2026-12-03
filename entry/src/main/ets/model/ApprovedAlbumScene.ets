import { AlbumCover, FridgeCard } from './CardSchema';
import { activeAlbum } from './AlbumRotation';
import { deriveAlbumScheme } from './AlbumAdaptiveColor';
import { normalizeAlbumEdgeColors } from './AlbumEdges';
import { TemplateMark, TemplateScene } from './TemplateSceneTypes';

export const APPROVED_ALBUM_IDS: string[] = ['album-sleeve-stage', 'album-ink'];

export function approvedAlbumColors(id: string, album: AlbumCover): string[] {
  const scheme = deriveAlbumScheme(album.tint || '#527478');
  if (id === 'album-ink') return [scheme.lightSurface, scheme.lightInk, scheme.posterBg];
  return [scheme.darkSurface, scheme.darkInk, scheme.lightSurface];
}

export function drawApprovedAlbum(card: FridgeCard, tick: number, s: TemplateScene, wide: boolean): void {
  const id = card.template?.id ?? '';
  const album = activeAlbum(card.capability ?? { k: 'album' }, tick);
  s.height = wide ? 150 : 300;
  const add = (kind: string, x: number, y: number, w: number, h: number, color: string): TemplateMark => {
    const m = new TemplateMark();
    m.kind = kind; m.x = x; m.y = y; m.w = w; m.h = h; m.color = color;
    s.marks.push(m);
    return m;
  };
  const art = (x: number, y: number, size: number, angle: number): void => {
    if (!album.cover) return;
    const mark = add('image', x, y, size, size, s.ink);
    mark.src = album.cover; mark.layer = 1; mark.fit = 'contain'; mark.angle = angle;
  };
  const label = (value: string, x: number, y: number, w: number, h: number, size: number,
    lines: number, font: string, weight: number): void => {
    if (!value) return;
    const m = add('text', x, y, w, h, s.ink);
    m.text = value; m.size = size; m.lines = lines; m.font = font; m.weight = weight;
  };
  const title = album.title.trim(), artist = album.artist.trim();
  const artOnly = !!album.cover && !title && !artist;
  const veryLong = title.length > 22;
  if (id === 'album-ink') {
    const scheme = deriveAlbumScheme(album.tint || '#527478');
    const foldScheme = deriveAlbumScheme(normalizeAlbumEdgeColors(album.edges)[1] || album.tint || '#B28865');
    const stock = add('path', 0, 0, 300, s.height, s.accent);
    stock.path = wide ? 'M 0 0 L 147 0 L 129 150 L 0 150 Z' : 'M 0 0 L 300 0 L 300 171 L 0 210 Z';
    const fold = add('path', 0, 0, 300, s.height, foldScheme.accentBg === scheme.posterBg ? scheme.lightSub : foldScheme.accentBg);
    fold.path = wide ? 'M 117 0 L 147 0 L 129 150 L 87 150 Z' : 'M 0 0 L 91.5 0 L 91.5 198 L 0 210 Z';
    if (wide) { stock.w = 147; fold.w = 147; }
    else { stock.h = 210; fold.h = 210; fold.w = 91.5; }
    if (!album.cover) {
      stock.opacity = .25; fold.opacity = .25;
      label('选择本地封面', wide ? 161 : 21, wide ? 90 : 237, wide ? 118 : 254, 28, 17, 1, 'sans-serif', 550);
      return;
    }
    art(artOnly ? (wide ? 89 : 42) : wide ? 15 : 91.5,
      artOnly ? (wide ? 14 : 38) : wide ? 14 : 15, artOnly && !wide ? 216 : wide ? 121 : 190, 0);
    const headlineFont = /^[\u0000-\u024F\u2000-\u206F]*$/.test(title) ? 'AlbumNews' : 'serif';
    const titleY = wide ? 25 : 212;
    label(title, wide ? 160 : 21, titleY, wide ? 122 : 257,
      wide ? 81 : 52, veryLong ? (wide ? 22 : 28) : wide ? 38 : 43, wide ? 3 : 2, headlineFont, 600);
    label(artist, wide ? 161 : 22, title ? (wide ? 113 : 270) : (wide ? 92 : 245),
      wide ? 120 : 255, wide ? 18 : 22, wide ? 13 : 16, 1, 'sans-serif', 530);
    return;
  }
  const shelf = add('path', 0, wide ? 112 : 205, 300, wide ? 38 : 95, '#08090B38');
  shelf.path = wide ? 'M 0 126 L 300 112 L 300 150 L 0 150 Z' : 'M 0 223 L 300 205 L 300 300 L 0 300 Z';
  const size = wide ? 111 : artOnly ? 205 : veryLong ? 160 : 174;
  const ax = wide ? (artOnly ? 95 : 165) : (300 - size) / 2, ay = wide ? 17 : artOnly ? 42 : 20;
  const cover = add('rect', ax + 3, ay + 1, size + 3, size + 1, s.accent);
  cover.r = 3; cover.angle = -7; cover.shadowBlur = 17; cover.shadowY = 9; cover.shadowColor = '#00000055';
  art(ax, ay, size, -7);
  label(album.cover ? title : '选择本地封面', wide ? 21 : 26, wide ? 31 : 207, wide ? 126 : 248, wide ? 67 : 55,
    album.cover ? wide ? 24 : 28 : 17, wide ? 3 : 2, 'sans-serif', 630);
  label(album.cover ? artist : '', wide ? 21 : 26, title ? (wide ? 104 : 269) : (wide ? 66 : 230),
    wide ? 126 : 247, wide ? 20 : 22, wide ? 12 : 16, 1, 'sans-serif', 480);
}
