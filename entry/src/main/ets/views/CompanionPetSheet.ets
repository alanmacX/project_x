import {
  PetProfile,
  PetPlacement,
  PetSpecies,
  PetAction,
  PetHat,
  PetEyewear,
  PetHeld,
  PET_PALETTES,
  PetPalette,
  normalizePetProfile,
  interactWithPet
} from '../model/PetProfile';
import { CompanionPetView } from './CompanionPetView';

interface PetChoice {
  id: string;
  label: string;
}

const SPECIES_CHOICES: PetChoice[] = [
  { id: 'mochi-cat', label: '糯米猫' },
  { id: 'cloud-bunny', label: '云朵兔' },
  { id: 'matcha-frog', label: '抹茶蛙' },
  { id: 'star-puff', label: '星星' }
];

const HAT_CHOICES: PetChoice[] = [
  { id: 'none', label: '无' },
  { id: 'sprout', label: '嫩芽' },
  { id: 'beret', label: '贝雷帽' },
  { id: 'headphones', label: '耳机' },
  { id: 'crown', label: '皇冠' },
  { id: 'halo', label: '光环' },
  { id: 'bunny', label: '兔耳' }
];

const EYEWEAR_CHOICES: PetChoice[] = [
  { id: 'none', label: '无' },
  { id: 'round-glasses', label: '圆框镜' },
  { id: 'shades', label: '墨镜' }
];

const HELD_CHOICES: PetChoice[] = [
  { id: 'none', label: '无' },
  { id: 'coffee', label: '咖啡' },
  { id: 'vinyl', label: '黑胶' },
  { id: 'fish', label: '小鱼干' },
  { id: 'book', label: '手账' },
  { id: 'sparkle', label: '星光' }
];

const ACTION_CHOICES: PetChoice[] = [
  { id: 'idle', label: '呼吸' },
  { id: 'happy', label: '开心跳' },
  { id: 'eat', label: '干饭' },
  { id: 'wave', label: '挥手' },
  { id: 'vibe', label: '听歌摇' },
  { id: 'sleep', label: '打盹' },
  { id: 'peek', label: '探头' }
];

@Component
export struct CompanionPetSheet {
  @Prop appDark: boolean = false;
  @Prop initialProfile: PetProfile = new PetProfile();
  @Prop initialPlacement: PetPlacement = new PetPlacement();
  onSave: (profile: PetProfile, placement: PetPlacement) => void = () => {};
  onClose: () => void = () => {};

  @State profile: PetProfile = new PetProfile();
  @State placement: PetPlacement = new PetPlacement();
  @State previewAction: PetAction = 'idle';
  @State phase: number = 0;
  private timerId: number = -1;

  aboutToAppear(): void {
    this.profile = normalizePetProfile(this.initialProfile);
    this.placement = new PetPlacement();
    this.placement.enabled = this.initialPlacement.enabled;
    this.placement.x = this.initialPlacement.x;
    this.placement.y = this.initialPlacement.y;
    this.placement.scale = this.initialPlacement.scale;
    this.placement.anchor = this.initialPlacement.anchor;
    this.placement.actionOverride = this.initialPlacement.actionOverride;
    this.previewAction = this.profile.action;
    this.timerId = setInterval(() => {
      this.phase++;
    }, 850);
  }

  aboutToDisappear(): void {
    if (this.timerId >= 0) {
      clearInterval(this.timerId);
      this.timerId = -1;
    }
  }

  private bgColor(): string { return this.appDark ? '#1B1C1A' : '#F8F6F1'; }
  private cardBg(): string { return this.appDark ? '#262824' : '#FFFFFF'; }
  private ink(): string { return this.appDark ? '#F3F1EB' : '#232420'; }
  private subInk(): string { return this.appDark ? '#9E9B92' : '#747066'; }

  private applyPatch(mutator: (p: PetProfile) => void): void {
    const next = normalizePetProfile(this.profile);
    mutator(next);
    this.profile = next;
    this.phase++;
  }

  private triggerInteract(kind: 'pet' | 'feed'): void {
    this.profile = interactWithPet(this.profile, kind, Date.now());
    this.previewAction = kind === 'feed' ? 'eat' : 'happy';
    this.phase++;
  }

