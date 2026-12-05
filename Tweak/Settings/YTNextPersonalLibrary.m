#import "YTNextIntelligenceController.h"
#import "../Product/YTNextViewingHistory.h"
#import "YTNextDataCenter.h"
#import "YTNextControlCenter.h"
#import "YTNextAppearanceStudio.h"
#import "YTKACESettingsPages.h"
#import "YTKACESettingsSearch.h"
#import "../Product/YTNextLibraryCatalog.h"
#import "../Product/YTNextStudyLibrary.h"
#import "../Features/Downloads/YTKACEDownloadPlayerController.h"
#import "../Features/Downloads/YTKACEAudioPlayerController.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"
#import "../UI/Notice.h"
#include <limits.h>

@interface YTNextSavedStudyReader : UITableViewController <UISearchResultsUpdating>
@property(nonatomic, copy, nullable) NSString *resultText;
@property(nonatomic, copy) NSArray<NSDictionary *> *cues;
@property(nonatomic, copy) NSArray<NSDictionary *> *visibleCues;
@property(nonatomic, copy, nullable) NSArray<NSDictionary *> *comparisonCandidates;
@property(nonatomic, copy, nullable) NSDictionary *comparisonTranscript;
@property(nonatomic, copy, nullable) NSString *firstTranscriptTitle;
@property(nonatomic, copy, nullable) NSArray<NSDictionary *> *comparisonMatches;
@property(nonatomic) BOOL hasCaptionQuery;
@property(nonatomic, copy, nullable) NSArray<NSDictionary *> *evidenceRecords;
@property(nonatomic, copy, nullable) NSArray<NSDictionary *> *evidenceMatches;
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic, strong, nullable) NSProgress *searchTask;
@end

static NSString *SavedTranscriptTitle(NSDictionary *record) {
    NSString *title = record[@"title"];
    return title.length != 0 ? title : YTKACELocalized(@"Saved Transcript");
}

@interface YTNextStudyComparisonPicker : UITableViewController
@property(nonatomic, copy) NSArray<NSDictionary *> *transcripts;
@property(nonatomic, copy) void (^selectTranscript)(NSDictionary *record);
@end

@implementation YTNextStudyComparisonPicker

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Choose a Transcript");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"compare-transcript"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView; (void)section;
    return (NSInteger)self.transcripts.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"compare-transcript" forIndexPath:path];
    NSDictionary *record = self.transcripts[(NSUInteger)path.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = SavedTranscriptTitle(record);
    content.textProperties.numberOfLines = 0;
    content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"Caption cues · %lu"),
        (unsigned long)[record[@"rows"] count]];
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    self.selectTranscript(self.transcripts[(NSUInteger)path.row]);
}

@end

static NSString *StudyReaderTimestamp(NSDictionary *cue) {
    NSUInteger seconds = (NSUInteger)[cue[@"start"] doubleValue];
    if (seconds >= 3600) {
        return [NSString stringWithFormat:@"%lu:%02lu:%02lu", (unsigned long)(seconds / 3600),
            (unsigned long)((seconds / 60) % 60), (unsigned long)(seconds % 60)];
    }
    return [NSString stringWithFormat:@"%lu:%02lu", (unsigned long)(seconds / 60), (unsigned long)(seconds % 60)];
}

static NSString *StudyReaderEvidenceLabel(NSDictionary *cue) {
    NSString *time = StudyReaderTimestamp(cue);
    if (cue[@"documentID"] == nil) return time;
    NSString *title = [cue[@"documentTitle"] length] > 0 ? cue[@"documentTitle"] : YTKACELocalized(@"Saved Transcript");
    return [@[title, time] componentsJoinedByString:@" · "];
}

static void CopyStudyReaderText(NSString *text) {
    [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text": text}]
        options:@{UIPasteboardOptionLocalOnly: @YES}];
    UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, YTKACELocalized(@"Copied"));
}

@implementation YTNextSavedStudyReader

- (void)viewDidLoad {
    [super viewDidLoad];
    self.visibleCues = self.comparisonTranscript == nil ? self.cues : @[];
    if (self.comparisonCandidates.count != 0) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithTitle:YTKACELocalized(@"Compare") style:UIBarButtonItemStylePlain
            target:self action:@selector(chooseComparison)];
    }
    self.worker = dispatch_queue_create("org.ytnext.library.caption-search", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    YTNextStyleStudioTable(self.tableView);
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"study-cue"];
    if (self.cues.count == 0 && self.evidenceRecords == nil) return;
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    NSString *placeholder = self.comparisonTranscript != nil ? @"Find a phrase in both transcripts" : @"Search Saved Captions";
    search.searchBar.placeholder = YTKACELocalized(placeholder);
    self.definesPresentationContext = YES;
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
}

- (void)dealloc {
    [_searchTask cancel];
}

- (void)chooseComparison {
    self.navigationItem.searchController.active = NO;
    YTNextStudyComparisonPicker *picker = [[YTNextStudyComparisonPicker alloc] initWithStyle:UITableViewStyleInsetGrouped];
    picker.transcripts = self.comparisonCandidates;
    __weak YTNextSavedStudyReader *weakSelf = self;
    picker.selectTranscript = ^(NSDictionary *record) {
        YTNextSavedStudyReader *source = weakSelf;
        if (source == nil) return;
        YTNextSavedStudyReader *comparison = [[YTNextSavedStudyReader alloc] initWithStyle:UITableViewStyleInsetGrouped];
        comparison.title = YTKACELocalized(@"Compare Saved Captions");
        comparison.cues = source.cues;
        comparison.firstTranscriptTitle = source.title;
        comparison.comparisonTranscript = record;
        [source.navigationController pushViewController:comparison animated:YES];
    };
    [self.navigationController pushViewController:picker animated:YES];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    [self.searchTask cancel];
    NSProgress *task = [NSProgress progressWithTotalUnitCount:0];
    self.searchTask = task;
    NSString *query = searchController.searchBar.text ?: @"";
    NSArray *cues = self.cues;
    NSArray *otherCues = self.comparisonTranscript[@"rows"];
    NSArray *records = self.evidenceRecords;
    __weak YTNextSavedStudyReader *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSArray *evidence = records != nil ? YTNextSearchSavedCaptionEvidence(records, query, task) : nil;
        NSArray<NSArray *> *pair = otherCues != nil ? YTNextCompareStudyCues(cues, otherCues, query, task) : nil;
        NSArray *results = nil;
        if (records == nil) results = otherCues != nil ? pair.firstObject : YTNextFindStudyCues(cues, query, task);
        BOOL hasQuery = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length != 0;
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextSavedStudyReader *reader = weakSelf;
            if (reader == nil || reader.searchTask != task || task.isCancelled) return;
            reader.searchTask = nil;
            reader.visibleCues = results ?: @[];
            reader.comparisonMatches = pair.lastObject;
            reader.evidenceMatches = evidence;
            reader.hasCaptionQuery = hasQuery;
            [reader.tableView reloadData];
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    if (self.evidenceRecords != nil) return (NSInteger)MAX(1, self.evidenceMatches.count);
    if (self.comparisonTranscript != nil) return 2;
    if (self.resultText == nil) return 1;
    return self.cues.count == 0 ? 1 : 2;
}

