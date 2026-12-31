#import "MSHFCells.h"
#import "MSHFArt.h"

/// Fills a cell's margins with a view.
static void MSHFFill(UITableViewCell *cell, UIView *view, CGFloat vertical) {
    view.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *content = cell.contentView;
    [content addSubview:view];
    UILayoutGuide *margins = content.layoutMarginsGuide;
    NSLayoutConstraint *bottom =
        [view.bottomAnchor constraintEqualToAnchor:content.bottomAnchor
                                          constant:-vertical];
    bottom.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [view.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
        [view.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
        [view.topAnchor constraintEqualToAnchor:content.topAnchor constant:vertical],
        bottom,
    ]];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
}

static UILabel *MSHFLabel(NSString *text, UIColor *color) {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.textColor = color;
    label.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

#pragma mark - Slider

@implementation MSHFSliderCell {
    double _step;
    double _initial;
    NSString * (^_format)(double);
    void (^_change)(double);
    UILabel *_titleLabel;
    UILabel *_valueLabel;
    UIButton *_resetButton;
    UISlider *_slider;
}

- (instancetype)initWithTitle:(NSString *)title
                      minimum:(double)minimum
                      maximum:(double)maximum
                         step:(double)step
                      initial:(double)initial
                       format:(NSString * (^)(double))format
                       change:(void (^)(double))change {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (self) {
        _step = step;
        _initial = initial;
        _format = [format copy];
        _change = [change copy];

        _titleLabel = MSHFLabel(title, UIColor.labelColor);
        [_titleLabel setContentHuggingPriority:UILayoutPriorityDefaultLow - 1
                                       forAxis:UILayoutConstraintAxisHorizontal];
        _valueLabel = MSHFLabel(nil, UIColor.secondaryLabelColor);
        _valueLabel.font = [[UIFontMetrics defaultMetrics]
            scaledFontForFont:[UIFont monospacedDigitSystemFontOfSize:17
                                                               weight:
                                                                   UIFontWeightRegular]];
        __weak typeof(self) weakSelf = self;
        _resetButton = [UIButton
            systemButtonWithImage:
                [UIImage systemImageNamed:@"arrow.counterclockwise"
                        withConfiguration:
                            [UIImageSymbolConfiguration
                                configurationWithPointSize:13
                                                    weight:UIImageSymbolWeightSemibold]]
                           target:self
                           action:@selector(reset)];
        _resetButton.tintColor = UIColor.mshf_coral;
        UIStackView *labels = [[UIStackView alloc]
            initWithArrangedSubviews:@[ _titleLabel, _resetButton, _valueLabel ]];
        labels.spacing = 8;

        _slider = [[UISlider alloc] init];
        _slider.minimumTrackTintColor = UIColor.mshf_coral;
        _slider.minimumValue = (float)minimum;
        _slider.maximumValue = (float)maximum;
        [_slider addAction:[UIAction actionWithHandler:^(UIAction *action) {
                   [weakSelf slide];
                 }]
            forControlEvents:UIControlEventValueChanged];

        UIStackView *rows =
            [[UIStackView alloc] initWithArrangedSubviews:@[ labels, _slider ]];
        rows.axis = UILayoutConstraintAxisVertical;
        rows.spacing = 6;
        MSHFFill(self, rows, 11);
        self.title = title;
        self.value = initial;
    }
    return self;
}

- (void)setTitle:(NSString *)title {
    _title = [title copy];
    _titleLabel.text = title;
    _slider.accessibilityLabel = title;
    _resetButton.accessibilityLabel = [@"Reset " stringByAppendingString:title];
}

- (void)setValue:(double)value {
    _value = value;
    // Not while a finger moves it, since the value is rounded.
    if (!_slider.tracking) {
        _slider.value = (float)value;
    }
    _valueLabel.text = _format(value);
    _slider.accessibilityValue = _valueLabel.text;
    _resetButton.hidden = fabs(value - _initial) < _step / 2;
}

- (void)slide {
    const double value = round(_slider.value / _step) * _step;
    if (value != _value) {
        self.value = value;
        _change(value);
    }
}

- (void)reset {
    [_slider setValue:(float)_initial animated:YES];
    self.value = _initial;
    _change(_initial);
}

@end

#pragma mark - Tiles

@interface MSHFTile : UIControl
@property(nonatomic, readonly) MSHFDrawingView *picture;
@property(nonatomic, readonly) UILabel *label;
@end

@implementation MSHFTile {
    UIView *_ring;
}

- (instancetype)initWithTitle:(NSString *)title drawing:(void (^)(CGRect))drawing {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _picture = [[MSHFDrawingView alloc] initWithDrawing:drawing];
        _picture.clipsToBounds = YES;
        _picture.layer.cornerRadius = 13;
        _picture.layer.cornerCurve = kCACornerCurveContinuous;
        _ring = [[UIView alloc] init];
        _ring.userInteractionEnabled = NO;
        _ring.layer.borderColor = UIColor.mshf_coral.CGColor;
        _ring.layer.borderWidth = 2.5;
        _ring.layer.cornerRadius = 17;
        _ring.layer.cornerCurve = kCACornerCurveContinuous;
        _label = [[UILabel alloc] init];
        _label.text = title;
        _label.textAlignment = NSTextAlignmentCenter;
        _label.adjustsFontSizeToFitWidth = YES;
        _label.minimumScaleFactor = 0.8;
        [self addSubview:_ring];
        [self addSubview:_picture];
        [self addSubview:_label];
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = title;
        self.selected = NO;
    }
    return self;
}

