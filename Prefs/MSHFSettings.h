#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The names of a surface's preferences. Its own name comes in front of them.
FOUNDATION_EXTERN NSString *const MSHFEnabled;
FOUNDATION_EXTERN NSString *const MSHFStyle;
FOUNDATION_EXTERN NSString *const MSHFPoints;
FOUNDATION_EXTERN NSString *const MSHFBarSpacing;
FOUNDATION_EXTERN NSString *const MSHFBarRadius;
FOUNDATION_EXTERN NSString *const MSHFLineThickness;
FOUNDATION_EXTERN NSString *const MSHFColorMode;
FOUNDATION_EXTERN NSString *const MSHFOpacity;
FOUNDATION_EXTERN NSString *const MSHFColor;
FOUNDATION_EXTERN NSString *const MSHFFrequencies;
FOUNDATION_EXTERN NSString *const MSHFGain;
FOUNDATION_EXTERN NSString *const MSHFSensitivity;
FOUNDATION_EXTERN NSString *const MSHFLimiter;
FOUNDATION_EXTERN NSString *const MSHFFramesPerSecond;
FOUNDATION_EXTERN NSString *const MSHFOffset;
FOUNDATION_EXTERN NSString *const MSHFKeepWarm;

typedef NS_ENUM(NSInteger, MSHFWaveStyle) {
    MSHFWaveStyleWave,
    MSHFWaveStyleBars,
    MSHFWaveStyleLine,
    MSHFWaveStyleDots,
    MSHFWaveStyleSiri,
};

typedef NS_ENUM(NSInteger, MSHFWaveColor) {
    MSHFWaveColorArtwork,
    MSHFWaveColorSiri,
    MSHFWaveColorCustom,
};

/// A place that has waves.
@interface MSHFSurface : NSObject
/// Part of its preference keys.
@property(nonatomic, readonly) NSString *name;
@property(nonatomic, readonly) NSString *title;
/// Completes "Waves move …".
@property(nonatomic, readonly) NSString *place;
/// Its waves run in an app of their own, not in SpringBoard.
@property(nonatomic, readonly) BOOL isApp;
@property(class, nonatomic, readonly) NSArray<MSHFSurface *> *allSurfaces;
@end

/// Posted on every change, before it is saved.
FOUNDATION_EXTERN NSNotificationName const MSHFSettingsDidChangeNotification;

/// The preferences of every surface. The pages see a change at once. Saving it and
/// telling SpringBoard waits until a slider rests for a moment.
@interface MSHFSettings : NSObject

@property(class, nonatomic, readonly) MSHFSettings *sharedSettings;
/// The frame rates to choose from: those that every display shows evenly.
@property(class, nonatomic, readonly) NSArray<NSNumber *> *frameRates;
/// Something changed that a running SpringBoard doesn't pick up.
@property(nonatomic, readonly) BOOL needsRespring;

- (BOOL)needsReopening:(MSHFSurface *)surface;
/// The saved value, or what it is until it's set.
- (id)valueOf:(NSString *)setting on:(MSHFSurface *)surface;
- (id)initialValueOf:(NSString *)setting;
- (void)setValue:(id)value of:(NSString *)setting on:(MSHFSurface *)surface;

- (BOOL)isCustomized:(MSHFSurface *)surface;
- (void)reset:(MSHFSurface *)surface;
- (void)resetAll;
/// Writes what is unsaved, if anything.
- (void)save;

@end

@interface UIColor (MSHFSettings)
@property(class, nonatomic, readonly) UIColor *mshf_coral;
+ (UIColor *)mshf_colorWithRGB:(uint32_t)rgb;
/// Reads `#RRGGBB` with an optional `:alpha`.
+ (nullable UIColor *)mshf_colorWithPreference:(NSString *)preference;
@property(nonatomic, readonly) NSString *mshf_preference;
@end

/// Ends a process, which iOS then starts again.
FOUNDATION_EXTERN void MSHFRestartProcess(NSString *name);
FOUNDATION_EXTERN void MSHFRespring(void);

NS_ASSUME_NONNULL_END
