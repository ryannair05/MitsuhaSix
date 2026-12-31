#import "MSHFPreviewView.h"
#import "MSHFArt.h"

#import <MitsuhaForever/MSHFConfig.h>

static const CGSize MSHFCanvasSize = {390, 212};
static const CGFloat MSHFCompactCanvasHeight = 112;

static UIVisualEffectView *MSHFGlass(CGRect frame, CGFloat cornerRadius) {
    UIVisualEffectView *glass = [[UIVisualEffectView alloc]
        initWithEffect:[UIBlurEffect
                           effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterialDark]];
    glass.frame = frame;
    glass.clipsToBounds = YES;
    glass.layer.cornerRadius = cornerRadius;
    glass.layer.cornerCurve = kCACornerCurveContinuous;
    return glass;
}

static UIView *MSHFBar(CGRect frame, CGFloat alpha) {
    UIView *bar = [[UIView alloc] initWithFrame:frame];
    bar.backgroundColor = [UIColor colorWithWhite:1 alpha:alpha];
    bar.layer.cornerRadius = CGRectGetHeight(frame) / 2;
    return bar;
}

static UIImageView *MSHFSymbol(NSString *name, CGFloat size, CGPoint center) {
    UIImageView *view = [[UIImageView alloc]
        initWithImage:[UIImage
                           systemImageNamed:name
                          withConfiguration:[UIImageSymbolConfiguration
                                                configurationWithPointSize:size]]];
    view.tintColor = UIColor.whiteColor;
    view.center = center;
    return view;
}

static UILabel *MSHFText(NSString *text, CGFloat size, UIFontWeight weight,
                         CGFloat alpha, CGRect frame) {
    UILabel *label = [[UILabel alloc] initWithFrame:frame];
    label.text = text;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.textColor = [UIColor colorWithWhite:1 alpha:alpha];
    return label;
}

@implementation MSHFPreviewView {
    MSHFSurface *_surface;
    UIView *_canvas;
    /// Holds the renderer, which some settings replace.
    UIView *_waveHost;
    MSHFConfig *_config;
    NSDictionary<NSString *, id> *_recipe;
    /// Where the waves rest, and how far the offset moves them.
    CGFloat _baseline;
    CGFloat _travel;
    /// The canvas's first visible point when there is little room.
    CGFloat _compactTop;
    UIView *_dimming;
}

+ (CGFloat)heightForWidth:(CGFloat)width {
    return round(width / MSHFCanvasSize.width * MSHFCanvasSize.height);
}

+ (CGFloat)compactHeightForWidth:(CGFloat)width {
    return round(width / MSHFCanvasSize.width * MSHFCompactCanvasHeight);
}

- (instancetype)initWithSurface:(MSHFSurface *)surface {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _surface = surface;
        _travel = 1;
        self.clipsToBounds = YES;
        self.userInteractionEnabled = NO;
        self.layer.cornerRadius = 26;
        self.layer.cornerCurve = kCACornerCurveContinuous;
        self.isAccessibilityElement = YES;
        self.accessibilityLabel =
            [NSString stringWithFormat:@"Preview, %@", surface.title];

        _canvas = [[UIView alloc]
            initWithFrame:(CGRect){CGPointZero, MSHFCanvasSize}];
        _canvas.layer.anchorPoint = CGPointZero;
        _canvas.layer.position = CGPointZero;
        [self addSubview:_canvas];
        if ([surface.name isEqualToString:@"HomeScreen"]) {
            [self buildHomeScreen];
        } else if ([surface.name isEqualToString:@"LockScreen"]) {
            [self buildLockScreen];
        } else if ([surface.name isEqualToString:@"Springboard"]) {
            [self buildPlayer];
        } else if ([surface.name isEqualToString:@"ControlCenter"]) {
            [self buildControlCenter];
        } else {
            [self buildNowPlaying];
        }

        _dimming = [[UIView alloc] initWithFrame:_canvas.bounds];
        _dimming.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
        [_canvas addSubview:_dimming];
        [self update];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    const CGFloat width = CGRectGetWidth(self.bounds);
    const CGFloat full = [MSHFPreviewView heightForWidth:width];
    const CGFloat compact = [MSHFPreviewView compactHeightForWidth:width];
    const CGFloat shrunk =
        MIN(MAX((full - CGRectGetHeight(self.bounds)) / (full - compact), 0), 1);
    const CGFloat scale = width / MSHFCanvasSize.width;
    _canvas.transform = CGAffineTransformMakeScale(scale, scale);
    _canvas.layer.position = CGPointMake(0, -_compactTop * scale * shrunk);
}

#pragma mark - Scenes

- (void)addBackground:(UIView *)background {
    background.frame = _canvas.bounds;
    [_canvas addSubview:background];
}

