#import "MSHFSettings.h"

#import <spawn.h>
#import <sys/wait.h>

NSString *const MSHFEnabled = @"Enabled";
NSString *const MSHFStyle = @"Style";
NSString *const MSHFPoints = @"NumberOfPoints";
NSString *const MSHFBarSpacing = @"BarSpacing";
NSString *const MSHFBarRadius = @"BarCornerRadius";
NSString *const MSHFLineThickness = @"LineThickness";
NSString *const MSHFColorMode = @"ColorMode";
NSString *const MSHFOpacity = @"DynamicColorAlpha";
NSString *const MSHFColor = @"WaveColor";
NSString *const MSHFFrequencies = @"EnableFFT";
NSString *const MSHFGain = @"Gain";
NSString *const MSHFSensitivity = @"Sensitivity";
NSString *const MSHFLimiter = @"Limiter";
NSString *const MSHFFramesPerSecond = @"Fps";
NSString *const MSHFOffset = @"WaveOffset";
NSString *const MSHFKeepWarm = @"KeepsAudioCaptureWarm";

NSNotificationName const MSHFSettingsDidChangeNotification =
    @"MSHFSettingsDidChangeNotification";

static NSString *const MSHFDomain = @"com.ryannair05.mitsuhasix";
/// Sandboxed apps can't see the domain. They read this copy.
static NSString *const MSHFSharedPath = @THEOS_PACKAGE_INSTALL_PREFIX
    "/var/mobile/Library/Preferences/com.ryannair05.mitsuhasix.plist";
static CFStringRef const MSHFReloadNotification =
    CFSTR("com.ryannair05.mitsuhasix/ReloadPrefs");

#pragma mark - Surfaces

@implementation MSHFSurface

- (instancetype)initWithName:(NSString *)name
                       title:(NSString *)title
                       place:(NSString *)place
                       isApp:(BOOL)isApp {
    self = [super init];
    if (self) {
        _name = name;
        _title = title;
        _place = place;
        _isApp = isApp;
    }
    return self;
}

+ (NSArray<MSHFSurface *> *)allSurfaces {
    static NSArray<MSHFSurface *> *surfaces;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      surfaces = @[
          [[self alloc] initWithName:@"HomeScreen"
                               title:@"Home Screen"
                               place:@"behind your icons and dock"
                               isApp:NO],
          [[self alloc] initWithName:@"LockScreen"
                               title:@"Lock Screen"
                               place:@"behind your notifications"
                               isApp:NO],
          [[self alloc] initWithName:@"Springboard"
                               title:@"Lock Screen Player"
                               place:@"inside the media player"
                               isApp:NO],
          [[self alloc] initWithName:@"ControlCenter"
                               title:@"Control Center"
                               place:@"inside the media controls"
                               isApp:NO],
          [[self alloc] initWithName:@"Music"
                               title:@"Apple Music"
                               place:@"behind Now Playing"
                               isApp:YES],
          [[self alloc] initWithName:@"Spotify"
                               title:@"Spotify"
                               place:@"behind Now Playing"
                               isApp:YES],
      ];
    });
    return surfaces;
}

@end

#pragma mark - Settings

static NSString *MSHFKey(NSString *setting, MSHFSurface *surface) {
    return [NSString stringWithFormat:@"MSHF%@%@", surface.name, setting];
}

@implementation MSHFSettings {
    NSUserDefaults *_defaults;
    NSMutableDictionary<NSString *, id> *_values;
    NSMutableSet<NSString *> *_unsavedKeys;
    NSMutableSet<NSString *> *_surfacesToReopen;
    NSTimer *_saveTimer;
}

+ (MSHFSettings *)sharedSettings {
    static MSHFSettings *settings;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      settings = [[self alloc] init];
    });
    return settings;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _defaults = [[NSUserDefaults alloc] initWithSuiteName:MSHFDomain];
        _values = [[_defaults persistentDomainForName:MSHFDomain] mutableCopy]
                      ?: [NSMutableDictionary dictionary];
        _unsavedKeys = [NSMutableSet set];
        _surfacesToReopen = [NSMutableSet set];
        [self migrateFrameRates];
    }
    return self;
}

+ (NSArray<NSNumber *> *)frameRates {
    return @[ @15, @20, @30, @60 ];
}

