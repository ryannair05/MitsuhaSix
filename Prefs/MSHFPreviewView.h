#import "MSHFSettings.h"

NS_ASSUME_NONNULL_BEGIN

/// A piece of the screen that a surface is on, with its waves in it.
///
/// It is laid out as wide as an iPhone, so that the waves have the height and speed
/// they will have there, and then scaled to fit. In less height than it would like,
/// it keeps the part around the waves.
@interface MSHFPreviewView : UIView

- (instancetype)initWithSurface:(MSHFSurface *)surface;
+ (CGFloat)heightForWidth:(CGFloat)width;
+ (CGFloat)compactHeightForWidth:(CGFloat)width;
/// Shows the surface's current settings.
- (void)update;

@end

/// The first page's header: the tweak's banner, with waves that move.
@interface MSHFBannerView : UIView
@end

NS_ASSUME_NONNULL_END
