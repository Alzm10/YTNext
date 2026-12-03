#import "YTNextBookmarkManager.h"
#import "../Product/YTNextBookmarkStore.h"
#import "../Runtime/Localization.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSString *BookmarkTimestamp(uint64_t milliseconds) {
    unsigned long long seconds = milliseconds / 1000;
    return [NSString stringWithFormat:@"%llu:%02llu", seconds / 60, seconds % 60];
}

static NSArray<NSArray<YTNextBookmark *> *> *GroupsForQuery(NSArray<YTNextBookmark *> *bookmarks, NSString *query) {
    NSMutableArray *groups = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSMutableArray *> *byVideo = [NSMutableDictionary dictionary];
    NSString *clean = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    for (YTNextBookmark *item in bookmarks) {
        if (clean.length != 0 && ![item.title localizedStandardContainsString:clean] &&
            ![item.note localizedStandardContainsString:clean]) continue;
        NSMutableArray *group = byVideo[item.mediaKey];
        if (group == nil) {
            group = [NSMutableArray array];
            byVideo[item.mediaKey] = group;
            [groups addObject:group];
        }
        [group addObject:item];
    }
    return groups;
}

@interface YTNextBookmarkManager : UITableViewController <UISearchResultsUpdating, UIDocumentPickerDelegate>
@property(nonatomic, strong) YTNextBookmarkStore *store;
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic, strong) UISearchController *search;
@property(nonatomic, copy) NSArray<YTNextBookmark *> *bookmarks;
@property(nonatomic, copy) NSArray<NSArray<YTNextBookmark *> *> *groups;
@property(nonatomic, strong) NSURL *exportDirectory;
@property(nonatomic, copy) dispatch_block_t pendingSearch;
@property(nonatomic) NSUInteger searchRevision;
@property(nonatomic) BOOL busy;
@property(nonatomic) BOOL sortByTitle;
@end

@implementation YTNextBookmarkManager

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Bookmarks");
    self.worker = dispatch_queue_create("org.ytnext.bookmark-manager", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    self.store = YTNextLocalBookmarkStore();
    self.search = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.search.obscuresBackgroundDuringPresentation = NO;
    self.search.searchResultsUpdater = self;
    self.search.searchBar.placeholder = YTKACELocalized(@"Search video titles and notes");
    self.navigationItem.searchController = self.search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 60;
    __weak YTNextBookmarkManager *weakSelf = self;
    UIAction *backUp = [UIAction actionWithTitle:YTKACELocalized(@"Export Bookmarks")
        image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil
        handler:^(__unused UIAction *action) { [weakSelf exportBookmarks]; }];
    UIAction *restore = [UIAction actionWithTitle:YTKACELocalized(@"Import Bookmarks")
        image:[UIImage systemImageNamed:@"square.and.arrow.down"] identifier:nil
        handler:^(__unused UIAction *action) { [weakSelf importBookmarks]; }];
    UIDeferredMenuElement *sort = [UIDeferredMenuElement elementWithUncachedProvider:^(void (^finish)(NSArray<UIMenuElement *> *)) {
        YTNextBookmarkManager *controller = weakSelf;
        UIAction *byTitle = [UIAction actionWithTitle:YTKACELocalized(@"Sort Videos by Title")
            image:[UIImage systemImageNamed:@"textformat.abc"] identifier:nil
            handler:^(__unused UIAction *action) {
                YTNextBookmarkManager *current = weakSelf;
                current.sortByTitle = !current.sortByTitle;
                [current updateSearchResultsForSearchController:current.search];
            }];
        byTitle.state = controller.sortByTitle ? UIMenuElementStateOn : UIMenuElementStateOff;
        finish(@[byTitle]);
    }];
    UIMenu *menu = [UIMenu menuWithTitle:YTKACELocalized(@"Bookmarks") children:@[sort, backUp, restore]];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:
        [UIImage systemImageNamed:@"ellipsis.circle"] menu:menu];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = YTKACELocalized(@"Bookmark Options");
    [self updateStore:nil];
}

- (void)dealloc {
    if (_pendingSearch != nil) dispatch_block_cancel(_pendingSearch);
    if (_exportDirectory != nil) [NSFileManager.defaultManager removeItemAtURL:_exportDirectory error:nil];
}