- (CGSize)intrinsicContentSize {
    return CGSizeMake(UIViewNoIntrinsicMetric, 78);
}

- (void)layoutSubviews {
    [super layoutSubviews];
    const CGFloat width = CGRectGetWidth(self.bounds);
    _picture.frame = CGRectMake(0, 4, width, 52);
    _ring.frame = CGRectInset(_picture.frame, -4, -4);
    _label.frame = CGRectMake(-4, 61, width + 8, 16);
}

- (void)setSelected:(BOOL)selected {
    [super setSelected:selected];
    _ring.alpha = selected;
    _label.font = [UIFont systemFontOfSize:12
                                    weight:selected ? UIFontWeightSemibold
                                                    : UIFontWeightRegular];
    _label.textColor = selected ? UIColor.mshf_coral : UIColor.secondaryLabelColor;
    self.accessibilityTraits = UIAccessibilityTraitButton |
                               (selected ? UIAccessibilityTraitSelected : 0);
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    _picture.alpha = highlighted ? 0.7 : 1;
}

@end

@implementation MSHFTileCell {
    NSArray<MSHFTile *> *_tiles;
}

- (instancetype)initWithTitles:(NSArray<NSString *> *)titles
                       drawing:(void (^)(NSInteger, CGRect))drawing
                        choose:(void (^)(NSInteger))choose {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (self) {
        NSMutableArray<MSHFTile *> *tiles = [NSMutableArray array];
        __weak typeof(self) weakSelf = self;
        [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index,
                                             BOOL *stop) {
          MSHFTile *tile = [[MSHFTile alloc] initWithTitle:title
                                                   drawing:^(CGRect bounds) {
                                                     drawing(index, bounds);
                                                   }];
          [tile addAction:[UIAction actionWithHandler:^(UIAction *action) {
                  if (weakSelf.selectedIndex != (NSInteger)index) {
                      [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
                      weakSelf.selectedIndex = index;
                      choose(index);
                  }
                }]
              forControlEvents:UIControlEventTouchUpInside];
          [tiles addObject:tile];
        }];
        _tiles = tiles;
        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:tiles];
        row.distribution = UIStackViewDistributionFillEqually;
        row.spacing = 11;
        MSHFFill(self, row, 12);
        // Pictures need no line below them.
        self.separatorInset = UIEdgeInsetsMake(0, 0, 0, CGFLOAT_MAX);
        self.selectedIndex = 0;
    }
    return self;
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
    _selectedIndex = selectedIndex;
    [UIView animateWithDuration:self.window ? 0.2 : 0
                     animations:^{
                       [self->_tiles enumerateObjectsUsingBlock:^(
                                         MSHFTile *tile, NSUInteger index, BOOL *stop) {
                         tile.selected = (NSInteger)index == selectedIndex;
                       }];
                     }];
}

- (void)redrawTileAtIndex:(NSInteger)index {
    [_tiles[index].picture setNeedsDisplay];
}

@end

#pragma mark - Simple controls

@implementation MSHFSegmentCell {
    UISegmentedControl *_control;
}

- (instancetype)initWithTitles:(NSArray<NSString *> *)titles
                        choose:(void (^)(NSInteger))choose {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (self) {
        _control = [[UISegmentedControl alloc] initWithItems:titles];
        [_control addAction:[UIAction actionWithHandler:^(UIAction *action) {
                    choose([(UISegmentedControl *)action.sender selectedSegmentIndex]);
                  }]
            forControlEvents:UIControlEventValueChanged];
        MSHFFill(self, _control, 12);
    }
    return self;
}

- (NSInteger)selectedIndex {
    return _control.selectedSegmentIndex;
}

- (void)setSelectedIndex:(NSInteger)selectedIndex {
    _control.selectedSegmentIndex = selectedIndex;
}

@end

@implementation MSHFSwitchCell {
    UISwitch *_control;
}

- (instancetype)initWithTitle:(NSString *)title change:(void (^)(BOOL))change {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (self) {
        self.textLabel.text = title;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _control = [[UISwitch alloc] init];
        _control.onTintColor = UIColor.mshf_coral;
        [_control addAction:[UIAction actionWithHandler:^(UIAction *action) {
                    change([(UISwitch *)action.sender isOn]);
                  }]
            forControlEvents:UIControlEventValueChanged];
        self.accessoryView = _control;
    }
    return self;
}

- (BOOL)on {
    return _control.on;
}

- (void)setOn:(BOOL)on {
    [_control setOn:on animated:self.window != nil];
}

@end

@implementation MSHFColorCell {
    UIColorWell *_well;
}

- (instancetype)initWithTitle:(NSString *)title change:(void (^)(UIColor *))change {
    self = [super initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    if (self) {
        self.textLabel.text = title;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _well = [[UIColorWell alloc] initWithFrame:CGRectMake(0, 0, 30, 30)];
        _well.title = title;
        [_well addAction:[UIAction actionWithHandler:^(UIAction *action) {
                 change([(UIColorWell *)action.sender selectedColor]);
               }]
            forControlEvents:UIControlEventValueChanged];
        self.accessoryView = _well;
    }
    return self;
}

- (UIColor *)color {
    return _well.selectedColor;
}

- (void)setColor:(UIColor *)color {
    _well.selectedColor = color;
}

@end
