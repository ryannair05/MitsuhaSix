// Test only. Built into one library with libmitsuha6 and the SpringBoard part, for a
// Simulator: it plays the audio server, says that music plays, and takes commands.
// run-simulator.sh builds, installs and removes it.

#import "MSHFViewInternal.h"

#import <notify.h>
#import <objc/message.h>
#import <objc/runtime.h>

#define Log(...) NSLog(@"[MitsuhaSim] " __VA_ARGS__)

#pragma mark - A server with a made-up signal

static dispatch_queue_t queue;
static dispatch_source_t timer;
static MSHFFrameReceiver receiver;
static uint32_t featureMask;

static void SendFrame(void) {
    if (!receiver) {
        return;
    }
    static uint64_t sequence;
    const double time = ++sequence / 30.0;
    MSHFFeatureFrame frame = {.streamEpoch = 1,
                              .presentFeatureMask = featureMask,
                              .sampleRate = 48000};
    for (int index = 0; index < MSHF_PROTOCOL_MAX_FEATURE_VALUES; ++index) {
        frame.waveform[index] = 0.6 * sin(index * 0.4 + time * 5);
        frame.spectrum[index] = 0.5 + 0.4 * sin(index * 0.3 + time * 3);
    }
    receiver(&frame);
}

static void Subscribe(uint64_t session, uint32_t mask, uint16_t rate, uint16_t grace,
                      MSHFFrameReceiver newReceiver) {
    receiver = newReceiver;
    featureMask = mask;
}

static void Unsubscribe(uint64_t session) {
    receiver = NULL;
}

__attribute__((visibility("default"))) const MSHFLocalServer *MSHFGetLocalServer(void) {
    static MSHFLocalServer server;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      queue = dispatch_queue_create("mitsuha.simulator", DISPATCH_QUEUE_SERIAL);
      server = (MSHFLocalServer){queue, Subscribe, Unsubscribe};
      timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, queue);
      dispatch_source_set_timer(timer, 0, NSEC_PER_SEC / 30, 0);
      dispatch_source_set_event_handler(timer, ^{
        SendFrame();
      });
      dispatch_activate(timer);
    });
    return &server;
}

#pragma mark - Playback

static BOOL playing = YES;

/// run-simulator.sh puts this in the place of MediaRemote's function.
void SimulatorIsPlaying(dispatch_queue_t handlerQueue, void (^handler)(Boolean)) {
    dispatch_async(handlerQueue, ^{
      handler(playing);
    });
}

static void SetPlaying(BOOL newPlaying) {
    playing = newPlaying;
    [NSNotificationCenter.defaultCenter
        postNotificationName:
            @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification"
                      object:nil];
}

#pragma mark - Commands

static id Shared(const char *className) {
    return ((id (*)(id, SEL))objc_msgSend)(objc_getClass(className),
                                           @selector(sharedInstance));
}

static void SetCoverSheet(BOOL presented) {
    ((void (*)(id, SEL, BOOL, BOOL, id))objc_msgSend)(
        Shared("SBCoverSheetPresentationManager"),
        NSSelectorFromString(@"setCoverSheetPresented:animated:withCompletion:"),
        presented, YES, nil);
}

/// Puts one of iOS's controllers on the Home Screen for three seconds. The Simulator
/// has no Control Center, and nothing to show in the lock screen's player.
static void ShowController(const char *className) {
    UIViewController *controller = [[objc_getClass(className) alloc] init];
    UIViewController *home;
    for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
        for (UIWindow *window in [scene isKindOfClass:UIWindowScene.class] ? scene.windows
                                                                           : @[]) {
            if ([NSStringFromClass(window.class) containsString:@"HomeScreen"]) {
                home = window.rootViewController;
            }
        }
    }
    controller.view.frame = CGRectMake(40, 120, 300, 300);
    [home addChildViewController:controller];
    [controller beginAppearanceTransition:YES animated:NO];
    [home.view addSubview:controller.view];
    [controller endAppearanceTransition];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
                     [controller beginAppearanceTransition:NO animated:NO];
                     [controller.view removeFromSuperview];
                     [controller endAppearanceTransition];
                     [controller removeFromParentViewController];
                   });
}

static void LogWaves(UIView *view) {
    if ([view isKindOfClass:MSHFView.class]) {
        NSMutableArray<NSString *> *siblings = [NSMutableArray array];
        for (UIView *sibling in view.superview.subviews) {
            [siblings addObject:sibling == view ? @"(waves)"
                                                : NSStringFromClass(sibling.class)];
        }
        Log(@"%@ running=%d alpha=%.2f at %@ in %@: %@", NSStringFromClass(view.class),
            ((MSHFView *)view).isMSHFRunning, view.layer.presentationLayer.opacity,
            NSStringFromCGRect([view convertRect:view.bounds toView:nil]),
            NSStringFromClass(view.superview.class),
            [siblings componentsJoinedByString:@" "]);
    }
    for (UIView *subview in view.subviews) {
        LogWaves(subview);
    }
}

static void OnCommand(const char *name, void (^block)(void)) {
    int token;
    notify_register_dispatch([@"mitsuha." stringByAppendingFormat:@"%s", name].UTF8String,
                             &token, dispatch_get_main_queue(), ^(int ignored) {
                               block();
                             });
}

__attribute__((constructor)) static void RegisterCommands(void) {
    OnCommand("state", ^{
      for (UIWindowScene *scene in UIApplication.sharedApplication.connectedScenes) {
          if ([scene isKindOfClass:UIWindowScene.class]) {
              for (UIWindow *window in scene.windows) {
                  LogWaves(window);
              }
          }
      }
      Log(@"done");
    });
    OnCommand("play", ^{ SetPlaying(YES); });
    OnCommand("pause", ^{ SetPlaying(NO); });
    OnCommand("cover", ^{ SetCoverSheet(YES); });
    OnCommand("uncover", ^{ SetCoverSheet(NO); });
    OnCommand("lock", ^{
      ((void (*)(id, SEL, int, id))objc_msgSend)(
          Shared("SBLockScreenManager"),
          NSSelectorFromString(@"lockUIFromSource:withOptions:"), 1, nil);
    });
    OnCommand("wake", ^{
      ((void (*)(id, SEL, long))objc_msgSend)(
          Shared("SBBacklightController"),
          NSSelectorFromString(@"turnOnScreenFullyWithBacklightSource:"), 1);
    });
    // From iOS 18.4 on, the module that replaces it is Swift and has no plain init.
    OnCommand("module", ^{ ShowController("MRUMediaControlsModuleViewController"); });
    OnCommand("player", ^{ ShowController("CSMediaControlsViewController"); });
}
