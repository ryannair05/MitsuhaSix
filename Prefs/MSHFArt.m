#import "MSHFArt.h"

@implementation MSHFDrawingView

- (instancetype)initWithDrawing:(void (^)(CGRect))drawing {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        _drawing = [drawing copy];
        self.opaque = NO;
        self.userInteractionEnabled = NO;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)setDrawing:(void (^)(CGRect))drawing {
    _drawing = [drawing copy];
    [self setNeedsDisplay];
}

- (void)drawRect:(CGRect)rect {
    self.drawing(self.bounds);
}

@end

@implementation MSHFGradientView

+ (Class)layerClass {
    return [CAGradientLayer class];
}

- (instancetype)initWithColors:(NSArray<UIColor *> *)colors
                     locations:(NSArray<NSNumber *> *)locations {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        NSMutableArray *layerColors = [NSMutableArray array];
        for (UIColor *color in colors) {
            [layerColors addObject:(__bridge id)color.CGColor];
        }
        CAGradientLayer *layer = (CAGradientLayer *)self.layer;
        layer.colors = layerColors;
        layer.locations = locations;
    }
    return self;
}

+ (instancetype)duskView {
    return [[self alloc] initWithColors:@[
        [UIColor mshf_colorWithRGB:0x1B1F4A], [UIColor mshf_colorWithRGB:0x5A3A7E],
        [UIColor mshf_colorWithRGB:0xC75B7A], [UIColor mshf_colorWithRGB:0xF6A56B]
    ]
                              locations:@[ @0, @0.45, @0.8, @1 ]];
}

@end

#pragma mark - Drawing

void MSHFDrawGradient(CGRect rect, NSArray<UIColor *> *colors) {
    NSMutableArray *gradientColors = [NSMutableArray array];
    for (UIColor *color in colors) {
        [gradientColors addObject:(__bridge id)color.CGColor];
    }
    CGGradientRef gradient =
        CGGradientCreateWithColors(NULL, (__bridge CFArrayRef)gradientColors, NULL);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    CGContextClipToRect(context, rect);
    CGContextDrawLinearGradient(context, gradient, rect.origin,
                                CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect)),
                                0);
    CGContextRestoreGState(context);
    CGGradientRelease(gradient);
}

/// A sine wave, filled down to the bottom. `height` is a fraction of the rect's.
static UIBezierPath *MSHFWavePath(CGRect rect, CGFloat crests, CGFloat height,
                                  CGFloat phase) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    [path moveToPoint:CGPointMake(CGRectGetMinX(rect), CGRectGetMaxY(rect))];
    for (int step = 0; step <= 48; ++step) {
        const CGFloat fraction = step / 48.0;
        const CGFloat y = height * (1 + sin(fraction * crests * 2 * M_PI + phase));
        [path addLineToPoint:CGPointMake(
                                 CGRectGetMinX(rect) + fraction * CGRectGetWidth(rect),
                                 CGRectGetMinY(rect) + y * CGRectGetHeight(rect))];
    }
    [path addLineToPoint:CGPointMake(CGRectGetMaxX(rect), CGRectGetMaxY(rect))];
    [path closePath];
    return path;
}

/// The part of a rect below a fraction of its height.
static CGRect MSHFLower(CGRect rect, CGFloat fraction) {
    CGRect upper, lower;
    CGRectDivide(rect, &upper, &lower, CGRectGetHeight(rect) * fraction,
                 CGRectMinYEdge);
    return lower;
}

