import { PetAction, PetProfile, petPaletteById } from '../model/PetProfile';

@Component
export struct CompanionPetView {
  @Prop profile: PetProfile = new PetProfile();
  @Prop @Watch('updateGaze') action: PetAction = 'idle';
  @Prop @Watch('updateGaze') phase: number = 0;
  @Prop sizeVp: number = 64;
  @Prop interactive: boolean = true;
  @Prop @Watch('updateGaze') staticThumbnail: boolean = false;
  onTapPet: () => void = () => {};

  @State private gazeX: number = 0;
  @State private gazeY: number = 0;
  @State private blink: boolean = false;
  @State private reacting: boolean = false;
  @State private lift: number = 0;
  @State private hatLift: number = 0;
  @State private shadowSpread: number = 1;
  @State private tapTilt:number=0;
  @State private tapSlide:number=0;
  private tapCount:number=0;
  private blinkTimer: number = -1;
  private hopTimers: number[] = [];

  aboutToAppear(): void {
    this.updateGaze();
  }

  aboutToDisappear(): void {
    clearTimeout(this.blinkTimer);
    this.clearHop();
  }

  private clearHop(): void {
    this.hopTimers.forEach((timer: number): void => clearTimeout(timer));
    this.hopTimers = [];
    this.reacting = false;
    this.lift = 0;
    this.hatLift = 0;
    this.shadowSpread = 1;
    this.tapSlide=0;this.tapTilt=0;
  }

  private activeAction(): PetAction {
    return this.staticThumbnail ? 'idle' : (this.reacting ? 'happy' : this.action);
  }

  private updateGaze(): void {
    if (this.staticThumbnail) this.clearHop();
    if (this.staticThumbnail || this.action === 'sleep') {
      clearTimeout(this.blinkTimer);
      this.blink = false;
      this.gazeX = 0;
      this.gazeY = 0;
      return;
    }

    const step: number = ((this.phase % 6) + 6) % 6;
    this.getUIContext().animateTo({ duration: 75, curve: Curve.EaseOut }, (): void => {
      this.gazeX = step === 1 ? -0.009 : step === 3 ? 0.009 : 0;
      this.gazeY = this.action === 'peek' ? -0.026 : step === 4 ? -0.008 : 0;
    });
    if (step === 5 && this.action !== 'happy' && !this.reacting && !this.blink) {
      this.blink = true;
      this.blinkTimer = setTimeout((): void => { this.blink = false; }, 120);
    }
  }

  private tap(): void {
    if (!this.interactive) return;
    if (!this.staticThumbnail && !this.reacting) {
      this.reacting = true;
      const gesture=this.tapCount++%4;
      const lift=gesture===0?-3.5:gesture===1?-6:gesture===2?-1.5:-4.5;
      this.blink = false;
      this.getUIContext().animateTo({ duration: 105, curve: Curve.EaseOut }, (): void => {
        this.lift = lift;
        this.tapSlide=gesture===2?-3:gesture===3?2.5:0;
        this.tapTilt=gesture===1?7:gesture===2?-10:gesture===3?11:0;
        this.shadowSpread = 1.07;
      });
      this.hopTimers.push(setTimeout((): void => {
        this.getUIContext().animateTo({ duration: 105, curve: Curve.EaseOut }, (): void => { this.hatLift = lift; });
      }, 40));
      this.hopTimers.push(setTimeout((): void => {
        this.getUIContext().animateTo({ duration: 170, curve: Curve.EaseInOut }, (): void => {
          this.lift = 0;this.tapTilt=0;this.tapSlide=0;
          this.shadowSpread = 1;
        });
      }, 105));
      this.hopTimers.push(setTimeout((): void => {
        this.getUIContext().animateTo({ duration: 170, curve: Curve.EaseInOut }, (): void => { this.hatLift = 0; });
      }, 145));
      this.hopTimers.push(setTimeout((): void => {
        this.reacting = false;
        this.hopTimers = [];
      }, 380));
    }
    this.onTapPet();
  }

  private isPebble(): boolean {
    return this.profile.species === 'cloud-bunny' || this.profile.species === 'matcha-frog';
  }

  private bodyAsset(): string {
    return 'pet/' + (this.profile.species === 'star-puff' ? 'star' : (this.isPebble() ? 'pebble' : 'orb')) + '_' + petPaletteById(this.profile.paletteId).id + '.png';
  }

  private bodyY(): number { return this.sizeVp * (this.isPebble() ? 0.09 : 0.03); }

  private eyeInk(): string {
    return this.profile.paletteId === 'sesame-latte' ? '#F7F4EE' : '#2D2926';
  }

  private arcPath(): string {
    const px: number = this.getUIContext().vp2px(this.sizeVp);
    return `M ${px * 0.013} ${px * 0.052} Q ${px * 0.049} ${px * 0.002} ${px * 0.085} ${px * 0.052}`;
  }

