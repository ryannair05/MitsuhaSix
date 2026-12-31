#import "Tweak.h"
#import <objc/runtime.h>

static MSHFConfig *SBconfig;
static MSHFConfig *SBLSconfig;

static MSHFView *MSHFViewOf(MSHFConfig *config) {
    return config.view ?: [config initializeViewWithFrame:CGRectZero];
}

/// Puts waves behind everything else in a container, from `top` down.
static void MSHFFillFromTop(MSHFView *waves, UIView *container, NSLayoutConstraint *top) {
    [NSLayoutConstraint activateConstraints:@[
        [waves.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [waves.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [waves.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
        top,
    ]];
}

static void MSHFAddPlayerWaves(MSHFView *waves, UIView *player) {
    waves.translatesAutoresizingMaskIntoConstraints = NO;
    [player insertSubview:waves atIndex:0];
    MSHFFillFromTop(waves, player,
                    [waves.topAnchor constraintEqualToAnchor:player.centerYAnchor]);
}

%group ios15SB
%hook MRUCoverSheetViewController

%property (retain,nonatomic) MSHFView *mshfView;
%property (assign,nonatomic) BOOL mshfSurfaceVisible;

-(void)viewDidLoad {
    %orig;
    self.mshfView = MSHFViewOf(SBconfig);
    MSHFAddPlayerWaves(self.mshfView, self.view);
}

-(void)dealloc {
    if (self.mshfSurfaceVisible) {
        MSHFSetSpringBoardSurfaceVisible(self.mshfView, NO);
    }
    %orig;
}

// Not viewIsAppearing:, which iOS 15 calls only after the lock screen came down.
-(void)viewWillAppear:(BOOL)animated {
    %orig;
    self.mshfSurfaceVisible = YES;
    MSHFSetSpringBoardSurfaceVisible(self.mshfView, YES);
}

-(void)viewDidDisappear:(BOOL)animated{
    %orig;
    self.mshfSurfaceVisible = NO;
    MSHFSetSpringBoardSurfaceVisible(self.mshfView, NO);
}
%end

%end

// The media player as a Live Activity, instead of an MRUCoverSheetViewController.
%group MediaActivity

%hook MSHFActivityItemViewController

%property (retain,nonatomic) MSHFView *mshfView;
%property (assign,nonatomic) BOOL mshfSurfaceVisible;

/// Every Live Activity has such a row. Only the media player's gets waves.
%new
-(BOOL)mshfIsMediaPlayer {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wunguarded-availability-new"
    // CSActivityItemViewController.activityHostViewController ->
    // CSActivityViewController.hostViewController in iOS 26.0
    ACUISActivityHostViewController *host =
        [self respondsToSelector:@selector(hostViewController)]
            ? [(CSActivityViewController *)self hostViewController]
            : [(CSActivityItemViewController *)self activityHostViewController];
    return [host.activitySceneDescriptor.activityDescriptor.platterTargetBundleIdentifier
        isEqualToString:@"com.apple.MediaRemoteUI"];
#pragma clang diagnostic pop
}

-(void)viewIsAppearing:(BOOL)animated {
    %orig;
    if ([self mshfView].superview != [self view] && [self mshfIsMediaPlayer]) {
        [self setMshfView:MSHFViewOf(SBconfig)];
        MSHFAddPlayerWaves([self mshfView], [self view]);
    }
    if ([self mshfView]) {
        [self setMshfSurfaceVisible:YES];
        MSHFSetSpringBoardSurfaceVisible([self mshfView], YES);
    }
}

/// A newer row may have taken over the shared view.
%new
-(void)mshfHideWaves {
    if ([self mshfSurfaceVisible] && [self mshfView].superview == [self viewIfLoaded]) {
        MSHFSetSpringBoardSurfaceVisible([self mshfView], NO);
    }
    [self setMshfSurfaceVisible:NO];
}

-(void)viewDidDisappear:(BOOL)animated {
    %orig;
    [self mshfHideWaves];
}

-(void)dealloc {
    [self mshfHideWaves];
    %orig;
}

%end

%end

%group ios13SBLS

%hook CSFixedFooterViewController

%property (strong,nonatomic) MSHFView *mshfView;
%property (assign,nonatomic) BOOL mshfSurfaceVisible;

-(void)viewDidLoad {
    %orig;
    MSHFView *waves = MSHFViewOf(SBLSconfig);
    self.mshfView = waves;
    waves.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view insertSubview:waves atIndex:0];
    MSHFFillFromTop(waves, self.view,
                    [NSLayoutConstraint constraintWithItem:waves
                                                 attribute:NSLayoutAttributeTop
                                                 relatedBy:NSLayoutRelationEqual
                                                    toItem:self.view
                                                 attribute:NSLayoutAttributeBottom
                                                multiplier:0.75
                                                  constant:0]);
}

// The footer is the rearmost view in iOS 18 but above the list, and so above the
// media player, in iOS 27. Keep the waves behind the list.
-(void)viewIsAppearing:(BOOL)animated {
    %orig;
    MSHFView *waves = self.mshfView;
    UIView *container = self.view.superview;
    if (waves.superview != self.view) {
        return;
    }
    for (UIView *sibling in container.subviews) {
        if (sibling == self.view) {
            return;
        }
        if ([sibling isKindOfClass:[UIScrollView class]]) {
            [container insertSubview:waves belowSubview:sibling];
            MSHFFillFromTop(waves, container,
                            [waves.heightAnchor constraintEqualToAnchor:container.heightAnchor
                                                             multiplier:0.25]);
            return;
        }
    }
}

-(void)viewWillAppear:(BOOL)animated{
    %orig;
    self.mshfSurfaceVisible = YES;
    MSHFSetSpringBoardSurfaceVisible(self.mshfView, YES);
}

-(void)viewDidDisappear:(BOOL)animated{
    %orig;
    self.mshfSurfaceVisible = NO;
    MSHFSetSpringBoardSurfaceVisible(self.mshfView, NO);
}

-(void)dealloc {
    if (self.mshfSurfaceVisible) {
        MSHFSetSpringBoardSurfaceVisible(self.mshfView, NO);
    }
    %orig;
}

%end

%end

%ctor{
    SBLSconfig = [[MSHFConfig alloc] initWithAppName:@"LockScreen"];
    if (SBLSconfig.enabled) {
        MSHFRegisterSpringBoardConfig(SBLSconfig);
        %init(ios13SBLS);
    }
    SBconfig = [[MSHFConfig alloc] initWithAppName:@"Springboard"];
    if (SBconfig.enabled) {
        MSHFRegisterSpringBoardConfig(SBconfig);
        %init(ios15SB);
        // CSActivityItemViewController -> CSActivityListItemViewController in iOS 26.0
        Class activityItemClass = objc_getClass("CSActivityListItemViewController")
            ?: objc_getClass("CSActivityItemViewController");
        if (activityItemClass) {
            %init(MediaActivity, MSHFActivityItemViewController = activityItemClass);
        }
    }
}
