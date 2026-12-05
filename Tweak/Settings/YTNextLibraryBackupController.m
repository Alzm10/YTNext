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
@property(nonatomic) BOOL recoveryPending;
@property(nonatomic, strong, nullable) NSProgress *restoreProgress;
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

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self updateBusy:self.busy];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return !self.recoveryPending && self.preview != nil ? 2 : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? (self.recoveryPending ? 1 : 3) : (self.preview.studyRecords != nil ? 4 : 3);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (self.recoveryPending) return YTKACELocalized(@"Library Recovery");
    return YTKACELocalized(section == 0 ? @"Apple Files" : @"Verified Backup");
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (self.busy) return YTKACELocalized(@"Working…");
    if (self.recoveryPending) return YTKACELocalized(@"Finish the interrupted restore before exporting or merging library data.");
    return section == 0 ? YTKACELocalized(@"Files you export can be read by anyone with access to the copy.")
        : YTKACELocalized(@"Restore all available sections or select one. Existing records win conflicts.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"library-backup" forIndexPath:indexPath];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    if (self.recoveryPending) {
        content.text = YTKACELocalized(@"Retry Library Recovery");
    } else if (indexPath.section == 0) {
        if (indexPath.row == 0) content.text = YTKACELocalized(@"Export Library Backup");
        else if (indexPath.row == 1) {
            content.text = YTKACELocalized(@"Export Library Backup with Saved Study");
            content.secondaryText = YTKACELocalized(@"Includes saved caption text and model insights.");
        } else content.text = YTKACELocalized(@"Open Library Backup");
    } else if (indexPath.row == 0) {
        content.text = YTKACELocalized(@"Restore All Library Sections");
        content.secondaryText = YTKACELocalized(@"A recoverable snapshot protects the library.");
    } else if (indexPath.row == 1) {
        content.text = YTKACELocalized(@"Merge Bookmarks and Notes");
        content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu bookmarks"),
            (unsigned long)self.preview.bookmarkCount];
    } else if (indexPath.row == 2) {
        content.text = YTKACELocalized(@"Merge Collections, Tags and Favorites");
        content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu organized items"),
            (unsigned long)self.preview.organization.count];
    } else {
        content.text = YTKACELocalized(@"Merge Saved Captions and Insights");
        content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu saved study records"),
            (unsigned long)self.preview.studyRecords.count];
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
    if (self.recoveryPending) {
        [self retryRecovery];
        return;
    }
    if (indexPath.section == 1) {
        [self restoreBookmarks:indexPath.row <= 1 organization:indexPath.row == 0 || indexPath.row == 2
            includeStudy:self.preview.studyRecords != nil && (indexPath.row == 0 || indexPath.row == 3)];
    } else if (indexPath.row == 2) {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
            initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else {
        [self exportBackupWithStudy:indexPath.row == 1];
    }
}

- (void)updateBusy:(BOOL)busy {
    self.busy = busy;
    self.recoveryPending = YTNextLibraryRestorePending(YTNextLocalBookmarkStore());
    if (self.recoveryPending) self.preview = nil;
    [self.tableView reloadData];
}

- (void)retryRecovery {
    YTNextBookmarkStore *store = YTNextLocalBookmarkStore();
    if (store == nil) {
        YTKACEShowNotice(YTKACELocalized(@"Library storage is unavailable."));
        return;
    }
    [self updateBusy:YES];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        BOOL recovered = YTNextRecoverLibraryRestore(store, NSUserDefaults.standardUserDefaults, &error);
        NSString *message = recovered ? @"Library recovery finished." :
            (error.localizedDescription ?: @"Library recovery is still pending.");
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryBackupController *page = weakSelf;
            [page updateBusy:NO];
            if (page.viewIfLoaded.window != nil) YTKACEShowNotice(YTKACELocalized(message));
        });
    });
}

