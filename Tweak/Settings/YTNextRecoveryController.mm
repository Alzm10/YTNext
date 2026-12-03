#import "../Product/YTNextHomeFilters.h"
#import "YTNextRecoveryController.h"
#import "../Runtime/Localization.h"
#import "../Runtime/ModuleRegistry.h"
#import "../Runtime/Preferences.h"
#import "../Runtime/StartupRecovery.h"
#import "../YTKACE.h"

#include <libavutil/ffversion.h>

static NSString *const OLEDModulePreference = @"YTKACE.Preference.Module.OLEDEnabled";
static NSString *const HapticsPreference = @"YTKACE.Preference.Module.HapticsEnabled";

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

static NSString *YTNextStatus(NSString *identifier) {
    NSNumber *status = YTNextModuleSnapshot()[identifier][@"status"];
    return YTNextModuleStatusLabel((YTNextModuleStatus)status.unsignedIntegerValue);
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
        @"YTNext system health report (schema 1)",
        [@"YTNext release: " stringByAppendingString:YTNextDisplayVersion],
        @"Upstream: YTKACE 1.2.0 (2e97fd5ed774)",
        [@"Host version: " stringByAppendingString:YTNextHostVersion()],
        [@"iOS version: " stringByAppendingString:UIDevice.currentDevice.systemVersion],
        [@"Build compiler: " stringByAppendingString:@__clang_version__],
        @"Settings compatibility: legacy YTNext preference namespace (schema 1)",
        [@"FFmpeg: " stringByAppendingString:@FFMPEG_VERSION],
        @"DuoKit source snapshot: 98a79dc. EJS: 0.8.0.",
        YTNextStartupReport(),
        [@"Storage capacity check: " stringByAppendingString:YTNextAvailableStorage() ? @"available" : @"unavailable"],
        [@"Link cleaning preference: " stringByAppendingString:YTNextPrivacyFlag(@"YTKACE.Preference.Sharing.CleanLinks")],
        [@"Search history suppression preference: " stringByAppendingString:YTNextPrivacyFlag(@"YTKACE.Preference.Privacy.SearchHistoryDisabled")],
        [@"Settings recovery: " stringByAppendingString:YTNextStatus(@"settings.recovery")],
        [@"Haptics module: " stringByAppendingString:YTNextStatus(@"interface.haptics")],
        [@"OLED module: " stringByAppendingString:YTNextStatus(@"appearance.oled")],
        @"Verification: Development build. Physical-device compatibility pending. Module status covers managed modules."
    ]];
    NSDictionary *snapshot = YTNextModuleSnapshot();
    for (NSString *identifier in @[@"settings.recovery", @"interface.haptics", @"appearance.oled"]) {
        NSString *fault = snapshot[identifier][@"fault"];
        if (fault != nil) [lines addObject:[NSString stringWithFormat:@"%@ fault: %@", identifier, fault]];
    }
    return [lines componentsJoinedByString:@"\n"];
}

@interface YTNextRecoveryController : UITableViewController
@property (nonatomic, copy) NSArray<NSArray<NSArray<NSString *> *> *> *sections;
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
    self.sections = @[
        @[
            @[YTNextStartupSafeMode() ? @"Safe Mode Is Active" : @"Normal Launch",
              @"Safe mode skips optional features to help you open settings."],
            @[@"Last Launch", YTNextPreviousLaunchStatus()],
            @[YTNextNextLaunchSafeMode() ? @"Use Normal Mode Next Launch" : @"Use Safe Mode Next Launch",
              @"Close and reopen the app for the change to take effect."]
        ],
        @[
            @[@"YTNext Version", YTNextDisplayVersion],
            @[@"Upstream Baseline", @"YTKACE 1.2.0 · 2e97fd5ed774"],
            @[@"Host App Version", YTNextHostVersion()],
            @[@"iOS Version", UIDevice.currentDevice.systemVersion],
            @[@"Build Information", [NSString stringWithFormat:@"Apple Clang %@ · internal version %@",
                @__clang_version__, YTKACEVersion]],
            @[@"Settings Schema", @"1 · legacy preference namespace"],
            @[@"Dependency Versions", [NSString stringWithFormat:@"FFmpeg %@ · DuoKit 98a79dc · EJS 0.8.0", @FFMPEG_VERSION]]
        ],
        @[
            @[@"Settings Recovery", YTNextStatus(@"settings.recovery")],
            @[@"Haptics Module", YTNextStatus(@"interface.haptics")],
            @[@"Enable Haptics Module Next Launch", @"Allows YTNext to manage haptics after restarting."],
            @[@"OLED Module", YTNextStatus(@"appearance.oled")],
            @[@"Enable OLED Module Next Launch", @"Allows OLED appearance hooks to load after restarting."]
        ],
        @[
            @[@"Available Local Storage", space],
            @[@"Clean Shared Links", YTNextPrivacyFlag(@"YTKACE.Preference.Sharing.CleanLinks")],
            @[@"Search History Suppression", YTNextPrivacyFlag(@"YTKACE.Preference.Privacy.SearchHistoryDisabled")],
            @[@"Home Filters", [YTNextHomeFilterConfiguration()[@"enabled"] isEqual:@YES]
                ? YTKACELocalized(@"Enabled") : YTKACELocalized(@"Paused")]
        ],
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
                  (indexPath.section == YTNextHealthDiagnostics && indexPath.row == 1);
    cell.selectionStyle = action ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    cell.accessoryView = nil;
    cell.accessoryType = action ? UITableViewCellAccessoryDisclosureIndicator : UITableViewCellAccessoryNone;
    if (indexPath.section == YTNextHealthModules && (indexPath.row == 2 || indexPath.row == 4)) {
        BOOL oledModule = indexPath.row == 4;
        UISwitch *toggle = [UISwitch new];
        id value = YTKACEPreferenceObject(oledModule ? OLEDModulePreference : HapticsPreference);
        toggle.on = value == nil || ([value isKindOfClass:NSNumber.class] && [value boolValue]);
        toggle.accessibilityLabel = content.text;
        [toggle addTarget:self action:(oledModule ? @selector(updateOLEDModule:) : @selector(updateHaptics:))
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
    }
    BOOL oled = !YTNextStartupSafeMode() && YTKACEOLEDActive(self.traitCollection);
    cell.backgroundColor = oled ? UIColor.blackColor : UIColor.secondarySystemGroupedBackgroundColor;
    return cell;
}

- (void)updateOLEDModule:(UISwitch *)sender {
    YTKACESetPreferenceObject(OLEDModulePreference, @(sender.isOn));
}

- (void)updateHaptics:(UISwitch *)sender {
    YTKACESetPreferenceObject(HapticsPreference, @(sender.isOn));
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
