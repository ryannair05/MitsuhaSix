#import "MSHFSettings.h"

NS_ASSUME_NONNULL_BEGIN

/// A view that draws itself with a block.
@interface MSHFDrawingView : UIView
- (instancetype)initWithDrawing:(void (^)(CGRect bounds))drawing;
@property(nonatomic, copy) void (^drawing)(CGRect bounds);
@end

/// A vertical gradient that fills its view.
@interface MSHFGradientView : UIView
- (instancetype)initWithColors:(NSArray<UIColor *> *)colors
                     locations:(nullable NSArray<NSNumber *> *)locations;
/// The sky at the hour the tweak's name belongs to.
+ (instancetype)duskView;
@end

FOUNDATION_EXTERN void MSHFDrawGradient(CGRect rect, NSArray<UIColor *> *colors);
/// A made-up cover, whose average is the coral that stands for "artwork".
FOUNDATION_EXTERN void MSHFDrawArtwork(CGRect rect);
FOUNDATION_EXTERN void MSHFDrawStyle(MSHFWaveStyle style, CGRect rect);
FOUNDATION_EXTERN void MSHFDrawSiriColors(CGRect rect);
/// A color to pick, over squares that show through where it is transparent.
FOUNDATION_EXTERN void MSHFDrawCustomColor(UIColor *color, CGRect rect);
/// The tilted phones behind the header's waves, after the tweak's first banner.
FOUNDATION_EXTERN void MSHFDrawBanner(CGRect rect);

/// An icon for a surface's row, in the tweak's colors.
FOUNDATION_EXTERN UIImage *MSHFSurfaceIcon(MSHFSurface *surface);
/// An installed app's icon as on the home screen, from iOS.
FOUNDATION_EXTERN UIImage *_Nullable MSHFAppIcon(NSString *bundleIdentifier);

NS_ASSUME_NONNULL_END