- (void)exportBackupWithStudy:(BOOL)includeStudy {
    [self updateBusy:YES];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        YTNextBookmarkStore *store = YTNextLocalBookmarkStore();
        YTNextStudyLibrary *study = includeStudy ? YTNextLocalStudyLibrary() : nil;
        NSData *data = store == nil || (includeStudy && study == nil) ? nil
            : YTNextExportLibraryBackup(store, NSUserDefaults.standardUserDefaults, study, &error);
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
            preview = [YTNextLibraryBackup inspectFileAtURL:copy error:nil];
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

- (void)cancelRestore {
    [self.restoreProgress cancel];
    self.navigationItem.rightBarButtonItem.enabled = NO;
}

static NSString *RestoreSummary(NSDictionary<NSString *, NSNumber *> *counts, BOOL preview) {
    return [NSString localizedStringWithFormat:YTKACELocalized(preview
        ? @"Will merge %lu bookmarks, %lu organization entries and %lu study records. Will skip %lu duplicates or unmatched entries."
        : @"Merged %lu bookmarks, %lu organization entries and %lu study records. Skipped %lu duplicates or unmatched entries."),
        (unsigned long)[counts[@"bookmarks"] unsignedIntegerValue],
        (unsigned long)[counts[@"organization"] unsignedIntegerValue],
        (unsigned long)[counts[@"study"] unsignedIntegerValue],
        (unsigned long)([counts[@"omitted"] unsignedIntegerValue] + [counts[@"duplicateBookmarks"] unsignedIntegerValue]
            + [counts[@"duplicateStudy"] unsignedIntegerValue])];
}

- (NSProgress *)startRestoreWork {
    [self updateBusy:YES];
    NSProgress *progress = [NSProgress progressWithTotalUnitCount:1];
    self.restoreProgress = progress;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancelRestore)];
    return progress;
}

- (void)finishRestoreWork {
    self.restoreProgress = nil;
    self.navigationItem.rightBarButtonItem = nil;
    [self updateBusy:NO];
}

- (void)restoreBookmarks:(BOOL)bookmarks organization:(BOOL)organization includeStudy:(BOOL)includeStudy {
    YTNextLibraryBackup *backup = self.preview;
    YTNextBookmarkStore *store = YTNextLocalBookmarkStore();
    YTNextStudyLibrary *study = includeStudy ? YTNextLocalStudyLibrary() : nil;
    if (backup == nil || store == nil || (includeStudy && study == nil)) {
        YTKACEShowNotice(YTKACELocalized(@"Library storage is unavailable."));
        return;
    }
    NSProgress *progress = [self startRestoreWork];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        YTNextLibraryRestorePreview *preview = YTNextPreviewLibraryRestore(backup, store, NSUserDefaults.standardUserDefaults,
            bookmarks, organization, study, progress, &error);
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryBackupController *page = weakSelf;
            [page finishRestoreWork];
            if (page.viewIfLoaded.window == nil || page.preview != backup || progress.isCancelled) return;
            if (preview == nil) {
                YTKACEShowNotice(YTKACELocalized(error.localizedDescription ?: @"Library backup could not be reviewed."));
                return;
            }
            UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Review Library Restore")
                message:RestoreSummary(preview.counts, YES) preferredStyle:UIAlertControllerStyleAlert];
            [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
            [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Merge") style:UIAlertActionStyleDefault
                handler:^(__unused UIAlertAction *action) { [weakSelf applyRestorePreview:preview]; }]];
            [page presentViewController:confirm animated:YES completion:nil];
        });
    });
}

- (void)applyRestorePreview:(YTNextLibraryRestorePreview *)preview {
    NSProgress *progress = [self startRestoreWork];
    __weak YTNextLibraryBackupController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        NSDictionary *counts = [preview applyWithProgress:progress error:&error];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryBackupController *page = weakSelf;
            [page finishRestoreWork];
            if (page.viewIfLoaded.window == nil) return;
            if (counts != nil) YTKACEShowNotice(RestoreSummary(counts, NO));
            else if (progress.isCancelled && error == nil) YTKACEShowNotice(YTKACELocalized(@"Restore cancelled."));
            else YTKACEShowNotice(YTKACELocalized(error.localizedDescription ?: @"Library backup could not be merged."));
        });
    });
}

@end

UIViewController *YTNextMakeLibraryBackupController(void) {
    return [[YTNextLibraryBackupController alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
