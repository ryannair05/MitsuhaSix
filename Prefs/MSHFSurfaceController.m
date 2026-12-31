#import "MSHFSurfaceController.h"
#import "MSHFArt.h"
#import "MSHFCells.h"
#import "MSHFPreviewView.h"

static NSString *const MSHFResetRow = @"Reset";
static const UIEdgeInsets MSHFPreviewMargins = {4, 20, 12, 20};

static NSString *MSHFPointsText(double value) {
    return [NSString stringWithFormat:value == round(value) ? @"%.0f pt" : @"%.1f pt",
                                      value];
}

static NSString *MSHFNumberText(double value) {
    return [NSString stringWithFormat:@"%.0f", value];
}

@implementation MSHFSurfaceController {
    MSHFSurface *_surface;
    /// Hides the rows that scroll under the preview.
    UIView *_previewBackground;
    UIView *_previewShadow;
    MSHFPreviewView *_preview;
    CGFloat _previewWidth;
}

- (instancetype)initWithSurface:(MSHFSurface *)surface {
    self = [super init];
    if (self) {
        _surface = surface;
    }
    return self;
}

- (MSHFSurface *)surface {
    return _surface;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = _surface.title;
    [self buildRows];

    _previewBackground = [[UIView alloc] init];
    _previewBackground.backgroundColor = UIColor.systemGroupedBackgroundColor;
    _previewShadow = [[UIView alloc] init];
    _previewShadow.layer.shadowOpacity = 0.18;
    _previewShadow.layer.shadowRadius = 10;
    _previewShadow.layer.shadowOffset = CGSizeMake(0, 4);
    _preview = [[MSHFPreviewView alloc] initWithSurface:_surface];
    [_previewShadow addSubview:_preview];
    [_previewBackground addSubview:_previewShadow];
    [self.view insertSubview:_previewBackground aboveSubview:self.tableView];
}

#pragma mark - Preview

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    const CGFloat width =
        MIN(CGRectGetWidth(self.view.safeAreaLayoutGuide.layoutFrame) -
                MSHFPreviewMargins.left - MSHFPreviewMargins.right,
            460);
    if (width != _previewWidth) {
        _previewWidth = width;
        const BOOL atTop = self.tableView.contentOffset.y <=
                           -self.tableView.adjustedContentInset.top;
        const CGFloat height = [MSHFPreviewView heightForWidth:width] +
                               MSHFPreviewMargins.top + MSHFPreviewMargins.bottom;
        UIEdgeInsets insets = self.tableView.contentInset;
        insets.top = height;
        self.tableView.contentInset = insets;
        self.tableView.verticalScrollIndicatorInsets = UIEdgeInsetsMake(height, 0, 0, 0);
        if (atTop) {
            self.tableView.contentOffset =
                CGPointMake(0, -self.tableView.adjustedContentInset.top);
        }
    }
    [self layoutPreview];
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    [self layoutPreview];
}

- (void)layoutPreview {
    UITableView *table = self.tableView;
    const CGFloat full = [MSHFPreviewView heightForWidth:_previewWidth];
    const CGFloat compact = [MSHFPreviewView compactHeightForWidth:_previewWidth];
    const CGFloat scrolled = table.contentOffset.y + table.adjustedContentInset.top;
    const CGFloat height = MIN(MAX(full - scrolled, compact), full);
    // Pulling the page down takes the preview along.
    const CGFloat top = self.view.safeAreaInsets.top + MAX(-scrolled, 0);

    const CGFloat width = CGRectGetWidth(self.view.bounds);
    _previewBackground.frame = CGRectMake(
        0, 0, width, top + MSHFPreviewMargins.top + height + MSHFPreviewMargins.bottom);
    const CGRect frame =
        CGRectMake((width - _previewWidth) / 2, top + MSHFPreviewMargins.top,
                   _previewWidth, height);
    _previewShadow.frame = frame;
    _previewShadow.layer.shadowPath =
        [UIBezierPath bezierPathWithRoundedRect:_previewShadow.bounds cornerRadius:26]
            .CGPath;
    _preview.frame = _previewShadow.bounds;
}

#pragma mark - Rows

