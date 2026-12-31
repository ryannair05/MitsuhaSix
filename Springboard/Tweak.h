//
//  Tweak.h
//  Mitsuha2
//
//  Created by c0ldra1n on 12/10/17.
//  Copyright © 2017 c0ldra1n. All rights reserved.
//

#import <MitsuhaForever/MSHFConfig.h>

#import "PrivateAPI.h"

// PlaybackCoordinator.m. Call all of it on the main thread.

/// Reports surface visibility. Playback eligibility remains coordinator-owned.
FOUNDATION_EXPORT void MSHFSetSpringBoardSurfaceVisible(MSHFView *view,
                                                        BOOL visible);

/// Reports that something translucent, such as Control Center, covers a visible
/// surface. Its waves then hold still instead of being blurred anew every frame.
FOUNDATION_EXPORT void MSHFSetSpringBoardSurfaceCovered(MSHFView *view,
                                                        BOOL covered);

/// Reloads a config when its preferences change and colors its waves like the
/// artwork, for as long as the config exists. Register once per configuration.
FOUNDATION_EXPORT void MSHFRegisterSpringBoardConfig(MSHFConfig *config);

// Stand-ins for classes that differ between iOS versions. The constructors map
// them to the real ones.

/// The lock screen's Live Activity row.
@interface MSHFActivityItemViewController : UIViewController
@property(retain, nonatomic) MSHFView *mshfView;
@property(nonatomic) BOOL mshfSurfaceVisible;
- (BOOL)mshfIsMediaPlayer;
- (void)mshfHideWaves;
@end

/// The view controller that owns the home screen's icons.
@interface MSHFHomeScreenController : UIViewController
@property(retain, nonatomic) MSHFView *mshfView;
@end

/// Control Center's media tile from iOS 18 on.
@interface MSHFMediaModuleController : UIViewController
@end

/// The second one in iOS 18.4 and 18.5.
@interface MSHFNewMediaModuleController : UIViewController
@end

/// One player inside it, from iOS 18.4 on.
@interface MSHFMediaTile : UIView
@end

@interface MRUCoverSheetViewController (Mitsuha)
@property(retain, nonatomic) MSHFView *mshfView;
@property(nonatomic) BOOL mshfSurfaceVisible;
@end

@interface CSFixedFooterViewController (Mitsuha)
@property(strong, nonatomic) MSHFView *mshfView;
@property(nonatomic) BOOL mshfSurfaceVisible;
@end