- (BOOL)isResultSection:(NSInteger)section {
    return self.resultText != nil && section == 0;
}

- (NSArray<NSDictionary *> *)cuesInSection:(NSInteger)section {
    if (self.evidenceRecords != nil) {
        return self.evidenceMatches.count == 0 ? @[] : self.evidenceMatches[(NSUInteger)section][@"cues"];
    }
    return self.comparisonTranscript != nil && section == 1 ? self.comparisonMatches : self.visibleCues;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return [self isResultSection:section] ? 1 : (NSInteger)[self cuesInSection:section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (self.evidenceRecords != nil) {
        if (self.evidenceMatches.count == 0) return nil;
        NSDictionary *record = self.evidenceMatches[(NSUInteger)section][@"source"];
        if ([record[@"title"] length] > 0) return record[@"title"];
        return YTKACELocalized([record[@"kind"] isEqual:@"insight"] ? @"Saved AI Insight" : @"Saved Transcript");
    }
    if (self.comparisonTranscript != nil) {
        NSString *title = section == 0 ? self.firstTranscriptTitle : SavedTranscriptTitle(self.comparisonTranscript);
        if (!self.hasCaptionQuery) return title;
        return [NSString localizedStringWithFormat:YTKACELocalized(@"%@ · Matches %lu"),
            title, (unsigned long)[self cuesInSection:section].count];
    }
    if ([self isResultSection:section]) return YTKACELocalized(@"Saved Result");
    return self.resultText != nil ? YTKACELocalized(@"Caption Evidence") : nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (self.evidenceRecords != nil) {
        if (!self.hasCaptionQuery) return YTKACELocalized(@"Enter a phrase to find caption evidence across saved study items.");
        if (self.evidenceMatches.count == 0) return YTKACELocalized(@"No matching captions");
        return [self.evidenceMatches[(NSUInteger)section][@"truncated"] boolValue]
            ? YTKACELocalized(@"Showing the first 50 matches. Refine the phrase to narrow the results.") : nil;
    }
    if (self.comparisonTranscript != nil && !self.hasCaptionQuery) {
        return section == 0 ? YTKACELocalized(@"Enter a phrase to compare the saved captions offline.") : nil;
    }
    return ![self isResultSection:section] && [self cuesInSection:section].count == 0
        ? YTKACELocalized(@"No matching captions") : nil;
}

- (NSString *)copyTextAtIndexPath:(NSIndexPath *)path {
    if ([self isResultSection:path.section]) return self.resultText;
    NSDictionary *cue = [self cuesInSection:path.section][(NSUInteger)path.row];
    return [NSString stringWithFormat:@"%@  %@", StudyReaderEvidenceLabel(cue), cue[@"text"]];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"study-cue" forIndexPath:path];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    if ([self isResultSection:path.section]) {
        content.text = self.resultText;
    } else {
        NSDictionary *cue = [self cuesInSection:path.section][(NSUInteger)path.row];
        content.text = cue[@"text"];
        content.secondaryText = StudyReaderEvidenceLabel(cue);
    }
    content.textProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    NSString *text = [self copyTextAtIndexPath:path];
    UIAccessibilityCustomAction *copy = [[UIAccessibilityCustomAction alloc] initWithName:YTKACELocalized(@"Copy")
        actionHandler:^BOOL(__unused UIAccessibilityCustomAction *action) {
            CopyStudyReaderText(text);
            return YES;
        }];
    cell.accessibilityCustomActions = @[copy];
    return cell;
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
    contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)path point:(CGPoint)point {
    (void)tableView; (void)point;
    NSString *text = [self copyTextAtIndexPath:path];
    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil
        actionProvider:^UIMenu *(__unused NSArray<UIMenuElement *> *suggested) {
            UIAction *copy = [UIAction actionWithTitle:YTKACELocalized(@"Copy") image:[UIImage systemImageNamed:@"doc.on.doc"]
                identifier:nil handler:^(__unused UIAction *action) { CopyStudyReaderText(text); }];
            return [UIMenu menuWithTitle:@"" children:@[copy]];
        }];
}

@end

@interface YTNextLibraryCollectionPicker : UITableViewController
@property(nonatomic, copy) NSArray<YTNextLibraryEntry *> *entries;
@property(nonatomic, copy) NSArray<NSDictionary *> *studyEntries;
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic) BOOL saving;
@end

@implementation YTNextLibraryCollectionPicker

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Select Library Items");
    YTNextStyleStudioTable(self.tableView);
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.allowsMultipleSelection = YES;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"collection-entry"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:YTKACELocalized(@"Set Collection") style:UIBarButtonItemStylePlain
        target:self action:@selector(editCollection)];
    [self updateSelection];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return self.studyEntries.count == 0 ? 1 : 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)(section == 0 ? self.entries.count : self.studyEntries.count);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(section == 0 ? @"Library Items" : @"Saved Study");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"collection-entry" forIndexPath:path];
    cell.accessoryType = [tableView.indexPathsForSelectedRows containsObject:path]
        ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    if (path.section == 1) {
        NSDictionary *record = self.studyEntries[(NSUInteger)path.row];
        BOOL insight = [record[@"kind"] isEqual:@"insight"];
        cell.contentConfiguration = YTNextStudioRow(record[@"title"], insight ? @"Saved AI Insight" : @"Saved Transcript",
            insight ? @"sparkles" : @"text.bubble");
        return cell;
    }
    YTNextLibraryEntry *entry = self.entries[(NSUInteger)path.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = entry.title.length != 0 ? entry.title : YTKACELocalized(@"Untitled Bookmark");
    if (entry.bookmark != nil) {
        content.secondaryText = entry.bookmark.note.length != 0 ? entry.bookmark.note : YTKACELocalized(@"Timestamp Bookmark");
    } else {
        content.secondaryText = entry.fileURL.lastPathComponent;
    }
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 2;
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView cellForRowAtIndexPath:path].accessoryType = UITableViewCellAccessoryCheckmark;
    [self updateSelection];
}

