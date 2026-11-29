import { menuBackground } from '../model/ChromeMaterial';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { vibrator } from '@kit.SensorServiceKit';
import { AppDesign } from '../model/AppDesign';
import { MaterialAsset, MaterialAssets } from '../model/MaterialAssets';
import { filterMaterialAssets } from '../model/MaterialBinding';
import {
  PetEyewear,
  PetHat,
  PetProfile,
  PetSpecies,
  PetRoomLighting,
  normalizePetProfile
} from '../model/PetProfile';
import { PET_STAGE_SWATCHES, PetStageSwatch } from '../model/PetThumbnailCache';
import { PetStage3D } from './PetStage3D';
import { PET_CAMERA_DURATION, PetCameraFocus } from '../model/PetCamera';
import { petFramePath, removePetFramePhoto, savePetFramePhoto } from '../model/PetFramePhoto';

const SHAPE_LABELS: string[] = ['圆球', '鹅卵石', '星星'];
const SHAPE_IDS: PetSpecies[] = ['mochi-cat', 'cloud-bunny', 'star-puff'];
const LIGHT_MODES: PetRoomLighting[] = ['system', 'day', 'night'];
const LIGHT_LABELS: string[] = ['跟随系统', '日光', '夜灯'];
const MATERIAL_IDS: string[] = ['clay', 'felt', 'ceramic'];
const MATERIAL_LABELS: string[] = ['哑光软陶', '短绒布', '柔釉陶瓷'];
const HAT_IDS: PetHat[] = ['none', 'sprout', 'beret', 'headphones', 'crown', 'ribbon', 'halo', 'bunny'];
const HAT_LABELS: string[] = ['无', '嫩叶', '贝雷帽', '耳机', '皇冠', '蝴蝶结', '光环', '兔耳'];
const EYEWEAR_IDS: PetEyewear[] = ['none', 'round-glasses', 'shades', 'blush-star'];
const PET_TABS: string[] = ['形态', '材质', '配色', '头饰', '眼饰'];
const EYEWEAR_LABELS: string[] = ['无', '圆框眼镜', '墨镜', '星星贴'];
export const PET_ICON_SIZE: number = 74;

export function petHomeX(width: number): number {
  return Math.max(12, width - 94);
}

export function petHomeY(height: number, safeTop: number, safeBottom: number): number {
  return Math.max(safeTop + 48, height - safeBottom - 160);
}

@Component
export struct PetSpaceOverlay {
  @Prop appDark: boolean = false;
  @Prop screenWidth: number = 390;
  @Prop screenHeight: number = 844;
  @Prop safeTop: number = 44;
  @Prop safeBottom: number = 28;
  @Prop @Watch('syncProfile') initialProfile: PetProfile = new PetProfile();
  @Prop @Watch('onOpenChanged') open: boolean = false;
  @Prop hostVisible: boolean = false;
  @Prop @Watch('onBackgroundChanged') backgrounded: boolean = false;
  @Link @Watch('onPanelChanged') sheetOpen: boolean;
  onRequestClose: () => void = () => {};
  onReturnSettled: () => void = () => {};
  onSave: (profile: PetProfile) => void = () => {};

  @State private profile: PetProfile = new PetProfile();
  @State private albumCoverUris: string[] = [];
  @State private focus: PetCameraFocus = '';
  @State private panelReady: boolean = false;
  @State private tab: number = 1;
  @State private choosingPhoto: boolean = false;
  @State private frameIndex: number = 0;
  private frameOrder: number[] = [];
  private shuffleTimer: number = -1;
  private albumTimer: number = -1;
  private panelTimer: number = -1;
  @State private springProgress: number = 0;
  private alive: boolean = false;
  private albumsRequested: boolean = false;
  private profileDirty: boolean = false;

  aboutToAppear(): void {
    this.alive = true;
    this.syncProfile();
    this.onOpenChanged();
  }

  aboutToDisappear(): void {
    this.alive = false;
    clearTimeout(this.panelTimer);
    clearTimeout(this.albumTimer);
    clearTimeout(this.shuffleTimer);
    this.commitProfile();
  }

