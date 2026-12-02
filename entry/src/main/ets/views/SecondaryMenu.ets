import { AppDesign } from '../model/AppDesign';
import { menuMaterial, menuBackground } from '../model/ChromeMaterial';

@Builder
export function SecondaryMenu(items: MenuElement[], dark: boolean) {
  Menu() {
    ForEach(items, (item: MenuElement) => {
      MenuItem({ content: item.value, startIcon: item.icon, symbolStartIcon: item.symbolIcon })
        .constraintSize({ minHeight: 46 })
        .contentFontColor(item.enabled !== false ? AppDesign.text(dark) : AppDesign.muted(dark))
        .enabled(item.enabled !== false)
        .onChange((selected: boolean): void => {
          if (selected && item.enabled !== false && item.action) item.action();
        })
    }, (item: MenuElement, index: number): string => index.toString())
  }
  .constraintSize({ minWidth: 168, maxWidth: 256 })
  .padding(6).borderRadius(16)
  .backgroundColor(menuBackground(dark))
  .systemMaterial(menuMaterial(dark))
}