/// Before 2.2, any number from 5 to 60 could be chosen. Displays showed most of
/// them unevenly.
- (void)migrateFrameRates {
    NSArray<NSNumber *> *rates = MSHFSettings.frameRates;
    for (MSHFSurface *surface in MSHFSurface.allSurfaces) {
        NSString *key = MSHFKey(MSHFFramesPerSecond, surface);
        NSNumber *saved = _values[key];
        if (![saved isKindOfClass:[NSNumber class]] || [rates containsObject:saved]) {
            continue;
        }
        NSNumber *migrated = rates.lastObject;
        for (NSNumber *rate in rates.reverseObjectEnumerator) {
            if (rate.doubleValue >= saved.doubleValue) {
                migrated = rate;
            }
        }
        _values[key] = migrated;
        [_unsavedKeys addObject:key];
    }
    [self save];
}

- (id)initialValueOf:(NSString *)setting {
    static NSDictionary<NSString *, id> *initialValues;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
      initialValues = @{
          MSHFEnabled : @YES,
          MSHFStyle : @(MSHFWaveStyleWave),
          MSHFPoints : @8,
          MSHFBarSpacing : @5,
          MSHFBarRadius : @0,
          MSHFLineThickness : @5,
          MSHFColorMode : @(MSHFWaveColorArtwork),
          MSHFOpacity : @0.7,
          MSHFColor : @"#EE645C:0.70",
          MSHFFrequencies : @NO,
          MSHFGain : @50,
          MSHFSensitivity : @1,
          MSHFLimiter : @0,
          MSHFFramesPerSecond : @30,
          MSHFOffset : @0,
          MSHFKeepWarm : @NO,
      };
    });
    return initialValues[setting];
}

- (id)valueOf:(NSString *)setting on:(MSHFSurface *)surface {
    const id initial = [self initialValueOf:setting];
    const id value = _values[MSHFKey(setting, surface)];
    const Class kind =
        [initial isKindOfClass:[NSString class]] ? [NSString class] : [NSNumber class];
    return [value isKindOfClass:kind] ? value : initial;
}

- (void)setValue:(id)value of:(NSString *)setting on:(MSHFSurface *)surface {
    NSString *key = MSHFKey(setting, surface);
    if ([_values[key] isEqual:value]) {
        return;
    }
    _values[key] = value;
    [_unsavedKeys addObject:key];
    [self noteChangeOf:setting on:surface];
}

- (void)noteChangeOf:(NSString *)setting on:(MSHFSurface *)surface {
    if (surface.isApp) {
        // An app reads its preferences when it starts.
        [_surfacesToReopen addObject:surface.name];
    } else if ([@[
                   MSHFEnabled, MSHFStyle, MSHFBarSpacing, MSHFBarRadius,
                   MSHFLineThickness
               ] containsObject:setting]) {
        _needsRespring = YES;
    }
    [NSNotificationCenter.defaultCenter
        postNotificationName:MSHFSettingsDidChangeNotification
                      object:self];

    [_saveTimer invalidate];
    __weak typeof(self) weakSelf = self;
    _saveTimer = [NSTimer timerWithTimeInterval:0.25
                                        repeats:NO
                                          block:^(NSTimer *timer) {
                                            [weakSelf save];
                                          }];
    [NSRunLoop.mainRunLoop addTimer:_saveTimer forMode:NSRunLoopCommonModes];
}

- (BOOL)needsReopening:(MSHFSurface *)surface {
    return [_surfacesToReopen containsObject:surface.name];
}

- (NSArray<NSString *> *)savedKeysOf:(MSHFSurface *)surface {
    NSString *prefix = MSHFKey(@"", surface);
    return [_values.allKeys
        filteredArrayUsingPredicate:
            [NSPredicate predicateWithFormat:@"SELF BEGINSWITH %@", prefix]];
}

- (BOOL)isCustomized:(MSHFSurface *)surface {
    return [self savedKeysOf:surface].count != 0;
}

- (void)reset:(MSHFSurface *)surface {
    NSArray<NSString *> *keys = [self savedKeysOf:surface];
    [_values removeObjectsForKeys:keys];
    [_unsavedKeys addObjectsFromArray:keys];
    [self noteChangeOf:MSHFStyle on:surface];
}

- (void)resetAll {
    for (MSHFSurface *surface in MSHFSurface.allSurfaces) {
        [self reset:surface];
    }
    [self save];
}

