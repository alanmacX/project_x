import { FridgeCard } from '../model/CardSchema';
import { CardFace } from './CardFace';
import { AppDesign } from '../model/AppDesign';
import { ambientSourceLight, illuminatedPillLight } from '../model/SpatialLight';

@Component
export struct SpaceObjectSheet {
  card: FridgeCard = new FridgeCard();
  name: string = '';
  dark: boolean = false;
  viewportWidth: number = 390;
  onClose: () => void = () => {};
  onSave: (value: string) => void = () => {};
  onCollect: () => void = () => {};
  onEdit: () => void = () => {};
  @State back: boolean = false;
  @State angle: number = 0;
  @State note: string = '';
  @State turning: boolean = false;
  @State primaryPressed: boolean = false;
  @State secondaryPressed: boolean = false;
  private alive: boolean = false;
  private savedNote: string = '';

  aboutToAppear(): void {
    this.alive = true;
    this.note = this.card.memento ?? '';
    this.savedNote = this.note;
  }

  aboutToDisappear(): void {
    this.saveNote();
    this.alive = false;
  }

  private saveNote(): void {
    if (this.note !== this.savedNote) {
      this.onSave(this.note);
      this.savedNote = this.note;
    }
  }

  private flip(): void {
    if (this.turning) return;
    this.turning = true;
    this.getUIContext().animateTo({
      duration: 150,
      curve: Curve.EaseIn,
      onFinish: () => {
        if (!this.alive) return;
        this.back = !this.back;
        this.angle = -90;
        this.getUIContext().animateTo({
          duration: 210,
          curve: Curve.EaseOut,
          onFinish: () => { this.turning = false; }
        }, () => { this.angle = 0; });
      }
    }, () => { this.angle = 90; });
  }

  private faceScale(): number {
    return Math.min((this.viewportWidth - 96) / Math.max(1, this.card.w), 252 / Math.max(1, this.card.h));
  }

  build() {
    Column({ space: 18 }) {
      Row({ space: 8 }) {
        Button('完成', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
          .height(40)
          .padding({ left: 16, right: 16 })
          .fontSize(14)
          .fontColor(AppDesign.text(this.dark))
          .backgroundColor(AppDesign.control(this.dark))
          .visualEffect(illuminatedPillLight(false))
          .onClick(() => this.onClose())

        Text(this.name)
          .fontSize(17)
          .fontWeight(FontWeight.Medium)
          .fontColor(AppDesign.text(this.dark))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
          .layoutWeight(1)
          .textAlign(TextAlign.Center)

        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Row({ space: 5 }) {
            SymbolGlyph($r('sys.symbol.rectangle_portrait_rotate'))
              .fontSize(15)
              .fontColor([AppDesign.text(this.dark)])
            Text(this.back ? '正面' : '背面')
              .fontSize(14)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.dark))
          }.hitTestBehavior(HitTestMode.None)
        }
        .height(40)
        .padding({ left: 14, right: 14 })
        .backgroundColor(AppDesign.control(this.dark))
        .enabled(!this.turning)
        .visualEffect(illuminatedPillLight(false))
        .onClick(() => {
          if (this.back) this.saveNote();
          this.flip();
        })
      }
      .width('100%')
      .height(44)

      Stack() {
        if (this.back) {
          Column({ space: 10 }) {
            Row({ space: 6 }) {
              SymbolGlyph($r('sys.symbol.square_and_pencil'))
                .fontSize(14)
                .fontColor(['#757063'])
              Text('背面小记')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#757063')
            }.width('100%')
            TextArea({ text: this.note, placeholder: '写点背面小记…' })
              .maxLength(2000)
              .fontSize(16)
              .lineHeight(24)
              .fontColor('#2E2D27')
              .placeholderColor('#9B9588')
              .backgroundColor(Color.Transparent)
              .padding(0)
              .layoutWeight(1)
              .onChange((value: string) => { this.note = value; })
          }
          .padding(22)
          .width('100%')
          .height('100%')
          .backgroundColor('#FAF6EC')
          .borderRadius(18)
          .border({ width: 0.5, color: '#20000000' })
          .shadow({ radius: 24, color: this.dark ? '#50000000' : '#20000000', offsetY: 10 })
        } else {
          Stack() {
            CardFace({ card: this.card, scaleFactor: this.faceScale(), tick: Date.now() })
              .width(this.card.w * this.faceScale())
              .height(this.card.h * this.faceScale())
          }
          .shadow({ radius: 24, color: this.dark ? '#54000000' : '#20000000', offsetY: 10 })
        }
      }
      .width(this.viewportWidth - 64)
      .height(276)
      .borderRadius(24)
      .backgroundColor(this.dark ? '#14FFFFFF' : '#66F6F2E9')
      .rotate({ y: 1, angle: this.angle, perspective: 900 })

      if (this.back) {
        Button('保存留言', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
          .height(48)
          .width('100%')
          .fontSize(15)
          .fontWeight(FontWeight.Medium)
          .backgroundColor(AppDesign.selected(this.dark))
          .fontColor(AppDesign.onSelected(this.dark))
          .visualEffect(ambientSourceLight(this.dark, this.primaryPressed))
          .onTouch((e: TouchEvent) => {
            if (e.type === TouchType.Down) this.primaryPressed = true;
            else if (e.type === TouchType.Up || e.type === TouchType.Cancel) this.primaryPressed = false;
          })
          .onClick(() => {
            this.saveNote();
            this.flip();
          })
      } else {
        Row({ space: 12 }) {
          Button('收入素材库', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL })
            .height(48)
            .layoutWeight(1)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(AppDesign.control(this.dark))
            .fontColor(AppDesign.text(this.dark))
            .visualEffect(illuminatedPillLight(this.secondaryPressed))
            .onTouch((e: TouchEvent) => {
              if (e.type === TouchType.Down) this.secondaryPressed = true;
              else if (e.type === TouchType.Up || e.type === TouchType.Cancel) this.secondaryPressed = false;
            })
            .onClick(() => this.onCollect())

          Button('编辑外观', { type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.EMPHASIZED })
            .height(48)
            .layoutWeight(1)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .backgroundColor(AppDesign.selected(this.dark))
            .fontColor(AppDesign.onSelected(this.dark))
            .visualEffect(ambientSourceLight(this.dark, this.primaryPressed))
            .onTouch((e: TouchEvent) => {
              if (e.type === TouchType.Down) this.primaryPressed = true;
              else if (e.type === TouchType.Up || e.type === TouchType.Cancel) this.primaryPressed = false;
            })
            .onClick(() => this.onEdit())
        }.width('100%')
      }
    }
    .width('100%')
    .padding({ left: 20, right: 20, top: 14, bottom: 28 })
    .backgroundColor(Color.Transparent)
  }
}