- (id)valueOf:(NSString *)setting {
    return [MSHFSettings.sharedSettings valueOf:setting on:_surface];
}

- (void)setValue:(id)value of:(NSString *)setting {
    [MSHFSettings.sharedSettings setValue:value of:setting on:_surface];
}

- (void)addSlider:(NSString *)setting
            title:(NSString *)title
          minimum:(double)minimum
          maximum:(double)maximum
             step:(double)step
           format:(NSString * (^)(double))format {
    __weak typeof(self) weakSelf = self;
    const double initial =
        [[MSHFSettings.sharedSettings initialValueOf:setting] doubleValue];
    MSHFSliderCell *cell = [[MSHFSliderCell alloc]
        initWithTitle:title
              minimum:minimum
              maximum:maximum
                 step:step
              initial:initial
               format:format
               change:^(double value) {
                 // The renderers want whole numbers for some, as whole numbers.
                 [weakSelf setValue:step == 1 ? @(lround(value)) : @(value) of:setting];
               }];
    [self addRow:setting cell:cell action:nil];
}

- (void)buildRows {
    __weak typeof(self) weakSelf = self;
    [self addRow:MSHFEnabled
            cell:[[MSHFSwitchCell alloc] initWithTitle:@"Show Waves"
                                                change:^(BOOL on) {
                                                  [weakSelf setValue:@(on)
                                                                  of:MSHFEnabled];
                                                }]
          action:nil];

    [self addRow:MSHFStyle
            cell:[[MSHFTileCell alloc]
                     initWithTitles:@[ @"Wave", @"Bars", @"Line", @"Dots", @"Siri" ]
                            drawing:^(NSInteger index, CGRect bounds) {
                              MSHFDrawStyle((MSHFWaveStyle)index, bounds);
                            }
                             choose:^(NSInteger index) {
                               [weakSelf setValue:@(index) of:MSHFStyle];
                             }]
          action:nil];
    [self addSlider:MSHFPoints
              title:@"Detail"
            minimum:4
            maximum:32
               step:1
             format:^(double value) {
               return MSHFNumberText(value);
             }];
    [self addSlider:MSHFBarRadius
              title:@"Rounded Corners"
            minimum:0
            maximum:30
               step:1
             format:^(double value) {
               return MSHFPointsText(value);
             }];
    [self addSlider:MSHFBarSpacing
              title:@"Spacing"
            minimum:1
            maximum:10
               step:0.5
             format:^(double value) {
               return MSHFPointsText(value);
             }];
    [self addSlider:MSHFLineThickness
              title:@"Thickness"
            minimum:1
            maximum:10
               step:0.5
             format:^(double value) {
               return MSHFPointsText(value);
             }];

    [self addRow:MSHFColorMode
            cell:[[MSHFTileCell alloc]
                     initWithTitles:@[ @"Artwork", @"Siri", @"Custom" ]
                            drawing:^(NSInteger index, CGRect bounds) {
                              if (index == MSHFWaveColorArtwork) {
                                  MSHFDrawArtwork(bounds);
                              } else if (index == MSHFWaveColorSiri) {
                                  MSHFDrawSiriColors(bounds);
                              } else {
                                  MSHFDrawCustomColor([weakSelf customColor], bounds);
                              }
                            }
                             choose:^(NSInteger index) {
                               if (index == MSHFWaveColorCustom) {
                                   // Without a saved color, the waves would be gray.
                                   [weakSelf setValue:[weakSelf valueOf:MSHFColor]
                                                   of:MSHFColor];
                               }
                               [weakSelf setValue:@(index) of:MSHFColorMode];
                             }]
          action:nil];
    [self addSlider:MSHFOpacity
              title:@"Opacity"
            minimum:0.1
            maximum:1
               step:0.05
             format:^(double value) {
               return [NSString stringWithFormat:@"%.0f%%", value * 100];
             }];
    [self addRow:MSHFColor
            cell:[[MSHFColorCell alloc] initWithTitle:@"Wave Color"
                                               change:^(UIColor *color) {
                                                 [weakSelf setValue:color.mshf_preference
                                                                 of:MSHFColor];
                                               }]
          action:nil];

    [self addRow:MSHFFrequencies
            cell:[[MSHFSegmentCell alloc]
                     initWithTitles:@[ @"Waveform", @"Frequencies" ]
                             choose:^(NSInteger index) {
                               [weakSelf setValue:@(index == 1) of:MSHFFrequencies];
                             }]
          action:nil];
    [self addSlider:MSHFGain
              title:@"Height"
            minimum:0
            maximum:100
               step:1
             format:^(double value) {
               return MSHFNumberText(value);
             }];
    [self addSlider:MSHFSensitivity
              title:@"Sensitivity"
            minimum:0.25
            maximum:4
               step:0.05
             format:^(double value) {
               return [NSString stringWithFormat:@"%.2f×", value];
             }];
    [self addSlider:MSHFLimiter
              title:@"Height Limit"
            minimum:0
            maximum:100
               step:1
             format:^(double value) {
               return value == 0 ? @"Off" : MSHFPointsText(value);
             }];
    NSMutableArray<NSString *> *frameRates = [NSMutableArray array];
    for (NSNumber *rate in MSHFSettings.frameRates) {
        [frameRates addObject:[NSString stringWithFormat:@"%@ fps", rate]];
    }
    [self addRow:MSHFFramesPerSecond
            cell:[[MSHFSegmentCell alloc]
                     initWithTitles:frameRates
                             choose:^(NSInteger index) {
                               [weakSelf setValue:MSHFSettings.frameRates[index]
                                               of:MSHFFramesPerSecond];
                             }]
          action:nil];

    // Down is positive for the waves, but not for anyone moving a slider.
    [self addRow:MSHFOffset
            cell:[[MSHFSliderCell alloc]
                     initWithTitle:@"Position"
                           minimum:-150
                           maximum:150
                              step:1
                           initial:0
                            format:^NSString *(double value) {
                              if (value == 0) {
                                  return @"Default";
                              }
                              return [MSHFPointsText(fabs(value))
                                  stringByAppendingString:value > 0 ? @" higher"
                                                                    : @" lower"];
                            }
                            change:^(double value) {
                              [weakSelf setValue:@(-lround(value)) of:MSHFOffset];
                            }]
          action:nil];
    [self addRow:MSHFKeepWarm
            cell:[[MSHFSwitchCell alloc] initWithTitle:@"Resume Faster"
                                                change:^(BOOL on) {
                                                  [weakSelf setValue:@(on)
                                                                  of:MSHFKeepWarm];
                                                }]
          action:nil];

    UITableViewCell *reset =
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                               reuseIdentifier:nil];
    reset.textLabel.text = @"Restore Defaults";
    reset.textLabel.textColor = UIColor.systemRedColor;
    [self addRow:MSHFResetRow
            cell:reset
          action:^{
            MSHFSurface *surface = weakSelf.surface;
            [weakSelf
                confirm:[NSString stringWithFormat:@"Restore the defaults for %@?",
                                                   surface.title]
                 button:@"Restore Defaults"
                   from:MSHFResetRow
                 action:^{
                   [MSHFSettings.sharedSettings reset:surface];
                 }];
          }];
}

