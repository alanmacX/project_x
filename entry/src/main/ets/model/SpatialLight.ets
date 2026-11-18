import { hdsEffect } from '@kit.UIDesignKit';

const sourceCache: Map<string, VisualEffect> = new Map<string, VisualEffect>();
const rimCache: Map<string, VisualEffect> = new Map<string, VisualEffect>();

/**
 * Stationary primary CTA point-light emitter + feathered rim receiver.
 * Never attach inside scrolling lists (HDS pointLight anchors to initial layout center).
 */
export function ambientSourceLight(dark: boolean, active: boolean = false): VisualEffect | undefined {
  const key = (dark ? 'd:' : 'l:') + (active ? '1' : '0');
  const hit = sourceCache.get(key);
  if (hit !== undefined) return hit;
  try {
    const effect = new hdsEffect.HdsEffectBuilder()
      .pointLight({
        illuminatedType: hdsEffect.PointLightIlluminatedType.DEFAULT_FEATHERING_BORDER,
        options: {
          color: dark ? '#FFF4E2' : '#FFFFFF',
          intensity: active ? 0.82 : 0.34,
          height: active ? 132 : 88,
          bloom: active ? 0.20 : 0.05
        }
      })
      .buildEffect();
    sourceCache.set(key, effect);
    return effect;
  } catch (_) {
    return undefined;
  }
}

/**
 * Feathered rim-light receiver (with optional soft press glow) for stationary dock islands and pills.
 * Callers must omit explicit border width so the illuminated edge is not occluded.
 */
export function illuminatedPillLight(pressed: boolean = false): VisualEffect | undefined {
  const key = pressed ? 'press' : 'idle';
  const hit = rimCache.get(key);
  if (hit !== undefined) return hit;
  try {
    const effect = new hdsEffect.HdsEffectBuilder()
      .pointLight({
        sourceType: pressed ? hdsEffect.PointLightSourceType.SOFT : hdsEffect.PointLightSourceType.NONE,
        illuminatedType: hdsEffect.PointLightIlluminatedType.DEFAULT_FEATHERING_BORDER
      })
      .buildEffect();
    rimCache.set(key, effect);
    return effect;
  } catch (_) {
    return undefined;
  }
}