  @Builder
  private eye() {
    Stack({ alignContent: Alignment.Center }) {
      if (this.activeAction() === 'happy') {
        Path()
          .width(this.sizeVp * 0.098).height(this.sizeVp * 0.074)
          .commands(this.arcPath()).fill(Color.Transparent).stroke(this.eyeInk())
          .strokeWidth(this.sizeVp * 0.019).strokeLineCap(LineCapStyle.Round)
      } else if (this.activeAction() === 'sleep' || (!this.staticThumbnail && this.blink)) {
        Row()
          .width(this.sizeVp * 0.075).height(this.sizeVp * 0.017)
          .borderRadius(this.sizeVp * 0.009).backgroundColor(this.eyeInk())
      } else {
        Row()
          .width(this.sizeVp * 0.032).height(this.sizeVp * 0.067)
          .borderRadius(this.sizeVp * 0.017).backgroundColor(this.eyeInk())
      }
    }
    .width(this.sizeVp * 0.098).height(this.sizeVp * 0.078)
  }

  @Builder
  private accessory() {
    if (this.profile.hat === 'sprout') {
      Image($rawfile('pet/hat_sprout.png'))
        .width(this.sizeVp * 0.34).height(this.sizeVp * 0.34)
        .translate({ y: this.sizeVp * (this.isPebble() ? -0.30 : -0.40) + this.hatLift })
        .interpolation(ImageInterpolation.High).hitTestBehavior(HitTestMode.None)
    } else if (this.profile.hat === 'beret') {
      Image($rawfile('pet/hat_beret.png'))
        .width(this.sizeVp * 0.49).height(this.sizeVp * 0.49)
        .translate({ x: this.sizeVp * 0.11, y: this.sizeVp * (this.isPebble() ? -0.23 : -0.33) + this.hatLift })
        .interpolation(ImageInterpolation.High).hitTestBehavior(HitTestMode.None)
    } else if (this.profile.hat === 'halo') {
      Image($rawfile('pet/hat_halo.png')).width(this.sizeVp * .39).height(this.sizeVp * .20)
        .translate({ y: this.sizeVp * (this.isPebble() ? -.25 : -.39) + this.hatLift })
        .interpolation(ImageInterpolation.High).hitTestBehavior(HitTestMode.None)
    } else if (this.profile.hat === 'bunny') {
      Image($rawfile('pet/hat_bunny.png')).width(this.sizeVp * .41).height(this.sizeVp * .37)
        .translate({ y: this.sizeVp * (this.isPebble() ? -.24 : -.36) + this.hatLift })
        .interpolation(ImageInterpolation.High).hitTestBehavior(HitTestMode.None)
    } else if (this.profile.hat === 'headphones') {
      Image($rawfile('pet/hat_headphones.png'))
        .width(this.sizeVp * 0.94).height(this.sizeVp * 0.94)
        .translate({ y: this.sizeVp * (this.isPebble() ? -0.065 : -0.11) + this.hatLift })
        .interpolation(ImageInterpolation.High).hitTestBehavior(HitTestMode.None)
    }
  }

  build() {
    Stack({ alignContent: Alignment.Center }) {
      Row()
        .width(this.sizeVp * 0.69).height(this.sizeVp * 0.14)
        .radialGradient({
          center: ['50%', '50%'], radius: '50%',
          colors: [['#40392B22', 0], ['#24392B22', 0.45], ['#00392B22', 1]]
        })
        .scale({ x: this.shadowSpread, y: 0.24 * this.shadowSpread })
        .translate({ y: this.sizeVp * 0.39 })
        .hitTestBehavior(HitTestMode.None)

      Stack({alignContent:Alignment.Center}) {
      Image($rawfile(this.bodyAsset()))
        .width(this.sizeVp * 0.79).height(this.sizeVp * 0.79)
        .objectFit(ImageFit.Contain).interpolation(ImageInterpolation.High)
        .translate({ y: this.bodyY() + this.lift })
        .hitTestBehavior(HitTestMode.None)

      Row({ space: this.sizeVp * 0.065 }) {
        this.eye()
        this.eye()
      }
      .translate({
        x: this.sizeVp * (this.staticThumbnail ? 0 : this.gazeX),
        y: this.bodyY() + this.sizeVp * (0.046 + (this.staticThumbnail ? 0 : this.gazeY)) + this.lift
      })
      .hitTestBehavior(HitTestMode.None)

      this.accessory()
      }.width(this.sizeVp).height(this.sizeVp).translate({x:this.tapSlide}).rotate({angle:this.tapTilt})
        .hitTestBehavior(HitTestMode.None)
    }
    .width(this.sizeVp).height(this.sizeVp)
    .hitTestBehavior(this.interactive ? HitTestMode.Default : HitTestMode.None)
    .onClick((): void => this.tap())
  }
}
