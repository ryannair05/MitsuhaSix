//
//  PrivateAPI.h
//  Mitsuha 6
//
//  iOS's private classes that the SpringBoard part hooks or calls, and the
//  versions that have them. "15.0" means 15.0 or earlier. Every other version is
//  the first where the change was seen; docs/ios-compatibility.md says how.
//
//  Look classes up at runtime. Where one path serves two of them, ask
//  `respondsToSelector:` which it is, not the version as well.
//

#import <UIKit/UIKit.h>
#import <os/availability.h>

#pragma mark - SpringBoard

@interface SpringBoard : UIApplication
/// Called with nil when the home screen comes to the front.
- (void)frontDisplayDidChange:(id)display API_AVAILABLE(ios(15.0));
@end

/// Owned the icons as a view controller. From iOS 17.0 it is a plain object.
API_DEPRECATED_WITH_REPLACEMENT("SBHomeScreenViewController", ios(15.0, 17.0))
@interface SBIconController : UIViewController
@end

API_AVAILABLE(ios(15.0))
@interface SBHomeScreenViewController : UIViewController
/// The app switcher or another app hides the icons.
@property(nonatomic, getter=isIconContentHidden) BOOL iconContentHidden
    API_AVAILABLE(ios(17.0));
@end

API_AVAILABLE(ios(15.0))
@interface SBLockScreenManager : NSObject
+ (instancetype)sharedInstanceIfExists;
@property(nonatomic, readonly) BOOL isLockScreenVisible;
@end

API_AVAILABLE(ios(15.0))
@interface SBCoverSheetPresentationManager : NSObject
/// From iOS 27.0, every window scene has a manager of its own.
+ (instancetype)sharedInstanceIfExists
    API_OBSOLETED_WITH_REPLACEMENT("SBLockScreenManager.isLockScreenVisible",
                                   ios(15.0, 27.0, 27.0));
@property(nonatomic, readonly) BOOL isPresented;
@end

FOUNDATION_EXTERN NSNotificationName const SBCoverSheetDidPresentNotification
    API_AVAILABLE(ios(15.0));
FOUNDATION_EXTERN NSNotificationName const SBCoverSheetWillDismissNotification
    API_AVAILABLE(ios(15.0));
FOUNDATION_EXTERN NSNotificationName const SBCoverSheetDidDismissNotification
    API_AVAILABLE(ios(15.0));

/// Its notifications only exist from iOS 18.4 on. These methods always did.
API_AVAILABLE(ios(15.0))
@interface SBControlCenterController : NSObject
- (void)_willPresent;
- (void)_didPresent;
- (void)_willDismiss;
- (void)_didDismiss;
@end

FOUNDATION_EXTERN NSNotificationName const SBControlCenterDidPresentNotification
    API_AVAILABLE(ios(18.4));
FOUNDATION_EXTERN NSNotificationName const SBControlCenterWillDismissNotification
    API_AVAILABLE(ios(18.4));

#pragma mark - Lock screen

API_AVAILABLE(ios(15.0))
@interface CSFixedFooterViewController : UIViewController
@end

/// The media player, until it became a Live Activity. The class is still there
/// in iOS 27.3; 27.0 stands for the first version where it was seen unused.
API_DEPRECATED_WITH_REPLACEMENT("CSActivityListItemViewController", ios(15.0, 27.0))
@interface MRUCoverSheetViewController : UIViewController
@end

API_AVAILABLE(ios(16.0))
@interface ACActivityDescriptor : NSObject
@property(nonatomic, readonly) NSString *platterTargetBundleIdentifier;
@end

API_AVAILABLE(ios(16.0))
@interface ACUISActivitySceneDescriptor : NSObject
@property(nonatomic, readonly) ACActivityDescriptor *activityDescriptor;
@end

API_AVAILABLE(ios(16.0))
@interface ACUISActivityHostViewController : UIViewController
@property(nonatomic, readonly)
    ACUISActivitySceneDescriptor *activitySceneDescriptor;
@end

/// A Live Activity in the list of notifications.
API_OBSOLETED_WITH_REPLACEMENT("CSActivityListItemViewController", ios(16.0, 26.0, 26.0))
@interface CSActivityItemViewController : UIViewController
@property(nonatomic, readonly)
    ACUISActivityHostViewController *activityHostViewController;
@end

API_AVAILABLE(ios(26.0))
@interface CSActivityViewController : UIViewController
@property(nonatomic, readonly) ACUISActivityHostViewController *hostViewController;
@end

API_AVAILABLE(ios(26.0))
@interface CSActivityListItemViewController : CSActivityViewController
@end

#pragma mark - Control Center

/// The view of an MRUControlCenterViewController.
API_OBSOLETED_WITH_REPLACEMENT("MRUMediaControlsModuleView", ios(15.0, 18.0, 18.3))
@interface MRUControlCenterView : UIView
/// The player, clipped to the tile's rounded corners.
@property(nonatomic, strong) UIView *contentView;
@end

/// The media tile. In iOS 18.0 and 18.1 its successor is there as well.
API_OBSOLETED_WITH_REPLACEMENT("MRUMediaControlsModuleViewController",
                               ios(15.0, 18.0, 18.3))
@interface MRUControlCenterViewController : UIViewController
@end

/// The view of an MRUMediaControlsModuleViewController before iOS 26.0.
API_OBSOLETED_WITH_REPLACEMENT("MediaControls.MediaControlsModuleView",
                               ios(18.0, 26.0, 26.0))
@interface MRUMediaControlsModuleView : UIView
/// The player, clipped to the tile's rounded corners.
@property(nonatomic, readonly) UIView *containerView;
@end

API_AVAILABLE(ios(18.0))
@interface MRUMediaControlsModuleViewController : UIViewController
@end

/// What became iOS 26's MRUMediaControlsModuleViewController.
API_OBSOLETED_WITH_REPLACEMENT("MRUMediaControlsModuleViewController",
                               ios(18.4, 26.0, 26.0))
@interface MRUNewMediaControlsModuleViewController : UIViewController
@end

#pragma mark - MediaRemote

/// The information of kMRMediaRemoteNowPlayingInfo…, without decoding the artwork
/// if it isn't asked for. NULL stands for this device.
FOUNDATION_EXTERN void MRMediaRemoteGetNowPlayingInfoWithOptionalArtwork(
    CFTypeRef origin, Boolean includeArtwork, dispatch_queue_t queue,
    void (^handler)(CFDictionaryRef information)) API_AVAILABLE(ios(15.0));
/// Not every app's information has it.
FOUNDATION_EXTERN CFStringRef const kMRMediaRemoteNowPlayingInfoArtworkIdentifier
    API_AVAILABLE(ios(15.0));
