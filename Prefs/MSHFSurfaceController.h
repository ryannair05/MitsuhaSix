#import "MSHFPageController.h"

NS_ASSUME_NONNULL_BEGIN

/// The settings of one surface, below a preview that shrinks but stays in view.
@interface MSHFSurfaceController : MSHFPageController
- (instancetype)initWithSurface:(MSHFSurface *)surface;
@end

NS_ASSUME_NONNULL_END
