#import "Tweak.h"

#import <MediaRemote/MediaRemote.h>
#import <notify.h>

/// Decides when the waves move, and colors them. Main thread only.
@interface MSHFSpringBoardPlaybackCoordinator : NSObject
@property(nonatomic) BOOL nowPlayingApplicationIsPlaying;
@property(nonatomic) BOOL displayActive;
@property(nonatomic) uint64_t playbackQueryGeneration;
@property(nonatomic) BOOL playbackLossPending;
@property(nonatomic) uint64_t playbackLossGeneration;
@property(nonatomic, strong) NSHashTable<MSHFView *> *visibleViews;
/// The visible views that something translucent covers.
@property(nonatomic, strong) NSHashTable<MSHFView *> *coveredViews;
@property(nonatomic, strong) NSHashTable<MSHFConfig *> *configs;
@property(nonatomic, strong) dispatch_queue_t artworkQueue;
/// The artwork may have changed since it was last looked at.
@property(nonatomic) BOOL artworkIsStale;
/// The current artwork's average color.
@property(nonatomic, strong) UIColor *artworkColor;
/// Identifies the artwork that has it, if iOS did.
@property(nonatomic, copy) NSString *artworkIdentifier;
@property(nonatomic) uint64_t artworkQueryGeneration;
@property(nonatomic) uint64_t artworkAppliedGeneration;
@end

static const NSTimeInterval MSHFPlaybackLossGraceDuration = 1.25;

static NSString *MSHFArtworkIdentifier(CFDictionaryRef information) {
    return ((__bridge NSDictionary *)information)
        [(__bridge id)kMRMediaRemoteNowPlayingInfoArtworkIdentifier];
}

@implementation MSHFSpringBoardPlaybackCoordinator {
    int _displayStatusToken;
    int _blankedScreenToken;
    BOOL _displayStatusIsPublished;
}

+ (instancetype)sharedCoordinator {
    static MSHFSpringBoardPlaybackCoordinator *coordinator;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      coordinator = [[self alloc] init];
    });
    return coordinator;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _visibleViews = [NSHashTable weakObjectsHashTable];
        _coveredViews = [NSHashTable weakObjectsHashTable];
        _configs = [NSHashTable weakObjectsHashTable];
        _artworkQueue = dispatch_queue_create(
            "com.ryannair05.mitsuhasix.artwork", DISPATCH_QUEUE_SERIAL);
        _artworkIsStale = YES;

        // It lives as long as SpringBoard does, so nothing here is ever undone.
        const notify_handler_t displayDidChange = ^(int token) {
          [self displayStateDidChange];
        };
        notify_register_dispatch("com.apple.iokit.hid.displayStatus",
                                 &_displayStatusToken, dispatch_get_main_queue(),
                                 displayDidChange);
        notify_register_dispatch("com.apple.springboard.hasBlankedScreen",
                                 &_blankedScreenToken, dispatch_get_main_queue(),
                                 displayDidChange);
        _displayActive = [self readDisplayActive];
        int reloadToken;
        notify_register_dispatch("com.ryannair05.mitsuhasix/ReloadPrefs",
                                 &reloadToken, dispatch_get_main_queue(),
                                 ^(int token) {
                                   [self reloadConfigs];
                                 });

        NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
        [center addObserver:self
                   selector:@selector(nowPlayingStateDidChange:)
                       name:(__bridge NSString *)
                                kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification
                     object:nil];
        [center addObserver:self
                   selector:@selector(nowPlayingInformationDidChange:)
                       name:(__bridge NSString *)
                                kMRMediaRemoteNowPlayingInfoDidChangeNotification
                     object:nil];
        MRMediaRemoteRegisterForNowPlayingNotifications(dispatch_get_main_queue());
        [self queryPlaybackStateInvalidatingCache:YES];
    }
    return self;
}

#pragma mark - Display