- (void)tableView:(UITableView *)tableView didDeselectRowAtIndexPath:(NSIndexPath *)path {
    [tableView cellForRowAtIndexPath:path].accessoryType = UITableViewCellAccessoryNone;
    [self updateSelection];
}

- (void)updateSelection {
    self.navigationItem.rightBarButtonItem.enabled = !self.saving && self.tableView.indexPathsForSelectedRows.count > 0;
}

- (void)editCollection {
    NSMutableSet<NSString *> *selection = [NSMutableSet set];
    for (NSIndexPath *path in self.tableView.indexPathsForSelectedRows) {
        NSString *identifier = path.section == 0 ? self.entries[(NSUInteger)path.row].identifier :
            YTNextStudyCatalogIdentifier(self.studyEntries[(NSUInteger)path.row][@"id"]);
        if (identifier != nil) [selection addObject:identifier];
    }
    if (selection.count == 0) return;
    NSString *message = [NSString localizedStringWithFormat:
        YTKACELocalized(@"Apply to %lu selected items. Leave the name blank to remove their collection."),
        (unsigned long)selection.count];
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Set Collection")
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Collection name");
        field.accessibilityLabel = field.placeholder;
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextLibraryCollectionPicker *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            [weakSelf saveCollection:weakEditor.textFields.firstObject.text ?: @"" identifiers:[selection copy]];
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)saveCollection:(NSString *)collection identifiers:(NSSet<NSString *> *)identifiers {
    if (self.saving) return;
    self.saving = YES;
    [self updateSelection];
    self.tableView.userInteractionEnabled = NO;
    __weak YTNextLibraryCollectionPicker *weakSelf = self;
    dispatch_async(self.worker, ^{
        BOOL saved = YTNextSetLibraryCollection(NSUserDefaults.standardUserDefaults, identifiers, collection);
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextLibraryCollectionPicker *page = weakSelf;
            if (page.viewIfLoaded.window == nil) return;
            page.saving = NO;
            page.tableView.userInteractionEnabled = YES;
            [page updateSelection];
            if (saved) [page.navigationController popViewControllerAnimated:YES];
            else YTKACEShowNotice(YTKACELocalized(@"Library details could not be saved."));
        });
    });
}

@end

@interface YTNextPersonalLibrary : UITableViewController <UISearchResultsUpdating>
@property(nonatomic, strong) dispatch_queue_t worker;
@property(nonatomic, copy) NSArray<YTNextLibraryEntry *> *catalog;
@property(nonatomic, copy) NSArray<YTNextLibraryEntry *> *visible;
@property(nonatomic, copy) NSDictionary *metadata;
@property(nonatomic, copy) NSDictionary<NSString *, NSNumber *> *viewingHistory;
@property(nonatomic, copy) NSArray<NSDictionary *> *settingsMatches;
@property(nonatomic, strong) YTNextSettingsSearchSession *settingsSearch;
@property(nonatomic, copy) NSArray<NSDictionary *> *studyRecords;
@property(nonatomic, copy) NSArray<NSDictionary *> *visibleStudy;
@property(nonatomic) BOOL studyOnly;
@property(nonatomic) YTNextStudyKindFilter studyKind;
@property(nonatomic, copy, nullable) NSString *collection;
@property(nonatomic, strong, nullable) NSProgress *searchTask;
@property(nonatomic) NSUInteger catalogRevision;
@property(nonatomic) YTNextLibraryScope scope;
@property(nonatomic) YTNextLibrarySortOrder sortOrder;
@end

static NSArray<NSString *> *LibraryScopeTitles(void) {
    return @[@"All Items", @"Favorites", @"Continue Watching", @"Bookmarks and Study Notes", @"Saved Media",
        @"Unfiled", @"Recently Modified Media", @"Recently Viewed"];
}

@implementation YTNextPersonalLibrary

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Personal Library");
    self.worker = dispatch_queue_create("org.ytnext.library.catalog", DISPATCH_QUEUE_SERIAL_WITH_AUTORELEASE_POOL);
    YTNextStyleStudioTable(self.tableView);
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"library-entry"];
    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchBar.placeholder = YTKACELocalized(@"Search library and settings");
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;
    self.settingsSearch = [[YTNextSettingsSearchSession alloc] initWithRecords:^{
        NSSet *pages = [NSSet setWithArray:@[@"appearance", @"captions", @"gestures", @"privacy"]];
        return [YTNextControlCenterSearchRecords() arrayByAddingObjectsFromArray:YTKACESettingsSearchRecordsForPages(pages)];
    }];
    [self updateMenu];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self loadCatalog];
}

- (void)dealloc {
    [_searchTask cancel];
}

- (NSDictionary *)metadataForEntry:(YTNextLibraryEntry *)entry {
    id result = self.metadata[entry.identifier];
    return [result isKindOfClass:NSDictionary.class] ? result : @{};
}

- (UIViewController *)libraryPresenter {
    UISearchController *search = self.navigationItem.searchController;
    return search.isActive && search.viewIfLoaded.window != nil ? search : self;
}

