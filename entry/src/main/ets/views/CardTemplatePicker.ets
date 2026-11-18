import { CARD_TEMPLATES, TemplateDefinition } from '../model/CardTemplate';
import { FridgeCard } from '../model/CardSchema';
import { makeTemplateCards } from '../model/TemplateFactory';
import { CAPABILITY_CATALOG, CapabilityDescriptor } from '../model/CapabilityCatalog';
import { TemplateFace } from './TemplateFace';
import { SettingsSegmented } from './SettingsSegmented';
import { AppDesign } from '../model/AppDesign';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';

@Component
export struct CardTemplatePicker {
  @Prop appDark: boolean = false;
  onChoose: (id: string) => void = () => {};
  onCreative: () => void = () => {};
  onMaterials: () => void = () => {};
  onClose: () => void = () => {};
  @State tab: number = 0;
  @State category: string = 'clock';
  @State gridWidth: number = 300;
  @State creativePressed: boolean = false;
  private tick: number = Date.now();

  private columns(): number {
    return this.gridWidth >= 860 ? 4 : this.gridWidth >= 620 ? 3 : 2;
  }

  private thumbnailSize(): number {
    return Math.max(48, Math.min(176, (this.gridWidth - (this.columns() - 1) * 12) / this.columns() - 20));
  }

  private card(id: string): FridgeCard {
    return makeTemplateCards(id, 1, () => id, this.tick)[0];
  }

  private recipe(id: string): FridgeCard[] {
    let index = 0;
    return makeTemplateCards(id, 1, () => id + String(++index), this.tick);
  }

  private items(): TemplateDefinition[] {
    return CARD_TEMPLATES.filter((item: TemplateDefinition): boolean => item.kind === this.category);
  }

  private tilePedestal(): string {
    return this.appDark ? '#16FFFFFF' : '#7AF6F2E9';
  }