  private syncProfile(): void {
    if (!this.profileDirty) this.profile = normalizePetProfile(this.initialProfile);
  }

  private commitProfile(): void {
    if (!this.profileDirty) return;
    this.profileDirty = false;
    this.onSave(this.profile);
  }

  private onBackgroundChanged(): void {
    if (this.backgrounded) this.commitProfile();
    this.scheduleFrameShuffle();
  }

  private onOpenChanged(): void {
    clearTimeout(this.albumTimer);
    if (this.open && !this.albumsRequested && this.alive) {
      this.albumTimer = setTimeout((): void => {
        if (!this.open || !this.alive) return;
        this.albumsRequested = true;
        this.loadAlbumCovers();
      }, 1250);
    } else if (!this.open) {
      this.sheetOpen = false;
      this.commitProfile();
    }
    this.scheduleFrameShuffle();
  }

  private onFlight(progress: number): void {
    if (progress===0 && !this.open) this.onReturnSettled();
    const mark = Math.round(Math.max(0,Math.min(1,(progress-.12)/.68))*12)/12;
    if (mark !== this.springProgress) this.springProgress = mark;
  }

  private backdropOpacity(): number {
    return this.springProgress;
  }

  private async loadAlbumCovers(): Promise<void> {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (!hostContext) return;
      const library: MaterialAssets = new MaterialAssets();
      await library.init(hostContext);
      const albums: MaterialAsset[] = filterMaterialAssets(library.items, '专辑');
      const uris: string[] = [];
      for (const item of albums) {
        const src: string = item.albumCover || item.original;
        if (src && !uris.includes(src)) uris.push(src);
      }
      if (this.alive) this.albumCoverUris = uris;
    } catch (_) {}
  }

  private pulseHaptic(): void {
    try {
      vibrator.startVibration(
        { type: 'preset', effectId: 'haptic.effect.soft', count: 1 },
        { usage: 'touch' }
      ).catch((): void => {});
    } catch (_) {}
  }

  private closeSpace(): void {
    if (!this.open) return;
    this.onRequestClose();
  }

  private handleStageTap(target: string): void {
    if (!this.open) return;
    if (target === 'frame') {
      this.openPanel('frame');
      return;
    }
    if (target === 'pet') {
      this.pulseHaptic();
      return;
    }
    if (target === 'lamp' && this.profile.lampVisible) {
      this.pulseHaptic();
      const lampOn = !this.effectiveLampOn();
      this.applyPatch((p: PetProfile): void => { p.lampOn = lampOn; p.lampConfigured = true; });
      this.commitProfile();
      return;
    }
    if (target === 'vinyl' && this.profile.vinylVisible) {
      this.pulseHaptic();
      return;
    }
    if (target === 'plant' && this.profile.plantVisible) {
      this.pulseHaptic();
    }
  }

  private openPanel(focus: PetCameraFocus): void {
    if (!this.open || (this.sheetOpen && this.focus === focus)) return;
    this.pulseHaptic();
    this.focus = focus;
    this.sheetOpen = true;
    this.onPanelChanged();
  }

  private onPanelChanged(): void {
    clearTimeout(this.panelTimer);
    if (!this.sheetOpen) {
      this.panelReady = false;
      this.focus = '';
      this.commitProfile();
      return;
    }
    this.panelReady = false;
    this.panelTimer = setTimeout((): void => {
      if (!this.alive || !this.open || !this.sheetOpen) return;
      this.getUIContext().animateTo({ duration: 180, curve: Curve.EaseOut }, (): void => {
        this.panelReady = true;
      });
    }, Math.round(PET_CAMERA_DURATION * .62));
  }

  private framePhotoUri(): string {
    const ctx = this.getUIContext().getHostContext();
    const id = this.profile.framePhotoIds[this.frameIndex] ?? this.profile.framePhotoId;
    const path = ctx ? petFramePath(ctx.filesDir, id) : '';
    return path ? 'file://' + path : '';
  }

  private scheduleFrameShuffle(): void {
    clearTimeout(this.shuffleTimer);
    if (!this.alive || !this.open || this.backgrounded || this.choosingPhoto ||
      !this.profile.frameShuffle || this.profile.framePhotoIds.length < 2) return;
    this.shuffleTimer = setTimeout((): void => this.nextFramePhoto(), 12000);
  }

  private nextFramePhoto(): void {
    const size = this.profile.framePhotoIds.length;
    if (size < 2) return;
    if (!this.frameOrder.length) {
      for (let i=0;i<size;i++) this.frameOrder.push(i);
      for (let i=size-1;i>0;i--) {
        const j=Math.floor(Math.random()*(i+1)), previous=this.frameOrder[i];
        this.frameOrder[i]=this.frameOrder[j]; this.frameOrder[j]=previous;
      }
    }
    if (this.frameOrder[0] === this.frameIndex) this.frameOrder.push(this.frameOrder.shift() ?? 0);
    this.frameIndex = this.frameOrder.shift() ?? 0;
    this.scheduleFrameShuffle();
  }

  private async pickFramePhoto(): Promise<void> {
    const ctx = this.getUIContext().getHostContext();
    if (this.choosingPhoto || !ctx) return;
    this.choosingPhoto = true;
    this.scheduleFrameShuffle();
    const ids: string[] = [];
    try {
      const selection = await new photoAccessHelper.PhotoViewPicker().select({
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE, maxSelectNumber: 12
      });
      if (!selection.photoUris.length || !this.alive || !this.open) return;
      for (const uri of selection.photoUris.slice(0,12)) ids.push(await savePetFramePhoto(uri, ctx.filesDir));
      if (!this.alive || !this.open) return;
      this.frameIndex = 0;
      this.frameOrder = [];
      this.applyPatch((p: PetProfile): void => {
        p.framePhotoIds = ids; p.framePhotoId = ids[0]; p.frameShuffle = ids.length > 1; p.roomDetailsVisible = true;
      });
      this.commitProfile();
    } catch (_) {
      if (this.alive && this.open) this.getUIContext().getPromptAction().showToast({ message: '照片未能挂上，原挂画未更改' });
    } finally {
      if (ids.length && this.profile.framePhotoId !== ids[0]) {
        for (const id of ids) await removePetFramePhoto(ctx.filesDir,id);
      }
      if (this.alive) { this.choosingPhoto = false; this.scheduleFrameShuffle(); }
    }
  }

  private applyPatch(edit: (profile: PetProfile) => void): void {
    const next: PetProfile = normalizePetProfile(this.profile);
    edit(next);
    this.profileDirty = true;
    this.profile = next;
  }

  private nightScene(): boolean {
    return this.profile.roomLighting === 'system' ? this.appDark : this.profile.roomLighting === 'night';
  }

  private effectiveLampOn(): boolean {
    return this.profile.lampConfigured ? this.profile.lampOn : this.nightScene();
  }

  private shapeIndex(): number {
    if (this.profile.species === 'star-puff') return 2;
    if (this.profile.species === 'cloud-bunny' || this.profile.species === 'matcha-frog') return 1;
    return 0;
  }

  private materialIndex(): number {
    const idx: number = MATERIAL_IDS.indexOf(this.profile.materialId);
    return idx >= 0 ? idx : 0;
  }

  @Builder
  private paletteControls() {
    Row() {
      ForEach(PET_STAGE_SWATCHES, (swatch: PetStageSwatch) => {
        PetLightButton({ appDark: this.appDark, label: swatch.label + (this.profile.paletteId === swatch.id ? '，已选中' : ''),
          icon: $r('sys.symbol.checkmark'), hasIcon: this.profile.paletteId === swatch.id, iconOnly: true,
          swatch: swatch.color, swatchDark: swatch.id === 'sesame-latte', highlighted: this.profile.paletteId === swatch.id,
          run: () : void => {
            this.pulseHaptic();
            this.applyPatch((p: PetProfile): void => { p.paletteId = swatch.id; });
          } })
      }, (swatch: PetStageSwatch): string => swatch.id)
    }.width('100%').justifyContent(FlexAlign.SpaceEvenly)
  }

  @Builder
  private wardrobeTabs() {
    Row({ space: 2 }) {
      ForEach(PET_TABS, (label: string, index: number): void => {
        Button({ type: ButtonType.Capsule, buttonStyle: ButtonStyleMode.NORMAL }) {
          Text(label).fontSize(13).fontWeight(this.tab === index ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(this.tab === index ? AppDesign.onSelected(this.appDark) : AppDesign.muted(this.appDark)).maxLines(1)
        }
        .layoutWeight(1).height(34).padding(0)
        .backgroundColor(this.tab === index ? AppDesign.selected(this.appDark) : Color.Transparent)
        .onClick((): void => { if (this.tab !== index) { this.pulseHaptic(); this.tab = index; } })
      }, (label: string): string => label)
    }
    .width('100%').padding(3).borderRadius(999)
    .backgroundColor(this.appDark ? '#33FFFFFF' : '#12000000')
  }

  @Builder
  private wardrobeControls() {
    Column({ space: 10 }) {
      this.wardrobeTabs()
      if (this.tab === 0) {
        PetChoices({ appDark: this.appDark, labels: SHAPE_LABELS, selected: this.shapeIndex(),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.species = SHAPE_IDS[i] ?? 'mochi-cat'; }) })
      } else if (this.tab === 1) {
        PetChoices({ appDark: this.appDark, labels: MATERIAL_LABELS, selected: this.materialIndex(),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.materialId = MATERIAL_IDS[i]; }) })
      } else if (this.tab === 2) {
        this.paletteControls()
      } else if (this.tab === 3) {
        PetChoices({ appDark: this.appDark, labels: HAT_LABELS, twoRows: true, selected: HAT_IDS.indexOf(this.profile.hat),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.hat = HAT_IDS[i]; }) })
      } else {
        PetChoices({ appDark: this.appDark, labels: EYEWEAR_LABELS, selected: EYEWEAR_IDS.indexOf(this.profile.eyewear),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.eyewear = EYEWEAR_IDS[i]; }) })
      }
    }.width('100%')
  }

  @Builder
  private decorControls() {
    Scroll() {
      Row({ space: 7 }) {
        PetLightButton({ appDark: this.appDark, label: '台灯', hasIcon: true, highlighted: this.profile.lampVisible, icon: $r('sys.symbol.lightbulb'),
          run: (): void => this.applyPatch((p: PetProfile): void => { p.lampVisible = !p.lampVisible; }) })
        if (this.profile.lampVisible) {
          PetLightButton({ appDark: this.appDark, label: '暖光', hasIcon: true, highlighted: this.effectiveLampOn(), icon: $r('sys.symbol.lightbulb'),
            run: (): void => this.handleStageTap('lamp') })
        }
        PetLightButton({ appDark: this.appDark, label: '多肉', hasIcon: true, highlighted: this.profile.plantVisible, icon: $r('sys.symbol.leaf'),
          run: (): void => this.applyPatch((p: PetProfile): void => { p.plantVisible = !p.plantVisible; }) })
        PetLightButton({ appDark: this.appDark, label: '黑胶', hasIcon: true, highlighted: this.profile.vinylVisible, icon: $r('sys.symbol.circle'),
          run: (): void => this.applyPatch((p: PetProfile): void => { p.vinylVisible = !p.vinylVisible; }) })
        PetLightButton({ appDark: this.appDark, label: '软装', hasIcon: true, highlighted: this.profile.roomDetailsVisible, icon: $r('sys.symbol.square_stack_3d'),
          run: (): void => this.applyPatch((p: PetProfile): void => { p.roomDetailsVisible = !p.roomDetailsVisible; }) })
      }.height(46)
    }.width('100%').scrollable(ScrollDirection.Horizontal).scrollBar(BarState.Off)
  }

  @Builder
  private frameControls() {
    Column({ space: 6 }) {
      Row({ space: 8 }) {
        PetLightButton({ appDark: this.appDark, label: this.choosingPhoto ? '正在导入…' :
          (this.profile.framePhotoId ? '更换相集' : '选择照片'), highlighted: true, disabled: this.choosingPhoto,
          run: (): void => { this.pickFramePhoto(); } }).layoutWeight(1)
        if (this.profile.framePhotoId) {
          PetLightButton({ appDark: this.appDark, label: '恢复原画', disabled: this.choosingPhoto, run: (): void => {
            this.frameIndex = 0;
            this.frameOrder = [];
            this.applyPatch((p: PetProfile): void => { p.framePhotoId = ''; p.framePhotoIds = []; p.frameShuffle = false; });
            this.scheduleFrameShuffle();
            this.commitProfile();
          } })
        }
      }.width('100%')
      if (this.profile.framePhotoIds.length > 1) {
        Row({ space: 8 }) {
          Text((this.frameIndex + 1) + ' / ' + this.profile.framePhotoIds.length)
            .fontSize(13).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
          PetLightButton({ appDark: this.appDark, label: this.profile.frameShuffle ? '随机播放：开' : '随机播放：关',
            highlighted: this.profile.frameShuffle, run: (): void => {
              this.applyPatch((p: PetProfile): void => { p.frameShuffle = !p.frameShuffle; });
              this.commitProfile(); this.scheduleFrameShuffle();
            } })
          PetLightButton({ appDark: this.appDark, label: '换一张', run: (): void => this.nextFramePhoto() })
        }.width('100%')
      }
    }.width('100%')
  }

  @Builder
  private focusPanel() {
    Column({ space: 10 }) {
      Row() {
        Text(this.focus === 'pet' ? '装扮' : (this.focus === 'room' ? '布置' : '挂画'))
          .fontSize(16).fontWeight(FontWeight.Bold).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(16).fontColor([AppDesign.text(this.appDark)]).hitTestBehavior(HitTestMode.None)
        }
        .width(34).height(34).padding(0)
        .backgroundColor(this.appDark ? '#26FFFFFF' : '#12000000')
        .accessibilityText('返回全景')
        .onClick((): void => { this.sheetOpen = false; })
      }.width('100%').alignItems(VerticalAlign.Center)
      if (this.focus === 'pet') {
        this.wardrobeControls()
      } else if (this.focus === 'room') {
        PetChoices({ appDark: this.appDark, labels: LIGHT_LABELS, selected: LIGHT_MODES.indexOf(this.profile.roomLighting),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.roomLighting = LIGHT_MODES[i] ?? 'system'; }) })
        this.decorControls()
      } else {
        this.frameControls()
      }
    }
    .width(Math.min(478, this.screenWidth - 24)).padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(28)
    .backgroundColor(this.appDark ? '#CC24221E' : '#DCF6F2E9')
    .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
    .border({ width: 0.5, color: this.appDark ? '#30FFFFFF' : '#28FFFFFF' })
    .shadow({ radius: 20, color: '#280C0804', offsetY: 6 })
    .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
  }

  @Builder
  private closeButton() {
    PetLightButton({ appDark: this.appDark, label: '关闭小贴空间', hasIcon: true, iconOnly: true,
      icon: $r('sys.symbol.xmark'), run: (): void => this.closeSpace() })
  }

  private dockHeight(): number {
    return this.sheetOpen && this.focus === 'pet' && this.tab === 3 ? 218 : 168;
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      Column()
        .width('100%').height('100%')
        .backgroundColor(this.appDark ? '#171816' : '#F6F3EB')
        .opacity(this.backdropOpacity()).hitTestBehavior(HitTestMode.None)

      Stack() {
        PetStage3D({
          species: this.profile.species,
          paletteId: this.profile.paletteId,
          materialId: this.profile.materialId,
          hat: this.profile.hat,
          eyewear: this.profile.eyewear,
          showLamp: this.profile.lampVisible,
          showPlant: this.profile.plantVisible,
          showVinyl: this.profile.vinylVisible,
          showRoomDetails: this.profile.roomDetailsVisible || this.focus === 'frame',
          focus: this.focus,
          framePhotoUri: this.framePhotoUri(),
          lampOn: this.effectiveLampOn(),
          darkMode: this.open ? this.nightScene() : this.appDark,
          albumCoverUris: this.albumCoverUris,
          expanded: this.open,
          stagePaused: this.backgrounded || (!this.open && !this.hostVisible),
          originNormX: (petHomeX(this.screenWidth) + PET_ICON_SIZE / 2) / Math.max(1, this.screenWidth),
          originNormY: (petHomeY(this.screenHeight, this.safeTop, this.safeBottom) + PET_ICON_SIZE / 2) / Math.max(1, this.screenHeight),
          originScaleRatio: 0.31,
          onSpringProgress: (p: number): void => this.onFlight(p),
          onStageTap: (target: string): void => this.handleStageTap(target)
        })
      }
      .width('100%').height('100%')
      .hitTestBehavior(this.open ? HitTestMode.Default : HitTestMode.None)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])

      if (this.open) {
        Row({ space: 12 }) {
          this.closeButton()
          Text(this.profile.name + '空间').fontSize(21).fontWeight(FontWeight.Bold).fontColor(AppDesign.text(this.appDark))
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).hitTestBehavior(HitTestMode.None)
            .height(44).padding({ left: 16, right: 16 }).borderRadius(999)
            .backgroundColor(this.appDark ? '#B82D2B27' : '#CCF6F2E9')
            .backgroundBlurStyle(BlurStyle.COMPONENT_THICK)
            .border({ width: 0.5, color: this.appDark ? '#30FFFFFF' : '#28FFFFFF' })
            .shadow({ radius: 12, color: this.appDark ? '#38000000' : '#14000000', offsetY: 4 })
        }
        .height(52).width(this.screenWidth - 32).zIndex(2).position({ x: 16, y: this.safeTop + 8 })
        .hitTestBehavior(HitTestMode.Default)

        Stack({ alignContent: Alignment.Bottom }) {
          if (this.panelReady && this.sheetOpen) {
            this.focusPanel()
          } else if (!this.sheetOpen && this.springProgress >= .72) {
            Row({ space: 6 }) {
              PetLightButton({ appDark: this.appDark, label: '装扮', hasIcon: true, icon: $r('sys.symbol.paintpalette'),
                run: (): void => this.openPanel('pet') })
              PetLightButton({ appDark: this.appDark, label: '布置', hasIcon: true, icon: $r('sys.symbol.square_stack_3d'),
                run: (): void => this.openPanel('room') })
              PetLightButton({ appDark: this.appDark, label: '挂画', hasIcon: true, icon: $r('sys.symbol.picture_on_square'),
                run: (): void => this.openPanel('frame') })
            }.justifyContent(FlexAlign.Center).hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
          }
        }.width('100%').height(this.dockHeight()).align(Alignment.Bottom).zIndex(2)
          .position({ x: 0, y: this.screenHeight - this.safeBottom - this.dockHeight() - 16 })
          .hitTestBehavior(HitTestMode.None)
      }
    }
    .width('100%').height('100%').clip(true)
    .visibility(this.open || this.hostVisible ? Visibility.Visible : Visibility.Hidden)
    .accessibilityLevel(this.open ? 'auto' : 'no-hide-descendants')
    .hitTestBehavior(this.open ? HitTestMode.Default : HitTestMode.BLOCK_DESCENDANTS)
  }
}