void MSHFDrawArtwork(CGRect rect) {
    MSHFDrawGradient(rect, @[
        [UIColor mshf_colorWithRGB:0xFFC27A], UIColor.mshf_coral,
        [UIColor mshf_colorWithRGB:0x8E3B78]
    ]);
    const CGFloat side = MIN(CGRectGetWidth(rect), CGRectGetHeight(rect));
    [[UIColor mshf_colorWithRGB:0xFFF0D2] setFill];
    [[UIBezierPath
        bezierPathWithOvalInRect:CGRectMake(CGRectGetMidX(rect) - side * 0.19,
                                            CGRectGetMidY(rect) - side * 0.27,
                                            side * 0.38, side * 0.38)] fill];
    [[[UIColor mshf_colorWithRGB:0x6B2C66] colorWithAlphaComponent:0.75] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.55), 1.5, 0.1, 0) fill];
    [[UIColor mshf_colorWithRGB:0x3E1D4A] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.7), 2, 0.12, 2) fill];
}

static UIBezierPath *MSHFLensPath(CGRect rect) {
    UIBezierPath *path = [UIBezierPath bezierPath];
    const CGPoint left = CGPointMake(CGRectGetMinX(rect), CGRectGetMidY(rect));
    const CGPoint right = CGPointMake(CGRectGetMaxX(rect), CGRectGetMidY(rect));
    const CGFloat reach = CGRectGetHeight(rect) * 0.7;
    const CGFloat near = CGRectGetMidX(rect) - CGRectGetWidth(rect) * 0.2;
    const CGFloat far = CGRectGetMidX(rect) + CGRectGetWidth(rect) * 0.2;
    [path moveToPoint:left];
    [path addCurveToPoint:right
            controlPoint1:CGPointMake(near, left.y - reach)
            controlPoint2:CGPointMake(far, left.y - reach)];
    [path addCurveToPoint:left
            controlPoint1:CGPointMake(far, left.y + reach)
            controlPoint2:CGPointMake(near, left.y + reach)];
    return path;
}

/// Mixes shapes like colored light.
static void MSHFFillWithLight(UIBezierPath *path, uint32_t rgb) {
    [[UIColor mshf_colorWithRGB:rgb] setFill];
    [path fillWithBlendMode:kCGBlendModeScreen alpha:1];
}

void MSHFDrawStyle(MSHFWaveStyle style, CGRect rect) {
    MSHFDrawGradient(rect, @[
        [UIColor mshf_colorWithRGB:0x4A4C52], [UIColor mshf_colorWithRGB:0x26272B]
    ]);
    const CGFloat width = CGRectGetWidth(rect);
    const CGFloat height = CGRectGetHeight(rect);
    [UIColor.mshf_coral set];
    switch (style) {
    case MSHFWaveStyleWave: {
        [[[UIColor mshf_colorWithRGB:0xFFB45E] colorWithAlphaComponent:0.75] setFill];
        [MSHFWavePath(MSHFLower(rect, 0.27), 1.4, 0.2, 2.4) fill];
        [UIColor.mshf_coral setFill];
        [MSHFWavePath(MSHFLower(rect, 0.27), 1.2, 0.22, 0) fill];
        break;
    }
    case MSHFWaveStyleBars: {
        const CGFloat heights[] = {0.35, 0.58, 0.44, 0.7, 0.29};
        const CGFloat step = (width - 18) / 5;
        for (int index = 0; index < 5; ++index) {
            const CGFloat top = height * (1 - heights[index]);
            [[UIBezierPath
                bezierPathWithRoundedRect:CGRectMake(9 + index * step + 1.5, top,
                                                     step - 3, height - top + 4)
                             cornerRadius:2] fill];
        }
        break;
    }
    case MSHFWaveStyleLine: {
        const CGFloat heights[] = {0.56, 0.42, 0.61, 0.3, 0.7, 0.5};
        UIBezierPath *path = [UIBezierPath bezierPath];
        for (int index = 0; index < 6; ++index) {
            const CGPoint point =
                CGPointMake(8 + index * (width - 16) / 5, height * heights[index]);
            index == 0 ? [path moveToPoint:point] : [path addLineToPoint:point];
        }
        path.lineWidth = 3;
        path.lineCapStyle = kCGLineCapRound;
        path.lineJoinStyle = kCGLineJoinRound;
        [path stroke];
        break;
    }
    case MSHFWaveStyleDots: {
        const CGFloat heights[] = {0.4, 0.6, 0.3, 0.54, 0.66};
        const CGFloat step = (width - 14) / 5;
        const CGFloat side = MIN(step - 3, 9);
        for (int index = 0; index < 5; ++index) {
            [[UIBezierPath
                bezierPathWithOvalInRect:CGRectMake(
                                             7 + (index + 0.5) * step - side / 2,
                                             height * heights[index] - side / 2, side,
                                             side)] fill];
        }
        break;
    }
    case MSHFWaveStyleSiri: {
        const CGFloat middle = CGRectGetMidY(rect);
        MSHFFillWithLight(
            MSHFLensPath(CGRectMake(2, middle - 11, width - 20, 22)), 0xFF4D5E);
        MSHFFillWithLight(
            MSHFLensPath(CGRectMake(16, middle - 14, width - 18, 28)), 0x35D07F);
        MSHFFillWithLight(
            MSHFLensPath(CGRectMake(9, middle - 8, width - 18, 16)), 0x3E7BFF);
        break;
    }
    }
}

