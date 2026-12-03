#import "VideoBookmarks.h"
#import "PlayerTimeline.h"
#import "../../Product/YTNextBookmarkStore.h"
#import "../../Runtime/Localization.h"
#import "../../Runtime/Preferences.h"
#import "../../UI/Notice.h"
#import "../../UI/OverlayButtonHost.h"

#import <objc/runtime.h>
#import <UIKit/UIKit.h>

NSString *const YTNextVideoBookmarksKey = @"YTKACE.Preference.Player.TimestampBookmarks";

static NSString *BookmarkTime(uint64_t milliseconds) {
    uint64_t seconds = milliseconds / 1000;
    return [NSString stringWithFormat:@"%llu:%02llu", (unsigned long long)(seconds / 60),
            (unsigned long long)(seconds % 60)];
}

static dispatch_queue_t BookmarkQueue(void) {
    static dispatch_queue_t queue;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ queue = dispatch_queue_create("org.ytnext.bookmarks", DISPATCH_QUEUE_SERIAL); });
    return queue;
}

static UIViewController *BookmarkPresenter(UIWindow *window) {
    UIViewController *presenter = window.rootViewController;
    while (presenter.presentedViewController != nil && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    return presenter.viewIfLoaded.window == window && !presenter.isBeingDismissed ? presenter : nil;
}

@interface YTNextVideoBookmarksController : UITableViewController
@property(nonatomic, weak) id player;
@property(nonatomic, copy) NSString *videoID;
@property(nonatomic, copy) NSString *videoTitle;
@property(nonatomic) uint64_t capturedPosition;
@property(nonatomic, strong) YTNextBookmarkStore *store;
@property(nonatomic, copy) NSArray<YTNextBookmark *> *bookmarks;
@property(nonatomic, strong) UILabel *emptyLabel;
@property(nonatomic, strong) UIBarButtonItem *saveButton;
@property(nonatomic) BOOL busy;
@end

@implementation YTNextVideoBookmarksController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Timestamp Bookmarks");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 60.0;
    self.emptyLabel = [[UILabel alloc] init];
    self.emptyLabel.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    self.emptyLabel.adjustsFontForContentSizeCategory = YES;
    self.emptyLabel.textColor = UIColor.secondaryLabelColor;
    self.emptyLabel.numberOfLines = 0;
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.tableView.backgroundView = self.emptyLabel;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:
        UIBarButtonSystemItemDone target:self action:@selector(close)];
    self.saveButton = [[UIBarButtonItem alloc]
        initWithTitle:[NSString stringWithFormat:YTKACELocalized(@"Save at %@"), BookmarkTime(self.capturedPosition)]
        style:UIBarButtonItemStylePlain target:self action:@selector(addBookmark)];
    self.navigationItem.rightBarButtonItem = self.saveButton;
    [self updateBookmarks:nil];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)showError:(NSString *)message {
    if (self.viewIfLoaded.window == nil) return;
    if (self.presentedViewController != nil) {
        YTKACEShowNotice(message);
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:self.title
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK") style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

// Keep the entire read, mutation and reload sequence off the main thread.
- (void)updateBookmarks:(BOOL (^ _Nullable)(YTNextBookmarkStore *, NSError **))mutation {
    if (self.busy) return;
    self.busy = YES;
    self.saveButton.enabled = NO;
    NSString *key = [@"youtube:" stringByAppendingString:self.videoID];
    YTNextBookmarkStore *store = self.store;
    __weak YTNextVideoBookmarksController *weakSelf = self;
    dispatch_async(BookmarkQueue(), ^{
        NSError *error = nil;
        NSArray<YTNextBookmark *> *items = nil;
        if (mutation == nil || mutation(store, &error)) {
            items = [store search:@"" mediaKey:key error:&error];
            items = [items sortedArrayUsingComparator:^NSComparisonResult(YTNextBookmark *a, YTNextBookmark *b) {
                if (a.milliseconds == b.milliseconds) return [a.identifier.UUIDString compare:b.identifier.UUIDString];
                return a.milliseconds < b.milliseconds ? NSOrderedAscending : NSOrderedDescending;
            }];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextVideoBookmarksController *controller = weakSelf;
            if (controller == nil) return;
            controller.busy = NO;
            controller.saveButton.enabled = YES;
            if (items == nil) {
                if (controller.bookmarks == nil) controller.emptyLabel.text = YTKACELocalized(@"Bookmarks unavailable");
                [controller showError:error.localizedDescription ?: YTKACELocalized(@"Bookmarks unavailable")];
                return;
            }
            controller.bookmarks = items;
            controller.emptyLabel.text = items.count == 0 ? YTKACELocalized(@"No bookmarks for this video") : nil;
            [controller.tableView reloadData];
        });
    });
}

- (void)addBookmark {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:BookmarkTime(self.capturedPosition)
        message:YTKACELocalized(@"Add a timestamp bookmark") preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Optional note");
        field.accessibilityLabel = field.placeholder;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    __weak YTNextVideoBookmarksController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        YTNextVideoBookmarksController *controller = weakSelf;
        if (controller == nil) return;
        if (![controller.videoID isEqualToString:YTNextPlayerBookmarkID(controller.player)]) {
            [controller showError:YTKACELocalized(@"The current video has changed.")];
            return;
        }
        NSString *note = weakAlert.textFields.firstObject.text ?: @"";
        YTNextBookmark *bookmark = [YTNextBookmark bookmarkForMediaKey:
            [@"youtube:" stringByAppendingString:controller.videoID]
            title:controller.videoTitle ?: @"" note:note milliseconds:controller.capturedPosition];
        if (bookmark == nil) {
            [controller showError:YTKACELocalized(@"Try a shorter note.")];
            return;
        }
        [controller updateBookmarks:^BOOL(YTNextBookmarkStore *store, NSError **error) {
            return [store saveBookmark:bookmark error:error];
        }];
    }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.bookmarks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"bookmark"];
    if (cell == nil) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"bookmark"];
    YTNextBookmark *bookmark = self.bookmarks[(NSUInteger)indexPath.row];
    UIListContentConfiguration *configuration = [cell defaultContentConfiguration];
    configuration.text = BookmarkTime(bookmark.milliseconds);
    configuration.secondaryText = bookmark.note.length != 0 ? bookmark.note : bookmark.title;
    configuration.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = configuration;
    cell.accessibilityHint = YTKACELocalized(@"Jump to bookmark");
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    YTNextBookmark *bookmark = self.bookmarks[(NSUInteger)indexPath.row];
    if (YTNextSeekToBookmark(self.player, self.videoID, bookmark.milliseconds)) {
        [self close];
    } else {
        [self showError:YTKACELocalized(@"This bookmark is unavailable for the current video.")];
    }
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style
 forRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (style != UITableViewCellEditingStyleDelete) return;
    NSUUID *identifier = self.bookmarks[(NSUInteger)indexPath.row].identifier;
    [self updateBookmarks:^BOOL(YTNextBookmarkStore *store, NSError **error) {
        return [store removeBookmark:identifier error:error];
    }];
}

