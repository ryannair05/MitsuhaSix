#import "Tweak.h"

static MSHFConfig *config;
static NSData *lastArtworkData;
static __weak AVAsset *lastVideoAsset;
/// Reads covers and videos one after the other, so that the newest color comes last.
static dispatch_queue_t artworkQueue;

static void MSHFSetArtworkColor(UIColor *(^average)(void)) {
    dispatch_async(artworkQueue, ^{
        UIColor *color = average();
        if (color) {
            dispatch_async(dispatch_get_main_queue(), ^{
                config.artworkColor = color;
            });
        }
    });
}

/// Spotify's own code doesn't count on the main thread here either.
static void MSHFReadVideoColor(SPTVideoDisplayView *view) {
    dispatch_async(dispatch_get_main_queue(), ^{
        AVAsset *asset = [view player].currentItem.asset;
        if (!asset || asset == lastVideoAsset) {
            return;
        }
        lastVideoAsset = asset;
        MSHFSetArtworkColor(^UIColor * {
            AVAssetImageGenerator *generator =
                [AVAssetImageGenerator assetImageGeneratorWithAsset:asset];
            generator.maximumSize = CGSizeMake(64, 64);
            CGImageRef frame = [generator copyCGImageAtTime:kCMTimeZero actualTime:nil error:nil];
            UIColor *color = frame ? MSHFAverageColorOfImage(frame) : nil;
            CGImageRelease(frame);
            return color;
        });
    });
}

%group ArtworkColor

%hook MPNowPlayingInfoCenterArtworkContext

- (void)setArtworkData:(NSData *)data {
    %orig;
    if (!data) {
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        // Spotify sets it again without a change. A video's color has to survive that.
        if (![lastArtworkData isEqualToData:data]) {
            lastArtworkData = data;
            MSHFSetArtworkColor(^{
                return MSHFAverageColorOfImageData(data);
            });
        }
    });
}
%end

%hook SPTVideoDisplayView

// refreshVideoRect -> refreshVideoRect: before Spotify 9.0.48
- (void)refreshVideoRect {
    %orig;
    MSHFReadVideoColor(self);
}

- (void)refreshVideoRect:(CGRect)rect {
    %orig;
    MSHFReadVideoColor(self);
}

%end

%end

%group MitsuhaVisuals

%hook SPTNowPlayingViewController

%new
- (void)handleMitsuhaApplicationState:(NSNotification *)notification {
    if ([notification.name isEqualToString:UIApplicationDidBecomeActiveNotification]) {
        // The player may be closed.
        if ([self viewIfLoaded].window) {
            [[config view] start];
        }
    } else {
        [[config view] stop];
    }
}

-(void)viewDidLoad {
    %orig;

    // Not in an initializer: which one Spotify calls differs between versions.
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleMitsuhaApplicationState:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleMitsuhaApplicationState:) name:UIApplicationDidEnterBackgroundNotification object:nil];

    UIView *container = [self view];
    MSHFView *waveView = config.view ?: [config initializeViewWithFrame:CGRectZero];
    waveView.translatesAutoresizingMaskIntoConstraints = NO;
    [container insertSubview:waveView atIndex:1];
    [NSLayoutConstraint activateConstraints:@[
        [waveView.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [waveView.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [waveView.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
        [waveView.heightAnchor constraintEqualToAnchor:container.heightAnchor],
    ]];
}

-(void)viewDidAppear:(BOOL)animated {
    %orig;
    MSHFView *waveView = [config view];
    [UIView animateWithDuration:0.5 delay:0.0 usingSpringWithDamping:3.5 initialSpringVelocity:2.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        waveView.transform = CGAffineTransformIdentity;
    } completion:nil];

    [waveView start];
}

-(void)viewDidDisappear:(BOOL)animated {
    %orig;
    MSHFView *waveView = [config view];
    if (waveView.superview != [self viewIfLoaded]) {
        return;
    }
    [waveView stop];
    CGFloat offsetY = CGRectGetHeight(waveView.bounds);
    [UIView animateWithDuration:0.5 delay:0.0 usingSpringWithDamping:3.5 initialSpringVelocity:2.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        waveView.transform = CGAffineTransformMakeTranslation(0, offsetY);
    } completion:nil];
}

%end

%end

%ctor{
    config = [[MSHFConfig alloc] initWithAppName:@"Spotify"];

    if (config.enabled) {
        config.waveOffsetOffset = 520;
        if (config.colorMode == 0) {
            artworkQueue = dispatch_queue_create("com.ryannair05.mitsuhasix.artwork",
                                                 DISPATCH_QUEUE_SERIAL);
            %init(ArtworkColor);
        }
        %init(MitsuhaVisuals,
              SPTNowPlayingViewController =
                  objc_getClass("NowPlaying_ViewImpl.NowPlayingViewController")
                      ?: objc_getClass("SPTNowPlayingViewController"));
    }
}