@Component
struct PetChoices {
  @Prop appDark: boolean = false;
  @Prop labels: string[] = [];
  @Prop selected: number = 0;
  @Prop twoRows: boolean = false;
  onSelect: (index: number) => void = () => {};

  @Builder
  private choicesRow(labels: string[], offset: number) {
    Row({ space: 6 }) {
      ForEach(labels, (label: string, index: number): void => {
        Button({ type: ButtonType.ROUNDED_RECTANGLE, buttonStyle: index + offset === this.selected ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
          Text(label).fontSize(13).fontWeight(index + offset === this.selected ? FontWeight.Medium : FontWeight.Regular)
            .fontColor(AppDesign.choiceText(this.appDark, index + offset === this.selected)).maxLines(1)
        }
        .layoutWeight(1).height(38).padding(0).borderRadius(12)
        .backgroundColor(index + offset === this.selected ? AppDesign.selected(this.appDark) : (this.appDark ? '#24FFFFFF' : '#0E000000'))
        .accessibilityText(label + (index + offset === this.selected ? '，已选中' : ''))
        .onClick((): void => { if (index + offset !== this.selected) this.onSelect(index + offset); })
      }, (label: string): string => label)
    }.width('100%')
  }

  build() {
    if (this.twoRows) {
      Column({ space: 6 }) {
        this.choicesRow(this.labels.slice(0, 4), 0)
        this.choicesRow(this.labels.slice(4), 4)
      }.width('100%')
    } else {
      this.choicesRow(this.labels, 0)
    }
  }
}

@Component
struct PetLightButton {
  @Prop appDark: boolean = false;
  @Prop label: string = '';
  @Prop icon: Resource = $r('sys.symbol.paintpalette');
  @Prop highlighted: boolean = false;
  @Prop hasIcon: boolean = false;
  @Prop iconOnly: boolean = false;
  @Prop swatch: string = '';
  @Prop swatchDark: boolean = false;
  @Prop disabled: boolean = false;
  run: () => void = () => {};