/// Adds the waves' view, from `top` to the bottom of its superview.
- (void)addWavesTo:(UIView *)view top:(CGFloat)top {
    const CGRect bounds = view.bounds;
    _waveHost = [[UIView alloc]
        initWithFrame:CGRectMake(0, top, CGRectGetWidth(bounds),
                                 CGRectGetHeight(bounds) - top)];
    [view addSubview:_waveHost];
}

- (void)addIcons:(NSArray<NSString *> *)identifiers at:(CGFloat)y to:(UIView *)view {
    static const uint32_t fallback[] = {0x5AA9FF, 0xFFB45E, 0xF2566F, 0x8C6CF5};
    const CGFloat left = (CGRectGetWidth(view.bounds) - 4 * 60 - 3 * 32) / 2;
    [identifiers enumerateObjectsUsingBlock:^(NSString *identifier, NSUInteger index,
                                              BOOL *stop) {
      UIImageView *icon =
          [[UIImageView alloc] initWithImage:MSHFAppIcon(identifier)];
      icon.frame = CGRectMake(left + index * 92, y, 60, 60);
      if (!icon.image) {
          icon.backgroundColor = [UIColor mshf_colorWithRGB:fallback[index % 4]];
          icon.layer.cornerRadius = 14;
          icon.layer.cornerCurve = kCACornerCurveContinuous;
      }
      [view addSubview:icon];
    }];
}

- (void)buildHomeScreen {
    [self addBackground:[MSHFGradientView duskView]];
    [self addWavesTo:_canvas top:56];
    [self addIcons:@[
        @"com.apple.mobileslideshow", @"com.apple.camera", @"com.apple.weather",
        @"com.apple.Preferences"
    ]
                at:14
                to:_canvas];
    UIVisualEffectView *dock = MSHFGlass(CGRectMake(12, 112, 366, 88), 34);
    [_canvas addSubview:dock];
    [self addIcons:@[
        @"com.apple.mobilephone", @"com.apple.mobilesafari", @"com.apple.MobileSMS",
        @"com.apple.Music"
    ]
                at:14
                to:dock.contentView];
}

- (void)buildLockScreen {
    [self addBackground:[MSHFGradientView duskView]];
    [self addWavesTo:_canvas top:56];
    const CGFloat widths[] = {150, 210};
    NSArray<NSString *> *identifiers = @[ @"com.apple.MobileSMS", @"com.apple.mobilecal" ];
    for (int index = 0; index < 2; ++index) {
        UIVisualEffectView *notification =
            MSHFGlass(CGRectMake(12, 12 + index * 66, 366, 58), 20);
        UIView *content = notification.contentView;
        UIImageView *icon =
            [[UIImageView alloc] initWithImage:MSHFAppIcon(identifiers[index])];
        icon.frame = CGRectMake(12, 11, 36, 36);
        [content addSubview:icon];
        [content addSubview:MSHFBar(CGRectMake(62, 17, 92, 8), 0.8)];
        [content addSubview:MSHFBar(CGRectMake(62, 33, widths[index], 8), 0.4)];
        [_canvas addSubview:notification];
    }
    NSArray<NSString *> *symbols = @[ @"flashlight.off.fill", @"camera.fill" ];
    for (int index = 0; index < 2; ++index) {
        UIVisualEffectView *button =
            MSHFGlass(CGRectMake(index == 0 ? 36 : 304, 150, 50, 50), 25);
        [button.contentView
            addSubview:MSHFSymbol(symbols[index], 19, CGPointMake(25, 25))];
        [_canvas addSubview:button];
    }
    [_canvas addSubview:MSHFBar(CGRectMake(130, 198, 130, 5), 0.9)];
}

- (UIView *)artworkWithFrame:(CGRect)frame cornerRadius:(CGFloat)cornerRadius {
    MSHFDrawingView *artwork = [[MSHFDrawingView alloc]
        initWithDrawing:^(CGRect bounds) {
          MSHFDrawArtwork(bounds);
        }];
    artwork.frame = frame;
    artwork.clipsToBounds = YES;
    artwork.layer.cornerRadius = cornerRadius;
    artwork.layer.cornerCurve = kCACornerCurveContinuous;
    return artwork;
}

- (void)addTransportTo:(UIView *)view progress:(CGRect)progress y:(CGFloat)y {
    [view addSubview:MSHFBar(progress, 0.28)];
    CGRect played = progress;
    played.size.width *= 0.32;
    [view addSubview:MSHFBar(played, 0.9)];
    const CGFloat middle = CGRectGetMidX(progress);
    [view addSubview:MSHFSymbol(@"backward.fill", 21, CGPointMake(middle - 72, y))];
    [view addSubview:MSHFSymbol(@"pause.fill", 30, CGPointMake(middle, y))];
    [view addSubview:MSHFSymbol(@"forward.fill", 21, CGPointMake(middle + 72, y))];
}

