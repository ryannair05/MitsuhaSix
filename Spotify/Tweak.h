//
//  Tweak.h
//  Mitsuha
//
//  Created by c0ldra1n on 2/17/17.
//  Copyright © 2017 c0ldra1n. All rights reserved.
//

#import <MitsuhaForever/MSHFConfig.h>
#import <AVKit/AVKit.h>
#import <objc/runtime.h>
#import <os/availability.h>

/// Part of MediaPlayer, not of Spotify. "15.0" means 15.0 or earlier.
API_AVAILABLE(ios(15.0))
@interface MPNowPlayingInfoCenterArtworkContext : NSObject
- (void)setArtworkData:(NSData *)data;
@end

// Spotify's own classes change with its version, not with iOS's, so they carry no
// availability. docs/ios-compatibility.md lists where they were seen.

@interface SPTNowPlayingViewController : UIViewController
@end

@interface SPTVideoDisplayView : UIView
@property (nonatomic, strong, readwrite) AVPlayer *player;
@property(nonatomic) _Bool playbackReady;
@end
