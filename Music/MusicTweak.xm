#import "Tweak.h"

static MSHFConfig *config;
static BOOL colorflow;

/// Reads covers one after the other, so that the newest color comes last.
static dispatch_queue_t artworkQueue;

static void MSHFSetArtworkColor(UIColor *(^average)(void)) {
    dispatch_async(artworkQueue, ^{
        UIColor *artwork = average();
        dispatch_async(dispatch_get_main_queue(), ^{
            UIColor *flow = colorflow
                ? [[%c(ChromaFlowColorManager) sharedInstance] primaryColor] : nil;
            UIColor *color = flow ?: artwork;
            if (color) {
                config.artworkColor = color;
            }
        });
    });
}

// iOS 15-17

/// Holds the cover of what is playing.
static Class nowPlayingContentViewClass;

%group MusicArtworkView

%hook MusicArtworkComponentImageView

// Every cover in the library comes through here, too.
-(void)setImage:(id)arg1 {
    %orig;
    UIImageView *me = (UIImageView *)self;
    UIImage *image = me.image;
    if (image.CGImage && [me.superview class] == nowPlayingContentViewClass) {
        MSHFSetArtworkColor(^{
            return MSHFAverageColorOfImage(image.CGImage);
        });
    }
}

%end

%end

// From iOS 18.0 on, Swift views draw the artwork. This is what Music tells the system.

%group MusicArtworkContext

%hook MPNowPlayingInfoCenterArtworkContext

- (void)setArtworkData:(NSData *)data {
    %orig;
    if (data) {
        MSHFSetArtworkColor(^{
            return MSHFAverageColorOfImageData(data);
        });
    }
}

%end

%end

%group MitsuhaVisuals

%hook MusicNowPlayingControlsViewController

%new
- (void)handleMitsuhaApplicationState:(NSNotification *)notification {
    if ([notification.name isEqualToString:UIApplicationDidBecomeActiveNotification]) {
        // The player may be closed.
        if (self.viewIfLoaded.window) {
            [[config view] start];
        }
    } else {
        [[config view] stop];
    }
}

-(void)viewDidLoad {
    %orig;

    // Not in an initializer: which one Music calls differs between versions.
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleMitsuhaApplicationState:) name:UIApplicationDidBecomeActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleMitsuhaApplicationState:) name:UIApplicationDidEnterBackgroundNotification object:nil];

    if (colorflow) {
        UIView *target = self.view.subviews.count > 3 ? self.view.subviews[3] : self.view;
        target.clipsToBounds = YES;
        CGRect frame = CGRectMake(0, -150, self.view.frame.size.width, (self.view.frame.size.height / 2) - 100);
        MSHFView *view = config.view ?: [config initializeViewWithFrame:frame];
        view.frame = frame;
        [target insertSubview:view atIndex:0];
    } else {
        self.view.clipsToBounds = YES;
        [self.view insertSubview:config.view
                               ?: [config initializeViewWithFrame:UIScreen.mainScreen.bounds]
                         atIndex:0];
    }
}

-(void)viewWillAppear:(BOOL)animated {
    %orig;
    [[config view] start];
    [config view].center = CGPointMake([config view].center.x, [config view].frame.size.height*2);
}

-(void)viewDidAppear:(BOOL)animated {
    %orig;
    [UIView animateWithDuration:0.5 delay:0.0 usingSpringWithDamping:3.5 initialSpringVelocity:2.0 options:UIViewAnimationOptionCurveEaseOut animations:^{
        if(colorflow) {
            [config view].center = CGPointMake([config view].center.x, 150);
        } else {
            [config view].center = CGPointMake([config view].center.x, [config view].frame.size.height);
        }
    } completion:nil];
}

-(void)viewWillDisappear:(BOOL)animated {
    %orig;
    [[config view] stop];
}

%end

%end

%ctor{
    config = [[MSHFConfig alloc] initWithAppName:@"Music"];
    config.waveOffsetOffset = 70;
    if (config.enabled) {
        if (%c(ChromaFlowColorManager)) {
            NSDictionary *prefs = [NSDictionary
                dictionaryWithContentsOfFile:@THEOS_PACKAGE_INSTALL_PREFIX
                    "/var/mobile/Library/Preferences/com.ryannair05.chromaflow.plist"];
            colorflow = [prefs[@"colorMusic"] ?: @YES boolValue];
        }
        %init(MitsuhaVisuals);
        if (config.colorMode != 0) {
            return;
        }
        artworkQueue = dispatch_queue_create("com.ryannair05.mitsuhasix.artwork",
                                             DISPATCH_QUEUE_SERIAL);
        // MusicApplication.ArtworkComponentImageView -> MusicArtworkComponentImageView in
        // iOS 16.0; gone in 18.0.
        Class artworkClass = objc_getClass("MusicArtworkComponentImageView")
            ?: objc_getClass("MusicApplication.ArtworkComponentImageView");
        if (artworkClass) {
            nowPlayingContentViewClass =
                objc_getClass("MusicApplication.NowPlayingContentView");
            %init(MusicArtworkView, MusicArtworkComponentImageView = artworkClass);
        } else {
            %init(MusicArtworkContext);
        }
    }
}