/// A blanked screen is inactive whatever the HID display status says: SpringBoard
/// also calls an Always-On display blanked. Where nothing publishes the display
/// status (Carryseed), it stays 0 with the screen on, so it only counts once it has
/// reported an active display.
- (BOOL)readDisplayActive {
    uint64_t blanked = 0;
    uint64_t displayStatus = 0;
    notify_get_state(_blankedScreenToken, &blanked);
    notify_get_state(_displayStatusToken, &displayStatus);
    _displayStatusIsPublished |= displayStatus != 0;
    return blanked == 0 && (displayStatus != 0 || !_displayStatusIsPublished);
}

- (void)displayStateDidChange {
    const BOOL displayActive = [self readDisplayActive];
    if (displayActive && self.displayActive) {
        // Both display notifications can announce the same wake.
        return;
    }
    self.displayActive = displayActive;
    if (displayActive) {
        [self queryPlaybackStateInvalidatingCache:YES];
        [self refreshArtworkIfNeeded];
    } else {
        [self invalidatePlaybackState];
    }
}

#pragma mark - Playback

// MediaRemote posts on a queue of its own, whichever one it was registered with.
- (void)nowPlayingStateDidChange:(NSNotification *)notification {
    dispatch_async(dispatch_get_main_queue(), ^{
      [self queryPlaybackStateInvalidatingCache:NO];
    });
}

- (void)cancelPendingPlaybackLoss {
    if (!self.playbackLossPending) {
        return;
    }
    self.playbackLossPending = NO;
    ++self.playbackLossGeneration;
}

- (void)commitPlaybackState:(BOOL)playing {
    [self cancelPendingPlaybackLoss];
    self.nowPlayingApplicationIsPlaying = playing;
    [self reevaluateVisibleViews];
}

/// Until the next answer, nothing plays.
- (void)invalidatePlaybackState {
    ++self.playbackQueryGeneration;
    [self commitPlaybackState:NO];
}

