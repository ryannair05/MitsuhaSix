#import "MSHFPageController.h"

@interface MSHFSection ()
@property(nonatomic, copy) NSString *header;
@property(nonatomic, copy) NSString *footer;
@property(nonatomic, copy) NSArray<NSString *> *rows;
@end

@implementation MSHFSection

+ (instancetype)sectionWithHeader:(NSString *)header
                           footer:(NSString *)footer
                             rows:(NSArray<NSString *> *)rows {
    MSHFSection *section = [[self alloc] init];
    section.header = header;
    section.footer = footer;
    section.rows = rows;
    return section;
}

/// Sections are told apart by their first row, which every one has to itself.
- (NSString *)identifier {
    return self.rows.firstObject;
}

@end

@implementation MSHFPageController {
    NSMutableDictionary<NSString *, UITableViewCell *> *_cells;
    NSMutableDictionary<NSString *, void (^)(void)> *_actions;
    NSMutableDictionary<NSString *, UITableViewHeaderFooterView *> *_footers;
    NSArray<MSHFSection *> *_sections;
    UITableViewDiffableDataSource<NSString *, NSString *> *_dataSource;

    UIVisualEffectView *_bar;
    UILabel *_barLabel;
    UIButton *_barButton;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode =
        UINavigationItemLargeTitleDisplayModeNever;
    _cells = [NSMutableDictionary dictionary];
    _actions = [NSMutableDictionary dictionary];
    _footers = [NSMutableDictionary dictionary];

    _tableView = [[UITableView alloc] initWithFrame:self.view.bounds
                                              style:UITableViewStyleInsetGrouped];
    _tableView.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    _tableView.delegate = self;
    _tableView.tintColor = UIColor.mshf_coral;
    _tableView.estimatedRowHeight = 60;
    [self.view addSubview:_tableView];

    __weak typeof(self) weakSelf = self;
    _dataSource = [[UITableViewDiffableDataSource alloc]
        initWithTableView:_tableView
             cellProvider:^UITableViewCell *(UITableView *tableView,
                                             NSIndexPath *indexPath, NSString *row) {
               return [weakSelf cellForRow:row];
             }];
    _dataSource.defaultRowAnimation = UITableViewRowAnimationFade;

    [self buildBar];
    [NSNotificationCenter.defaultCenter
        addObserver:self
           selector:@selector(mshf_settingsDidChange)
               name:MSHFSettingsDidChangeNotification
             object:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self mshf_settingsDidChange];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [MSHFSettings.sharedSettings save];
}

#pragma mark - Rows

- (void)addRow:(NSString *)row
          cell:(UITableViewCell *)cell
        action:(void (^)(void))action {
    _cells[row] = cell;
    _actions[row] = [action copy];
}

- (UITableViewCell *)cellForRow:(NSString *)row {
    return _cells[row];
}

- (void)showSections:(NSArray<MSHFSection *> *)sections {
    _sections = sections;
    NSDiffableDataSourceSnapshot<NSString *, NSString *> *snapshot =
        [[NSDiffableDataSourceSnapshot alloc] init];
    BOOL footersChanged = NO;
    for (MSHFSection *section in sections) {
        [snapshot appendSectionsWithIdentifiers:@[ section.identifier ]];
        [snapshot appendItemsWithIdentifiers:section.rows];

        UITableViewHeaderFooterView *footer = _footers[section.identifier];
        UIListContentConfiguration *content =
            (UIListContentConfiguration *)footer.contentConfiguration;
        if (content && ![content.text isEqualToString:section.footer ?: @""]) {
            content.text = section.footer;
            footer.contentConfiguration = content;
            footersChanged = YES;
        }
    }
    const BOOL rowsChanged = ![snapshot.itemIdentifiers
        isEqualToArray:_dataSource.snapshot.itemIdentifiers];
    if (rowsChanged) {
        [_dataSource applySnapshot:snapshot
              animatingDifferences:_tableView.window != nil];
    } else if (footersChanged) {
        [_tableView performBatchUpdates:nil completion:nil];
    }
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)index {
    if (!_sections[index].header) {
        return nil;
    }
    UITableViewHeaderFooterView *view =
        [[UITableViewHeaderFooterView alloc] initWithReuseIdentifier:nil];
    UIListContentConfiguration *content =
        [UIListContentConfiguration groupedHeaderConfiguration];
    content.text = _sections[index].header;
    view.contentConfiguration = content;
    return view;
}

- (UIView *)tableView:(UITableView *)tableView viewForFooterInSection:(NSInteger)index {
    MSHFSection *section = _sections[index];
    if (!section.footer) {
        return nil;
    }
    UITableViewHeaderFooterView *view = _footers[section.identifier];
    if (!view) {
        view = [[UITableViewHeaderFooterView alloc] initWithReuseIdentifier:nil];
        UIListContentConfiguration *content =
            [UIListContentConfiguration groupedFooterConfiguration];
        content.text = section.footer;
        view.contentConfiguration = content;
        _footers[section.identifier] = view;
    }
    return view;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)index {
    return _sections[index].header ? UITableViewAutomaticDimension : 10;
}