void MSHFDrawSiriColors(CGRect rect) {
    MSHFDrawGradient(rect, @[
        [UIColor mshf_colorWithRGB:0x4A4C52], [UIColor mshf_colorWithRGB:0x26272B]
    ]);
    const CGFloat x = CGRectGetMidX(rect) - 16;
    const CGFloat y = CGRectGetMidY(rect) - 16;
    MSHFFillWithLight(
        [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x - 13, y + 6, 32, 32)],
        0xFF3B4B);
    MSHFFillWithLight(
        [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x + 13, y + 6, 32, 32)],
        0x34C759);
    MSHFFillWithLight(
        [UIBezierPath bezierPathWithOvalInRect:CGRectMake(x, y - 9, 32, 32)],
        0x2F7BFF);
}

void MSHFDrawCustomColor(UIColor *color, CGRect rect) {
    [UIColor.whiteColor setFill];
    UIRectFill(rect);
    [[UIColor colorWithWhite:0.82 alpha:1] setFill];
    const CGFloat side = 7;
    for (int row = 0; row * side < CGRectGetHeight(rect); ++row) {
        for (int column = row % 2; column * side < CGRectGetWidth(rect); column += 2) {
            UIRectFill(CGRectMake(column * side, row * side, side, side));
        }
    }
    [color setFill];
    UIRectFillUsingBlendMode(rect, kCGBlendModeNormal);

    UIImage *symbol = [[UIImage
          systemImageNamed:@"eyedropper"
         withConfiguration:[UIImageSymbolConfiguration
                               configurationWithPointSize:18
                                                   weight:UIImageSymbolWeightMedium]]
        imageWithTintColor:UIColor.whiteColor];
    CGContextSetShadowWithColor(UIGraphicsGetCurrentContext(), CGSizeZero, 3,
                                [UIColor colorWithWhite:0 alpha:0.5].CGColor);
    [symbol drawAtPoint:CGPointMake(CGRectGetMidX(rect) - symbol.size.width / 2,
                                    CGRectGetMidY(rect) - symbol.size.height / 2)];
}

#pragma mark - Banner

/// The tweak's emblem: a dark crest with a glow on either side.
static void MSHFDrawEmblem(CGRect rect) {
    MSHFDrawGradient(rect, @[
        [UIColor mshf_colorWithRGB:0x8C8A88], [UIColor mshf_colorWithRGB:0x55504E]
    ]);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    CGContextClipToRect(context, rect);
    [[UIColor mshf_colorWithRGB:0xFFB45E] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.36), 1, 0.16, -0.4) fill];
    [UIColor.mshf_coral setFill];
    [MSHFWavePath(MSHFLower(rect, 0.34), 1, 0.17, 2.6) fill];
    [[UIColor mshf_colorWithRGB:0x2B2C30] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.38), 1, 0.17, 1.4) fill];
    CGContextRestoreGState(context);
}

