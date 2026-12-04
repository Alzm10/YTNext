#import "YTNextDataCenter.h"
#import "YTKACESettingsPages.h"
#import "../Features/SponsorBlock/DeArrow.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"

@interface YTNextDataCenter : UITableViewController
@property(nonatomic, copy) NSArray<NSDictionary<NSString *, NSString *> *> *rows;
@end

@implementation YTNextDataCenter

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 60;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"data-center"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"data-center" forIndexPath:indexPath];
    NSDictionary<NSString *, NSString *> *row = self.rows[(NSUInteger)indexPath.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = YTKACELocalized(row[@"title"]);
    content.secondaryText = YTKACELocalized(row[@"detail"]);
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    NSString *key = row[@"preference"];
    BOOL opensPage = row[@"page"] != nil;
    cell.accessoryView = nil;
    cell.accessoryType = opensPage ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    cell.selectionStyle = opensPage ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    if (key != nil) {
        UISwitch *toggle = [UISwitch new];
        toggle.on = YTKACEFeatureEnabled(key);
        toggle.accessibilityLabel = content.text;
        [toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
            if ([action.sender isKindOfClass:UISwitch.class]) {
                YTKACESetPreference(key, ((UISwitch *)action.sender).isOn);
            }
        }] forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *page = self.rows[(NSUInteger)indexPath.row][@"page"];
    if (page == nil) return;
    UIViewController *destination = YTKACEMakeSettingsPage(page);
    if (destination != nil) [self.navigationController pushViewController:destination animated:YES];
}

@end

UIViewController *YTNextMakePrivacyCenter(void) {
    YTNextDataCenter *controller = [[YTNextDataCenter alloc] initWithStyle:UITableViewStyleInsetGrouped];
    controller.title = YTKACELocalized(@"Privacy Center");
    controller.rows = @[
        @{@"title": @"Study Excerpts", @"detail": @"Processed on this device from captions you open."},
        @{@"title": @"SponsorBlock", @"detail": @"SponsorBlock receives the video ID for enabled lookups.",
            @"preference": YTKACESponsorBlockKey},
        @{@"title": @"DeArrow Titles", @"detail": @"DeArrow receives the video ID for enabled title lookups.",
            @"preference": YTKACEDeArrowTitlesKey},
        @{@"title": @"DeArrow Thumbnails", @"detail": @"DeArrow receives the video ID for enabled thumbnail lookups.",
            @"preference": YTKACEDeArrowThumbModeKey},
        @{@"title": @"Return YouTube Dislike", @"detail": @"Return YouTube Dislike receives the video ID for enabled lookups.",
            @"preference": @"YTKACE.Preference.ActionBar.ReturnDislike"},
        @{@"title": @"Submit Votes", @"detail": @"Send your likes and dislikes to Return YouTube Dislike with an anonymous ID.",
            @"preference": @"YTKACE.Preference.ActionBar.ReturnDislikeVotes"},
        @{@"title": @"Privacy", @"detail": @"Manage shared links and search visibility.", @"page": @"privacy"},
        @{@"title": @"Backup and Restore", @"detail": @"Manage local settings and media backups.", @"page": @"backup"}
    ];
    return controller;
}

UIViewController *YTNextMakePersonalLibrary(void) {
    YTNextDataCenter *controller = [[YTNextDataCenter alloc] initWithStyle:UITableViewStyleInsetGrouped];
    controller.title = YTKACELocalized(@"Personal Library");
    controller.rows = @[
        @{@"title": @"Bookmarks and Study Notes", @"detail": @"Search, edit and export saved timestamp notes.",
            @"page": @"bookmarks-manager"},
        @{@"title": @"Media Library", @"detail": @"Play and organize saved video and audio.", @"page": @"media-library"}
    ];
    return controller;
}
