#import "YTNextDataCenter.h"
#import "YTNextViewingHistoryController.h"
#import "YTNextAppearanceStudio.h"
#import "YTNextLibraryBackupController.h"
#import "../Product/YTNextStudyLibrary.h"
#import "../Product/YTNextLibraryCatalog.h"
#import "../UI/Notice.h"
#import "YTKACESettingsPages.h"
#import "../Features/SponsorBlock/DeArrow.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"

@interface YTNextDataCenter : UITableViewController
@property(nonatomic, copy) NSArray<NSDictionary<NSString *, NSString *> *> *rows;
@property(nonatomic) BOOL deletingStudy;
@end

@implementation YTNextDataCenter

- (void)viewDidLoad {
    [super viewDidLoad];
    YTNextStyleStudioTable(self.tableView);
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"data-center"];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return YTKACELocalized(@"These controls apply to YTNext. Manage YouTube activity and account data from the host application.");
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"data-center" forIndexPath:indexPath];
    NSDictionary<NSString *, NSString *> *row = self.rows[(NSUInteger)indexPath.row];
    UIListContentConfiguration *content = YTNextStudioRow(row[@"title"], row[@"detail"], row[@"symbol"] ?: @"");
    NSString *key = row[@"preference"];
    BOOL opensPage = row[@"page"] != nil;
    if ([row[@"page"] isEqual:@"delete-study"]) content.textProperties.color = UIColor.systemRedColor;
    cell.contentConfiguration = content;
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
    if ([page isEqual:@"delete-study"]) {
        [self confirmStudyDeletion];
        return;
    }
    UIViewController *destination;
    if ([page isEqual:@"library-backup"]) destination = YTNextMakeLibraryBackupController();
    else if ([page isEqual:@"viewing-history"]) destination = YTNextMakeViewingHistoryController();
    else destination = YTKACEMakeSettingsPage(page);
    if (destination != nil) [self.navigationController pushViewController:destination animated:YES];
}

- (void)confirmStudyDeletion {
    if (self.deletingStudy) return;
    UIAlertController *confirmation = [UIAlertController
        alertControllerWithTitle:YTKACELocalized(@"Delete Saved Study?")
        message:YTKACELocalized(@"This removes saved transcripts and AI insights from this device. Files you exported and separately saved bookmark notes remain.")
        preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextDataCenter *weakSelf = self;
    [confirmation addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Delete Saved Study") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) {
            YTNextDataCenter *page = weakSelf;
            if (page == nil || page.deletingStudy) return;
            page.deletingStudy = YES;
            dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                BOOL removed;
                @synchronized (YTNextLibraryEntry.class) {
                    @synchronized (YTNextStudyLibrary.class) {
                        removed = [YTNextLocalStudyLibrary() removeAllRecordsWithError:nil];
                        if (removed) YTNextClearStudyOrganization(NSUserDefaults.standardUserDefaults);
                    }
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    YTNextDataCenter *current = weakSelf;
                    current.deletingStudy = NO;
                    if (current.viewIfLoaded.window == nil) return;
                    YTKACEShowNotice(YTKACELocalized(removed
                        ? @"Saved Study deleted."
                        : @"Saved Study could not be deleted. Check Library Backup for pending recovery."));
                });
            });
        }]];
    [confirmation addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirmation animated:YES completion:nil];
}

@end

UIViewController *YTNextMakePrivacyCenter(void) {
    YTNextDataCenter *controller = [[YTNextDataCenter alloc] initWithStyle:UITableViewStyleInsetGrouped];
    controller.title = YTKACELocalized(@"Privacy Center");
    controller.rows = @[
        @{@"title": @"Study Excerpts", @"detail": @"Processed on this device from captions you open.", @"symbol": @"text.book.closed"},
        @{@"title": @"OpenAI", @"detail": @"Only a request you approve sends the previewed captions. Manage the key in Intelligence.",
            @"symbol": @"sparkles"},
        @{@"title": @"Library Backup", @"detail": @"Export local library data to Files with optional password protection.",
            @"page": @"library-backup", @"symbol": @"lock.doc"},
        @{@"title": @"Viewing History", @"detail": @"Choose whether to record and keep local playback dates.",
            @"page": @"viewing-history", @"symbol": @"clock"},
        @{@"title": @"Delete Saved Study", @"detail": @"Remove local saved transcripts and AI insights.",
            @"page": @"delete-study", @"symbol": @"trash"},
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