- (CGFloat)tableView:(UITableView *)tableView heightForFooterInSection:(NSInteger)index {
    return _sections[index].footer ? UITableViewAutomaticDimension : 10;
}

- (BOOL)tableView:(UITableView *)tableView
    shouldHighlightRowAtIndexPath:(NSIndexPath *)indexPath {
    return _actions[[_dataSource itemIdentifierForIndexPath:indexPath]] != nil;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    void (^action)(void) = _actions[[_dataSource itemIdentifierForIndexPath:indexPath]];
    if (action) {
        action();
    }
}

- (void)confirm:(NSString *)question
          button:(NSString *)button
            from:(NSString *)row
          action:(void (^)(void))action {
    UIAlertController *alert = [UIAlertController
        alertControllerWithTitle:nil
                         message:question
                  preferredStyle:UIAlertControllerStyleActionSheet];
    [alert addAction:[UIAlertAction actionWithTitle:button
                                              style:UIAlertActionStyleDestructive
                                            handler:^(UIAlertAction *chosen) {
                                              action();
                                            }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Cancel"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    UIView *source = [self cellForRow:row];
    alert.popoverPresentationController.sourceView = source;
    alert.popoverPresentationController.sourceRect = source.bounds;
    [self presentViewController:alert animated:YES completion:nil];
}

#pragma mark - What is left to do

- (void)buildBar {
    _bar = [[UIVisualEffectView alloc]
        initWithEffect:[UIBlurEffect
                           effectWithStyle:UIBlurEffectStyleSystemMaterial]];
    _bar.translatesAutoresizingMaskIntoConstraints = NO;
    _bar.clipsToBounds = YES;
    _bar.layer.cornerRadius = 28;
    _bar.layer.borderWidth = 1 / UIScreen.mainScreen.scale;
    _bar.layer.borderColor = [UIColor colorWithWhite:0.5 alpha:0.3].CGColor;
    _bar.alpha = 0;

    _barLabel = [[UILabel alloc] init];
    _barLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    UIButtonConfiguration *configuration =
        [UIButtonConfiguration filledButtonConfiguration];
    configuration.title = @"Respring";
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    configuration.baseBackgroundColor = UIColor.mshf_coral;
    _barButton = [UIButton buttonWithConfiguration:configuration
                                     primaryAction:[UIAction actionWithHandler:^(
                                                                 UIAction *action) {
                                       MSHFRespring();
                                     }]];
    [_barButton setContentHuggingPriority:UILayoutPriorityRequired
                                  forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *row =
        [[UIStackView alloc] initWithArrangedSubviews:@[ _barLabel, _barButton ]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [_bar.contentView addSubview:row];
    [self.view addSubview:_bar];

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    NSLayoutConstraint *width =
        [_bar.widthAnchor constraintEqualToAnchor:safeArea.widthAnchor constant:-40];
    width.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [_bar.centerXAnchor constraintEqualToAnchor:safeArea.centerXAnchor],
        [_bar.widthAnchor constraintLessThanOrEqualToConstant:460],
        width,
        [_bar.bottomAnchor constraintEqualToAnchor:safeArea.bottomAnchor constant:-8],
        [_bar.heightAnchor constraintEqualToConstant:56],
        [row.leadingAnchor constraintEqualToAnchor:_bar.leadingAnchor constant:22],
        [row.trailingAnchor constraintEqualToAnchor:_bar.trailingAnchor constant:-9],
        [row.topAnchor constraintEqualToAnchor:_bar.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:_bar.bottomAnchor],
    ]];
}

- (void)updateBar {
    MSHFSettings *settings = MSHFSettings.sharedSettings;
    const BOOL reopen = self.surface.isApp && [settings needsReopening:self.surface];
    const BOOL respring = !self.surface.isApp && settings.needsRespring;
    const BOOL visible = reopen || respring;
    if (visible) {
        _barLabel.text =
            respring ? @"Respring to finish"
                     : [NSString stringWithFormat:@"Reopen %@ to finish",
                                                  self.surface.title];
        _barButton.hidden = !respring;
    }
    if (visible == (_bar.alpha != 0)) {
        return;
    }
    UIEdgeInsets insets = _tableView.contentInset;
    insets.bottom = visible ? 72 : 0;
    _tableView.contentInset = insets;
    [UIView animateWithDuration:self.view.window ? 0.25 : 0
                     animations:^{
                       self->_bar.alpha = visible;
                     }];
}

- (void)mshf_settingsDidChange {
    [self settingsDidChange];
    [self updateBar];
}

- (void)settingsDidChange {
}

@end