- (BOOL)startWork {
    if (self.busy) return NO;
    if (self.store == nil) {
        [self showMessage:YTKACELocalized(@"Bookmarks unavailable")];
        return NO;
    }
    self.busy = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    return YES;
}

- (void)finishWork {
    self.busy = NO;
    self.navigationItem.rightBarButtonItem.enabled = YES;
}

- (void)showMessage:(NSString *)message {
    if (self.viewIfLoaded.window == nil) return;
    UIViewController *presenter = self.search.isActive ? self.search : self;
    if (presenter.presentedViewController != nil) {
        UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, 64)];
        status.textAlignment = NSTextAlignmentCenter;
        status.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        status.adjustsFontForContentSizeCategory = YES;
        status.numberOfLines = 0;
        status.text = message;
        self.tableView.tableFooterView = status;
        UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, message);
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:self.title
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK") style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)updateStore:(BOOL (^ _Nullable)(YTNextBookmarkStore *, NSError **))change {
    if (![self startWork]) return;
    YTNextBookmarkStore *store = self.store;
    __weak YTNextBookmarkManager *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        NSArray *bookmarks = change == nil || change(store, &error)
            ? [store search:@"" mediaKey:nil error:&error] : nil;
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextBookmarkManager *controller = weakSelf;
            [controller finishWork];
            if (bookmarks != nil) {
                controller.bookmarks = bookmarks;
                [controller updateSearchResultsForSearchController:controller.search];
            } else {
                [controller showMessage:error.localizedDescription ?: YTKACELocalized(@"Bookmarks unavailable")];
            }
        });
    });
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *query = searchController.searchBar.text ?: @"";
    if (self.pendingSearch != nil) dispatch_block_cancel(self.pendingSearch);
    NSUInteger revision = ++self.searchRevision;
    NSArray *bookmarks = self.bookmarks;
    BOOL sortByTitle = self.sortByTitle;
    __weak YTNextBookmarkManager *weakSelf = self;
    dispatch_block_t search = dispatch_block_create(0, ^{
        NSArray *groups = GroupsForQuery(bookmarks, query);
        if (sortByTitle) {
            groups = [groups sortedArrayUsingComparator:^NSComparisonResult(NSArray *left, NSArray *right) {
                YTNextBookmark *a = left.firstObject;
                YTNextBookmark *b = right.firstObject;
                NSString *titleA = a.title.length != 0 ? a.title : a.mediaKey;
                NSString *titleB = b.title.length != 0 ? b.title : b.mediaKey;
                NSComparisonResult order = [titleA localizedStandardCompare:titleB];
                return order == NSOrderedSame ? [a.mediaKey compare:b.mediaKey] : order;
            }];
        }
        NSArray *results = groups;
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextBookmarkManager *controller = weakSelf;
            if (controller == nil || revision != controller.searchRevision) return;
            controller.groups = results;
            controller.pendingSearch = nil;
            [controller.tableView reloadData];
            if (results.count != 0) {
                controller.tableView.backgroundView = nil;
            } else {
                UILabel *empty = [UILabel new];
                empty.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
                empty.adjustsFontForContentSizeCategory = YES;
                empty.textAlignment = NSTextAlignmentCenter;
                empty.numberOfLines = 0;
                empty.textColor = UIColor.secondaryLabelColor;
                empty.text = YTKACELocalized(query.length == 0 ? @"No saved bookmarks" : @"No matching bookmarks");
                controller.tableView.backgroundView = empty;
            }
        });
    });
    self.pendingSearch = search;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, query.length == 0 ? 0 : 120 * NSEC_PER_MSEC), self.worker, search);
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return (NSInteger)self.groups.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)self.groups[(NSUInteger)section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    YTNextBookmark *first = self.groups[(NSUInteger)section].firstObject;
    return first.title.length != 0 ? first.title : first.mediaKey;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"saved-bookmark"];
    if (cell == nil) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"saved-bookmark"];
    YTNextBookmark *bookmark = self.groups[(NSUInteger)path.section][(NSUInteger)path.row];
    UIListContentConfiguration *content = [cell defaultContentConfiguration];
    content.text = BookmarkTimestamp(bookmark.milliseconds);
    content.secondaryText = bookmark.note;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.accessibilityHint = YTKACELocalized(@"Edit bookmark note");
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (self.busy) return;
    YTNextBookmark *bookmark = self.groups[(NSUInteger)path.section][(NSUInteger)path.row];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Edit bookmark note")
        message:BookmarkTimestamp(bookmark.milliseconds) preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = bookmark.note;
        field.placeholder = YTKACELocalized(@"Optional note");
        field.accessibilityLabel = field.placeholder;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    __weak YTNextBookmarkManager *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            YTNextBookmark *updated = [bookmark bookmarkByUpdatingTitle:bookmark.title
                note:weakAlert.textFields.firstObject.text ?: @""];
            if (updated == nil) {
                [weakSelf showMessage:YTKACELocalized(@"Try a shorter note.")];
                return;
            }
            [weakSelf updateStore:^BOOL(YTNextBookmarkStore *store, NSError **error) {
                return [store updateBookmark:updated error:error];
            }];
        }]];
    UIViewController *presenter = self.search.isActive ? self.search : self;
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style
 forRowAtIndexPath:(NSIndexPath *)path {
    (void)tableView;
    if (style != UITableViewCellEditingStyleDelete) return;
    NSUUID *identifier = self.groups[(NSUInteger)path.section][(NSUInteger)path.row].identifier;
    [self updateStore:^BOOL(YTNextBookmarkStore *store, NSError **error) {
        return [store removeBookmark:identifier error:error];
    }];
}