- (UIColor *)customColor {
    return [UIColor mshf_colorWithPreference:[self valueOf:MSHFColor]]
               ?: UIColor.mshf_coral;
}

- (void)settingsDidChange {
    const MSHFWaveStyle style = [[self valueOf:MSHFStyle] integerValue];
    const MSHFWaveColor color = [[self valueOf:MSHFColorMode] integerValue];
    const BOOL frequencies = [[self valueOf:MSHFFrequencies] boolValue];

    for (NSString *setting in @[
             MSHFPoints, MSHFBarRadius, MSHFBarSpacing, MSHFLineThickness, MSHFOpacity,
             MSHFGain, MSHFSensitivity, MSHFLimiter
         ]) {
        MSHFSliderCell *cell = [self cellForRow:setting];
        cell.value = [[self valueOf:setting] doubleValue];
    }
    [[self cellForRow:MSHFOffset] setValue:-[[self valueOf:MSHFOffset] doubleValue]];
    [[self cellForRow:MSHFPoints] setTitle:style == MSHFWaveStyleBars   ? @"Bars"
                                           : style == MSHFWaveStyleDots ? @"Dots"
                                                                        : @"Detail"];
    [[self cellForRow:MSHFEnabled] setOn:[[self valueOf:MSHFEnabled] boolValue]];
    [[self cellForRow:MSHFKeepWarm] setOn:[[self valueOf:MSHFKeepWarm] boolValue]];
    [[self cellForRow:MSHFFrequencies] setSelectedIndex:frequencies];
    [[self cellForRow:MSHFFramesPerSecond]
        setSelectedIndex:[MSHFSettings.frameRates
                             indexOfObject:[self valueOf:MSHFFramesPerSecond]]];
    [[self cellForRow:MSHFStyle] setSelectedIndex:style];
    [[self cellForRow:MSHFColorMode] setSelectedIndex:color];
    [[self cellForRow:MSHFColorMode] redrawTileAtIndex:MSHFWaveColorCustom];
    [[self cellForRow:MSHFColor] setColor:[self customColor]];

    [self showSections:[self sectionsWithStyle:style color:color frequencies:frequencies]];
    [_preview update];
}

