import { TitleBarStyleOptions, BlurStrategy, ScrollEffectType, hdsMaterial } from '@kit.UIDesignKit';
import { AppDesign } from './AppDesign';

/** Material belongs to the native HDS title bar, including every generated menu/back button.
 * The gallery uses the SDK gradient extent; safe-area coverage belongs to HdsNavigation.
 * Non-scrolling stages (e.g. live 3D PetSpace) keep native IMMERSIVE buttons while disabling
 * scroll gradient blur snapshots over the transparent header. */
export function navigationChrome(dark: boolean, nativeGradient: boolean = false, scrollable: boolean = true): TitleBarStyleOptions {
  return {
    blurStrategy: BlurStrategy.ADAPTIVE, thermoCtrl: true,
    scrollEffectOpts: scrollable
      ? { enableScrollEffect: true, scrollEffectType: ScrollEffectType.IMMERSIVE_GRADIENT_BLUR }
      : { enableScrollEffect: false },
    systemMaterialEffect: { materialType: hdsMaterial.MaterialType.IMMERSIVE, materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE },
    originalStyle: {
      backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: nativeGradient ? undefined : 0, blurRadius: scrollable ? 16 : 0 },
      contentStyle: {
        titleStyle: { mainTitleColor: AppDesign.text(dark), subTitleColor: AppDesign.muted(dark) },
        menuStyle: { backgroundColor: AppDesign.surface(dark), textColor: AppDesign.text(dark), iconColor: AppDesign.text(dark) },
        backIconStyle: { backgroundColor: AppDesign.surface(dark), textColor: AppDesign.text(dark), iconColor: AppDesign.text(dark) }
      }
    },
    scrollEffectStyle: {
      backgroundStyle: { backgroundColor: Color.Transparent, maskExtraHeight: nativeGradient ? undefined : 0, blurRadius: scrollable ? 16 : 0 },
      contentStyle: {
        titleStyle: { mainTitleColor: AppDesign.text(dark), subTitleColor: AppDesign.muted(dark) },
        menuStyle: { backgroundColor: AppDesign.surface(dark), textColor: AppDesign.text(dark), iconColor: AppDesign.text(dark) },
        backIconStyle: { backgroundColor: AppDesign.surface(dark), textColor: AppDesign.text(dark), iconColor: AppDesign.text(dark) }
      }
    }
  };
}
