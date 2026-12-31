#import "Tweak.h"
#import <objc/runtime.h>

static MSHFConfig *mshConfig;
static NSInteger viewIndex = 1;
static __weak MSHFView *homeScreenView;
static BOOL homeViewAppeared = NO;
static BOOL homeIconContentHidden = NO;
static BOOL homeCoverSheetPresented = NO;
static BOOL homeFrontDisplayActive = NO;
static BOOL homeReportedVisible = NO;

/// What can cover the home screen without hiding it.
typedef NS_OPTIONS(NSUInteger, MSHFHomeScreenCover) {
    MSHFHomeScreenCoverControlCenter = 1 << 0,
    MSHFHomeScreenCoverKeyboard = 1 << 1,
};
static MSHFHomeScreenCover homeCovers;

static void MSHFSetHomeScreenCover(MSHFHomeScreenCover cover, BOOL present) {
    homeCovers = present ? homeCovers | cover : homeCovers & ~cover;
    MSHFSetSpringBoardSurfaceCovered(homeScreenView, homeCovers != 0);
}

static BOOL MSHFQueryCoverSheetPresented(void) {
    // SBCoverSheetPresentationManager knows, too, but has no shared one in iOS 27.
    return [[%c(SBLockScreenManager) sharedInstanceIfExists] isLockScreenVisible];
}

static void MSHFReevaluateHomeScreenVisibility(void) {
    MSHFView *view = homeScreenView;
    const BOOL visible = homeViewAppeared && !homeIconContentHidden &&
                         !homeCoverSheetPresented && !homeFrontDisplayActive;
    if (visible == homeReportedVisible) {
        return;
    }
    homeReportedVisible = visible;
    MSHFSetSpringBoardSurfaceVisible(view, visible);
}

%group HomeScreenOcclusion
%hook SpringBoard

-(void)frontDisplayDidChange:(id)frontDisplay {
    %orig;
    homeFrontDisplayActive = (frontDisplay != nil);
    MSHFReevaluateHomeScreenVisibility();
}

%end

%hook SBControlCenterController

-(void)_didPresent {
    %orig;
    MSHFSetHomeScreenCover(MSHFHomeScreenCoverControlCenter, YES);
}

-(void)_willDismiss {
    %orig;
    MSHFSetHomeScreenCover(MSHFHomeScreenCoverControlCenter, NO);
}

%end
%end

%group HomeScreen
%hook MSHFHomeScreenController

%property (strong,nonatomic) MSHFView *mshfView;

-(void)viewDidLoad {
    %orig;
    MSHFView *waves = [mshConfig view] ?: [mshConfig initializeViewWithFrame:CGRectZero];
    UIView *container = [self view];
    [self setMshfView:waves];
    homeScreenView = waves;
    homeCoverSheetPresented = MSHFQueryCoverSheetPresented();

    [container insertSubview:waves atIndex:viewIndex];
    waves.translatesAutoresizingMaskIntoConstraints = NO;
    [NSLayoutConstraint activateConstraints:@[
        [waves.leadingAnchor constraintEqualToAnchor:container.leadingAnchor],
        [waves.trailingAnchor constraintEqualToAnchor:container.trailingAnchor],
        [waves.bottomAnchor constraintEqualToAnchor:container.bottomAnchor],
        [NSLayoutConstraint constraintWithItem:waves
                                     attribute:NSLayoutAttributeTop
                                     relatedBy:NSLayoutRelationEqual
                                        toItem:container
                                     attribute:NSLayoutAttributeBottom
                                    multiplier:0.75
                                      constant:0],
    ]];
}

-(void)setIconContentHidden:(BOOL)hidden {
    %orig;
    homeIconContentHidden = hidden;
    MSHFReevaluateHomeScreenVisibility();
}

-(void)viewIsAppearing:(BOOL)animated {
    %orig;
    homeScreenView = [self mshfView];
    homeViewAppeared = YES;
    homeCoverSheetPresented = MSHFQueryCoverSheetPresented();
    MSHFSetHomeScreenCover(homeCovers, NO);
    MSHFReevaluateHomeScreenVisibility();
}

-(void)viewWillDisappear:(BOOL)animated {
    %orig;
    homeViewAppeared = NO;
    MSHFReevaluateHomeScreenVisibility();
}

-(void)dealloc {
    if (homeScreenView == [self mshfView]) {
        homeViewAppeared = NO;
        MSHFReevaluateHomeScreenVisibility();
        homeScreenView = nil;
    }
    %orig;
}

%end
%end

%ctor{
    mshConfig = [[MSHFConfig alloc] initWithAppName:@"HomeScreen"];
    if (!mshConfig.enabled) {
        return;
    }
    MSHFRegisterSpringBoardConfig(mshConfig);

    NSNotificationCenter *center = [NSNotificationCenter defaultCenter];
    [center addObserverForName:@"SBCoverSheetDidPresentNotification"
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                      homeCoverSheetPresented = YES;
                      MSHFReevaluateHomeScreenVisibility();
                    }];
    [center addObserverForName:@"SBCoverSheetWillDismissNotification"
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                      homeCoverSheetPresented = NO;
                      MSHFReevaluateHomeScreenVisibility();
                    }];
    [center addObserverForName:@"SBCoverSheetDidDismissNotification"
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                      homeCoverSheetPresented = NO;
                      MSHFReevaluateHomeScreenVisibility();
                    }];

    // Spotlight announces nothing itself, and its keyboard lies over the waves.
    [center addObserverForName:UIKeyboardDidShowNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                      MSHFSetHomeScreenCover(MSHFHomeScreenCoverKeyboard, YES);
                    }];
    [center addObserverForName:UIKeyboardWillHideNotification
                        object:nil
                         queue:[NSOperationQueue mainQueue]
                    usingBlock:^(NSNotification *note) {
                      MSHFSetHomeScreenCover(MSHFHomeScreenCoverKeyboard, NO);
                    }];

    %init(HomeScreenOcclusion);

    // SBIconController: UIViewController -> NSObject in iOS 17.0
    Class homeScreenClass = objc_getClass("SBIconController");
    if (![homeScreenClass isSubclassOfClass:[UIViewController class]]) {
        homeScreenClass = objc_getClass("SBHomeScreenViewController");
        viewIndex = 0; // its icons are at 0 here
    }
    %init(HomeScreen, MSHFHomeScreenController = homeScreenClass);
}