  private buttonWidth(): number {
    return this.iconOnly ? 44 : Math.max(48, this.label.length * 14 + (this.hasIcon ? 50 : 26));
  }

  private ink(): string {
    return this.swatch ? AppDesign.text(this.swatchDark) : AppDesign.choiceText(this.appDark,this.highlighted);
  }

  build() {
    Button({ type: this.iconOnly ? ButtonType.Circle : ButtonType.Capsule,
      buttonStyle: this.highlighted ? ButtonStyleMode.EMPHASIZED : ButtonStyleMode.NORMAL }) {
      Row({ space: 5 }) {
        if (this.hasIcon) SymbolGlyph(this.icon).fontSize(this.iconOnly ? 18 : 16).fontColor([this.ink()])
        if (!this.iconOnly) Text(this.label).fontSize(14).fontWeight(FontWeight.Medium).fontColor(this.ink()).maxLines(1)
      }.height(44).width('100%').justifyContent(FlexAlign.Center)
        .padding({ left: this.iconOnly ? 0 : 8, right: this.iconOnly ? 0 : 8 })
        .hitTestBehavior(HitTestMode.None)
    }.width(this.buttonWidth()).height(44).padding(0)
      .backgroundColor(this.swatch ? this.swatch :
        (this.highlighted ? AppDesign.selected(this.appDark) : (this.appDark ? '#B82D2B27' : '#CCF6F2E9')))
      .backgroundBlurStyle(this.swatch || this.highlighted ? BlurStyle.NONE : BlurStyle.COMPONENT_THICK)
      .border(this.swatch ?
        { width: this.highlighted ? 2 : 0.5, color: this.highlighted ? AppDesign.selected(this.appDark) : '#28FFFFFF' } :
        (this.highlighted ? { width: 0, color: Color.Transparent } :
          { width: 0.5, color: this.appDark ? '#30FFFFFF' : '#28FFFFFF' }))
      .shadow(this.swatch ? { radius: 0, color: Color.Transparent, offsetY: 0 } :
        { radius: this.highlighted ? 10 : 12, color: this.appDark ? '#38000000' : '#14000000',
          offsetY: this.highlighted ? 3 : 4 })
      .enabled(!this.disabled)
      .accessibilityText(this.label + (this.highlighted && !this.iconOnly ? '，已选中' : ''))
      .onClick(():void => this.run())
  }
}
