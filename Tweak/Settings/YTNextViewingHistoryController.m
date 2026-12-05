#import "YTNextViewingHistoryController.h"
#import "YTNextAppearanceStudio.h"
#import "../Product/YTNextViewingHistory.h"
#import "../Runtime/Localization.h"
#import "../UI/Notice.h"

typedef NS_ENUM(NSInteger, HistoryRow) {
    HistoryRecording, HistoryRetention, HistorySize, HistoryExport, HistoryClear, HistoryRowCount
};

@interface YTNextViewingHistoryController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic, copy, nullable) NSURL *exportFolder;
@property(nonatomic, copy) NSString *storageText;
@property(nonatomic) BOOL working;
@end

@implementation YTNextViewingHistoryController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Viewing History");
    self.worker = dispatch_queue_create("org.ytnext.viewing-history.settings", DISPATCH_QUEUE_SERIAL);
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"viewing-history"];
    YTNextStyleStudioTable(self.tableView);
    [self readStorageSize];
}

- (void)dealloc {
    if (_exportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:_exportFolder error:nil];
}

- (void)readStorageSize {
    __weak YTNextViewingHistoryController *weakSelf = self;
    dispatch_async(self.worker, ^{
        YTNextViewingHistory *history = YTNextLocalViewingHistory();
        NSDictionary *items = [history recentItemsAtDate:NSDate.date];
        NSNumber *bytes = nil;
        [history.fileURL getResourceValue:&bytes forKey:NSURLFileSizeKey error:nil];
        NSString *detail = items == nil ? YTKACELocalized(@"History storage is unavailable.") :
            [NSByteCountFormatter stringFromByteCount:bytes.longLongValue countStyle:NSByteCountFormatterCountStyleFile];
        dispatch_async(dispatch_get_main_queue(), ^{
            weakSelf.storageText = detail;
            [weakSelf.tableView reloadData];
        });
    });
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return HistoryRowCount;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"viewing-history" forIndexPath:path];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (path.row == HistoryRecording) {
        cell.contentConfiguration = YTNextStudioRow(@"Record Local Playback", @"Save recently played local files on this device.", @"clock");
        UISwitch *toggle = [UISwitch new];
        toggle.on = [NSUserDefaults.standardUserDefaults boolForKey:YTNextViewingHistoryEnabledKey];
        toggle.accessibilityLabel = YTKACELocalized(@"Record Local Playback");
        [toggle addTarget:self action:@selector(recordingChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    } else if (path.row == HistoryRetention) {
        NSUInteger days = YTNextViewingHistoryRetentionDays(NSUserDefaults.standardUserDefaults);
        cell.contentConfiguration = YTNextStudioRow(@"Keep History",
            [NSString localizedStringWithFormat:YTKACELocalized(@"%lu days"), (unsigned long)days], @"calendar");
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else if (path.row == HistorySize) {
        cell.contentConfiguration = YTNextStudioRow(@"History Storage", self.storageText ?: @"Calculating…", @"internaldrive");
    } else if (path.row == HistoryExport) {
        cell.contentConfiguration = YTNextStudioRow(@"Export Viewing History", @"Save local file names and play dates to Files.", @"square.and.arrow.up");
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else {
        cell.contentConfiguration = YTNextStudioRow(@"Clear Viewing History", @"Remove stored playback dates.", @"trash");
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)recordingChanged:(UISwitch *)toggle {
    if (!toggle.on) {
        [YTNextLocalViewingHistory() setRecordingEnabled:NO];
        return;
    }
    toggle.on = NO;
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Record Local Playback?")
        message:YTKACELocalized(@"YTNext will retain the most recent play date for each supported local file. This history stays on this device unless you export it.")
        preferredStyle:UIAlertControllerStyleAlert];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Enable") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            YTNextViewingHistory *history = YTNextLocalViewingHistory();
            [history setRecordingEnabled:YES];
            toggle.on = [NSUserDefaults.standardUserDefaults boolForKey:YTNextViewingHistoryEnabledKey];
        }]];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)chooseRetention {
    UIAlertController *choices = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Keep History")
        message:YTKACELocalized(@"Older entries are removed when history is next read or updated.") preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingHistoryController *weakSelf = self;
    for (NSNumber *days in @[@7, @30, @90, @365]) {
        NSString *title = [NSString localizedStringWithFormat:YTKACELocalized(@"%lu days"), (unsigned long)days.unsignedIntegerValue];
        [choices addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            [NSUserDefaults.standardUserDefaults setInteger:days.integerValue forKey:YTNextViewingHistoryRetentionKey];
            [weakSelf readStorageSize];
        }]];
    }
    [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:choices animated:YES completion:nil];
}

- (void)clearHistory {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Clear Viewing History?")
        message:YTKACELocalized(@"This clears the Recently Viewed list and leaves your saved media and playback positions.")
        preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingHistoryController *weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Clear") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) {
            YTNextViewingHistoryController *page = weakSelf;
            if (page == nil || page.working) return;
            page.working = YES;
            dispatch_async(page.worker, ^{
                BOOL cleared = [YTNextLocalViewingHistory() clearHistory];
                dispatch_async(dispatch_get_main_queue(), ^{
                    weakSelf.working = NO;
                    [weakSelf readStorageSize];
                    if (!cleared) YTKACEShowNotice(YTKACELocalized(@"Viewing history could not be cleared."));
                });
            });
        }]];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)exportHistory {
    self.working = YES;
    __weak YTNextViewingHistoryController *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSDictionary *items = [YTNextLocalViewingHistory() recentItemsAtDate:NSDate.date];
        NSData *data = items == nil ? nil : [NSJSONSerialization dataWithJSONObject:@{
            @"format": @"org.ytnext.history.v1", @"items": items
        } options:NSJSONWritingSortedKeys error:nil];
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *folder = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *file = [folder URLByAppendingPathComponent:@"YTNext-Viewing-History.json"];
        BOOL written = data != nil && [files createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:nil] &&
            [data writeToURL:file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextViewingHistoryController *page = weakSelf;
            page.working = NO;
            if (!written || page.viewIfLoaded.window == nil) {
                [files removeItemAtURL:folder error:nil];
                if (page.viewIfLoaded.window != nil) YTKACEShowNotice(YTKACELocalized(@"Viewing history could not be exported."));
                return;
            }
            page.exportFolder = folder;
            UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
            picker.delegate = page;
            [page presentViewController:picker animated:YES completion:nil];
        });
    });
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    (void)picker;
    if (self.exportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:self.exportFolder error:nil];
    self.exportFolder = nil;
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    (void)urls;
    [self documentPickerWasCancelled:picker];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (self.working) return;
    if (path.row == HistoryRetention) [self chooseRetention];
    else if (path.row == HistoryExport) [self exportHistory];
    else if (path.row == HistoryClear) [self clearHistory];
}

@end

UIViewController *YTNextMakeViewingHistoryController(void) {
    return [[YTNextViewingHistoryController alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