- (void)loadCatalog {
    [self.searchTask cancel];
    NSUInteger revision = ++self.catalogRevision;
    NSURL *downloads = [YTKACEApplicationSupportDirectory() URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
    NSDictionary *resume = [defaults dictionaryForKey:@"YTKACE.Preference.Downloads.ResumePositions"] ?: @{};
    __weak YTNextPersonalLibrary *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSError *error = nil;
        NSArray *bookmarks = [YTNextLocalBookmarkStore() search:@"" mediaKey:nil error:&error];
        NSArray *catalog = YTNextBuildLibraryCatalog(downloads, bookmarks ?: @[], resume);
        NSDictionary *metadata = YTNextLibraryMetadataEntries(defaults);
        NSDictionary *history = [YTNextLocalViewingHistory() recentItemsAtDate:NSDate.date];
        NSError *studyError = nil;
        NSArray *study = [YTNextLocalStudyLibrary() recordsWithError:&studyError];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextPersonalLibrary *controller = weakSelf;
            if (controller == nil || controller.catalogRevision != revision) return;
            controller.catalog = catalog;
            controller.metadata = metadata ?: @{};
            controller.viewingHistory = history ?: @{};
            controller.studyRecords = study ?: @[];
            [controller updateMenu];
            [controller updateSearchResultsForSearchController:controller.navigationItem.searchController];
            if (error != nil) YTKACEShowNotice(YTKACELocalized(@"Bookmarks unavailable"));
            else if (studyError != nil) YTKACEShowNotice(YTKACELocalized(@"Study Library unavailable."));
        });
    });
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    [self.searchTask cancel];
    NSProgress *work = [NSProgress progressWithTotalUnitCount:0];
    self.searchTask = work;
    NSArray *catalog = self.catalog ?: @[];
    NSDictionary *metadata = self.metadata ?: @{};
    NSString *query = [searchController.searchBar.text
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
    YTNextLibraryScope scope = self.scope;
    YTNextLibrarySortOrder order = self.sortOrder;
    NSString *collection = self.collection;
    NSArray *study = self.studyRecords ?: @[];
    BOOL studyOnly = self.studyOnly;
    YTNextStudyKindFilter studyKind = studyOnly ? self.studyKind : YTNextStudyAnyKind;
    BOOL searchStudy = studyOnly || scope == YTNextLibraryAll || scope == YTNextLibraryFavorites ||
        scope == YTNextLibraryUnfiled;
    NSDictionary<NSString *, NSNumber *> *history = self.viewingHistory ?: @{};
    __weak YTNextPersonalLibrary *weakSelf = self;
    dispatch_async(self.worker, ^{
        NSArray *matches = studyOnly ? @[] : YTNextQueryLibraryCatalog(catalog, metadata, query, scope, collection,
            order, NSDate.date, work);
        if (scope == YTNextLibraryRecentlyViewed && matches != nil && !work.isCancelled) {
            NSMutableArray<YTNextLibraryEntry *> *played = [NSMutableArray array];
            for (YTNextLibraryEntry *entry in matches) {
                if (work.isCancelled) return;
                if (history[entry.identifier.precomposedStringWithCanonicalMapping] != nil) [played addObject:entry];
            }
            matches = [played sortedArrayUsingComparator:^NSComparisonResult(YTNextLibraryEntry *left, YTNextLibraryEntry *right) {
                NSNumber *leftDate = history[left.identifier.precomposedStringWithCanonicalMapping];
                NSNumber *rightDate = history[right.identifier.precomposedStringWithCanonicalMapping];
                NSComparisonResult order = [rightDate compare:leftDate];
                return order == NSOrderedSame ? [left.identifier compare:right.identifier] : order;
            }];
        }
        NSMutableArray *studyMatches = [NSMutableArray array];
        if (searchStudy) {
            NSMutableArray *eligible = [NSMutableArray array];
            for (NSDictionary *record in study) {
                if (work.isCancelled) return;
                NSString *key = YTNextStudyCatalogIdentifier(record[@"id"]);
                if (key == nil) continue;
                NSDictionary *info = metadata[key];
                NSString *group = info[@"collection"];
                if (collection != nil && ![group isEqual:collection]) continue;
                if (scope == YTNextLibraryFavorites && ![info[@"favorite"] boolValue]) continue;
                if (scope == YTNextLibraryUnfiled && group.length > 0) continue;
                NSMutableArray *labels = [NSMutableArray arrayWithArray:info[@"tags"] ?: @[]];
                if (group.length > 0) [labels addObject:group];
                BOOL labelMatches = NO;
                for (NSString *label in labels) {
                    if (query.length > 0 && [label localizedStandardContainsString:query]) {
                        labelMatches = YES;
                        break;
                    }
                }
                if (labelMatches && (studyKind == YTNextStudyAnyKind ||
                    [record[@"kind"] isEqual:studyKind == YTNextStudyTranscripts ? @"transcript" : @"insight"])) {
                    [studyMatches addObject:record];
                } else {
                    [eligible addObject:record];
                }
            }
            NSArray *found = YTNextFindStudyRecords(eligible, query, studyKind, work);
            if (found == nil) return;
            [studyMatches addObjectsFromArray:found];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextPersonalLibrary *controller = weakSelf;
            if (controller == nil || controller.searchTask != work || work.isCancelled) return;
            controller.visible = matches;
            controller.visibleStudy = studyMatches;
            NSArray *settings = !studyOnly && scope == YTNextLibraryAll && collection == nil
                ? [controller.settingsSearch matchesForQuery:query] : @[];
            controller.settingsMatches = [settings subarrayWithRange:NSMakeRange(0, MIN(settings.count, 30))];
            controller.searchTask = nil;
            [controller.tableView reloadData];
        });
    });
}

- (NSArray<NSString *> *)collectionNames {
    NSMutableSet *names = [NSMutableSet set];
    for (YTNextLibraryEntry *entry in self.catalog) {
        id name = [self metadataForEntry:entry][@"collection"];
        if ([name isKindOfClass:NSString.class] && [name length] > 0 && [name length] <= 64) [names addObject:name];
    }
    for (NSDictionary *record in self.studyRecords) {
        NSString *key = YTNextStudyCatalogIdentifier(record[@"id"]);
        NSString *name = key == nil ? nil : self.metadata[key][@"collection"];
        if (name.length > 0) [names addObject:name];
    }
    return [names.allObjects sortedArrayUsingSelector:@selector(localizedStandardCompare:)];
}

- (void)setLibraryScope:(YTNextLibraryScope)scope collection:(NSString *)collection {
    self.scope = scope;
    if (scope == YTNextLibraryRecentMedia) self.sortOrder = YTNextLibrarySortByNewestFile;
    self.studyOnly = NO;
    self.collection = collection;
    [self updateMenu];
    [self updateSearchResultsForSearchController:self.navigationItem.searchController];
}

- (void)showCollectionPicker {
    UIAlertController *picker = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Collections")
        message:YTKACELocalized(@"Enter a collection name to show its items.") preferredStyle:UIAlertControllerStyleAlert];
    [picker addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Collection name");
        field.accessibilityLabel = field.placeholder;
    }];
    __weak UIAlertController *weakPicker = picker;
    __weak YTNextPersonalLibrary *weakSelf = self;
    [picker addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Show Collection") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *name = weakPicker.textFields.firstObject.text ?: @"";
            for (NSString *candidate in [weakSelf collectionNames]) {
                if ([candidate localizedCaseInsensitiveCompare:name] == NSOrderedSame) {
                    [weakSelf setLibraryScope:YTNextLibraryAll collection:candidate];
                    return;
                }
            }
            YTKACEShowNotice(YTKACELocalized(@"Collection not found."));
        }]];
    [picker addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:picker animated:YES completion:nil];
}

