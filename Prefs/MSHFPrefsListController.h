#import "MSHFPageController.h"

/// The first page. Settings creates the bundle's principal class, so Resources/Info.plist
/// has to name it: without that, iOS takes whichever class comes first in the binary.
@interface MSHFPrefsListController : MSHFPageController
@end