@end

@interface YTNextBookmarkButton : NSObject
@property(nonatomic, weak) UIView *overlay;
@end

@implementation YTNextBookmarkButton

- (void)openBookmarks {
    UIView *overlay = self.overlay;
    UIWindow *window = overlay.window;
    if (window == nil) return;
    UIResponder *player = overlay;
    uint64_t milliseconds = 0;
    NSString *videoID = nil;
    for (NSUInteger depth = 0; player != nil && depth < 20; depth++, player = player.nextResponder) {
        if (!YTNextPlayerSupportsSeek(player) || !YTNextPlayerBookmarkPosition(player, &milliseconds)) continue;
        videoID = YTNextPlayerBookmarkID(player);
        if (videoID != nil) break;
    }
    if (videoID == nil) {
        YTKACEShowNotice(YTKACELocalized(@"Timestamp bookmarks are unavailable for this video."));
        return;
    }
    UIViewController *presenter = BookmarkPresenter(window);
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                        inDomains:NSUserDomainMask].firstObject;
    if (presenter == nil || support == nil) return;
    NSURL *file = [[support URLByAppendingPathComponent:@"YTNext" isDirectory:YES]
        URLByAppendingPathComponent:@"Bookmarks.json"];
    YTNextVideoBookmarksController *controller =
        [[YTNextVideoBookmarksController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    controller.store = [[YTNextBookmarkStore alloc] initWithFileURL:file];
    controller.player = player;
    controller.videoID = videoID;
    controller.videoTitle = YTNextPlayerBookmarkTitle(player) ?: @"";
    controller.capturedPosition = milliseconds;
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    [presenter presentViewController:navigation animated:YES completion:nil];
}

@end

void YTNextInstallVideoBookmarks(void) {
    static char association;
    YTKACERegisterOverlayConfigurator(@"bookmarks", ^(UIView *overlay, UIStackView *stack) {
        BOOL enabled = YTKACEFeatureEnabled(YTNextVideoBookmarksKey);
        YTNextBookmarkButton *target = objc_getAssociatedObject(overlay, &association);
        if (!enabled && target == nil) return;
        if (target == nil) {
            target = [YTNextBookmarkButton new];
            target.overlay = overlay;
            objc_setAssociatedObject(overlay, &association, target, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        }
        UIButton *button = YTKACEOverlayButton(stack, @"YTNext Timestamp Bookmarks", @"bookmark",
                                              target, @selector(openBookmarks));
        button.hidden = !enabled;
        button.accessibilityLabel = YTKACELocalized(@"Timestamp Bookmarks");
    });
}