- (NSArray<MSHFSection *> *)sectionsWithStyle:(MSHFWaveStyle)style
                                        color:(MSHFWaveColor)color
                                  frequencies:(BOOL)frequencies {
    NSMutableArray<MSHFSection *> *sections = [NSMutableArray array];
    [sections
        addObject:[MSHFSection
                      sectionWithHeader:nil
                                 footer:[NSString stringWithFormat:
                                                      @"Waves move %@ while music plays.",
                                                      _surface.place]
                                   rows:@[ MSHFEnabled ]]];
    if ([[self valueOf:MSHFEnabled] boolValue]) {
        NSMutableArray *styleRows = [@[ MSHFStyle, MSHFPoints ] mutableCopy];
        if (style == MSHFWaveStyleBars) {
            [styleRows addObject:MSHFBarRadius];
        }
        if (style == MSHFWaveStyleBars || style == MSHFWaveStyleDots) {
            [styleRows addObject:MSHFBarSpacing];
        }
        if (style == MSHFWaveStyleLine) {
            [styleRows addObject:MSHFLineThickness];
        }
        [sections addObject:[MSHFSection sectionWithHeader:@"Style"
                                                    footer:nil
                                                      rows:styleRows]];

        NSString *colorFooters[] = {
            @"Takes the color of what is playing.",
            @"Three waves in red, green and blue, each a moment behind the last.",
            @"The color picker sets the opacity, too.",
        };
        [sections
            addObject:[MSHFSection
                          sectionWithHeader:@"Color"
                                     footer:(color >= 0 && color <= MSHFWaveColorCustom)
                                                ? colorFooters[color]
                                                : nil
                                       rows:@[
                                           MSHFColorMode, color == MSHFWaveColorCustom
                                                              ? MSHFColor
                                                              : MSHFOpacity
                                       ]]];

        NSString *reaction =
            frequencies ? @"Each part of the wave follows a pitch, from bass on the left "
                          @"to treble on the right."
                        : @"The wave follows the shape of the sound itself.";
        [sections
            addObject:[MSHFSection
                          sectionWithHeader:@"Motion"
                                     footer:[reaction
                                                stringByAppendingString:
                                                    @" A higher frame rate is smoother "
                                                    @"and uses more battery."]
                                       rows:@[
                                           MSHFFrequencies, MSHFGain, MSHFSensitivity,
                                           MSHFLimiter, MSHFFramesPerSecond
                                       ]]];

        // From iOS 18, capture starts from nothing every time.
        if (@available(iOS 18, *)) {
            [sections addObject:[MSHFSection sectionWithHeader:nil
                                                        footer:nil
                                                          rows:@[ MSHFOffset ]]];
        } else {
            [sections
                addObject:[MSHFSection
                              sectionWithHeader:nil
                                         footer:@"Resuming faster watches the audio for "
                                                @"ten seconds after the waves stop."
                                           rows:@[ MSHFOffset, MSHFKeepWarm ]]];
        }
    }
    if ([MSHFSettings.sharedSettings isCustomized:_surface]) {
        [sections addObject:[MSHFSection sectionWithHeader:nil
                                                    footer:nil
                                                      rows:@[ MSHFResetRow ]]];
    }
    return sections;
}

@end