- (void)exportBookmarks {
    if (self.exportDirectory != nil || ![self startWork]) return;
    YTNextBookmarkStore *store = self.store;
    __weak YTNextBookmarkManager *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        NSData *data = [store backupDataWithError:&error];
        NSURL *directory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
            URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *file = [directory URLByAppendingPathComponent:@"YTNext-Bookmarks.json"];
        NSFileManager *manager = NSFileManager.defaultManager;
        BOOL created = data != nil && [manager createDirectoryAtURL:directory withIntermediateDirectories:NO
            attributes:@{NSFilePosixPermissions: @0700} error:&error];
        BOOL saved = created && [data writeToURL:file
            options:NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication error:&error];
        if (created && !saved) [manager removeItemAtURL:directory error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextBookmarkManager *controller = weakSelf;
            [controller finishWork];
            if (!saved) {
                [controller showMessage:error.localizedDescription ?: YTKACELocalized(@"Bookmarks unavailable")];
                return;
            }
            if (controller.viewIfLoaded.window == nil) {
                [manager removeItemAtURL:directory error:nil];
                return;
            }
            controller.exportDirectory = directory;
            UIDocumentPickerViewController *picker =
                [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
            picker.delegate = controller;
            [controller presentViewController:picker animated:YES completion:nil];
        });
    });
}

- (void)importBookmarks {
    if (self.busy) return;
    UIDocumentPickerViewController *picker =
        [[UIDocumentPickerViewController alloc] initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)discardExport {
    if (self.exportDirectory == nil) return;
    NSURL *directory = self.exportDirectory;
    self.exportDirectory = nil;
    dispatch_async(self.worker, ^{
        [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
    });
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    (void)controller;
    [self discardExport];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    (void)controller;
    if (self.exportDirectory != nil) {
        [self discardExport];
        return;
    }
    NSURL *url = urls.firstObject;
    if (url == nil || ![self startWork]) return;
    YTNextBookmarkStore *store = self.store;
    __weak YTNextBookmarkManager *weakSelf = self;
    dispatch_async(self.worker, ^{
        BOOL accessing = [url startAccessingSecurityScopedResource];
        NSError *error = nil;
        NSDictionary *receipt = [store mergeBackupFromURL:url error:&error];
        if (accessing) [url stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextBookmarkManager *manager = weakSelf;
            [manager finishWork];
            if (receipt == nil) {
                [manager showMessage:error.localizedDescription ?: YTKACELocalized(@"Bookmarks unavailable")];
                return;
            }
            [manager updateStore:nil];
            [manager showMessage:[NSString stringWithFormat:YTKACELocalized(@"Imported %lu bookmarks · %lu skipped"),
                (unsigned long)[receipt[@"imported"] unsignedIntegerValue],
                (unsigned long)[receipt[@"skipped"] unsignedIntegerValue]]];
        });
    });
}

@end

UIViewController *YTNextMakeBookmarkManager(void) {
    return [[YTNextBookmarkManager alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