- (void)saveSmartCollection {
    NSString *query = self.navigationItem.searchController.searchBar.text ?: @"";
    NSString *collection = self.collection ?: @"";
    YTNextLibraryScope scope = self.scope;
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Save Smart Collection")
        message:YTKACELocalized(@"Save this view’s filter and search. Its results update as the library changes.")
        preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Collection name");
        field.accessibilityLabel = field.placeholder;
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextPersonalLibrary *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *name = weakEditor.textFields.firstObject.text ?: @"";
            if (!YTNextSaveLibrarySmartCollection(NSUserDefaults.standardUserDefaults, name, query, scope, collection)) {
                YTKACEShowNotice(YTKACELocalized(@"Could not save the smart collection. Use a unique name and keep up to 20 collections."));
                return;
            }
            [weakSelf updateMenu];
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:editor animated:YES completion:nil];
}

- (void)openSmartCollection:(NSDictionary *)record {
    self.navigationItem.searchController.searchBar.text = record[@"query"];
    NSString *collection = [record[@"collection"] length] == 0 ? nil : record[@"collection"];
    [self setLibraryScope:(YTNextLibraryScope)[record[@"scope"] integerValue] collection:collection];
}

- (void)removeSmartCollection:(NSString *)name {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Remove Smart Collection?")
        message:name preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextPersonalLibrary *weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Remove") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) {
            if (YTNextRemoveLibrarySmartCollection(NSUserDefaults.standardUserDefaults, name)) [weakSelf updateMenu];
        }]];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:confirm animated:YES completion:nil];
}

- (void)updateMenu {
    __weak YTNextPersonalLibrary *weakSelf = self;
    NSMutableArray *actions = [NSMutableArray array];
    NSArray<NSString *> *titles = LibraryScopeTitles();
    [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index, __unused BOOL *stop) {
        UIAction *action = [UIAction actionWithTitle:YTKACELocalized(title) image:nil identifier:nil
            handler:^(__unused UIAction *selection) { [weakSelf setLibraryScope:(YTNextLibraryScope)index collection:nil]; }];
        action.state = !self.studyOnly && self.collection == nil && self.scope == (YTNextLibraryScope)index
            ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:action];
    }];
    NSMutableArray<UIAction *> *studyActions = [NSMutableArray array];
    NSArray<NSString *> *studyTitles = @[@"All Saved Study", @"Saved Transcripts", @"Saved AI Insights"];
    [studyTitles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index, __unused BOOL *stop) {
        UIAction *study = [UIAction actionWithTitle:YTKACELocalized(title) image:nil identifier:nil
            handler:^(__unused UIAction *selection) {
                YTNextPersonalLibrary *page = weakSelf;
                page.studyOnly = YES;
                page.studyKind = (YTNextStudyKindFilter)index;
                page.scope = YTNextLibraryAll;
                page.collection = nil;
                [page updateMenu];
                [page updateSearchResultsForSearchController:page.navigationItem.searchController];
            }];
        study.state = self.studyOnly && self.studyKind == (YTNextStudyKindFilter)index
            ? UIMenuElementStateOn : UIMenuElementStateOff;
        [studyActions addObject:study];
    }];
    UIAction *evidence = [UIAction actionWithTitle:YTKACELocalized(@"Search Caption Evidence")
        image:[UIImage systemImageNamed:@"text.magnifyingglass"] identifier:nil
        handler:^(__unused UIAction *action) {
            YTNextPersonalLibrary *page = weakSelf;
            if (page == nil) return;
            page.navigationItem.searchController.active = NO;
            YTNextSavedStudyReader *reader = [[YTNextSavedStudyReader alloc] initWithStyle:UITableViewStyleInsetGrouped];
            reader.title = YTKACELocalized(@"Search Caption Evidence");
            reader.evidenceRecords = page.studyRecords ?: @[];
            [page.navigationController pushViewController:reader animated:YES];
        }];
    [studyActions addObject:evidence];
    [studyActions addObject:[UIAction actionWithTitle:YTKACELocalized(@"Analyze Saved Transcripts")
        image:[UIImage systemImageNamed:@"sparkles"] identifier:nil handler:^(__unused UIAction *selection) {
            YTNextPersonalLibrary *page = weakSelf;
            if (page == nil) return;
            page.navigationItem.searchController.active = NO;
            UIViewController *picker = YTNextMakeSavedTranscriptIntelligencePicker(page.studyRecords ?: @[]);
            [page.navigationController pushViewController:picker animated:YES];
        }]];
    [actions addObject:[UIMenu menuWithTitle:YTKACELocalized(@"Saved Study")
        image:[UIImage systemImageNamed:@"text.book.closed"] identifier:nil options:0 children:studyActions]];
    NSArray<NSString *> *names = [self collectionNames];
    if (names.count != 0) {
        NSMutableArray *groups = [NSMutableArray array];
        for (NSString *name in [names subarrayWithRange:NSMakeRange(0, MIN(names.count, 20))]) {
            UIAction *action = [UIAction actionWithTitle:name image:[UIImage systemImageNamed:@"folder"] identifier:nil
                handler:^(__unused UIAction *selection) { [weakSelf setLibraryScope:YTNextLibraryAll collection:name]; }];
            action.state = [self.collection isEqualToString:name] ? UIMenuElementStateOn : UIMenuElementStateOff;
            [groups addObject:action];
        }
        if (names.count > groups.count) {
            [groups addObject:[UIAction actionWithTitle:YTKACELocalized(@"Find Collection") image:nil identifier:nil
                handler:^(__unused UIAction *selection) { [weakSelf showCollectionPicker]; }]];
        }
        [actions addObject:[UIMenu menuWithTitle:YTKACELocalized(@"Collections") children:groups]];
    }
    if (!self.studyOnly) {
        NSMutableArray<UIMenuElement *> *smart = [NSMutableArray array];
        for (NSDictionary *record in YTNextLibrarySmartCollections(NSUserDefaults.standardUserDefaults)) {
            NSString *name = record[@"name"];
            UIAction *open = [UIAction actionWithTitle:YTKACELocalized(@"Show Results") image:[UIImage systemImageNamed:@"line.3.horizontal.decrease"]
                identifier:nil handler:^(__unused UIAction *action) { [weakSelf openSmartCollection:record]; }];
            UIAction *remove = [UIAction actionWithTitle:YTKACELocalized(@"Remove Smart Collection") image:[UIImage systemImageNamed:@"trash"]
                identifier:nil handler:^(__unused UIAction *action) { [weakSelf removeSmartCollection:name]; }];
            remove.attributes = UIMenuElementAttributesDestructive;
            [smart addObject:[UIMenu menuWithTitle:name children:@[open, remove]]];
        }
        [smart addObject:[UIAction actionWithTitle:YTKACELocalized(@"Save This View") image:[UIImage systemImageNamed:@"plus"]
            identifier:nil handler:^(__unused UIAction *action) { [weakSelf saveSmartCollection]; }]];
        [actions addObject:[UIMenu menuWithTitle:YTKACELocalized(@"Smart Collections") children:smart]];
    }
    if (!self.studyOnly && self.scope != YTNextLibraryRecentlyViewed) {
        NSMutableArray<UIAction *> *orderActions = [NSMutableArray array];
        NSArray *orders = @[@"Name", @"Newest Media File", @"Largest Media File", @"Watch Progress"];
        [orders enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index, __unused BOOL *stop) {
            UIAction *order = [UIAction actionWithTitle:YTKACELocalized(title) image:nil identifier:nil
                handler:^(__unused UIAction *selection) {
                    YTNextPersonalLibrary *page = weakSelf;
                    page.sortOrder = (YTNextLibrarySortOrder)index;
                    [page updateMenu];
                    [page updateSearchResultsForSearchController:page.navigationItem.searchController];
                }];
            order.state = (NSUInteger)self.sortOrder == index ? UIMenuElementStateOn : UIMenuElementStateOff;
            [orderActions addObject:order];
        }];
        [actions addObject:[UIMenu menuWithTitle:YTKACELocalized(@"Sort Library")
            image:[UIImage systemImageNamed:@"arrow.up.arrow.down"] identifier:nil options:0 children:orderActions]];
    }
    [actions addObject:[UIAction actionWithTitle:YTKACELocalized(@"Manage Bookmarks") image:[UIImage systemImageNamed:@"bookmark"] identifier:nil
        handler:^(__unused UIAction *selection) { [weakSelf openSettingsPage:@"bookmarks-manager"]; }]];
    [actions addObject:[UIAction actionWithTitle:YTKACELocalized(@"Manage Media") image:[UIImage systemImageNamed:@"externaldrive"] identifier:nil
        handler:^(__unused UIAction *selection) { [weakSelf openSettingsPage:@"media-library"]; }]];
    {
        UIAction *organize = [UIAction actionWithTitle:YTKACELocalized(@"Organize Multiple Items")
            image:[UIImage systemImageNamed:@"checkmark.circle"] identifier:nil handler:^(__unused UIAction *selection) {
                [weakSelf openCollectionSelection];
            }];
        [actions addObject:organize];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"line.3.horizontal.decrease.circle"]
        menu:[UIMenu menuWithTitle:YTKACELocalized(@"Library Filters") children:actions]];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = YTKACELocalized(@"Library Filters");
}