- (void)save {
    [_saveTimer invalidate];
    _saveTimer = nil;
    if (_unsavedKeys.count == 0) {
        return;
    }
    for (NSString *key in _unsavedKeys) {
        [_defaults setObject:_values[key] forKey:key];
    }
    [_unsavedKeys removeAllObjects];

    // A rootful jailbreak has no root of its own: there, the domain's file is that copy.
    if (sizeof(THEOS_PACKAGE_INSTALL_PREFIX) > 1) {
        [NSFileManager.defaultManager
                  createDirectoryAtPath:MSHFSharedPath.stringByDeletingLastPathComponent
            withIntermediateDirectories:YES
                             attributes:nil
                                  error:nil];
        [_values writeToFile:MSHFSharedPath atomically:YES];
    }
    CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                         MSHFReloadNotification, NULL, NULL, YES);
}

@end

#pragma mark - Colors

@implementation UIColor (MSHFSettings)

+ (UIColor *)mshf_coral {
    return [self mshf_colorWithRGB:0xEE645C];
}

+ (UIColor *)mshf_colorWithRGB:(uint32_t)rgb {
    return [self colorWithRed:(rgb >> 16 & 0xFF) / 255.0
                        green:(rgb >> 8 & 0xFF) / 255.0
                         blue:(rgb & 0xFF) / 255.0
                        alpha:1];
}

+ (UIColor *)mshf_colorWithPreference:(NSString *)preference {
    NSArray<NSString *> *parts = [preference componentsSeparatedByString:@":"];
    NSScanner *scanner = [NSScanner
        scannerWithString:[parts[0] stringByReplacingOccurrencesOfString:@"#"
                                                              withString:@""]];
    unsigned int rgb = 0;
    if (scanner.string.length != 6 || ![scanner scanHexInt:&rgb] || !scanner.atEnd) {
        return nil;
    }
    const CGFloat alpha = parts.count > 1 ? parts[1].doubleValue : 1;
    return [[self mshf_colorWithRGB:rgb] colorWithAlphaComponent:alpha];
}

- (NSString *)mshf_preference {
    CGFloat red = 0, green = 0, blue = 0, alpha = 1;
    [self getRed:&red green:&green blue:&blue alpha:&alpha];
    // Wide colors reach outside of sRGB.
    return [NSString stringWithFormat:@"#%02lX%02lX%02lX:%.2f",
                                      lround(MIN(MAX(red, 0), 1) * 255),
                                      lround(MIN(MAX(green, 0), 1) * 255),
                                      lround(MIN(MAX(blue, 0), 1) * 255), alpha];
}

@end

#pragma mark - Restarting

/// As -[SBActionHandler _executeRestartAction:fromProcess:] reads them.
typedef NS_OPTIONS(NSUInteger, SBSRelaunchActionOptions) {
    SBSRelaunchActionOptionsRestartRenderServer = 1 << 0,
    SBSRelaunchActionOptionsKeepSnapshot = 1 << 1,
    SBSRelaunchActionOptionsFadeToBlack = 1 << 2,
};

@interface SBSRelaunchAction : NSObject
+ (instancetype)actionWithReason:(NSString *)reason
                         options:(SBSRelaunchActionOptions)options
                       targetURL:(NSURL *)targetURL;
@end

@interface FBSSystemService : NSObject
+ (instancetype)sharedService;
- (void)sendActions:(NSSet *)actions withResult:(id)result;
@end

void MSHFRestartProcess(NSString *name) {
    char *const arguments[] = {"killall", (char *)name.UTF8String, NULL};
    pid_t pid;
    if (posix_spawn(&pid, THEOS_PACKAGE_INSTALL_PREFIX "/usr/bin/killall", NULL, NULL,
                    arguments, NULL) == 0) {
        waitpid(pid, NULL, 0);
    }
}

void MSHFRespring(void) {
    [MSHFSettings.sharedSettings save];
    // Settings may ask SpringBoard for this: it has com.apple.frontboard.shutdown.
    SBSRelaunchAction *action =
        [SBSRelaunchAction actionWithReason:@"Mitsuha"
                                    options:SBSRelaunchActionOptionsFadeToBlack
                                  targetURL:nil];
    [[FBSSystemService sharedService] sendActions:[NSSet setWithObject:action]
                                       withResult:nil];
}
