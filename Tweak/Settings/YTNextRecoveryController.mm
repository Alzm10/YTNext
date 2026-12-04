#import "../Product/YTNextHomeFilters.h"
#import "YTNextDataCenter.h"
#import "YTNextRecoveryController.h"
#import "../Runtime/Localization.h"
#import "../Runtime/ModuleRegistry.h"
#import "../Runtime/Preferences.h"
#import "../Runtime/StartupRecovery.h"
#import "../YTKACE.h"

#include <libavutil/ffversion.h>

typedef NS_ENUM(NSInteger, YTNextHealthSection) {
    YTNextHealthLaunch,
    YTNextHealthBuild,
    YTNextHealthModules,
    YTNextHealthPrivacy,
    YTNextHealthDiagnostics,
    YTNextHealthSectionCount,
};

static NSString *YTNextHostVersion(void) {
    id version = [NSBundle.mainBundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"0123456789."];
    return [version isKindOfClass:NSString.class] && [version length] > 0 && [version length] <= 32 &&
        [version rangeOfCharacterFromSet:allowed.invertedSet].location == NSNotFound ? version : @"Unknown";
}

static NSString *YTNextModuleDetail(NSDictionary *module, BOOL localized) {
    NSString *status = YTNextModuleStatusLabel((YTNextModuleStatus)[module[@"status"] unsignedIntegerValue]);
    NSMutableArray<NSString *> *parts = [NSMutableArray arrayWithObject:localized ? YTKACELocalized(status) : status];
    if ([module[@"installerInvoked"] boolValue] && ![module[@"setupConfirmed"] boolValue]) {
        NSString *setup = @"Installer invoked · setup unconfirmed";
        [parts addObject:localized ? YTKACELocalized(setup) : setup];
    }
    NSNumber *duration = module[@"durationMilliseconds"];
    if (duration != nil) [parts addObject:[NSString stringWithFormat:@"%.2f ms", duration.doubleValue]];
    // Export only registry-owned identifiers and fault codes. Exception text can contain private data.
    for (NSString *field in @[@"fault", @"detail"]) {
        if (module[field] != nil) [parts addObject:module[field]];
    }
    return [parts componentsJoinedByString:@" · "];
}

static NSNumber *YTNextAvailableStorage(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
        inDomains:NSUserDomainMask].firstObject;
    NSNumber *space = nil;
    [support getResourceValue:&space forKey:NSURLVolumeAvailableCapacityKey error:nil];
    return space;
}

static NSString *YTNextPrivacyFlag(NSString *key) {
    return YTKACEFeatureEnabled(key) ? @"On" : @"Off";
}

static NSString *YTNextHealthReport(void) {
    NSMutableArray<NSString *> *lines = [NSMutableArray arrayWithArray:@[
        @"YTNext system health report (schema 2)",
        [@"YTNext release: " stringByAppendingString:YTNextDisplayVersion],
        @"Upstream: YTKACE 1.2.0 (2e97fd5ed774)",
        [@"Host version: " stringByAppendingString:YTNextHostVersion()],
        [@"iOS version: " stringByAppendingString:UIDevice.currentDevice.systemVersion],
        [@"Build compiler: " stringByAppendingString:@__clang_version__],
        [@"Source revision: " stringByAppendingString:YTNextSourceRevision],
        @"Settings compatibility: legacy YTNext preference namespace (schema 1)",
        [@"FFmpeg: " stringByAppendingString:@FFMPEG_VERSION],
        @"DuoKit source snapshot: 98a79dc. EJS: 0.8.0.",
        YTNextStartupReport(),
        [@"Storage capacity check: " stringByAppendingString:YTNextAvailableStorage() ? @"available" : @"unavailable"],
        [@"Link cleaning preference: " stringByAppendingString:YTNextPrivacyFlag(@"YTKACE.Preference.Sharing.CleanLinks")],
        [@"Search history suppression preference: " stringByAppendingString:YTNextPrivacyFlag(@"YTKACE.Preference.Privacy.SearchHistoryDisabled")],
        @"Verification: Development build. Physical-device compatibility pending. Module status covers managed modules."
    ]];
    NSDictionary *snapshot = YTNextModuleSnapshot();
    for (NSString *identifier in [snapshot.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSDictionary *module = snapshot[identifier];
        [lines addObject:[NSString stringWithFormat:@"%@ v%@: %@; next-launch preference: %@", identifier,
            module[@"version"], YTNextModuleDetail(module, NO), [module[@"nextLaunchEnabled"] boolValue] ? @"on" : @"off"]];
    }
    return [lines componentsJoinedByString:@"\n"];
}

@interface YTNextRecoveryController : UITableViewController
@property (nonatomic, copy) NSArray<NSArray<NSArray<NSString *> *> *> *sections;
@property (nonatomic, copy) NSArray<NSString *> *moduleIdentifiers;
@property (nonatomic, copy) NSDictionary<NSString *, NSDictionary<NSString *, id> *> *moduleSnapshot;
@end

@implementation YTNextRecoveryController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"System Health");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 54.0;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"YTNextHealthRow"];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshRows];
}