/// A lake at night under a comet, like the one in the film Mitsuha is from.
static void MSHFDrawNight(CGRect rect) {
    MSHFDrawGradient(rect, @[
        [UIColor mshf_colorWithRGB:0x3B2470], [UIColor mshf_colorWithRGB:0x8A4FB0],
        [UIColor mshf_colorWithRGB:0xD98BC0]
    ]);
    const CGFloat side = CGRectGetWidth(rect);
    uint32_t seed = 6;
    for (int star = 0; star < 24; ++star) {
        seed = seed * 1664525u + 1013904223u;
        const CGFloat x = (seed >> 8 & 0xFFF) / 4095.0 * side;
        const CGFloat y = (seed >> 20) / 4095.0 * side * 0.5;
        [[UIColor colorWithWhite:1 alpha:0.6] setFill];
        UIRectFillUsingBlendMode(CGRectMake(CGRectGetMinX(rect) + x,
                                            CGRectGetMinY(rect) + y, 1, 1),
                                 kCGBlendModeNormal);
    }
    UIBezierPath *comet = [UIBezierPath bezierPath];
    const CGPoint head = CGPointMake(CGRectGetMinX(rect) + side * 0.36,
                                     CGRectGetMinY(rect) + side * 0.42);
    [comet moveToPoint:CGPointMake(CGRectGetMaxX(rect), CGRectGetMinY(rect))];
    [comet addLineToPoint:CGPointMake(head.x + 1, head.y + 1.6)];
    [comet addLineToPoint:CGPointMake(head.x - 1, head.y - 1.6)];
    [comet closePath];
    [[UIColor colorWithRed:1 green:0.93 blue:0.85 alpha:0.9] setFill];
    [comet fill];
    [[UIColor mshf_colorWithRGB:0x2A1748] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.58), 1.3, 0.12, 0.5) fill];
    [[UIColor mshf_colorWithRGB:0x120A24] setFill];
    [MSHFWavePath(MSHFLower(rect, 0.72), 3, 0.05, 0) fill];
}

static void MSHFDrawText(NSString *text, CGPoint point, CGFloat size,
                         UIFontWeight weight, UIColor *color) {
    [text drawAtPoint:point
        withAttributes:@{
            NSFontAttributeName : [UIFont systemFontOfSize:size weight:weight],
            NSForegroundColorAttributeName : color,
        }];
}

static void MSHFDrawSymbol(NSString *name, CGPoint center, CGFloat size,
                           UIColor *color) {
    UIImage *image = [[UIImage
          systemImageNamed:name
         withConfiguration:[UIImageSymbolConfiguration
                               configurationWithPointSize:size]]
        imageWithTintColor:color];
    [image drawAtPoint:CGPointMake(center.x - image.size.width / 2,
                                   center.y - image.size.height / 2)];
}

/// Progress and buttons, centered below `y`.
static void MSHFDrawTransport(CGRect panel, CGFloat y, UIColor *color) {
    const CGFloat left = CGRectGetMinX(panel) + 12;
    const CGFloat width = CGRectGetWidth(panel) - 24;
    [[color colorWithAlphaComponent:0.35] setFill];
    UIRectFillUsingBlendMode(CGRectMake(left, y, width, 2), kCGBlendModeNormal);
    [color setFill];
    UIRectFillUsingBlendMode(CGRectMake(left, y, width * 0.2, 2), kCGBlendModeNormal);
    const CGFloat middle = CGRectGetMidX(panel);
    MSHFDrawSymbol(@"backward.fill", CGPointMake(middle - 34, y + 22), 13, color);
    MSHFDrawSymbol(@"pause.fill", CGPointMake(middle, y + 22), 18, color);
    MSHFDrawSymbol(@"forward.fill", CGPointMake(middle + 34, y + 22), 13, color);
}

