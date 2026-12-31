#import "MSHFPrefsListController.h"
#import "MSHFArt.h"
#import "MSHFPreviewView.h"
#import "MSHFSurfaceController.h"

static NSString *const MSHFRespringRow = @"Respring";
static NSString *const MSHFAudioRow = @"Audio";
static NSString *const MSHFResetAllRow = @"ResetAll";
static const CGFloat MSHFBannerHeight = 210;

@implementation MSHFPrefsListController {
    UIView *_header;
    MSHFBannerView *_banner;
    NSArray<NSString *> *_linkRows;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Mitsuha 6";
    // The banner has the name. The title is for the next page's back button.
    self.navigationItem.titleView = [[UIView alloc] init];

    _banner = [[MSHFBannerView alloc] init];
    _header = [[UIView alloc] init];
    [_header addSubview:_banner];
    self.tableView.tableHeaderView = _header;
    [self buildRows];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UITableView *table = self.tableView;
    const CGFloat width = CGRectGetWidth(table.bounds);
    if (CGRectGetWidth(_header.frame) != width || CGRectGetHeight(_header.frame) == 0) {
        _header.frame = CGRectMake(0, 0, width, MSHFBannerHeight + 12);
        _banner.frame = CGRectMake(0, 0, width, MSHFBannerHeight);
        table.tableHeaderView = _header;
    }
}

- (UITableViewCell *)cellWithText:(NSString *)text
                             more:(NSString *)more
                            image:(UIImage *)image {
    UITableViewCell *cell =
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
                               reuseIdentifier:nil];
    UIListContentConfiguration *content =
        [UIListContentConfiguration subtitleCellConfiguration];
    content.text = text;
    content.secondaryText = more;
    content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
    content.textToSecondaryTextVerticalPadding = 2;
    content.image = image;
    content.imageToTextPadding = 14;
    NSDirectionalEdgeInsets margins = content.directionalLayoutMargins;
    margins.top = margins.bottom = 10;
    content.directionalLayoutMargins = margins;
    cell.contentConfiguration = content;
    return cell;
}

- (void)addButton:(NSString *)row
            title:(NSString *)title
            color:(UIColor *)color
           action:(void (^)(void))action {
    UITableViewCell *cell =
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                               reuseIdentifier:nil];
    cell.textLabel.text = title;
    cell.textLabel.textColor = color;
    [self addRow:row cell:cell action:action];
}

/// The process that captures audio, unless a respring restarts it anyway.
static NSString *MSHFAudioProcess(void) {
    if (@available(iOS 18, *)) {
        return nil;
    }
    if (@available(iOS 17, *)) {
        return @"audiomxd";
    }
    return @"mediaserverd";
}

