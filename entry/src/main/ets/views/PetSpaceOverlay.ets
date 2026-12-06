import { PET_BEACH_CASTLE, PET_BEACH_CHEST, PET_BEACH_FLAG, PET_BEACH_OPEN, PET_WORLD_LIGHTS, PET_WORLD_POWER, PET_WORLD_PROP, PET_WORLD_DETAIL, petWorldHas, PET_WORLDS, PET_WORLD_LABELS, petWorldBackdrop } from '../model/PetWorld';
import { common } from '@kit.AbilityKit';
import { image } from '@kit.ImageKit';
import lazy { discardUnsharedImage, shareGifFile, shareImageFile, writeShareGif, writeSharePixelMap } from '../model/ImageShare';
import { ShareImageFooter } from './ShareImageFooter';
import { petAppearanceKey } from '../model/PetProfile';
import { SymbolGlyphModifier } from '@kit.ArkUI';
import { HdsNavigation, HdsNavigationTitleMode, IconStyleMode } from '@kit.UIDesignKit';
import { navigationChrome } from '../model/NavigationChrome';
import { immersiveChrome, sheetBackground, sheetMaterial } from '../model/ChromeMaterial';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { vibrator } from '@kit.SensorServiceKit';
import { AppDesign } from '../model/AppDesign';
import { MaterialAsset, readExistingMaterials } from '../model/MaterialAssets';
import { filterMaterialAssets } from '../model/MaterialBinding';
import {
  PetEyewear,
  PetHat,
  PetProfile,
  PetSpecies,
  PetRoomLighting,
  normalizePetProfile
} from '../model/PetProfile';
import { PET_STAGE_SWATCHES, PetStageSwatch } from '../model/PetStagePalette';
import { PET_SHOWCASE_ACTIONS, PetBehaviorState, petStateSpec } from '../model/PetStateMachine';
import { PetReaction } from '../model/PetPoseEngine';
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
const PET_TABS: string[] = ['形态', '材质', '配色', '头饰', '眼饰', '动作'];
const EYEWEAR_LABELS: string[] = ['无', '圆框眼镜', '墨镜', '星星贴'];
const ACTION_LABELS: string[] = PET_SHOWCASE_ACTIONS.map((a: PetBehaviorState): string => petStateSpec(a).label);
export const PET_ICON_SIZE: number = 74;
const PET_SPACE_CAPTURE: string = 'petSpaceCapture';
const PET_SPACE_SEND: string = 'petSpaceSend';
const PET_SHARE_WIDTH: number = 344;
const SHARE_POSE_IDS: string[] = ['wave', 'celebrate', 'peek', 'sleep'];
const PET_GIF_FRAMES: number = 30;
const PET_GIF_INTERVAL_MS: number = 50;
const PET_GIF_DELAY_CS: number = 5;
const PET_GIF_TARGET_WIDTH: number = 480;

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
  @State private panelFocus: PetCameraFocus = '';
  @State private panelReady: boolean = false;
  @State private tab: number = 1;
  @State private activeAction: PetBehaviorState = 'wave';
  @State private actionTriggerSeq: number = 0;
  @State private actionTriggerKind: PetReaction = 'wave';
  @State private choosingPhoto: boolean = false;
  @State private frameIndex: number = 0;
  @State private shareStageReady: boolean = false;
  @State private shareBuilding: boolean = false;
  @State private shareMenuOpen: boolean = false;
  @State private shareGifStatus: string = '';
  @State private sharePose: string = '';
  private shareRequest: number = 0;
  private shareRoom: image.PixelMap | null = null;
  private shareRoomHeight: number = 344;
  private frameOrder: number[] = [];
  private shuffleTimer: number = -1;
  private albumTimer: number = -1;
  private panelTimer: number = -1;
  @State private backdropAlpha: number = 0;
  @State private dockVisible: boolean = false;
  private alive: boolean = false;
  private albumRequest: number = 0;
  private profileDirty: boolean = false;
  private appearanceTimer: number = -1;

  aboutToAppear(): void {
    this.alive = true;
    this.syncProfile();
    this.onOpenChanged();
  }

  aboutToDisappear(): void {
    this.alive = false;
    ++this.shareRequest;
    clearTimeout(this.panelTimer);
    clearTimeout(this.albumTimer);
    clearTimeout(this.shuffleTimer);
    this.commitProfile();
  }

  private syncProfile(): void {
    if (!this.profileDirty) this.profile = normalizePetProfile(this.initialProfile);
  }

  private commitProfile(): void {
    clearTimeout(this.appearanceTimer);
    this.appearanceTimer = -1;
    if (!this.profileDirty) return;
    this.profileDirty = false;
    this.onSave(this.profile);
  }

  private onBackgroundChanged(): void {
    if (this.backgrounded) {
      this.shareMenuOpen = false;
      this.shareGifStatus = '';
      this.commitProfile();
    }
    this.scheduleFrameShuffle();
  }

  private onOpenChanged(): void {
    clearTimeout(this.albumTimer);
    const request = ++this.albumRequest;
    if (this.open && this.alive) {
      this.dockVisible = false;
      this.getUIContext().animateTo({ duration: 340, curve: Curve.FastOutSlowIn }, (): void => {
        this.backdropAlpha = 1;
      });
      this.albumTimer = setTimeout((): void => {
        if (!this.open || !this.alive) return;
        this.loadAlbumCovers(request);
      }, 1250);
    } else if (!this.open) {
      ++this.shareRequest;
      this.shareMenuOpen = false;
      this.shareGifStatus = '';
      this.shareStageReady = false;
      this.dockVisible = false;
      this.sheetOpen = false;
      this.getUIContext().animateTo({ duration: 280, curve: Curve.FastOutSlowIn }, (): void => {
        this.backdropAlpha = 0;
      });
      this.commitProfile();
    }
    this.scheduleFrameShuffle();
  }

  private onFlight(progress: number): void {
    if (progress === 0 && !this.open) this.onReturnSettled();
    const shareReady = this.open && progress >= .995;
    if (shareReady !== this.shareStageReady) this.shareStageReady = shareReady;
    const showDock = this.open && progress >= .72;
    if (showDock !== this.dockVisible) this.dockVisible = showDock;
  }

  private backdropOpacity(): number {
    return this.backdropAlpha;
  }

  private async loadAlbumCovers(request: number): Promise<void> {
    try {
      const hostContext = this.getUIContext().getHostContext();
      if (!hostContext) return;
      const albums: MaterialAsset[] = filterMaterialAssets(await readExistingMaterials(hostContext.filesDir)??[], '专辑');
      const uris: string[] = [];
      for (const item of albums) {
        const src: string = item.albumCover || item.original;
        if (src && !uris.includes(src)) uris.push(src);
      }
      if (this.alive && this.open && request === this.albumRequest) this.albumCoverUris = uris;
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
    if (this.profile.world==='beach' && (target==='beach-castle'||target==='beach-chest')) {
      this.toggleBeachPlay(target==='beach-castle'?PET_BEACH_FLAG:PET_BEACH_OPEN);
      return;
    }
    if(this.profile.world!=='room'&&target==='world-light'){
      if(this.stageDark())this.toggleWorldDecor(PET_WORLD_POWER);
      return;
    }
    if(target==='frame'&&this.profile.world==='room'){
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
    const wasOpen = this.sheetOpen;
    this.focus = focus;
    this.panelFocus = focus;
    this.sheetOpen = true;
    if (wasOpen) this.onPanelChanged();
  }

  private onPanelChanged(): void {
    clearTimeout(this.panelTimer);
    if (!this.sheetOpen) {
      this.panelReady = false;
      this.focus = '';
      if (!this.open) this.commitProfile();
      return;
    }
    if (this.focus) this.panelFocus = this.focus;
    this.panelReady = false;
    this.panelTimer = setTimeout((): void => {
      if (!this.alive || !this.open || !this.sheetOpen) return;
      this.panelReady = true;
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

  private stageDark():boolean {return this.open?this.nightScene():this.appDark;}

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
        .layoutWeight(1).height(38).padding(0)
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
      } else if (this.tab === 4) {
        PetChoices({ appDark: this.appDark, labels: EYEWEAR_LABELS, selected: EYEWEAR_IDS.indexOf(this.profile.eyewear),
          onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.eyewear = EYEWEAR_IDS[i]; }) })
      } else {
        PetChoices({ appDark: this.appDark, labels: ACTION_LABELS, twoRows: true, selected: PET_SHOWCASE_ACTIONS.indexOf(this.activeAction),
          onSelect: (i: number): void => {
            const state: PetBehaviorState = PET_SHOWCASE_ACTIONS[i] ?? 'wave';
            this.activeAction = state;
            this.actionTriggerKind = petStateSpec(state).reaction;
            this.actionTriggerSeq += 1;
            this.pulseHaptic();
          } })
      }
    }.width('100%')
  }

  private roomControlWidth(): number {
    return Math.max(0, (Math.min(478, this.screenWidth - 24) - 44) / 3);
  }

  private worldDecor(): number {
    return this.profile.world === 'beach' ? this.profile.beachDecor : this.profile.glasshouseDecor;
  }

  private toggleWorldDecor(bit: number): void {
    if (this.profile.world === 'room') return;
    this.pulseHaptic();
    this.applyPatch((p: PetProfile): void => {
      if (p.world === 'beach') p.beachDecor ^= bit;
      else if (p.world === 'glasshouse') p.glasshouseDecor ^= bit;
    });
    this.commitProfile();
  }

  private toggleBeachPlay(bit:number):void {
    this.pulseHaptic();
    this.applyPatch((p:PetProfile):void=>{p.beachPlay^=bit;});
    this.commitProfile();
  }

  @Builder
  private worldDecorControls() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        PetLightButton({ appDark: this.appDark, label: this.profile.world === 'beach' ? '潮线灯' : '星星灯',
          hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(),
          highlighted: petWorldHas(this.worldDecor(), PET_WORLD_LIGHTS), icon: $r('sys.symbol.lightbulb'),
          run: (): void => this.toggleWorldDecor(PET_WORLD_LIGHTS) })
        PetLightButton({ appDark: this.appDark, label: '夜间点亮',
          hasIcon: false, inline: true, fixedWidth: this.roomControlWidth(),
          disabled: !petWorldHas(this.worldDecor(), PET_WORLD_LIGHTS),
          highlighted: petWorldHas(this.worldDecor(), PET_WORLD_POWER), icon: $r('sys.symbol.lightbulb'),
          run: (): void => this.toggleWorldDecor(PET_WORLD_POWER) })
      }.width('100%')
      Row({ space: 6 }) {
        PetLightButton({ appDark: this.appDark, label: this.profile.world === 'beach' ? '遮阳伞' : '盆栽',
          hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(),
          highlighted: petWorldHas(this.worldDecor(), PET_WORLD_PROP), icon: $r('sys.symbol.leaf'),
          run: (): void => this.toggleWorldDecor(PET_WORLD_PROP) })
        PetLightButton({ appDark: this.appDark, label: this.profile.world === 'beach' ? '木栈桥' : '花架',
          hasIcon: false, inline: true, fixedWidth: this.roomControlWidth(),
          highlighted: petWorldHas(this.worldDecor(), PET_WORLD_DETAIL), icon: $r('sys.symbol.square_stack_3d'),
          run: (): void => this.toggleWorldDecor(PET_WORLD_DETAIL) })
      }.width('100%')
      if (this.profile.world==='beach') {
        Row({space:6}) {
          PetLightButton({appDark:this.appDark,label:'沙堡',hasIcon:false, inline:true, fixedWidth:this.roomControlWidth(),
            highlighted:petWorldHas(this.profile.beachPlay,PET_BEACH_CASTLE),icon:$r('sys.symbol.flag'),
            run:():void=>this.toggleBeachPlay(PET_BEACH_CASTLE)})
          PetLightButton({appDark:this.appDark,label:'贝壳箱',hasIcon:false, inline:true, fixedWidth:this.roomControlWidth(),
            highlighted:petWorldHas(this.profile.beachPlay,PET_BEACH_CHEST),icon:$r('sys.symbol.square_stack_3d'),
            run:():void=>this.toggleBeachPlay(PET_BEACH_CHEST)})
        }.width('100%')
      }
    }.width('100%')
  }

  @Builder
  private decorControls() {
    Column({ space: 6 }) {
      Row({ space: 6 }) {
        PetLightButton({ appDark: this.appDark, label: '台灯', hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(), highlighted: this.profile.lampVisible,
          icon: $r('sys.symbol.lightbulb'), run: (): void => this.applyPatch((p: PetProfile): void => { p.lampVisible = !p.lampVisible; }) })
        PetLightButton({ appDark: this.appDark, label: '暖光', hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(),
          disabled: !this.profile.lampVisible, highlighted: this.profile.lampVisible && this.effectiveLampOn(),
          icon: $r('sys.symbol.lightbulb'), run: (): void => this.handleStageTap('lamp') })
        PetLightButton({ appDark: this.appDark, label: '多肉', hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(), highlighted: this.profile.plantVisible,
          icon: $r('sys.symbol.leaf'), run: (): void => this.applyPatch((p: PetProfile): void => { p.plantVisible = !p.plantVisible; }) })
      }.width('100%')
      Row({ space: 6 }) {
        PetLightButton({ appDark: this.appDark, label: '黑胶', hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(), highlighted: this.profile.vinylVisible,
          icon: $r('sys.symbol.circle'), run: (): void => this.applyPatch((p: PetProfile): void => { p.vinylVisible = !p.vinylVisible; }) })
        PetLightButton({ appDark: this.appDark, label: '软装', hasIcon: true, inline: true, fixedWidth: this.roomControlWidth(), highlighted: this.profile.roomDetailsVisible,
          icon: $r('sys.symbol.square_stack_3d'), run: (): void => this.applyPatch((p: PetProfile): void => { p.roomDetailsVisible = !p.roomDetailsVisible; }) })
      }.width('100%')
    }.width('100%')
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
        Text(this.panelFocus === 'pet' ? '装扮' : (this.panelFocus === 'room' ? '布置' : '挂画'))
          .fontSize(16).fontWeight(FontWeight.Bold).fontColor(AppDesign.text(this.appDark)).layoutWeight(1)
        Button({ type: ButtonType.Circle, buttonStyle: ButtonStyleMode.NORMAL }) {
          SymbolGlyph($r('sys.symbol.xmark')).fontSize(16).fontColor([AppDesign.text(this.appDark)]).hitTestBehavior(HitTestMode.None)
        }
        .width(44).height(44).padding(0)
        .attributeModifier(immersiveChrome(this.appDark, false))
        .accessibilityText('返回全景')
        .onClick((): void => { this.sheetOpen = false; })
      }.width('100%').alignItems(VerticalAlign.Center)
      Scroll() {
        Column({ space: 10 }) {
          if (this.panelFocus === 'pet') {
            this.wardrobeControls()
          } else if (this.panelFocus === 'room') {
            PetChoices({ appDark:this.appDark, labels:PET_WORLD_LABELS, selected:PET_WORLDS.indexOf(this.profile.world),
              onSelect:(i:number):void=>this.applyPatch((p:PetProfile):void=>{p.world=PET_WORLDS[i]??'room';}) })
            PetChoices({ appDark: this.appDark, labels: LIGHT_LABELS, selected: LIGHT_MODES.indexOf(this.profile.roomLighting),
              onSelect: (i: number): void => this.applyPatch((p: PetProfile): void => { p.roomLighting = LIGHT_MODES[i] ?? 'system'; }) })
            if (this.profile.world === 'room') { this.decorControls() } else { this.worldDecorControls() }
          } else {
            this.frameControls()
          }
        }.width('100%')
      }.width('100%').constraintSize({maxHeight:Math.max(40,this.dockHeight()-82)})
        .scrollBar(BarState.Auto).edgeEffect(EdgeEffect.Spring)

    }
    .width(Math.min(478, this.screenWidth - 24)).padding({ left: 16, right: 16, top: 14, bottom: 14 })
    .borderRadius(24).clip(true).backgroundColor(sheetBackground(this.appDark))
    .systemMaterial(sheetMaterial(this.appDark))
    .shadow({ radius: 20, color: '#330C0804', offsetY: 6 })
    .transition(TransitionEffect.asymmetric(
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 14 })).animation({ duration: 200, curve: Curve.Friction }),
      TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 10 })).animation({ duration: 150, curve: Curve.EaseIn })
    ))
    .hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
  }

  @Builder
  private shareArtwork() {
    Column() {
      if (this.shareRoom) {
        Image(this.shareRoom).width('100%').height(this.shareRoomHeight).objectFit(ImageFit.Fill).syncLoad(true)
      }
      ShareImageFooter()
    }.width(PET_SHARE_WIDTH).height(this.shareRoomHeight + 38).backgroundColor(petWorldBackdrop(this.profile.world,this.nightScene()))
  }

  @Builder
  private petShareMenu() {
    Menu() {
      MenuItem({ content: '分享动图 GIF' }).onClick((): void => {
        this.shareMenuOpen = false;
        this.prepareShareGif();
      })
      MenuItem({ content: '分享静态海报' }).onClick((): void => {
        this.shareMenuOpen = false;
        this.prepareShare();
      })
    }
  }

  private async prepareShareGif(): Promise<void> {
    if (!this.alive || !this.open || !this.shareStageReady || this.sheetOpen || this.shareBuilding) return;
    const ui = this.getUIContext();
    const context = ui.getHostContext() as common.UIAbilityContext | undefined;
    if (!context) return;
    const request = ++this.shareRequest;
    this.shareBuilding = true;
    this.shareMenuOpen = false;
    this.shareGifStatus = '准备录制动图…';
    const frames: image.PixelMap[] = [];
    try {
      // Trigger a lively pet reaction so the recorded loop is expressive immediately.
      const reaction: PetReaction = this.activeAction === 'sleep' ? 'wave' : (this.activeAction as PetReaction);
      this.actionTriggerKind = reaction;
      this.actionTriggerSeq++;
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 60); });

      const snap = ui.getComponentSnapshot();
      const minVp = Math.min(this.screenWidth, this.screenHeight);
      const captureScale = Math.min(1, PET_GIF_TARGET_WIDTH / Math.max(1, ui.vp2px(minVp)));

      for (let i = 0; i < PET_GIF_FRAMES; i++) {
        if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) return;
        this.shareGifStatus = '录制动图 ' + (i + 1) + '/' + PET_GIF_FRAMES;
        const t0 = Date.now();
        const frame = await snap.get(PET_SPACE_CAPTURE, { scale: captureScale, waitUntilRenderFinished: false });
        if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) {
          await frame.release().catch(() => {});
          return;
        }
        const info = await frame.getImageInfo();
        const fw = info.size.width;
        const fh = info.size.height;
        if (fw > 0 && fh > 0) {
          // Frame the pet room cleanly (4:5 vertical card ~480x600 on phones, 1:1 square on tablets)
          const isPortrait = fh > fw * 1.25;
          const targetW = isPortrait ? fw : Math.min(fw, fh);
          const targetH = isPortrait ? Math.min(fh, Math.round(fw * 1.25)) : targetW;
          const cropX = Math.max(0, Math.floor((fw - targetW) / 2));
          const cropY = Math.max(0, Math.min(fh - targetH, Math.floor((fh - targetH) * 0.46)));
          if (targetW > 0 && targetH > 0 && (targetW < fw || targetH < fh)) {
            await frame.crop({ x: cropX, y: cropY, size: { width: targetW, height: targetH } });
          }
          frames.push(frame);
        } else {
          await frame.release().catch(() => {});
        }
        const elapsed = Date.now() - t0;
        const waitMs = Math.max(4, PET_GIF_INTERVAL_MS - elapsed);
        if (i + 1 < PET_GIF_FRAMES) {
          await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, waitMs); });
        }
      }

      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) return;
      if (frames.length < 4) throw new Error('录制帧数不足');
      this.shareGifStatus = '正在生成 GIF…';
      const path = await writeShareGif(context, frames, PET_GIF_DELAY_CS);
      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) {
        discardUnsharedImage(path).catch(() => {});
        return;
      }
      this.shareGifStatus = '';
      await shareGifFile(context, path, 'sharePetSpace', this.profile.name + '空间动图');
    } catch (_) {
      if (this.alive && this.open && request === this.shareRequest) {
        ui.getPromptAction().showToast({ message: '动图生成失败，请重试' });
      }
    } finally {
      this.shareGifStatus = '';
      for (let i = 0; i < frames.length; i++) {
        await frames[i].release().catch(() => {});
      }
      this.shareBuilding = false;
    }
  }

  private async prepareShare(): Promise<void> {
    if (!this.alive || !this.open || !this.shareStageReady || this.sheetOpen || this.shareBuilding) return;
    const ui = this.getUIContext();
    const context = ui.getHostContext() as common.UIAbilityContext | undefined;
    if (!context) return;
    const idx = Math.floor(Math.random() * SHARE_POSE_IDS.length);
    const request = ++this.shareRequest;
    this.shareBuilding = true;
    this.sharePose = SHARE_POSE_IDS[idx];
    let room: image.PixelMap | null = null, poster: image.PixelMap | null = null;
    try {
      await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, 90); });
      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) return;
      const snap = ui.getComponentSnapshot();
      const captureScale = Math.min(1, 1800 / ui.vp2px(Math.max(this.screenWidth, this.screenHeight)));
      room = await snap.get(PET_SPACE_CAPTURE, { scale: captureScale, waitUntilRenderFinished: true });
      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) return;
      const size = (await room.getImageInfo()).size;
      if (!size.width || !size.height) throw new Error('未能截图');
      this.shareRoom = room;
      this.shareRoomHeight = PET_SHARE_WIDTH * size.height / size.width;
      const scale = Math.min(3, 1440 / ui.vp2px(Math.max(PET_SHARE_WIDTH, this.shareRoomHeight + 38)));
      poster = await snap.createFromBuilder(() => { this.shareArtwork(); }, 120, true, { scale: scale, waitUntilRenderFinished: true });
      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) return;
      const path = await writeSharePixelMap(context, poster, false);
      if (!this.alive || !this.open || this.backgrounded || request !== this.shareRequest) {
        discardUnsharedImage(path).catch(() => {});
        return;
      }
      await shareImageFile(context, path, false, 'sharePetSpace', this.profile.name + '空间');
    } catch (_) {
      if (this.alive && this.open && request === this.shareRequest) ui.getPromptAction().showToast({ message: '未能打开分享，请重试' });
    } finally {
      this.sharePose = '';
      this.shareRoom = null;
      if (room) await room.release().catch(() => {});
      if (poster) await poster.release().catch(() => {});
      this.shareBuilding = false;
    }
  }

  private dockHeight(): number {
    const activeFocus = this.panelFocus || this.focus;
    const content=activeFocus==='room'?(this.profile.world==='beach'?348:300):
      activeFocus==='frame'?360:(this.tab===3||this.tab===5?242:208);
    return Math.max(120,Math.min(content,this.screenHeight-this.safeTop-this.safeBottom-106));
  }

  private atmosphere(): Resource {
    if (this.profile.world === 'beach') {
      return this.stageDark() ? $rawfile('pet3d/sky_beach_night.jpg') : $rawfile('pet3d/sky_beach_day.jpg');
    }
    return this.stageDark() ? $rawfile('pet3d/sky_glasshouse_night.jpg') : $rawfile('pet3d/sky_glasshouse_day.jpg');
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
      if (!this.open || this.profile.world === 'room') {
        Column().width('100%').height('100%')
          .backgroundColor(this.open ? petWorldBackdrop('room',this.stageDark()) : (this.appDark ? '#171816' : '#F6F3EB'))
          .opacity(this.backdropOpacity()).hitTestBehavior(HitTestMode.None)
      }

      Stack() {
        if (this.open && this.profile.world === 'room') {
          Column().width('100%').height('100%')
            .backgroundColor(petWorldBackdrop('room', this.stageDark()))
            .opacity(this.backdropOpacity()).hitTestBehavior(HitTestMode.None)
        } else if (this.open && this.profile.world !== 'room') {
          Image(this.atmosphere()).width('100%').height('100%').objectFit(ImageFit.Fill)
            .backgroundColor(petWorldBackdrop(this.profile.world,this.stageDark()))
            .opacity(this.backdropOpacity()).hitTestBehavior(HitTestMode.None)
        }
        PetStage3D({
          species: this.profile.species,
          world: this.profile.world,
          worldDecor: this.worldDecor(),
          beachPlay: this.profile.beachPlay,
          paletteId: this.profile.paletteId,
          materialId: this.profile.materialId,
          hat: this.profile.hat,
          eyewear: this.profile.eyewear,
          showLamp: this.profile.world==='room'&&this.profile.lampVisible,
          showPlant: this.profile.world==='room'&&this.profile.plantVisible,
          showVinyl: this.profile.world==='room'&&this.profile.vinylVisible,
          showRoomDetails: this.profile.roomDetailsVisible || this.focus === 'frame',
          focus: this.focus,
          framePhotoUri: this.framePhotoUri(),
          lampOn: this.effectiveLampOn(),
          darkMode: this.stageDark(),
          actionTriggerSeq: this.actionTriggerSeq,
          actionTriggerKind: this.actionTriggerKind,
          albumCoverUris: this.albumCoverUris,
          expanded: this.open,
          stagePaused: this.backgrounded || (!this.open && !this.hostVisible),
          sharePose: this.sharePose,
          originNormX: (petHomeX(this.screenWidth) + PET_ICON_SIZE / 2) / Math.max(1, this.screenWidth),
          originNormY: (petHomeY(this.screenHeight, this.safeTop, this.safeBottom) + PET_ICON_SIZE / 2) / Math.max(1, this.screenHeight),
          originScaleRatio: 0.31,
          onSpringProgress: (p: number): void => this.onFlight(p),
          onStageTap: (target: string): void => this.handleStageTap(target)
        })
      }
      .id(PET_SPACE_CAPTURE).width('100%').height('100%')
      .hitTestBehavior(this.open ? HitTestMode.Default : HitTestMode.None)
      .ignoreLayoutSafeArea([LayoutSafeAreaType.SYSTEM], [LayoutSafeAreaEdge.TOP, LayoutSafeAreaEdge.BOTTOM])

      if (this.open) {
        HdsNavigation() {
        }.titleMode(HdsNavigationTitleMode.MINI)
          .titleBar({ enableComponentSafeArea: true, avoidLayoutSafeArea: true, content: {
            title: { mainTitle: this.profile.name + '空间' },
            backIcon: { icon: new SymbolGlyphModifier($r('sys.symbol.xmark')).fontSize(20).fontColor([AppDesign.text(this.stageDark())]),
              label: '关闭小贴空间', type: IconStyleMode.NORMAL, isEnabled: true, action: () => this.closeSpace() },
            menu: { maxCount: 1, value: [{ content: {
              icon: new SymbolGlyphModifier($r('sys.symbol.rectangle_and_arrowshape_turn_up_right')).fontColor([AppDesign.text(this.stageDark())]),
              label: '分享小贴空间', componentId: 'sharePetSpace', type: IconStyleMode.NORMAL,
              isEnabled: this.shareStageReady && !this.sheetOpen && !this.shareBuilding,
              action: () => { this.shareMenuOpen = true; }
            } }] }
          }, style: navigationChrome(this.stageDark(), false, false) })
          .hideBackButton(false).hideToolBar(true).mode(NavigationMode.Stack).backgroundColor(Color.Transparent)
          .width('100%').height(this.safeTop + 68).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP])
          .zIndex(2).hitTestBehavior(HitTestMode.Transparent)

        // Native menu anchor for sharePetSpace (GIF / Static Poster)
        Column()
          .width(1)
          .height(1)
          .position({ x: this.screenWidth - 20, y: this.safeTop + 56 })
          .zIndex(3)
          .hitTestBehavior(HitTestMode.None)
          .bindMenu(this.shareMenuOpen, this.petShareMenu, {
            placement: Placement.BottomRight,
            onDisappear: (): void => { this.shareMenuOpen = false; }
          })

        // Subtle recording / encoding progress pill (outside PET_SPACE_CAPTURE so never recorded in GIF)
        if (this.shareGifStatus.length > 0) {
          Row({ space: 8 }) {
            LoadingProgress()
              .width(16)
              .height(16)
              .color(AppDesign.text(this.stageDark()))
            Text(this.shareGifStatus)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(AppDesign.text(this.stageDark()))
          }
          .height(36)
          .padding({ left: 14, right: 16 })
          .borderRadius(18)
          .backgroundColor(this.stageDark() ? '#CC22211E' : '#E6F8F5EE')
          .shadow({ radius: 14, color: '#26000000', offsetY: 4 })
          .position({ x: Math.max(16, (this.screenWidth - 156) / 2), y: this.safeTop + 64 })
          .zIndex(3)
          .hitTestBehavior(HitTestMode.None)
        }

        Stack({ alignContent: Alignment.Bottom }) {
          if (this.panelReady && this.sheetOpen) {
            this.focusPanel()
          }
          if (!this.sheetOpen && this.dockVisible) {
            Row({ space: 4 }) {
              PetLightButton({ appDark: this.stageDark(), label: '装扮', hasIcon: true, inline: true, docked:true, icon: $r('sys.symbol.paintpalette'),
                run: (): void => this.openPanel('pet') })
              PetLightButton({ appDark: this.stageDark(), label: '布置', hasIcon: true, inline: true, docked:true, icon: $r('sys.symbol.square_stack_3d'),
                run: (): void => this.openPanel('room') })
              if(this.profile.world==='room') {
                PetLightButton({ appDark: this.stageDark(), label: '挂画', hasIcon: true, inline: true, docked:true, icon: $r('sys.symbol.picture_on_square'),
                run: (): void => this.openPanel('frame') })
              }
            }
              .padding(5).borderRadius(27).backgroundColor(this.stageDark()?'#F72A2823':'#FCF7F1E6')
              .border({width:.8,color:this.stageDark()?'#665B5141':'#D6CDBB'})
              .shadow({radius:18,color:'#440F0D09',offsetY:5})
              .transition(TransitionEffect.asymmetric(
                TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 8 })).animation({ duration: 180, curve: Curve.Friction }),
                TransitionEffect.OPACITY.combine(TransitionEffect.translate({ y: 6 })).animation({ duration: 140, curve: Curve.EaseIn })
              ))
              .justifyContent(FlexAlign.Center).hitTestBehavior(HitTestMode.BLOCK_HIERARCHY)
          }
        }.width('100%').height('100%').padding({ bottom: this.safeBottom + 16 }).zIndex(2)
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
  @Prop inline: boolean = false;
  @Prop docked: boolean = false;
  @Prop fixedWidth: number = 0;
  run: () => void = () => {};

  private buttonWidth(): number {
    if (this.fixedWidth > 0) return this.fixedWidth;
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
      .backgroundColor(this.swatch ? this.swatch : (this.highlighted ? AppDesign.selected(this.appDark) : this.docked?Color.Transparent:
        (this.inline ? (this.appDark ? '#14FFFFFF' : '#0C000000') : (this.appDark ? '#99242320' : '#CCF6F2E9'))))
      .backgroundBlurStyle(this.swatch || this.highlighted || this.inline ? BlurStyle.NONE : BlurStyle.COMPONENT_THICK)
      .border(this.swatch ?
        { width: this.highlighted ? 2 : 0.5, color: this.highlighted ? AppDesign.selected(this.appDark) : '#28FFFFFF' } :
        (this.highlighted || this.inline ? { width: 0, color: Color.Transparent } :
          { width: 0.75, color: this.appDark ? '#2EFFFFFF' : '#1F000000' }))
      .opacity(this.disabled ? .48 : 1)
      .enabled(!this.disabled)
      .accessibilityText(this.label + (this.highlighted && !this.iconOnly ? '，已选中' : ''))
      .onClick(():void => this.run())
  }
}
