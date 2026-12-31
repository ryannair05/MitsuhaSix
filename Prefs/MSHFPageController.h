#import "MSHFSettings.h"

#import <Preferences/PSViewController.h>

NS_ASSUME_NONNULL_BEGIN

/// A group of rows, which are named by the cells they show.
@interface MSHFSection : NSObject
+ (instancetype)sectionWithHeader:(nullable NSString *)header
                           footer:(nullable NSString *)footer
                             rows:(NSArray<NSString *> *)rows;
@end

/// A page of cells that exist once and stay. Sections and rows can come and go.
@interface MSHFPageController : PSViewController <UITableViewDelegate>

@property(nonatomic, readonly) UITableView *tableView;
/// The surface that the page is about, for telling what is left to do.
@property(nonatomic, readonly, nullable) MSHFSurface *surface;

- (void)addRow:(NSString *)row
          cell:(UITableViewCell *)cell
        action:(nullable void (^)(void))action;
- (__kindof UITableViewCell *)cellForRow:(NSString *)row;
- (void)showSections:(NSArray<MSHFSection *> *)sections;
/// Called when a setting changed, and before the page first appears.
- (void)settingsDidChange;
/// Asks before doing something that can't be undone.
- (void)confirm:(NSString *)question
          button:(NSString *)button
            from:(NSString *)row
          action:(void (^)(void))action;

@end

NS_ASSUME_NONNULL_END
