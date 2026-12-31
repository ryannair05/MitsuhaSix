#import "MSHFSettings.h"

NS_ASSUME_NONNULL_BEGIN

/// A labelled slider that shows its value, and a way back to the original one.
@interface MSHFSliderCell : UITableViewCell
- (instancetype)initWithTitle:(NSString *)title
                      minimum:(double)minimum
                      maximum:(double)maximum
                         step:(double)step
                      initial:(double)initial
                       format:(NSString * (^)(double value))format
                       change:(void (^)(double value))change;
@property(nonatomic, copy) NSString *title;
@property(nonatomic) double value;
@end

/// A row of pictures to choose from.
@interface MSHFTileCell : UITableViewCell
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles
                       drawing:(void (^)(NSInteger index, CGRect bounds))drawing
                        choose:(void (^)(NSInteger index))choose;
@property(nonatomic) NSInteger selectedIndex;
- (void)redrawTileAtIndex:(NSInteger)index;
@end

/// Two or more words to choose from.
@interface MSHFSegmentCell : UITableViewCell
- (instancetype)initWithTitles:(NSArray<NSString *> *)titles
                        choose:(void (^)(NSInteger index))choose;
@property(nonatomic) NSInteger selectedIndex;
@end

@interface MSHFSwitchCell : UITableViewCell
- (instancetype)initWithTitle:(NSString *)title change:(void (^)(BOOL on))change;
@property(nonatomic) BOOL on;
@end

@interface MSHFColorCell : UITableViewCell
- (instancetype)initWithTitle:(NSString *)title change:(void (^)(UIColor *color))change;
@property(nonatomic) UIColor *color;
@end

NS_ASSUME_NONNULL_END