/// Siri's three waves along the bottom of a panel.
static void MSHFDrawSiriWaves(CGRect rect) {
    const uint32_t colors[] = {0xFF3B4B, 0x34C759, 0x2F7BFF};
    for (int index = 0; index < 3; ++index) {
        [[UIColor mshf_colorWithRGB:colors[index]] setFill];
        [MSHFWavePath(rect, 1.3 + index * 0.25, 0.16, index * 2.1)
            fillWithBlendMode:kCGBlendModeScreen
                        alpha:0.75];
    }
}

static void MSHFDrawTile(CGRect tile, CGFloat cornerRadius, UIColor *color) {
    [color setFill];
    [[UIBezierPath bezierPathWithRoundedRect:tile cornerRadius:cornerRadius] fill];
}

/// Control Center, with waves in its media tile.
static void MSHFDrawControlCenter(CGRect panel, CGFloat top) {
    MSHFDrawGradient(panel, @[
        [UIColor mshf_colorWithRGB:0x5B6E8C], [UIColor mshf_colorWithRGB:0x3B3558]
    ]);
    UIColor *glass = [UIColor colorWithWhite:1 alpha:0.28];
    UIColor *white = [UIColor colorWithWhite:1 alpha:0.95];
    const CGFloat gap = CGRectGetWidth(panel) * 0.06;
    const CGFloat small = (CGRectGetWidth(panel) - 5 * gap) / 4;
    const CGFloat big = 2 * small + gap;
    const CGFloat left = CGRectGetMinX(panel) + gap;
    const CGFloat right = left + big + gap;

    // Connections: airplane mode is off.
    MSHFDrawTile(CGRectMake(left, top, big, big), small * 0.5, glass);
    const uint32_t colors[] = {0, 0x34C759, 0x2F7BFF, 0x2F7BFF};
    const CGFloat dot = big * 0.36;
    const CGFloat space = (big - 2 * dot) / 3;
    for (int index = 0; index < 4; ++index) {
        const CGRect button = CGRectMake(left + space + index % 2 * (dot + space),
                                         top + space + index / 2 * (dot + space), dot, dot);
        MSHFDrawTile(button, dot / 2,
                     index == 0 ? glass : [UIColor mshf_colorWithRGB:colors[index]]);
    }

    // The player.
    const CGRect player = CGRectMake(right, top, big, big);
    MSHFDrawTile(player, small * 0.5, glass);
    CGContextRef context = UIGraphicsGetCurrentContext();
    CGContextSaveGState(context);
    [[UIBezierPath bezierPathWithRoundedRect:player cornerRadius:small * 0.5] addClip];
    [UIColor.mshf_coral setFill];
    [MSHFWavePath(MSHFLower(player, 0.42), 1.4, 0.13, 0.6) fill];
    const CGRect cover = CGRectMake(right + space, top + space, dot, dot);
    CGContextSaveGState(context);
    [[UIBezierPath bezierPathWithRoundedRect:cover cornerRadius:dot * 0.22] addClip];
    MSHFDrawArtwork(cover);
    CGContextRestoreGState(context);
    MSHFDrawSymbol(@"pause.fill", CGPointMake(CGRectGetMidX(player), top + big * 0.76),
                   big * 0.24, white);
    CGContextRestoreGState(context);

    // Two buttons and a wide one beside brightness and volume, then four buttons.
    const CGFloat second = top + big + gap;
    MSHFDrawTile(CGRectMake(left, second, small, small), small / 2, glass);
    MSHFDrawTile(CGRectMake(left + small + gap, second, small, small), small / 2, glass);
    MSHFDrawTile(CGRectMake(left, second + small + gap, big, small), small / 2, glass);
    for (int index = 0; index < 2; ++index) {
        const CGRect slider =
            CGRectMake(right + index * (small + gap), second, small, big);
        CGContextSaveGState(context);
        [[UIBezierPath bezierPathWithRoundedRect:slider cornerRadius:small * 0.5] addClip];
        MSHFDrawTile(slider, 0, glass);
        MSHFDrawTile(MSHFLower(slider, index == 0 ? 0.5 : 0.3), 0, white);
        CGContextRestoreGState(context);
    }
    for (int index = 0; index < 4; ++index) {
        MSHFDrawTile(CGRectMake(left + index * (small + gap), second + big + gap, small,
                                small),
                     small / 2,
                     index == 1 ? [UIColor mshf_colorWithRGB:0xFFB45E] : glass);
    }
}

