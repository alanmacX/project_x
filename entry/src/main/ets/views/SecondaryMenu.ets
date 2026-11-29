import { AppDesign } from '../model/AppDesign';

/** ArkUI's generated array menu may still sample the host surface. Give its actual
 * content a solid fill while keeping native menu dismissal and focus traversal. */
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
  .backgroundColor(AppDesign.popup(dark)).backgroundBlurStyle(BlurStyle.NONE)
}