- (void)buildRows {
    __weak typeof(self) weakSelf = self;
    for (MSHFSurface *surface in MSHFSurface.allSurfaces) {
        UITableViewCell *cell = [self cellWithText:surface.title
                                              more:nil
                                             image:MSHFSurfaceIcon(surface)];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        [self addRow:surface.name
                cell:cell
              action:^{
                [weakSelf.navigationController
                    pushViewController:[[MSHFSurfaceController alloc]
                                           initWithSurface:surface]
                              animated:YES];
              }];
    }

    NSArray<NSArray<NSString *> *> *links = @[
        @[
            @"Source Code", @"Report a problem or take part",
            @"https://github.com/ryannair05/MitsuhaSix"
        ],
        @[
            @"Donate to Ryan Nair", @"Develops Mitsuha Six",
            @"https://paypal.me/ryannair05"
        ],
        @[
            @"Donate to c0ldra1n", @"Made the first Mitsuha, for iOS 9 and 10",
            @"https://www.paypal.me/c0ldra1n"
        ],
    ];
    NSMutableArray<NSString *> *linkRows = [NSMutableArray array];
    for (NSArray<NSString *> *link in links) {
        UITableViewCell *cell = [self cellWithText:link[0] more:link[1] image:nil];
        UIImageView *arrow = [[UIImageView alloc]
            initWithImage:[UIImage
                               systemImageNamed:@"arrow.up.right"
                              withConfiguration:
                                  [UIImageSymbolConfiguration
                                      configurationWithPointSize:13
                                                          weight:
                                                              UIImageSymbolWeightSemibold]]];
        arrow.tintColor = UIColor.tertiaryLabelColor;
        cell.accessoryView = arrow;
        [linkRows addObject:link[0]];
        [self addRow:link[0]
                cell:cell
              action:^{
                [UIApplication.sharedApplication openURL:[NSURL URLWithString:link[2]]
                                                 options:@{}
                                       completionHandler:nil];
              }];
    }
    _linkRows = linkRows;

    [self addButton:MSHFRespringRow
              title:@"Respring"
              color:UIColor.mshf_coral
             action:^{
               MSHFRespring();
             }];
    NSString *audioProcess = MSHFAudioProcess();
    if (audioProcess) {
        [self addButton:MSHFAudioRow
                  title:[@"Restart " stringByAppendingString:audioProcess]
                  color:UIColor.mshf_coral
                 action:^{
                   MSHFRestartProcess(audioProcess);
                 }];
    }
    [self addButton:MSHFResetAllRow
              title:@"Restore All Defaults"
              color:UIColor.systemRedColor
             action:^{
               [weakSelf confirm:@"Restore the defaults everywhere and respring?"
                          button:@"Restore and Respring"
                            from:MSHFResetAllRow
                          action:^{
                            [MSHFSettings.sharedSettings resetAll];
                            MSHFRespring();
                          }];
             }];
}

- (NSString *)summaryOf:(MSHFSurface *)surface {
    MSHFSettings *settings = MSHFSettings.sharedSettings;
    if (![[settings valueOf:MSHFEnabled on:surface] boolValue]) {
        return @"Off";
    }
    NSArray<NSString *> *styles = @[ @"Wave", @"Bars", @"Line", @"Dots", @"Siri" ];
    NSArray<NSString *> *colors =
        @[ @"in the artwork’s color", @"in Siri’s colors", @"in your color" ];
    const NSUInteger style = [[settings valueOf:MSHFStyle on:surface] unsignedIntegerValue];
    const NSUInteger color =
        [[settings valueOf:MSHFColorMode on:surface] unsignedIntegerValue];
    return [NSString stringWithFormat:@"%@ %@", styles[MIN(style, styles.count - 1)],
                                      colors[MIN(color, colors.count - 1)]];
}

- (void)settingsDidChange {
    NSMutableArray<NSString *> *surfaceRows = [NSMutableArray array];
    for (MSHFSurface *surface in MSHFSurface.allSurfaces) {
        [surfaceRows addObject:surface.name];
        UITableViewCell *cell = [self cellForRow:surface.name];
        UIListContentConfiguration *content =
            (UIListContentConfiguration *)cell.contentConfiguration;
        content.secondaryText = [self summaryOf:surface];
        cell.contentConfiguration = content;
    }
    NSMutableArray<NSString *> *tools = [@[ MSHFRespringRow ] mutableCopy];
    if (MSHFAudioProcess()) {
        [tools addObject:MSHFAudioRow];
    }
    [tools addObject:MSHFResetAllRow];
    [self showSections:@[
        [MSHFSection sectionWithHeader:@"Waves" footer:nil rows:surfaceRows],
        [MSHFSection sectionWithHeader:@"Support" footer:nil rows:_linkRows],
        [MSHFSection sectionWithHeader:@"Troubleshooting"
                                footer:@"Mitsuha and Mitsuha 2 by c0ldra1n\n"
                                       @"Mitsuha XI and Mitsuha Infinity by Nepeta\n"
                                       @"Mitsuha Forever by ConorTheDev\n"
                                       @"Siri style and colors by biD3V"
                                  rows:tools],
    ]];
}

@end