- (void)buildPlayer {
    [self addBackground:[MSHFGradientView duskView]];
    UIVisualEffectView *card = MSHFGlass(CGRectMake(12, 12, 366, 188), 32);
    UIView *content = card.contentView;
    content.frame = card.bounds;
    [self addWavesTo:content top:94];
    [content addSubview:[self artworkWithFrame:CGRectMake(18, 18, 56, 56)
                                  cornerRadius:11]];
    [content addSubview:MSHFText(@"Half Light", 17, UIFontWeightSemibold, 1,
                                 CGRectMake(88, 24, 200, 22))];
    [content addSubview:MSHFText(@"Mitsuha Six", 15, UIFontWeightRegular, 0.65,
                                 CGRectMake(88, 46, 200, 20))];
    [content addSubview:MSHFSymbol(@"waveform", 19, CGPointMake(334, 46))];
    [self addTransportTo:content progress:CGRectMake(20, 104, 326, 5) y:148];
    [_canvas addSubview:card];
    _compactTop = 66;
}

- (void)buildControlCenter {
    [self addBackground:[MSHFGradientView duskView]];
    UIView *shade = [[UIView alloc] init];
    shade.backgroundColor = [UIColor colorWithWhite:0 alpha:0.3];
    [self addBackground:shade];

    static const uint32_t colors[] = {0, 0x34C759, 0x2F7BFF, 0x2F7BFF};
    NSArray<NSString *> *symbols =
        @[ @"airplane", @"antenna.radiowaves.left.and.right", @"wifi", @"headphones" ];
    UIVisualEffectView *connections = MSHFGlass(CGRectMake(20, 20, 170, 172), 34);
    for (int index = 0; index < 4; ++index) {
        UIView *button = MSHFBar(CGRectMake(18 + index % 2 * 74, 19 + index / 2 * 74, 60, 60),
                                 index == 0 ? 0.2 : 1);
        if (index != 0) {
            button.backgroundColor = [UIColor mshf_colorWithRGB:colors[index]];
        }
        [button addSubview:MSHFSymbol(symbols[index], 20, CGPointMake(30, 30))];
        [connections.contentView addSubview:button];
    }
    [_canvas addSubview:connections];

    UIVisualEffectView *player = MSHFGlass(CGRectMake(200, 20, 170, 172), 34);
    UIView *content = player.contentView;
    content.frame = player.bounds;
    [self addWavesTo:content top:86];
    [content addSubview:[self artworkWithFrame:CGRectMake(16, 16, 48, 48)
                                  cornerRadius:11]];
    [content addSubview:MSHFText(@"Half Light", 15, UIFontWeightSemibold, 1,
                                 CGRectMake(16, 74, 140, 19))];
    [content addSubview:MSHFText(@"Mitsuha Six", 14, UIFontWeightRegular, 0.65,
                                 CGRectMake(16, 93, 140, 18))];
    [content addSubview:MSHFSymbol(@"airplayaudio", 19, CGPointMake(134, 38))];
    [content addSubview:MSHFSymbol(@"backward.fill", 18, CGPointMake(37, 138))];
    [content addSubview:MSHFSymbol(@"pause.fill", 26, CGPointMake(85, 138))];
    [content addSubview:MSHFSymbol(@"forward.fill", 18, CGPointMake(133, 138))];
    [_canvas addSubview:player];
    _compactTop = 88;
}

- (void)buildNowPlaying {
    const BOOL music = [_surface.name isEqualToString:@"Music"];
    [self addBackground:[[MSHFGradientView alloc]
                            initWithColors:@[
                                [UIColor mshf_colorWithRGB:music ? 0x7A3650 : 0x23694A],
                                [UIColor mshf_colorWithRGB:music ? 0x2A1230 : 0x0B1D14]
                            ]
                                 locations:nil]];
    // Here the waves can move over much more of the screen than this shows.
    [self addWavesTo:_canvas top:40];
    _baseline = 66;
    _travel = 0.5;
    [_canvas addSubview:[self artworkWithFrame:CGRectMake(153, 12, 84, 84)
                                  cornerRadius:11]];
    UILabel *title = MSHFText(@"Half Light", 16, UIFontWeightSemibold, 1,
                              CGRectMake(95, 101, 200, 20));
    UILabel *artist = MSHFText(@"Mitsuha Six", 14, UIFontWeightRegular, 0.65,
                               CGRectMake(95, 120, 200, 18));
    title.textAlignment = artist.textAlignment = NSTextAlignmentCenter;
    [_canvas addSubview:title];
    [_canvas addSubview:artist];
    [self addTransportTo:_canvas progress:CGRectMake(42, 148, 306, 5) y:180];
    _compactTop = 52;
}

#pragma mark - Waves