- (void)schedulePlaybackLossConfirmation {
    if (self.playbackLossPending) {
        return;
    }
    self.playbackLossPending = YES;
    const uint64_t lossGeneration = ++self.playbackLossGeneration;
    dispatch_after(
        dispatch_time(DISPATCH_TIME_NOW,
                      (int64_t)(MSHFPlaybackLossGraceDuration * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
          if (self.playbackLossGeneration != lossGeneration) {
              return;
          }
          MRMediaRemoteGetNowPlayingApplicationIsPlaying(
              dispatch_get_main_queue(), ^(Boolean playing) {
                if (self.playbackLossGeneration == lossGeneration) {
                    [self commitPlaybackState:playing];
                }
              });
        });
}

- (void)queryPlaybackStateInvalidatingCache:(BOOL)invalidateCache {
    if (invalidateCache) {
        [self invalidatePlaybackState];
    }
    const uint64_t generation = ++self.playbackQueryGeneration;
    MRMediaRemoteGetNowPlayingApplicationIsPlaying(
        dispatch_get_main_queue(), ^(Boolean playing) {
          if (self.playbackQueryGeneration != generation) {
              return;
          }
          if (playing || !self.nowPlayingApplicationIsPlaying) {
              [self commitPlaybackState:playing];
          } else {
              [self schedulePlaybackLossConfirmation];
          }
        });
}

#pragma mark - Views

- (void)setView:(MSHFView *)view visible:(BOOL)visible {
    if (!view) {
        return;
    }
    if (!visible) {
        [view stop];
        [self.visibleViews removeObject:view];
        [self.coveredViews removeObject:view];
        return;
    }

    const BOOL hadVisibleViews = self.visibleViews.anyObject != nil;
    [self.visibleViews addObject:view];
    [self reevaluateView:view];
    if (!hadVisibleViews) {
        // Notifications keep the state current, so start on it and only confirm.
        [self queryPlaybackStateInvalidatingCache:NO];
        [self refreshArtworkIfNeeded];
    }
}

- (void)setView:(MSHFView *)view covered:(BOOL)covered {
    if (!view || [self.coveredViews containsObject:view] == covered) {
        return;
    }
    if (covered) {
        [self.coveredViews addObject:view];
    } else {
        [self.coveredViews removeObject:view];
    }
    if ([self.visibleViews containsObject:view]) {
        [self reevaluateView:view];
    }
}

- (void)reevaluateVisibleViews {
    for (MSHFView *view in self.visibleViews.allObjects) {
        [self reevaluateView:view];
    }
}

- (void)reevaluateView:(MSHFView *)view {
    if (!self.displayActive || !self.nowPlayingApplicationIsPlaying) {
        [view stop];
    } else if ([self.coveredViews containsObject:view]) {
        [view pause];
    } else {
        [view start];
    }
}

#pragma mark - Configs and artwork

- (void)registerConfig:(MSHFConfig *)config {
    [self.configs addObject:config];
    config.artworkColor = self.artworkColor;
    [self refreshArtworkIfNeeded];
}

/// Applies what can change without a respring.
- (void)reloadConfigs {
    for (MSHFConfig *config in self.configs.allObjects) {
        [config reload];
    }
    [self refreshArtworkIfNeeded];
}

- (BOOL)hasDynamicColorConfig {
    for (MSHFConfig *config in self.configs) {
        if (config.enabled && config.colorMode == 0) {
            return YES;
        }
    }
    return NO;
}

- (void)nowPlayingInformationDidChange:(NSNotification *)notification {
    dispatch_async(dispatch_get_main_queue(), ^{
      self.artworkIsStale = YES;
      [self refreshArtworkIfNeeded];
    });
}

/// Looks at the artwork if it may have changed and someone can see its color.
/// Every seek and pause announces new information, usually with the same cover.
- (void)refreshArtworkIfNeeded {
    if (!self.artworkIsStale || !self.displayActive ||
        self.visibleViews.anyObject == nil || ![self hasDynamicColorConfig]) {
        return;
    }
    self.artworkIsStale = NO;
    const uint64_t generation = ++self.artworkQueryGeneration;
    NSString *currentIdentifier = self.artworkIdentifier;
    if (!currentIdentifier) {
        [self fetchArtworkForGeneration:generation];
        return;
    }
    // Without the image, this is a small message.
    MRMediaRemoteGetNowPlayingInfoWithOptionalArtwork(
        NULL, false, self.artworkQueue, ^(CFDictionaryRef information) {
          if (![MSHFArtworkIdentifier(information) isEqual:currentIdentifier]) {
              [self fetchArtworkForGeneration:generation];
          }
        });
}

- (void)fetchArtworkForGeneration:(uint64_t)generation {
    MRMediaRemoteGetNowPlayingInfo(self.artworkQueue, ^(CFDictionaryRef information) {
      // Missing while the app is still loading it. Another change follows then.
      NSData *data = ((__bridge NSDictionary *)information)
          [(__bridge id)kMRMediaRemoteNowPlayingInfoArtworkData];
      UIColor *color = data ? MSHFAverageColorOfImageData(data) : nil;
      NSString *identifier = MSHFArtworkIdentifier(information);
      dispatch_async(dispatch_get_main_queue(), ^{
        if (!color || generation <= self.artworkAppliedGeneration) {
            return;
        }
        self.artworkAppliedGeneration = generation;
        self.artworkColor = color;
        self.artworkIdentifier = identifier;
        for (MSHFConfig *config in self.configs) {
            config.artworkColor = color;
        }
      });
    });
}

@end

void MSHFSetSpringBoardSurfaceVisible(MSHFView *view, BOOL visible) {
    [MSHFSpringBoardPlaybackCoordinator.sharedCoordinator setView:view visible:visible];
}

void MSHFSetSpringBoardSurfaceCovered(MSHFView *view, BOOL covered) {
    [MSHFSpringBoardPlaybackCoordinator.sharedCoordinator setView:view covered:covered];
}

void MSHFRegisterSpringBoardConfig(MSHFConfig *config) {
    [MSHFSpringBoardPlaybackCoordinator.sharedCoordinator registerConfig:config];
}
