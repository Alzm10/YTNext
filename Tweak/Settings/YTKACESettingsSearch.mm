#import "YTKACESettingsSearch.h"
#import "YTKACESettingsPages.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"
#import "../UI/Assets.h"

#import <objc/message.h>
#import <objc/runtime.h>

static UIViewController *YTKACEControllerForPageID(NSString *pageID) {
    return pageID.length != 0 ? YTKACEMakeSettingsPage(pageID) : nil;
}

static NSArray<NSDictionary *> *YTKACESearchIndex(void) {
    NSMutableArray<NSDictionary *> *records = [NSMutableArray array];
    for (NSDictionary *group in YTKACESettingsMenu()) {
        NSString *header = YTKACELocalized(group[@"header"]);
        for (NSDictionary *row in group[@"rows"]) {
            NSString *pageID = row[@"id"];
            NSString *title = YTKACELocalized(row[@"title"]);
            NSString *subtitle = YTKACELocalized(row[@"detail"]);
            NSDictionary *item = @{@"type": @"controller", @"title": title,
                @"subtitle": subtitle, @"asset": @"", @"symbol": row[@"symbol"],
                @"builder": [^UIViewController *{ return YTKACEControllerForPageID(pageID); } copy]};
            [records addObject:@{@"en": row[@"title"], @"title": title, @"subtitle": subtitle,
                @"item": item, @"header": @"", @"pageTitle": header, @"pageID": pageID}];
        }
    }
    [records addObjectsFromArray:YTKACESettingsSearchRecordsForPages(nil)];
    return [records copy];
}

NSArray<NSDictionary *> *YTKACESettingsSearchRecordsForPages(NSSet<NSString *> *pageIDs) {
    NSMutableArray<NSDictionary *> *records = [NSMutableArray array];
    for (NSDictionary *page in YTKACEAllPageDefinitions()) {
        if (pageIDs != nil && ![pageIDs containsObject:page[@"id"]]) continue;
        NSArray *sections = page[@"sections"];
        NSArray *headers = page[@"headers"];
        NSString *pageTitle = YTKACELocalized(page[@"title"]);
        for (NSUInteger section = 0; section < sections.count; section++) {
            NSArray *items = sections[section];
            NSString *header = section < headers.count
                ? YTKACELocalized(headers[section]) : @"";
            for (NSUInteger row = 0; row < items.count; row++) {
                NSDictionary *item = items[row];
                NSString *title = item[@"title"];
                if (![title isKindOfClass:NSString.class] || title.length == 0) continue;
                if ([item[@"type"] isEqualToString:@"text"]) continue;
                NSString *subtitle = [item[@"subtitle"] isKindOfClass:NSString.class]
                    ? item[@"subtitle"] : @"";
                [records addObject:@{
                    @"en": [item[@"en"] isKindOfClass:NSString.class] ? item[@"en"] : @"",
                    @"item": item,
                    @"pageID": page[@"id"],
                    @"pageTitle": pageTitle,
                    @"header": header,
                    @"title": title,
                    @"subtitle": subtitle,
                    @"section": @(section),
                    @"row": @(row)
                }];
            }
        }
    }
    return records;
}

YTNextSettingsSearchSession *YTKACEMakeSettingsSearchSession(void) {
    return [[YTNextSettingsSearchSession alloc] initWithRecords:^{ return YTKACESearchIndex(); }];
}

void YTKACEOpenSettingsRecord(NSDictionary *record, UIViewController *presenter) {
    UIViewController *page = YTKACEControllerForPageID(record[@"pageID"]);
    if (page == nil || presenter == nil) return;
    NSIndexPath *target = record[@"row"] != nil
        ? [NSIndexPath indexPathForRow:[record[@"row"] integerValue] inSection:[record[@"section"] integerValue]]
        : nil;
    SEL push = NSSelectorFromString(@"pushViewController:");
    if ([presenter respondsToSelector:push]) {
        ((void (*)(id, SEL, id))objc_msgSend)(presenter, push, page);
    } else if (presenter.navigationController != nil) {
        [presenter.navigationController pushViewController:page animated:YES];
    } else {
        return;
    }
    if (target == nil) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.45 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        if (![page isKindOfClass:UITableViewController.class] || page.viewIfLoaded.window == nil ||
            page.navigationController.topViewController != page) return;
        BOOL animate = !UIAccessibilityIsReduceMotionEnabled();
        UITableView *table = ((UITableViewController *)page).tableView;
        if (target.section >= [table numberOfSections] ||
            target.row >= [table numberOfRowsInSection:target.section]) return;
        [table scrollToRowAtIndexPath:target
                     atScrollPosition:UITableViewScrollPositionMiddle
                             animated:animate];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            UITableViewCell *cell = [table cellForRowAtIndexPath:target];
            if (cell == nil || cell.window == nil || page.navigationController.topViewController != page) return;
            if (UIAccessibilityIsVoiceOverRunning()) {
                UIAccessibilityPostNotification(UIAccessibilityLayoutChangedNotification, cell);
            }
            if (!animate) return;
            UIColor *original = cell.contentView.backgroundColor;
            cell.contentView.backgroundColor =
                [YTKACEAccentColor() colorWithAlphaComponent:0.28];
            [UIView animateWithDuration:0.9 delay:0.4
                                options:UIViewAnimationOptionCurveEaseOut
                             animations:^{ cell.contentView.backgroundColor = original; }
                             completion:nil];
        });
    });
}