- (void)openCollectionSelection {
    if (self.searchTask != nil || self.visible.count + self.visibleStudy.count == 0) {
        YTKACEShowNotice(YTKACELocalized(self.searchTask != nil ? @"Working…" : @"No items match this view."));
        return;
    }
    YTNextLibraryCollectionPicker *picker = [[YTNextLibraryCollectionPicker alloc] initWithStyle:UITableViewStyleInsetGrouped];
    picker.entries = self.visible;
    picker.studyEntries = self.visibleStudy;
    picker.worker = self.worker;
    self.navigationItem.searchController.active = NO;
    [self.navigationController pushViewController:picker animated:YES];
}

- (void)openSettingsPage:(NSString *)page {
    self.navigationItem.searchController.active = NO;
    UIViewController *destination = YTKACEMakeSettingsPage(page);
    if (destination != nil) [self.navigationController pushViewController:destination animated:YES];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) return self.settingsMatches.count > 0 ? YTKACELocalized(@"Settings") : nil;
    if (section == 2) return YTKACELocalized(@"Saved Study");
    if (self.studyOnly) return nil;
    if (self.collection != nil) return self.collection;
    return YTKACELocalized(LibraryScopeTitles()[(NSUInteger)self.scope]);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 2 && self.studyOnly && self.visibleStudy.count == 0) {
        return YTKACELocalized(@"No saved study items match this view.");
    }
    if (section == 0 && !self.studyOnly && self.scope == YTNextLibraryRecentMedia) {
        return YTKACELocalized(self.visible.count > 0 ? @"Local media files modified in the last 30 days."
            : @"No matching media files were modified in the last 30 days.");
    }
    if (section == 0 && !self.studyOnly && self.scope == YTNextLibraryRecentlyViewed) {
        BOOL enabled = [NSUserDefaults.standardUserDefaults boolForKey:YTNextViewingHistoryEnabledKey];
        if (self.visible.count > 0) return nil;
        return YTKACELocalized(enabled ? @"No matching local items have been played." :
            @"Viewing history is off. You can enable it in Privacy Center.");
    }
    return section == 0 && !self.studyOnly && self.catalog != nil && self.visible.count == 0 &&
        self.settingsMatches.count == 0 && self.visibleStudy.count == 0
        ? YTKACELocalized(@"No items match this view.") : nil;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return self.studyOnly || self.visibleStudy.count > 0 ? 3 : (self.settingsMatches.count == 0 ? 1 : 2);
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 2) return (NSInteger)self.visibleStudy.count;
    return (NSInteger)(section == 0 ? self.visible.count : self.settingsMatches.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"library-entry" forIndexPath:indexPath];
    if (indexPath.section == 2) {
        NSDictionary *record = self.visibleStudy[(NSUInteger)indexPath.row];
        BOOL insight = [record[@"kind"] isEqual:@"insight"];
        NSString *kind = YTKACELocalized(insight ? @"Saved AI Insight" : @"Saved Transcript");
        NSString *identifier = YTNextStudyCatalogIdentifier(record[@"id"]);
        NSDictionary *info = identifier == nil ? nil : self.metadata[identifier];
        NSString *group = info[@"collection"];
        NSString *title = [record[@"title"] length] > 0 ? record[@"title"] : kind;
        NSString *detail = group.length > 0 ? [@[kind, group] componentsJoinedByString:@" · "] : kind;
        BOOL favorite = [info[@"favorite"] boolValue];
        UIListContentConfiguration *content = YTNextStudioRow(title, detail,
            favorite ? @"star.fill" : (insight ? @"sparkles" : @"text.bubble"));
        cell.contentConfiguration = content;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (indexPath.section == 1) {
        NSDictionary *route = self.settingsMatches[(NSUInteger)indexPath.row];
        UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
        content.text = route[@"title"];
        NSString *page = route[@"pageTitle"];
        NSString *subtitle = route[@"subtitle"];
        content.secondaryText = page.length == 0 ? subtitle : subtitle.length == 0 ? page
            : [NSString stringWithFormat:@"%@ · %@", page, subtitle];
        content.image = [UIImage systemImageNamed:route[@"icon"] ?: @"slider.horizontal.3"];
        content.textProperties.numberOfLines = 0;
        content.secondaryTextProperties.numberOfLines = 0;
        cell.contentConfiguration = content;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    YTNextLibraryEntry *entry = self.visible[(NSUInteger)indexPath.row];
    NSDictionary *info = [self metadataForEntry:entry];
    BOOL favorite = [info[@"favorite"] isKindOfClass:NSNumber.class] && [info[@"favorite"] boolValue];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = entry.title.length != 0 ? entry.title : YTKACELocalized(@"Untitled Bookmark");
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 2;
    content.image = [UIImage systemImageNamed:favorite ? @"star.fill" : entry.bookmark != nil ? @"bookmark" : @"play.rectangle"];
    if (self.scope == YTNextLibraryRecentlyViewed) {
        NSTimeInterval played = self.viewingHistory[entry.identifier.precomposedStringWithCanonicalMapping].doubleValue;
        NSDate *date = [NSDate dateWithTimeIntervalSince1970:played];
        content.secondaryText = [NSDateFormatter localizedStringFromDate:date dateStyle:NSDateFormatterMediumStyle
            timeStyle:NSDateFormatterShortStyle];
    } else if (entry.bookmark != nil) {
        content.secondaryText = entry.bookmark.note.length ? entry.bookmark.note : YTKACELocalized(@"Timestamp Bookmark");
    } else {
        NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)MIN(entry.fileSize, (unsigned long long)LLONG_MAX)
            countStyle:NSByteCountFormatterCountStyleFile];
        content.secondaryText = entry.progress > 0
            ? [NSString localizedStringWithFormat:YTKACELocalized(@"%@ · %.0f%% watched"), size, entry.progress * 100] : size;
    }
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 2) {
        NSDictionary *record = self.visibleStudy[(NSUInteger)indexPath.row];
        self.navigationItem.searchController.active = NO;
        YTNextSavedStudyReader *reader = [[YTNextSavedStudyReader alloc] initWithStyle:UITableViewStyleInsetGrouped];
        reader.title = [record[@"title"] length] != 0 ? record[@"title"]
            : YTKACELocalized([record[@"kind"] isEqual:@"insight"] ? @"Saved AI Insight" : @"Saved Transcript");
        NSArray<NSDictionary *> *rows = record[@"rows"];
        if (rows.count == 0) return;
        if ([record[@"kind"] isEqual:@"insight"]) {
            // The saved-insight format places the generated text before the original caption cues.
            reader.resultText = rows.firstObject[@"text"];
            reader.cues = [rows subarrayWithRange:NSMakeRange(1, rows.count - 1)];
        } else {
            reader.cues = rows;
            NSMutableArray *alternatives = [NSMutableArray array];
            for (NSDictionary *candidate in self.studyRecords) {
                if ([candidate[@"kind"] isEqual:@"transcript"] && ![candidate[@"id"] isEqual:record[@"id"]]) {
                    [alternatives addObject:candidate];
                }
            }
            reader.comparisonCandidates = alternatives;
        }
        [self.navigationController pushViewController:reader animated:YES];
        return;
    }
    if (indexPath.section == 1) {
        NSDictionary *record = self.settingsMatches[(NSUInteger)indexPath.row];
        void (^open)(UIViewController *) = record[@"action"];
        self.navigationItem.searchController.active = NO;
        if (open != nil) open(self);
        else YTKACEOpenSettingsRecord(record, self);
        return;
    }
    YTNextLibraryEntry *entry = self.visible[(NSUInteger)indexPath.row];
    if (entry.bookmark == nil) {
        [self playEntry:entry];
        return;
    }
    uint64_t seconds = entry.bookmark.milliseconds / 1000;
    NSString *time = [NSString stringWithFormat:@"%llu:%02llu", (unsigned long long)(seconds / 60), (unsigned long long)(seconds % 60)];
    NSString *message = entry.bookmark.note.length == 0 ? time : [NSString stringWithFormat:@"%@\n\n%@", time, entry.bookmark.note];
    UIAlertController *preview = [UIAlertController alertControllerWithTitle:entry.title message:message preferredStyle:UIAlertControllerStyleAlert];
    [preview addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Done") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:preview animated:YES completion:nil];
}