  build() {
    Column({ space: 14 }) {
      // Header
      Row() {
        Column({ space: 2 }) {
          Text('软磁伙伴 · ' + this.profile.name)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor(this.ink())
          Text(`Lv.${this.profile.level}  ·  亲密度 ${this.profile.affection}  ·  XP ${this.profile.xp}`)
            .fontSize(12)
            .fontColor(this.subInk())
        }
        .alignItems(HorizontalAlign.Start)

        Blank()

        Button('完成')
          .height(34)
          .fontSize(13)
          .fontWeight(FontWeight.Medium)
          .backgroundColor('#2B2D28')
          .fontColor('#FFFFFF')
          .borderRadius(17)
          .onClick(() => this.onSave(this.profile, this.placement))
      }
      .width('100%')

      // Live Stage
      Stack({ alignContent: Alignment.Center }) {
        Column()
          .width('100%')
          .height(150)
          .borderRadius(22)
          .backgroundColor(this.cardBg())
          .border({ width: 1, color: this.appDark ? '#333630' : '#E9E4DA' })

        CompanionPetView({
          profile: this.profile,
          action: this.previewAction,
          phase: this.phase,
          sizeVp: 96,
          interactive: true,
          onTapPet: () => this.triggerInteract('pet')
        })

        Row({ space: 8 }) {
          Button('摸摸 +2')
            .height(30)
            .fontSize(12)
            .backgroundColor('#F6E8E4')
            .fontColor('#9E4238')
            .borderRadius(15)
            .onClick(() => this.triggerInteract('pet'))
          Button('喂食 +3')
            .height(30)
            .fontSize(12)
            .backgroundColor('#E7F0E4')
            .fontColor('#35613B')
            .borderRadius(15)
            .onClick(() => this.triggerInteract('feed'))
        }
        .position({ x: 12, y: 108 })

        Row({ space: 6 }) {
          Text('贴到画布')
            .fontSize(12)
            .fontColor(this.subInk())
          Toggle({ type: ToggleType.Switch, isOn: this.placement.enabled })
            .selectedColor('#4A7C59')
            .onChange((isOn: boolean) => {
              const next = new PetPlacement();
              next.enabled = isOn;
              next.x = this.placement.x;
              next.y = this.placement.y;
              next.scale = this.placement.scale;
              next.anchor = this.placement.anchor;
              next.actionOverride = this.placement.actionOverride;
              this.placement = next;
            })
        }
        .position({ x: '56%', y: 108 })
      }
      .width('100%')
      .height(150)

      // Scrollable Customization Controls
      Scroll() {
        Column({ space: 14 }) {
          this.sectionLabel('物种')
          this.choiceRow(SPECIES_CHOICES, this.profile.species, (id: string) => {
            this.applyPatch((p: PetProfile) => { p.species = id as PetSpecies; });
          })

          this.sectionLabel('配色')
          Row({ space: 10 }) {
            ForEach(PET_PALETTES, (item: PetPalette) => {
              Column({ space: 4 }) {
                Column()
                  .width(34)
                  .height(34)
                  .borderRadius(17)
                  .backgroundColor(item.body)
                  .border({
                    width: this.profile.paletteId === item.id ? 2.5 : 1,
                    color: this.profile.paletteId === item.id ? item.ink : '#D6D0C4'
                  })
                Text(item.label)
                  .fontSize(10)
                  .fontColor(this.subInk())
              }
              .onClick(() => {
                this.applyPatch((p: PetProfile) => { p.paletteId = item.id; });
              })
            }, (item: PetPalette): string => item.id)
          }
          .width('100%')

          this.sectionLabel('帽子')
          this.choiceRow(HAT_CHOICES, this.profile.hat, (id: string) => {
            this.applyPatch((p: PetProfile) => { p.hat = id as PetHat; });
          })

          this.sectionLabel('眼饰')
          this.choiceRow(EYEWEAR_CHOICES, this.profile.eyewear, (id: string) => {
            this.applyPatch((p: PetProfile) => { p.eyewear = id as PetEyewear; });
          })

          this.sectionLabel('手持')
          this.choiceRow(HELD_CHOICES, this.profile.held, (id: string) => {
            this.applyPatch((p: PetProfile) => { p.held = id as PetHeld; });
          })

          this.sectionLabel('动作试播')
          this.choiceRow(ACTION_CHOICES, this.previewAction, (id: string) => {
            this.previewAction = id as PetAction;
            this.applyPatch((p: PetProfile) => { p.action = id as PetAction; });
          })
        }
        .width('100%')
        .padding({ bottom: 20 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 18, right: 18, top: 18, bottom: 16 })
    .backgroundColor(this.bgColor())
  }

  @Builder
  private sectionLabel(title: string) {
    Text(title)
      .fontSize(12)
      .fontWeight(FontWeight.Medium)
      .fontColor(this.subInk())
      .width('100%')
  }

  @Builder
  private choiceRow(items: PetChoice[], activeId: string, onPick: (id: string) => void) {
    Flex({ wrap: FlexWrap.Wrap }) {
      ForEach(items, (item: PetChoice) => {
        Text(item.label)
          .fontSize(12)
          .fontWeight(activeId === item.id ? FontWeight.Medium : FontWeight.Normal)
          .fontColor(activeId === item.id ? '#FFFFFF' : this.ink())
          .backgroundColor(activeId === item.id ? '#2B2D28' : this.cardBg())
          .border({ width: 1, color: activeId === item.id ? '#2B2D28' : (this.appDark ? '#343730' : '#E5E0D5') })
          .borderRadius(14)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .margin({ right: 8, bottom: 8 })
          .onClick(() => onPick(item.id))
      }, (item: PetChoice): string => item.id)
    }
    .width('100%')
  }
}