- (void)refreshRows {
    NSNumber *storage = YTNextAvailableStorage();
    NSString *space = storage != nil ? [NSByteCountFormatter stringFromByteCount:storage.longLongValue
        countStyle:NSByteCountFormatterCountStyleFile] : YTKACELocalized(@"Unavailable");
    self.moduleSnapshot = YTNextModuleSnapshot();
    self.moduleIdentifiers = [self.moduleSnapshot.allKeys sortedArrayUsingSelector:@selector(compare:)];
    NSMutableArray *moduleRows = [NSMutableArray arrayWithCapacity:self.moduleIdentifiers.count];
    for (NSString *identifier in self.moduleIdentifiers) {
        NSDictionary *module = self.moduleSnapshot[identifier];
        [moduleRows addObject:@[module[@"name"], YTNextModuleDetail(module, YES)]];
    }
    NSNumber *startup = YTNextStartupWorkMilliseconds();
    NSMutableArray *privacyRows = [@[
        @[@"Available Local Storage", space],
        @[@"Clean Shared Links", YTNextPrivacyFlag(@"YTKACE.Preference.Sharing.CleanLinks")],
        @[@"Search History Suppression", YTNextPrivacyFlag(@"YTKACE.Preference.Privacy.SearchHistoryDisabled")],
        @[@"Home Filters", [YTNextHomeFilterConfiguration()[@"enabled"] isEqual:@YES]
            ? YTKACELocalized(@"Enabled") : YTKACELocalized(@"Paused")]
    ] mutableCopy];
    if (!YTNextStartupSafeMode()) {
        [privacyRows addObject:@[@"Personal Library", @"Open bookmarks, study notes and saved media"]];
        [privacyRows addObject:@[@"Privacy Center", @"Local data, service controls and sharing"]];
    }
    self.sections = @[
        @[
            @[YTNextStartupSafeMode() ? @"Safe Mode Is Active" : @"Normal Launch",
              @"Safe mode skips optional features to help you open settings."],
            @[@"Last Launch", YTNextPreviousLaunchStatus()],
            @[YTNextNextLaunchSafeMode() ? @"Use Normal Mode Next Launch" : @"Use Safe Mode Next Launch",
              @"Close and reopen the app for the change to take effect."],
            @[@"Startup Work", startup == nil ? @"Pending" :
                [NSString stringWithFormat:@"%.2f ms", startup.doubleValue]]
        ],
        @[
            @[@"YTNext Version", YTNextDisplayVersion],
            @[@"Upstream Baseline", @"YTKACE 1.2.0 · 2e97fd5ed774"],
            @[@"Host App Version", YTNextHostVersion()],
            @[@"iOS Version", UIDevice.currentDevice.systemVersion],
            @[@"Source Revision", YTNextSourceRevision],
            @[@"Build Information", [NSString stringWithFormat:@"Apple Clang %@ · internal version %@",
                @__clang_version__, YTKACEVersion]],
            @[@"Settings Schema", @"1 · legacy preference namespace"],
            @[@"Dependency Versions", [NSString stringWithFormat:@"FFmpeg %@ · DuoKit 98a79dc · EJS 0.8.0", @FFMPEG_VERSION]]
        ],
        [moduleRows copy],
        [privacyRows copy],
        @[
            @[@"Verification Limits", @"Development build. Physical-device checks are pending. Module status covers managed modules."],
            @[@"Share Redacted Report", @"Includes versions, startup state and managed modules."]
        ]
    ];
    BOOL oled = !YTNextStartupSafeMode() && YTKACEOLEDActive(self.traitCollection);
    self.tableView.backgroundColor = oled ? UIColor.blackColor : UIColor.systemGroupedBackgroundColor;
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return YTNextHealthSectionCount;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)self.sections[(NSUInteger)section].count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(@[@"Launch Recovery", @"Version and Build", @"Managed Modules",
        @"Storage and Privacy", @"Diagnostics"][(NSUInteger)section]);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    return section == YTNextHealthModules ? YTKACELocalized(
        @"Switches apply on next launch. Some player capabilities are checked when you open a video.") : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"YTNextHealthRow"
                                                           forIndexPath:indexPath];
    NSArray<NSString *> *row = self.sections[(NSUInteger)indexPath.section][(NSUInteger)indexPath.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = YTKACELocalized(row[0]);
    content.secondaryText = YTKACELocalized(row[1]);
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    BOOL action = (indexPath.section == YTNextHealthLaunch && indexPath.row == 2) ||
                  (indexPath.section == YTNextHealthPrivacy && indexPath.row >= 4) ||
                  (indexPath.section == YTNextHealthDiagnostics && indexPath.row == 1);
    cell.selectionStyle = action ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    cell.accessoryView = nil;
    cell.accessoryType = action ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    if (indexPath.section == YTNextHealthModules) {
        NSString *identifier = self.moduleIdentifiers[(NSUInteger)indexPath.row];
        NSDictionary *module = self.moduleSnapshot[identifier];
        if ([module[@"canChangeNextLaunch"] boolValue]) {
            UISwitch *toggle = [UISwitch new];
            toggle.on = [module[@"nextLaunchEnabled"] boolValue];
            toggle.accessibilityLabel = content.text;
            toggle.accessibilityHint = YTKACELocalized(@"Close and reopen the app for the change to take effect.");
            __weak YTNextRecoveryController *weakSelf = self;
            [toggle addAction:[UIAction actionWithHandler:^(__kindof UIAction *action) {
                id sender = action.sender;
                if ([sender isKindOfClass:UISwitch.class]) {
                    UISwitch *changed = sender;
                    if (YTNextSetModuleEnabledForNextLaunch(identifier, changed.isOn)) {
                        weakSelf.moduleSnapshot = YTNextModuleSnapshot();
                    } else {
                        [changed setOn:!changed.isOn animated:YES];
                    }
                }
            }] forControlEvents:UIControlEventValueChanged];
            cell.accessoryView = toggle;
        }
    }
    BOOL oled = !YTNextStartupSafeMode() && YTKACEOLEDActive(self.traitCollection);
    cell.backgroundColor = oled ? UIColor.blackColor : UIColor.secondarySystemGroupedBackgroundColor;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == YTNextHealthLaunch && indexPath.row == 2) {
        if (YTNextSetNextLaunchSafeMode(!YTNextNextLaunchSafeMode())) {
            [self refreshRows];
        } else {
            UIAlertController *alert = [UIAlertController
                alertControllerWithTitle:YTKACELocalized(@"Could Not Save Launch Setting")
                message:nil preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK")
                style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        }
    } else if (indexPath.section == YTNextHealthPrivacy && indexPath.row >= 4 && !YTNextStartupSafeMode()) {
        UIViewController *destination = indexPath.row == 4 ? YTNextMakePersonalLibrary() : YTNextMakePrivacyCenter();
        [self.navigationController pushViewController:destination animated:YES];
    } else if (indexPath.section == YTNextHealthDiagnostics && indexPath.row == 1) {
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[YTNextHealthReport()] applicationActivities:nil];
        share.popoverPresentationController.sourceView = tableView;
        share.popoverPresentationController.sourceRect = [tableView rectForRowAtIndexPath:indexPath];
        [self presentViewController:share animated:YES completion:nil];
    }
}

- (void)closeRecovery {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

UIViewController *YTNextMakeRecoveryController(BOOL standalone) {
    YTNextRecoveryController *controller = [[YTNextRecoveryController alloc]
        initWithStyle:UITableViewStyleInsetGrouped];
    if (standalone) {
        controller.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:controller action:@selector(closeRecovery)];
    }
    return controller;
}