void MSHFDrawBanner(CGRect rect) {
    CGContextRef context = UIGraphicsGetCurrentContext();
    const CGFloat width = CGRectGetWidth(rect);
    [[UIColor mshf_colorWithRGB:0x8D7B72] setFill];
    UIRectFill(rect);

    CGContextSaveGState(context);
    CGContextTranslateCTM(context, CGRectGetMidX(rect), CGRectGetMidY(rect));
    CGContextRotateCTM(context, -10 * M_PI / 180);
    // Panels reach past the edges, so that turning them leaves no corner bare.
    const CGFloat panelWidth = MAX(width * 0.3, 120);
    const CGFloat gap = 9;
    CGRect panels[4];
    for (int index = 0; index < 4; ++index) {
        panels[index] = CGRectMake((index - 2) * (panelWidth + gap) + gap / 2, -190,
                                   panelWidth, 400);
    }
    const CGRect left = panels[0], center = panels[1], right = panels[3];

    // Lock screen: the player with Siri's waves, and bars on the wallpaper.
    MSHFDrawGradient(left, @[
        [UIColor mshf_colorWithRGB:0x9AA36B], [UIColor mshf_colorWithRGB:0x7A5C46]
    ]);
    const CGRect card = CGRectMake(CGRectGetMinX(left) + 6, -92, panelWidth - 12, 112);
    CGContextSaveGState(context);
    [[UIBezierPath bezierPathWithRoundedRect:card cornerRadius:12] addClip];
    [[UIColor mshf_colorWithRGB:0xDCD9B4] setFill];
    UIRectFill(card);
    MSHFDrawSiriWaves(MSHFLower(card, 0.66));
    UIColor *olive = [UIColor mshf_colorWithRGB:0x4B4A2C];
    MSHFDrawText(@"Half Light", CGPointMake(CGRectGetMinX(card) + 12, -84), 13,
                 UIFontWeightSemibold, olive);
    MSHFDrawText(@"Mitsuha Six", CGPointMake(CGRectGetMinX(card) + 12, -68), 11,
                 UIFontWeightRegular, olive);
    MSHFDrawTransport(card, -46, olive);
    CGContextRestoreGState(context);
    const CGFloat bars[] = {46, 70, 58, 84, 64};
    [[UIColor colorWithWhite:1 alpha:0.4] setFill];
    for (int index = 0; index < 5; ++index) {
        const CGFloat step = panelWidth / 5;
        UIRectFillUsingBlendMode(CGRectMake(CGRectGetMinX(left) + index * step + 2,
                                            120 - bars[index], step - 4, 80),
                                 kCGBlendModeNormal);
    }

    // Now Playing, with waves in the color of its cover.
    [[UIColor mshf_colorWithRGB:0x1A1524] setFill];
    UIRectFill(center);
    const CGFloat side = panelWidth - 24;
    MSHFDrawNight(CGRectMake(CGRectGetMinX(center) + 12, -86, side, side));
    UIColor *lilac = [UIColor mshf_colorWithRGB:0xD7B6EE];
    [[[UIColor mshf_colorWithRGB:0x8A4FB0] colorWithAlphaComponent:0.7] setFill];
    [MSHFWavePath(CGRectMake(CGRectGetMinX(center), side - 26, panelWidth, 150), 1.6, 0.1,
                  0) fill];
    MSHFDrawText(@"Comet", CGPointMake(CGRectGetMinX(center) + 12, side - 80), 14,
                 UIFontWeightSemibold, lilac);
    MSHFDrawText(@"Mitsuha Six", CGPointMake(CGRectGetMinX(center) + 12, side - 63), 12,
                 UIFontWeightRegular, lilac);
    MSHFDrawTransport(center, side - 40, lilac);

    MSHFDrawControlCenter(panels[2], -22); // clear of the title

    // Music, playing something with the tweak's emblem on it.
    MSHFDrawGradient(right, @[
        [UIColor mshf_colorWithRGB:0xE9D5CC], [UIColor mshf_colorWithRGB:0xC59A92]
    ]);
    MSHFDrawEmblem(CGRectMake(CGRectGetMinX(right) + 12, -100, side, side));
    MSHFDrawSiriWaves(CGRectMake(CGRectGetMinX(right), side - 40, panelWidth, 90));
    UIColor *red = [UIColor mshf_colorWithRGB:0x9C2F3C];
    MSHFDrawText(@"Six", CGPointMake(CGRectGetMinX(right) + 12, side - 92), 14,
                 UIFontWeightSemibold, red);
    MSHFDrawText(@"Mitsuha Six", CGPointMake(CGRectGetMinX(right) + 12, side - 75), 12,
                 UIFontWeightRegular, red);
    MSHFDrawTransport(right, side - 52, red);
    CGContextRestoreGState(context);

    [[UIColor colorWithRed:0.17 green:0.11 blue:0.09 alpha:0.7] setFill];
    UIRectFillUsingBlendMode(rect, kCGBlendModeNormal);
}

