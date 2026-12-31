//
//  Tweak.h
//  Mitsuha 6
//
//  Created by Ryan Nair on 12/27/23.
//  Copyright © 2023 Ryan Nair. All rights reserved.
//

#import <MitsuhaForever/MSHFConfig.h>
#import <objc/runtime.h>
#import <os/availability.h>

// The versions are the first where the change was seen; "15.0" means 15.0 or
// earlier. docs/ios-compatibility.md says how.

/// `MusicApplication.ArtworkComponentImageView` before.
API_OBSOLETED_WITH_REPLACEMENT("MPNowPlayingInfoCenterArtworkContext", ios(16.0, 18.0, 18.0))
@interface MusicArtworkComponentImageView : UIImageView
@end

API_AVAILABLE(ios(15.0))
@interface MPNowPlayingInfoCenterArtworkContext : NSObject
- (void)setArtworkData:(NSData *)data;
@end

API_AVAILABLE(ios(15.0))
@interface MusicNowPlayingControlsViewController : UIViewController
@end

@interface ChromaFlowColorManager : NSObject
@property(nonatomic, strong) UIColor *primaryColor;
+ (instancetype)sharedInstance;
@end