- (void)playEntry:(YTNextLibraryEntry *)entry {
    NSURL *URL = entry.fileURL;
    NSDictionary *values = [URL resourceValuesForKeys:@[NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey] error:nil];
    if (![values[NSURLIsRegularFileKey] boolValue] || [values[NSURLIsSymbolicLinkKey] boolValue] ||
        ![URL.path isEqualToString:URL.URLByResolvingSymlinksInPath.path]) {
        YTKACEShowNotice(YTKACELocalized(@"Saved media is unavailable."));
        [self loadCatalog];
        return;
    }
    NSMutableArray<NSURL *> *playlist = [NSMutableArray array];
    for (YTNextLibraryEntry *item in self.catalog) if (item.fileURL != nil) [playlist addObject:item.fileURL];
    NSUInteger index = [playlist indexOfObject:URL];
    if (index == NSNotFound) return;
    YTKACEDownloadPlaybackSession *session = YTKACEDownloadPlaybackSession.sharedSession;
    [session loadURL:URL playlist:playlist index:(NSInteger)index];
    BOOL audio = [URL.URLByDeletingLastPathComponent.lastPathComponent isEqualToString:@"Audio"];
    UIViewController *player = audio ? [[YTKACEAudioPlayerController alloc] initWithSession:session]
        : [[YTKACEDownloadPlayerController alloc] initWithSession:session];
    player.modalPresentationStyle = UIModalPresentationFullScreen;
    [[self libraryPresenter] presentViewController:player animated:YES completion:nil];
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    (void)tableView;
    if (indexPath.section == 2) {
        NSDictionary *record = self.visibleStudy[(NSUInteger)indexPath.row];
        __weak YTNextPersonalLibrary *weakSelf = self;
        UIContextualAction *remove = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
            title:YTKACELocalized(@"Delete") handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
                [weakSelf confirmStudyRemoval:record[@"id"]];
                finish(YES);
            }];
        UIContextualAction *rename = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
            title:YTKACELocalized(@"Rename") handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
                [weakSelf renameStudyRecord:record];
                finish(YES);
            }];
        NSString *identifier = YTNextStudyCatalogIdentifier(record[@"id"]);
        NSDictionary *info = identifier != nil ? self.metadata[identifier] : nil;
        BOOL favorite = [info[@"favorite"] boolValue];
        NSArray *tags = info[@"tags"] ?: @[];
        NSString *group = info[@"collection"] ?: @"";
        UIContextualAction *organize = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
            title:YTKACELocalized(@"Organize") handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
                [weakSelf editIdentifier:identifier favorite:favorite collection:group tags:tags];
                finish(identifier != nil);
            }];
        UIContextualAction *toggle = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
            title:YTKACELocalized(favorite ? @"Unfavorite" : @"Favorite")
            handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
                finish([weakSelf saveIdentifier:identifier favorite:!favorite collection:group tags:tags]);
            }];
        UISwipeActionsConfiguration *config = [UISwipeActionsConfiguration configurationWithActions:@[remove, rename, organize, toggle]];
        config.performsFirstActionWithFullSwipe = NO;
        return config;
    }
    if (indexPath.section != 0) return nil;
    YTNextLibraryEntry *entry = self.visible[(NSUInteger)indexPath.row];
    NSDictionary *info = [self metadataForEntry:entry];
    BOOL favorite = [info[@"favorite"] isKindOfClass:NSNumber.class] && [info[@"favorite"] boolValue];
    NSArray *tags = [info[@"tags"] isKindOfClass:NSArray.class] ? info[@"tags"] : @[];
    NSString *collection = [info[@"collection"] isKindOfClass:NSString.class] ? info[@"collection"] : @"";
    __weak YTNextPersonalLibrary *weakSelf = self;
    UIContextualAction *organize = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
        title:YTKACELocalized(@"Organize") handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
            [weakSelf editIdentifier:entry.identifier favorite:favorite collection:collection tags:tags];
            finish(YES);
        }];
    UIContextualAction *toggle = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
        title:YTKACELocalized(favorite ? @"Unfavorite" : @"Favorite")
        handler:^(__unused UIContextualAction *action, __unused UIView *view, void (^finish)(BOOL)) {
            finish([weakSelf saveIdentifier:entry.identifier favorite:!favorite collection:collection tags:tags]);
        }];
    UISwipeActionsConfiguration *actions = [UISwipeActionsConfiguration configurationWithActions:@[organize, toggle]];
    actions.performsFirstActionWithFullSwipe = NO;
    return actions;
}

