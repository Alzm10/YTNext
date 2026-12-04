#import "YTNextLibraryBackupController.h"
#import "../Product/YTNextLibraryBackup.h"
#import "../Product/YTNextLibraryCatalog.h"
#import "../Runtime/Localization.h"
#import "../UI/Notice.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface YTNextLibraryBackupController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic, strong, nullable) YTNextLibraryBackup *preview;
@property(nonatomic, strong, nullable) NSURL *exportDirectory;
@property(nonatomic) BOOL busy;
@end

@implementation YTNextLibraryBackupController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Library Backup");
    self.worker = dispatch_queue_create("org.ytnext.library.backup", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"library-backup"];
}

- (void)dealloc {
    if (_exportDirectory != nil) [NSFileManager.defaultManager removeItemAtURL:_exportDirectory error:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return self.preview != nil ? 2 : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(section == 0 ? @"Apple Files" : @"Verified Backup");
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (self.busy) return YTKACELocalized(@"Working…");
    return section == 0 ? YTKACELocalized(@"Includes bookmarks, notes, collections, tags and favorites.")
        : YTKACELocalized(@"Each merge can run separately. Existing items keep their current details.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"library-backup" forIndexPath:indexPath];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    if (indexPath.section == 0) {
        content.text = YTKACELocalized(indexPath.row == 0 ? @"Export Library Backup" : @"Open Library Backup");
    } else if (indexPath.row == 0) {
        content.text = YTKACELocalized(@"Merge Bookmarks and Notes");
        content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu bookmarks"),
            (unsigned long)self.preview.bookmarkCount];
    } else {
        content.text = YTKACELocalized(@"Merge Collections, Tags and Favorites");
        content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu organized items"),
            (unsigned long)self.preview.organization.count];
    }
    content.textProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.userInteractionEnabled = !self.busy;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.busy) return;
    if (indexPath.section == 1) {
        [self mergeBookmarks:indexPath.row == 0];
    } else if (indexPath.row == 1) {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
            initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else {
        [self exportBackup];
    }
}

- (void)updateBusy:(BOOL)busy {
    self.busy = busy;
    [self.tableView reloadData];
}

- (void)exportBackup {
    [self updateBusy:YES];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        NSData *bookmarks = [YTNextLocalBookmarkStore() backupDataWithError:&error];
        NSDictionary *organization = YTNextLibraryMetadataEntries(NSUserDefaults.standardUserDefaults);
        NSData *data = bookmarks == nil || organization == nil ? nil
            : [YTNextLibraryBackup archiveBookmarks:bookmarks organization:organization error:&error];
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *folder = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *file = [folder URLByAppendingPathComponent:@"YTNext-Library-Backup.json"];
        BOOL written = data != nil && [files createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:&error] &&
            [data writeToURL:file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryBackupController *controller = weakSelf;
            [controller updateBusy:NO];
            if (!written || controller.viewIfLoaded.window == nil) {
                [files removeItemAtURL:folder error:nil];
                if (!written) YTKACEShowNotice(YTKACELocalized(@"Library backup could not be exported."));
                return;
            }
            controller.exportDirectory = folder;
            UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
            picker.delegate = controller;
            [controller presentViewController:picker animated:YES completion:nil];
        });
    });
}

- (void)discardExport {
    if (self.exportDirectory == nil) return;
    [NSFileManager.defaultManager removeItemAtURL:self.exportDirectory error:nil];
    self.exportDirectory = nil;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    (void)controller;
    [self discardExport];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)URLs {
    (void)controller;
    if (self.exportDirectory != nil) {
        [self discardExport];
        return;
    }
    NSURL *URL = URLs.firstObject;
    if (!URL.isFileURL) return;
    [self updateBusy:YES];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        BOOL scoped = [URL startAccessingSecurityScopedResource];
        NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        __block YTNextLibraryBackup *preview = nil;
        [coordinator coordinateReadingItemAtURL:URL options:0 error:nil byAccessor:^(NSURL *copy) {
            NSDictionary *details = [copy resourceValuesForKeys:@[NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey, NSURLFileSizeKey] error:nil];
            if (![details[NSURLIsRegularFileKey] boolValue] || [details[NSURLIsSymbolicLinkKey] boolValue] ||
                [details[NSURLFileSizeKey] unsignedLongLongValue] > YTNextMaximumLibraryBackupBytes) return;
            NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:copy error:nil];
            NSData *data = [handle readDataUpToLength:YTNextMaximumLibraryBackupBytes + 1 error:nil];
            [handle closeAndReturnError:nil];
            preview = [YTNextLibraryBackup inspectData:data ?: [NSData data] error:nil];
        }];
        if (scoped) [URL stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryBackupController *current = weakSelf;
            current.preview = preview;
            [current updateBusy:NO];
            if (current != nil && preview == nil) YTKACEShowNotice(YTKACELocalized(@"Library backup could not be verified."));
        });
    });
}

- (void)mergeBookmarks:(BOOL)bookmarks {
    YTNextLibraryBackup *backup = self.preview;
    if (backup == nil) return;
    [self updateBusy:YES];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSNumber *added = bookmarks
            ? [YTNextLocalBookmarkStore() mergeBackupData:backup.bookmarkData error:nil][@"imported"]
            : YTNextMergeLibraryOrganization(NSUserDefaults.standardUserDefaults, backup.organization);
        dispatch_async(dispatch_get_main_queue(), ^{
            [weakSelf updateBusy:NO];
            if (weakSelf.viewIfLoaded.window == nil) return;
            NSString *message = added != nil ? [NSString localizedStringWithFormat:
                YTKACELocalized(@"Merged %lu new items."), (unsigned long)added.unsignedIntegerValue]
                : YTKACELocalized(@"Library backup could not be merged.");
            YTKACEShowNotice(message);
        });
    });
}

@end

UIViewController *YTNextMakeLibraryBackupController(void) {
    return [[YTNextLibraryBackupController alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