#pragma mark - Icons

@interface UIImage (MSHFIcons)
+ (UIImage *)_applicationIconImageForBundleIdentifier:(NSString *)identifier
                                               format:(int)format
                                                scale:(CGFloat)scale;
@end

@interface LSApplicationProxy : NSObject
+ (instancetype)applicationProxyForIdentifier:(NSString *)identifier;
@property(nonatomic, readonly, getter=isInstalled) BOOL installed;
@end

UIImage *MSHFAppIcon(NSString *bundleIdentifier) {
    // For an app that isn't there, iOS would return a blank icon.
    if (![LSApplicationProxy applicationProxyForIdentifier:bundleIdentifier].installed) {
        return nil;
    }
    return [UIImage _applicationIconImageForBundleIdentifier:bundleIdentifier
                                                      format:2
                                                       scale:UIScreen.mainScreen.scale];
}

/// The waves at the bottom of the drawn icons.
static void MSHFDrawIconWaves(CGFloat top) {
    const CGRect rect = CGRectMake(0, top, 30, 30 - top);
    [[UIColor mshf_colorWithRGB:0xFFB45E] setFill];
    [MSHFWavePath(CGRectOffset(rect, 0, -1), 1.1, 0.14, 2.9) fill];
    [UIColor.mshf_coral setFill];
    [MSHFWavePath(rect, 1.1, 0.14, 0.2) fill];
}

/// Two joined notes, in the upper part of an icon.
static void MSHFDrawNotes(void) {
    [UIColor.whiteColor setFill];
    UIBezierPath *beam = [UIBezierPath bezierPath];
    [beam moveToPoint:CGPointMake(11.4, 6.6)];
    [beam addLineToPoint:CGPointMake(20.6, 4.4)];
    [beam addLineToPoint:CGPointMake(20.6, 7.8)];
    [beam addLineToPoint:CGPointMake(11.4, 10)];
    [beam closePath];
    [beam fill];
    UIRectFill(CGRectMake(11.4, 7, 1.7, 11));
    UIRectFill(CGRectMake(18.9, 5, 1.7, 11));
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(8, 15.6, 5.1, 4.2)] fill];
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(15.5, 13.6, 5.1, 4.2)] fill];
}