  build() {
    Column({ space: 14 }) {
      Row({ space: 8 }) {
        Text('添加卡片')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .fontColor(AppDesign.text(this.appDark))
          .layoutWeight(1)
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 6 }) {
            SymbolGlyph($r('sys.symbol.picture_on_square'))
              .fontSize(16)
              .fontColor([AppDesign.text(this.appDark)])
            Text('素材库')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.appDark))
          }.hitTestBehavior(HitTestMode.None)
        }
        .height(40)
        .padding({ left: 14, right: 14 })
        .backgroundColor(AppDesign.control(this.appDark))
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => this.onMaterials())

        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark'))
            .fontSize(17)
            .fontColor([AppDesign.text(this.appDark)])
            .hitTestBehavior(HitTestMode.None)
        }
        .width(40)
        .height(40)
        .backgroundColor(AppDesign.control(this.appDark))
        .accessibilityText('关闭')
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => this.onClose())
      }
      .height(44)
      .width('100%')

      SettingsSegmented({
        labels: ['模板', '创作'],
        selectedIndex: this.tab,
        appDark: this.appDark,
        onSelect: (i: number) => { this.tab = i; }
      })

      Swiper() {
        Column({ space: 14 }) {
          Scroll() {
            Row({ space: 8 }) {
              ForEach(CAPABILITY_CATALOG, (item: CapabilityDescriptor) => {
                Button(item.name, { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                  .height(40)
                  .padding({ left: 16, right: 16 })
                  .fontSize(13)
                  .fontWeight(this.category === item.key ? FontWeight.Medium : FontWeight.Normal)
                  .fontColor(AppDesign.choiceText(this.appDark, this.category === item.key))
                  .backgroundColor(AppDesign.choice(this.appDark, this.category === item.key))
                  .onClick(() => { this.category = item.key; })
              }, (item: CapabilityDescriptor): string => item.key)
              Button('组合', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
                .height(40)
                .padding({ left: 16, right: 16 })
                .fontSize(13)
                .fontWeight(this.category === 'ensemble' ? FontWeight.Medium : FontWeight.Normal)
                .fontColor(AppDesign.choiceText(this.appDark, this.category === 'ensemble'))
                .backgroundColor(AppDesign.choice(this.appDark, this.category === 'ensemble'))
                .onClick(() => { this.category = 'ensemble'; })
            }.padding({ top: 2, bottom: 2 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .scrollBar(BarState.Off)
          .width('100%')

          Grid() {
            ForEach(this.items(), (item: TemplateDefinition) => {
              GridItem() {
                Button({ type: ButtonType.ROUNDED_RECTANGLE, buttonStyle: ButtonStyleMode.NORMAL }) {
                  Column({ space: 10 }) {
                    Stack({ alignContent: Alignment.TopStart }) {
                      if (item.kind === 'ensemble') {
                        ForEach(this.recipe(item.id), (card: FridgeCard) => {
                          TemplateFace({ card: card, scaleFactor: this.thumbnailSize() / 344, tick: this.tick })
                            .width(card.w * this.thumbnailSize() / 344)
                            .height(card.h * this.thumbnailSize() / 344)
                            .position({ x: card.x * this.thumbnailSize() / 344, y: card.y * this.thumbnailSize() / 470 })
                            .clip(true)
                        })
                      } else {
                        TemplateFace({ card: this.card(item.id), scaleFactor: this.thumbnailSize() / 260, tick: this.tick })
                      }
                    }
                    .width(this.thumbnailSize())
                    .height(this.thumbnailSize())
                    .borderRadius(20)
                    .shadow({ radius: 14, color: this.appDark ? '#36000000' : '#12000000', offsetY: 5 })
                    .clip(true)

                    Text(item.name)
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(AppDesign.text(this.appDark))
                      .maxLines(1)
                      .textOverflow({ overflow: TextOverflow.Ellipsis })
                  }
                  .padding({ left: 10, right: 10, top: 10, bottom: 12 })
                  .width('100%')
                }
                .borderRadius(24)
                .backgroundColor(this.tilePedestal())
                .onClick(() => this.onChoose(item.id))
              }
            }, (item: TemplateDefinition): string => item.id)
          }
          .columnsTemplate(this.columns() === 4 ? '1fr 1fr 1fr 1fr' : this.columns() === 3 ? '1fr 1fr 1fr' : '1fr 1fr')
          .columnsGap(12)
          .rowsGap(12)
          .scrollBar(BarState.Off)
          .layoutWeight(1)
          .width('100%')
          .onAreaChange((_before: Area, after: Area) => { this.gridWidth = Number(after.width); })
        }
        .width('100%')
        .height('100%')

        Column({ space: 20 }) {
          Blank()
          Column({ space: 18 }) {
            Stack() {
              SymbolGlyph($r('sys.symbol.plus'))
                .fontSize(36)
                .fontColor([AppDesign.text(this.appDark)])
            }
            .width(84)
            .height(84)
            .borderRadius(26)
            .backgroundColor(AppDesign.control(this.appDark))
            .visualEffect(illuminatedPillLight(false))

            Column({ space: 6 }) {
              Text('从空白卡片开始')
                .fontSize(19)
                .fontWeight(FontWeight.Medium)
                .fontColor(AppDesign.text(this.appDark))
              Text('自由拼贴照片、手写文字、异形抠图与动态能力')
                .fontSize(13)
                .fontColor(AppDesign.muted(this.appDark))
                .textAlign(TextAlign.Center)
            }.alignItems(HorizontalAlign.Center)

            Button('新建自由卡片', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
              .height(48)
              .padding({ left: 32, right: 32 })
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.onSelected(this.appDark))
              .backgroundColor(AppDesign.selected(this.appDark))
              .visualEffect(ambientSourceLight(this.appDark, this.creativePressed))
              .onTouch((e: TouchEvent) => {
                if (e.type === TouchType.Down) this.creativePressed = true;
                else if (e.type === TouchType.Up || e.type === TouchType.Cancel) this.creativePressed = false;
              })
              .onClick(() => this.onCreative())
          }
          .width('100%')
          .padding({ left: 24, right: 24, top: 36, bottom: 36 })
          .borderRadius(28)
          .backgroundColor(this.tilePedestal())
          .alignItems(HorizontalAlign.Center)
          Blank()
        }
        .width('100%')
        .height('100%')
      }
      .index(this.tab)
      .indicator(false)
      .loop(false)
      .onChange((i: number) => { this.tab = i; })
      .layoutWeight(1)
    }
    .padding({ left: 20, right: 20, top: 14, bottom: 20 })
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Transparent)
  }
}
