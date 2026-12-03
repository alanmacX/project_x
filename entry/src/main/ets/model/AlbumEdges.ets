/** Four evenly spaced cover-edge samples of each side, top/right/bottom/left. */
export function normalizeAlbumEdgeColors(colors: string[] | undefined): string[] {
  if (!Array.isArray(colors) || colors.length !== 16 ||
      !colors.every((c: string): boolean => typeof c === 'string' && /^#[0-9A-Fa-f]{6}$/.test(c))) return [];
  return colors.slice();
}

export function sampleAlbumEdges(rgba: Uint8Array, width: number, height: number): string[] {
  if (width < 1 || height < 1 || rgba.length < width * height * 4) return [];
  const colors: string[] = [];
  const hex = (n: number): string => ('0' + Math.round(n).toString(16)).slice(-2);
  for (let side = 0; side < 4; side++) {
    const horizontal = side === 0 || side === 2;
    const length = horizontal ? width : height, depth = horizontal ? height : width;
    const thickness = Math.max(1, Math.round(depth * .055));
    for (let index = 0; index < 4; index++) {
      const start = Math.floor(index * length / 4);
      const end = Math.min(length, Math.max(start + 1, Math.ceil((index + 1) * length / 4)));
      let r = 0, g = 0, b = 0, weight = 0;
      for (let i = start; i < end; i++) for (let j = 0; j < thickness; j++) {
        const normal = side === 1 || side === 2 ? depth - 1 - j : j;
        const p = 4 * (horizontal ? normal * width + i : i * width + normal);
        const alpha = rgba[p + 3] / 255;
        r += rgba[p] * alpha; g += rgba[p + 1] * alpha; b += rgba[p + 2] * alpha; weight += alpha;
      }
      colors.push(weight ? '#' + hex(r / weight) + hex(g / weight) + hex(b / weight) : '#323638');
    }
  }
  return colors;
}