static void MSHFDrawSurfaceIcon(MSHFSurface *surface) {
    const CGRect rect = CGRectMake(0, 0, 30, 30);
    if ([surface.name isEqualToString:@"HomeScreen"]) {
        MSHFDrawGradient(rect, @[
            [UIColor mshf_colorWithRGB:0x5C6B8F], [UIColor mshf_colorWithRGB:0x2C3350]
        ]);
        MSHFDrawIconWaves(15);
        [[UIColor colorWithWhite:1 alpha:0.95] setFill];
        for (int index = 0; index < 8; ++index) {
            [[UIBezierPath
                bezierPathWithRoundedRect:CGRectMake(4.5 + index % 4 * 5.6,
                                                     5 + index / 4 * 6.2, 4.2, 4.2)
                             cornerRadius:1.2] fill];
        }
        [[UIColor colorWithWhite:1 alpha:0.45] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(3.5, 21.5, 23, 5.5)
                                    cornerRadius:2.4] fill];
    } else if ([surface.name isEqualToString:@"LockScreen"]) {
        MSHFDrawGradient(rect, @[
            [UIColor mshf_colorWithRGB:0x6E5A8E], [UIColor mshf_colorWithRGB:0x2E2547]
        ]);
        MSHFDrawIconWaves(17);
        NSDictionary *attributes = @{
            NSFontAttributeName : [UIFont systemFontOfSize:10.5
                                                    weight:UIFontWeightBold],
            NSForegroundColorAttributeName : UIColor.whiteColor,
        };
        const CGFloat width = [@"6:06" sizeWithAttributes:attributes].width;
        [@"6:06" drawAtPoint:CGPointMake(15 - width / 2, 3.5)
              withAttributes:attributes];
    } else if ([surface.name isEqualToString:@"ControlCenter"]) {
        MSHFDrawGradient(rect, @[
            [UIColor mshf_colorWithRGB:0x4E7F86], [UIColor mshf_colorWithRGB:0x1D3440]
        ]);
        MSHFDrawIconWaves(19);
        // Two switches, one of them on.
        for (int index = 0; index < 2; ++index) {
            const CGFloat y = 4.6 + index * 7.6;
            [[UIColor colorWithWhite:1 alpha:index == 0 ? 0.95 : 0.4] setFill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(7.5, y, 15, 6)
                                        cornerRadius:3] fill];
            [index == 0 ? [UIColor mshf_colorWithRGB:0x3B6972] : UIColor.whiteColor
                setFill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(index == 0 ? 17.4 : 8.4,
                                                               y + 0.9, 4.2, 4.2)] fill];
        }
    } else if (surface.isApp) {
        const BOOL music = [surface.name isEqualToString:@"Music"];
        MSHFDrawGradient(rect, @[
            [UIColor mshf_colorWithRGB:music ? 0x8A4A5C : 0x55575E],
            [UIColor mshf_colorWithRGB:music ? 0x3E1D2E : 0x25262A]
        ]);
        MSHFDrawIconWaves(18);
        music ? MSHFDrawNotes()
              : MSHFDrawSymbol(@"headphones", CGPointMake(15, 12), 14,
                               UIColor.whiteColor);
    } else {
        MSHFDrawGradient(rect, @[
            [UIColor mshf_colorWithRGB:0x55575E], [UIColor mshf_colorWithRGB:0x25262A]
        ]);
        MSHFDrawIconWaves(17);
        [[UIColor colorWithWhite:1 alpha:0.95] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(5, 5, 8, 8)
                                    cornerRadius:2] fill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(15, 6, 10, 2)
                                    cornerRadius:1] fill];
        [[UIColor colorWithWhite:1 alpha:0.55] setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(15, 10, 7, 2)
                                    cornerRadius:1] fill];
        MSHFDrawSymbol(@"play.fill", CGPointMake(15.5, 22.5), 8, UIColor.whiteColor);
    }
}

UIImage *MSHFSurfaceIcon(MSHFSurface *surface) {
    const CGRect rect = CGRectMake(0, 0, 30, 30);
    return [[[UIGraphicsImageRenderer alloc] initWithSize:rect.size]
        imageWithActions:^(UIGraphicsImageRendererContext *context) {
          [[UIBezierPath bezierPathWithRoundedRect:rect cornerRadius:7.5] addClip];
          MSHFDrawSurfaceIcon(surface);
        }];
}