- (void)update {
    MSHFSettings *settings = MSHFSettings.sharedSettings;
    id (^value)(NSString *) = ^(NSString *setting) {
      return [settings valueOf:setting on:self->_surface];
    };
    const MSHFWaveColor colorMode = [value(MSHFColorMode) integerValue];
    const BOOL enabled = [value(MSHFEnabled) boolValue];

    // What a renderer only takes when it is made.
    NSDictionary<NSString *, id> *recipe = @{
        @"style" : value(MSHFStyle),
        @"colorMode" : value(MSHFColorMode),
        @"barSpacing" : value(MSHFBarSpacing),
        @"barCornerRadius" : value(MSHFBarRadius),
        @"lineThickness" : value(MSHFLineThickness),
    };
    const BOOL remade = ![recipe isEqual:_recipe];
    if (remade) {
        _recipe = recipe;
        [_config.view removeFromSuperview];
        _config = [[MSHFConfig alloc] initWithDictionary:recipe];
        [_waveHost addSubview:[_config initializeViewWithFrame:_waveHost.bounds]];
    }
    if (remade || enabled != _dimming.hidden) {
        enabled ? [_config.view startPreview] : [_config.view stop];
    }
    _dimming.hidden = enabled;

    MSHFView *waves = _config.view;
    waves.preferredFramesPerSecond = [value(MSHFFramesPerSecond) integerValue];
    waves.numberOfPoints = [value(MSHFPoints) integerValue];
    waves.waveOffset = _baseline + [value(MSHFOffset) doubleValue] * _travel;
    waves.sensitivity = [value(MSHFSensitivity) doubleValue];
    waves.gain = [value(MSHFGain) floatValue];
    waves.limiter = [value(MSHFLimiter) floatValue];
    waves.audioFeatureMode = [value(MSHFFrequencies) boolValue]
                                 ? MSHFAudioFeatureModeSpectrum
                                 : MSHFAudioFeatureModeWaveform;

    const CGFloat opacity = [value(MSHFOpacity) doubleValue];
    if (colorMode == MSHFWaveColorSiri) {
        [waves updateWaveColor:[UIColor.redColor colorWithAlphaComponent:opacity].CGColor
                  subwaveColor:[UIColor.greenColor colorWithAlphaComponent:opacity].CGColor
               subSubwaveColor:[UIColor.blueColor colorWithAlphaComponent:opacity].CGColor];
        return;
    }
    UIColor *color =
        colorMode == MSHFWaveColorCustom
            ? [UIColor mshf_colorWithPreference:value(MSHFColor)] ?: UIColor.mshf_coral
            : [UIColor.mshf_coral colorWithAlphaComponent:opacity];
    [waves updateWaveColor:color.CGColor subwaveColor:color.CGColor];
}

@end

#pragma mark - Banner

@implementation MSHFBannerView {
    MSHFDrawingView *_picture;
    MSHFConfig *_config;
    UIStackView *_labels;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = YES;

        _picture = [[MSHFDrawingView alloc] initWithDrawing:^(CGRect bounds) {
          MSHFDrawBanner(bounds);
        }];
        [self addSubview:_picture];

        _config = [[MSHFConfig alloc] initWithDictionary:@{@"colorMode" : @2}];
        MSHFView *waves = [_config initializeViewWithFrame:CGRectZero];
        waves.numberOfPoints = 14;
        waves.gain = 110;
        waves.waveOffset = 50;
        UIColor *pale =
            [[UIColor mshf_colorWithRGB:0xDCC8BC] colorWithAlphaComponent:0.34];
        [waves updateWaveColor:pale.CGColor subwaveColor:pale.CGColor];
        [self addSubview:waves];
        [waves startPreview];

        UILabel *title = MSHFText(@"Mitsuha Six", 38, UIFontWeightBold, 1, CGRectZero);
        UILabel *version = MSHFText(@"Version " MSHF_VERSION, 18, UIFontWeightRegular,
                                    1, CGRectZero);
        UILabel *author =
            MSHFText(@"By Ryan Nair", 13, UIFontWeightLight, 1, CGRectZero);
        _labels = [[UIStackView alloc]
            initWithArrangedSubviews:@[ title, version, author ]];
        _labels.axis = UILayoutConstraintAxisVertical;
        _labels.alignment = UIStackViewAlignmentCenter;
        _labels.spacing = 5;
        [_labels setCustomSpacing:7 afterView:title];
        [self addSubview:_labels];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    const CGRect bounds = self.bounds;
    _picture.frame = bounds;
    _config.view.frame = CGRectMake(0, CGRectGetHeight(bounds) - 112,
                                    CGRectGetWidth(bounds), 112);
    const CGSize size =
        [_labels systemLayoutSizeFittingSize:UILayoutFittingCompressedSize];
    _labels.frame = CGRectMake((CGRectGetWidth(bounds) - size.width) / 2, 26,
                               size.width, size.height);
}

@end