@interface YTKACESearchOverlayController : UIViewController <UISearchBarDelegate>
@property(nonatomic, weak) UIViewController *hostController;
@property(nonatomic, strong) UISearchBar *searchBar;
@property(nonatomic, strong) UIViewController *results;
@property(nonatomic, strong) UILabel *emptyLabel;
@property(nonatomic, strong) YTNextSettingsSearchSession *searchSession;
@end

@implementation YTKACESearchOverlayController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.searchSession = YTKACEMakeSettingsSearchSession();
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(searchPreferencesChanged:)
        name:YTKACEPreferencesDidChangeNotification object:nil];

    self.searchBar = [UISearchBar new];
    self.searchBar.delegate = self;
    self.searchBar.placeholder = YTKACELocalized(@"Search settings");
    self.searchBar.searchBarStyle = UISearchBarStyleMinimal;
    self.searchBar.tintColor = YTKACEAccentColor();
    self.searchBar.searchTextField.tintColor = YTKACEAccentColor();
    self.searchBar.autocorrectionType = UITextAutocorrectionTypeNo;
    self.searchBar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.searchBar.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.searchBar];

    self.results = YTKACEMakeSettingsResultsController(@[], @[]);
    [self addChildViewController:self.results];
    UIView *resultsView = self.results.view;
    resultsView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:resultsView];
    [self.results didMoveToParentViewController:self];
    if ([self.results isKindOfClass:UITableViewController.class]) {
        ((UITableViewController *)self.results).tableView.keyboardDismissMode =
            UIScrollViewKeyboardDismissModeOnDrag;
    }

    self.emptyLabel = [UILabel new];
    self.emptyLabel.text = YTKACELocalized(@"No matching settings");
    self.emptyLabel.textColor = UIColor.secondaryLabelColor;
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.hidden = YES;
    self.emptyLabel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.emptyLabel];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.searchBar.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.searchBar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.searchBar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [resultsView.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor],
        [resultsView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [resultsView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [resultsView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.emptyLabel.topAnchor constraintEqualToAnchor:self.searchBar.bottomAnchor constant:40.0],
        [self.emptyLabel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:20.0],
        [self.emptyLabel.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-20.0]
    ]];
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.searchBar becomeFirstResponder];
}

- (void)dismissOverlay {
    [self.searchBar resignFirstResponder];
    [self willMoveToParentViewController:nil];
    [self.view removeFromSuperview];
    [self removeFromParentViewController];
}

- (void)searchBarTextDidBeginEditing:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:YES animated:YES];
}

- (void)searchPreferencesChanged:(NSNotification *)notification {
    (void)notification;
    [self.searchSession invalidate];
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
    (void)searchBar;
    NSString *query = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (query.length == 0) [self.searchSession invalidate];
    NSArray<NSString *> *titles = @[];
    NSArray *sections = YTKACESearchResultSections([self.searchSession matchesForQuery:query], &titles);
    YTKACEUpdateSettingsResultsController(self.results, sections, titles);
    self.emptyLabel.hidden = query.length == 0 || sections.count != 0;
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    [searchBar setShowsCancelButton:NO animated:YES];
    [self dismissOverlay];
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
}

@end

void YTKACEPresentSettingsSearchOverlay(UIViewController *host) {
    if (host == nil || !host.isViewLoaded) return;
    for (UIViewController *child in host.childViewControllers) {
        if ([child isKindOfClass:YTKACESearchOverlayController.class]) return;
    }
    YTKACESearchOverlayController *overlay = [YTKACESearchOverlayController new];
    overlay.hostController = host;
    [host addChildViewController:overlay];
    overlay.view.frame = host.view.bounds;
    overlay.view.autoresizingMask =
        UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [host.view addSubview:overlay.view];
    [overlay didMoveToParentViewController:host];
}

NSArray<NSArray<NSDictionary *> *> *YTKACESearchResultSections(
        NSArray<NSDictionary *> *matches, NSArray<NSString *> **sectionTitles) {
    NSMutableArray<NSString *> *titles = [NSMutableArray array];
    NSMutableArray<NSMutableArray<NSDictionary *> *> *sections =
        [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *groupIndexes = [NSMutableDictionary dictionary];
    for (NSDictionary *record in matches) {
        NSDictionary *item = record[@"item"];
        if (![item isKindOfClass:NSDictionary.class]) continue;
        NSString *page = record[@"pageTitle"] ?: @"";
        NSString *area = record[@"header"] ?: @"";
        NSString *group = area.length != 0
            ? [NSString stringWithFormat:@"%@ › %@", page, area] : page;
        NSNumber *index = groupIndexes[group];
        if (index == nil) {
            index = @(titles.count);
            groupIndexes[group] = index;
            [titles addObject:group];
            [sections addObject:[NSMutableArray array]];
        }
        [sections[index.unsignedIntegerValue] addObject:item];
    }
    if (sectionTitles != NULL) *sectionTitles = [titles copy];
    return [sections copy];
}