- (void)renameStudyRecord:(NSDictionary *)record {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Rename Saved Study Item")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = record[@"title"];
        field.placeholder = YTKACELocalized(@"Title");
        field.accessibilityLabel = field.placeholder;
    }];
    __weak YTNextPersonalLibrary *weakSelf = self;
    __weak UIAlertController *weakEditor = editor;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            YTNextPersonalLibrary *page = weakSelf;
            if (page == nil) return;
            NSString *title = weakEditor.textFields.firstObject.text ?: @"";
            dispatch_async(page.worker, ^{
                BOOL saved = [YTNextLocalStudyLibrary() renameRecord:record[@"id"] title:title error:nil];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (saved) [weakSelf loadCatalog];
                    else YTKACEShowNotice(YTKACELocalized(@"The title could not be saved. Enter up to 240 characters."));
                });
            });
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:editor animated:YES completion:nil];
}

- (void)confirmStudyRemoval:(NSString *)identifier {
    UIAlertController *prompt = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Delete Saved Study Item?")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextPersonalLibrary *weakSelf = self;
    [prompt addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Delete") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) {
            YTNextPersonalLibrary *page = weakSelf;
            if (page == nil) return;
            dispatch_async(page.worker, ^{
                BOOL removed = [YTNextLocalStudyLibrary() removeRecord:identifier error:nil];
                NSString *catalogKey = YTNextStudyCatalogIdentifier(identifier);
                if (removed && catalogKey != nil) YTNextSetLibraryMetadata(NSUserDefaults.standardUserDefaults, catalogKey, NO, @"", @[]);
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (removed) [weakSelf loadCatalog];
                    else YTKACEShowNotice(YTKACELocalized(@"Study Library unavailable."));
                });
            });
        }]];
    [prompt addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:prompt animated:YES completion:nil];
}

- (BOOL)saveIdentifier:(NSString *)identifier favorite:(BOOL)favorite collection:(NSString *)collection tags:(NSArray *)tags {
    if (identifier == nil || !YTNextSetLibraryMetadata(NSUserDefaults.standardUserDefaults, identifier, favorite, collection, tags)) {
        YTKACEShowNotice(YTKACELocalized(@"Library details could not be saved."));
        return NO;
    }
    self.metadata = YTNextLibraryMetadataEntries(NSUserDefaults.standardUserDefaults);
    [self updateMenu];
    [self updateSearchResultsForSearchController:self.navigationItem.searchController];
    return YES;
}

- (void)editIdentifier:(NSString *)identifier favorite:(BOOL)favorite collection:(NSString *)collection tags:(NSArray *)tags {
    if (identifier == nil) return;
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Organize Item")
        message:YTKACELocalized(@"Assign a collection and up to 12 comma-separated tags.") preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = collection;
        field.placeholder = YTKACELocalized(@"Collection name");
        field.accessibilityLabel = field.placeholder;
    }];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        NSMutableArray<NSString *> *labels = [NSMutableArray array];
        for (id tag in tags) if ([tag isKindOfClass:NSString.class]) [labels addObject:tag];
        field.text = [labels componentsJoinedByString:@", "];
        field.placeholder = YTKACELocalized(@"Tags");
        field.accessibilityLabel = field.placeholder;
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextPersonalLibrary *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *group = weakEditor.textFields.firstObject.text ?: @"";
            NSString *input = [weakEditor.textFields.lastObject.text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            NSArray *labels = input.length == 0 ? @[] : [input componentsSeparatedByString:@","];
            [weakSelf saveIdentifier:identifier favorite:favorite collection:group tags:labels];
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [[self libraryPresenter] presentViewController:editor animated:YES completion:nil];
}

@end

UIViewController *YTNextMakePersonalLibrary(void) {
    return [[YTNextPersonalLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];
}


UIViewController *YTNextMakeStudyLibrary(void) {
    YTNextPersonalLibrary *page = [[YTNextPersonalLibrary alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.studyOnly = YES;
    return page;
}
