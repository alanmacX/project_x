/** Shared branded footer for the canvas showcase and the Xiaotie room image. */
@Component
export struct ShareImageFooter {
  build() {
    Row({ space: 2 }) {
      Image($r('app.media.foreground')).width(36).height(36).objectFit(ImageFit.Contain)
        .accessibilityText('冰箱贴桌面小组件 logo')
      Stack() {
        Image($rawfile('share/signature.png')).width(138).height(138 / 3).objectFit(ImageFit.Contain)
          .accessibilityText('created by 冰箱贴')
      }.width(138).height(38)
    }.width('100%').height(38).justifyContent(FlexAlign.Center).backgroundColor('#F7F5EF')
  }
}
