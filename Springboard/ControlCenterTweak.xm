#import "Tweak.h"
#import <objc/runtime.h>

// Waves in Control Center's media tile, small and expanded. A page of its own can
// show the tile a second time, so every tile has its own config and view.

static const void *const MSHFTileConfigKey = &MSHFTileConfigKey;
static const void *const MSHFTileWavesKey = &MSHFTileWavesKey;

/// Fills a tile and shows waves in its lower part, scaled with the tile. The waves
/// themselves never change their size, so that the small tile has the same picture as
/// the expanded one and grows into it smoothly.
@interface MSHFTileWavesView : UIView
- (instancetype)initWithWaves:(MSHFView *)waves;
@end

@implementation MSHFTileWavesView {
    MSHFView *_waves;
}

- (instancetype)initWithWaves:(MSHFView *)waves {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.userInteractionEnabled = NO;
        _waves = waves;
        // Between a small tile's width and an expanded one's, and taller than any:
        // tiles clip.
        _waves.layer.anchorPoint = CGPointZero;
        _waves.bounds = CGRectMake(0, 0, 240, 640);
        [self addSubview:_waves];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    const CGSize size = self.bounds.size;
    const CGFloat scale = size.width / CGRectGetWidth(_waves.bounds);
    if (scale > 0) {
        _waves.transform = CGAffineTransformMakeScale(scale, scale);
        // An expanded player's cover reaches just past the middle.
        const CGFloat top = size.height * (size.height > 1.3 * size.width ? 0.6 : 0.5);
        const CGFloat pixels = self.traitCollection.displayScale ?: 1;
        _waves.center = CGPointMake(0, round(top * pixels) / pixels);
    }
}

@end

/// Swift classes in MediaControls, from iOS 18.4 on: a tile, and the artwork's glow
/// at its back.
static Class MSHFTileClass;
static Class MSHFGlowClass;

static UIView *MSHFFindView(UIView *view, Class cls) {
    if ([view isKindOfClass:cls]) {
        return view;
    }
    for (UIView *subview in view.subviews) {
        UIView *found = MSHFFindView(subview, cls);
        if (found) {
            return found;
        }
    }
    return nil;
}

/// The view that clips the player to the tile's rounded corners. With several
/// players, the first one's.
static UIView *MSHFTile(UIViewController *module) {
    UIView *view = module.view;
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
    if ([view respondsToSelector:@selector(contentView)]) {
        return [(MRUControlCenterView *)view contentView];
    }
    if ([view respondsToSelector:@selector(containerView)]) {
        return [(MRUMediaControlsModuleView *)view containerView];
    }
#pragma clang diagnostic pop
    return MSHFFindView(view, MSHFTileClass);
}

/// Moves a module's waves into its tile, if it has both and they aren't there yet.
/// Any other responder has no waves.
static void MSHFPlaceWaves(UIResponder *module) {
    MSHFTileWavesView *waves = objc_getAssociatedObject(module, MSHFTileWavesKey);
    UIView *tile = waves ? MSHFTile((UIViewController *)module) : nil;
    if (!tile || waves.superview == tile) {
        return;
    }
    const BOOL glows = [tile.subviews.firstObject isKindOfClass:MSHFGlowClass];
    [tile insertSubview:waves atIndex:glows ? 1 : 0];
    waves.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [waves.leadingAnchor constraintEqualToAnchor:tile.leadingAnchor],
        [waves.trailingAnchor constraintEqualToAnchor:tile.trailingAnchor],
        [waves.topAnchor constraintEqualToAnchor:tile.topAnchor],
        [waves.bottomAnchor constraintEqualToAnchor:tile.bottomAnchor],
    ]];
}

static void MSHFSetTileVisible(UIViewController *module, BOOL visible) {
    MSHFConfig *config = objc_getAssociatedObject(module, MSHFTileConfigKey);
    if (visible && !config) {
        config = [[MSHFConfig alloc] initWithAppName:@"ControlCenter"];
        [config initializeViewWithFrame:CGRectZero];
        MSHFTileWavesView *waves = [[MSHFTileWavesView alloc] initWithWaves:config.view];
        objc_setAssociatedObject(module, MSHFTileConfigKey, config,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        objc_setAssociatedObject(module, MSHFTileWavesKey, waves,
                                 OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        MSHFRegisterSpringBoardConfig(config);
    }
    if (visible) {
        MSHFPlaceWaves(module);
    }
    MSHFSetSpringBoardSurfaceVisible(config.view, visible);
}

// Control Center takes more than a second to appear, and iOS 15 calls
// viewIsAppearing: only at the end of that.

%group ControlCenterPlayer

%hook MRUControlCenterViewController

-(void)viewWillAppear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, YES);
}

-(void)viewDidDisappear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, NO);
}

-(void)dealloc {
    MSHFSetTileVisible(self, NO);
    %orig;
}

%end

%hook MRUControlCenterView

// Another device's player takes the place of this one's.
-(void)setContentView:(UIView *)contentView {
    %orig;
    MSHFPlaceWaves(self.nextResponder);
}

%end

%end

%group MediaModule

%hook MSHFMediaModuleController

-(void)viewWillAppear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, YES);
}

-(void)viewDidDisappear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, NO);
}

-(void)dealloc {
    MSHFSetTileVisible(self, NO);
    %orig;
}

%end

%end

%group MediaTile

%hook MSHFMediaTile

// A module makes its tiles when it knows the players, often after it appeared.
-(void)didMoveToWindow {
    %orig;
    if (![(UIView *)self window]) {
        return;
    }
    for (UIResponder *responder = self; responder; responder = responder.nextResponder) {
        MSHFPlaceWaves(responder);
    }
}

%end

%end

%group NewMediaModule

%hook MSHFNewMediaModuleController

-(void)viewWillAppear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, YES);
}

-(void)viewDidDisappear:(BOOL)animated {
    %orig;
    MSHFSetTileVisible(self, NO);
}

-(void)dealloc {
    MSHFSetTileVisible(self, NO);
    %orig;
}

%end

%end

%ctor{
    MSHFConfig *config = [[MSHFConfig alloc] initWithAppName:@"ControlCenter"];
    if (!config.enabled) {
        return;
    }

    // MRUControlCenterViewController -> MRUMediaControlsModuleViewController in iOS 18.0.
    // 18.0, 18.1, 18.4 and 18.5 have two of them, so hook whichever are there.
    if (objc_getClass("MRUControlCenterViewController")) {
        %init(ControlCenterPlayer);
    }
    Class module = objc_getClass("MRUMediaControlsModuleViewController");
    if (module) {
        %init(MediaModule, MSHFMediaModuleController = module);
    }
    Class newModule = objc_getClass("MRUNewMediaControlsModuleViewController");
    if (newModule) {
        %init(NewMediaModule, MSHFNewMediaModuleController = newModule);
    }
    MSHFTileClass = NSClassFromString(@"MediaControls.MediaControlsModuleSessionView");
    MSHFGlowClass = NSClassFromString(@"MediaControls.MediaControlsModuleBackgroundView");
    if (MSHFTileClass) {
        %init(MediaTile, MSHFMediaTile = MSHFTileClass);
    }
}
