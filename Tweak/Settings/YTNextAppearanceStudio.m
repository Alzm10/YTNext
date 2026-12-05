#import "YTNextAppearanceStudio.h"
#import "YTKACERootOptionsController.h"
#import "../Product/YTNextAppearance.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"
#import "../UI/Notice.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

static NSDictionary<NSString *, NSString *> *CurrentAppearance(void) {
    return YTNextValidateAppearance(YTKACEPreferenceObject(YTNextAppearancePreferenceKey)) ?: YTNextDefaultAppearance();
}

static UIColor *Accent(NSString *accent) {
    if ([accent isEqual:@"teal"]) return UIColor.systemTealColor;
    if ([accent isEqual:@"indigo"]) return UIColor.systemIndigoColor;
    if ([accent isEqual:@"orange"]) return UIColor.systemOrangeColor;
    return UIColor.systemBlueColor;
}

void YTNextApplySettingsTheme(UINavigationController *navigation) {
    if (!YTKACEOwnsNavigationController(navigation)) return;
    NSDictionary *theme = CurrentAppearance();
    NSString *mode = theme[@"mode"];
    UIUserInterfaceStyle style = UIUserInterfaceStyleUnspecified;
    if ([mode isEqual:@"light"]) style = UIUserInterfaceStyleLight;
    if ([mode isEqual:@"dark"] || [mode isEqual:@"oled"]) style = UIUserInterfaceStyleDark;
    navigation.overrideUserInterfaceStyle = style;
    navigation.view.tintColor = Accent(theme[@"accent"]);
    navigation.navigationBar.prefersLargeTitles = [theme[@"navigation"] isEqual:@"large"];
}

void YTNextStyleStudioTable(UITableView *tableView) {
    NSDictionary *theme = CurrentAppearance();
    BOOL compact = [theme[@"density"] isEqual:@"compact"];
    tableView.rowHeight = UITableViewAutomaticDimension;
    tableView.estimatedRowHeight = compact ? 54 : 66;
    tableView.sectionHeaderTopPadding = compact ? 6 : 18;
    tableView.backgroundColor = [theme[@"mode"] isEqual:@"oled"] ? UIColor.blackColor : UIColor.systemGroupedBackgroundColor;
}

UIListContentConfiguration *YTNextStudioRow(NSString *title, NSString *detail, NSString *symbol) {
    NSDictionary *theme = CurrentAppearance();
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = YTKACELocalized(title);
    content.secondaryText = YTKACELocalized(detail);
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    content.image = symbol.length > 0 ? [UIImage systemImageNamed:symbol] : nil;
    content.imageProperties.tintColor = Accent(theme[@"accent"]);
    content.imageProperties.reservedLayoutSize = CGSizeMake(28, 0);
    CGFloat padding = [theme[@"density"] isEqual:@"compact"] ? 10 : 15;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(padding, 16, padding, 16);
    return content;
}

static NSArray<NSDictionary<NSString *, NSString *> *> *Choices(NSUInteger section) {
    switch (section) {
        case 1: return @[@{@"value": @"system", @"title": @"System"}, @{@"value": @"light", @"title": @"Light"},
            @{@"value": @"dark", @"title": @"Dark"}, @{@"value": @"oled", @"title": @"OLED Black"}];
        case 2: return @[@{@"value": @"blue", @"title": @"Blue"}, @{@"value": @"teal", @"title": @"Teal"},
            @{@"value": @"indigo", @"title": @"Indigo"}, @{@"value": @"orange", @"title": @"Orange"}];
        case 3: return @[@{@"value": @"comfortable", @"title": @"Comfortable"}, @{@"value": @"compact", @"title": @"Compact"}];
        default: return @[@{@"value": @"large", @"title": @"Large Titles"}, @{@"value": @"inline", @"title": @"Inline Titles"}];
    }
}

static NSArray<NSDictionary<NSString *, NSString *> *> *ThemePresets(void) {
    return @[
        @{@"mode": @"system", @"accent": @"blue", @"density": @"comfortable", @"navigation": @"large"},
        @{@"mode": @"light", @"accent": @"teal", @"density": @"comfortable", @"navigation": @"large"},
        @{@"mode": @"oled", @"accent": @"indigo", @"density": @"compact", @"navigation": @"inline"}
    ];
}

static NSData *ReadTheme(NSURL *url) {
    const char *path = url.isFileURL ? url.fileSystemRepresentation : NULL;
    if (path == NULL) return nil;
    int descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor < 0) return nil;
    struct stat state;
    if (fstat(descriptor, &state) != 0 || !S_ISREG(state.st_mode) || state.st_size <= 0 ||
        (uint64_t)state.st_size > YTNextMaximumThemeBytes) {
        close(descriptor);
        return nil;
    }
    NSUInteger length = (NSUInteger)state.st_size;
    NSFileHandle *file = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    NSData *data = [file readDataUpToLength:length + 1 error:nil];
    return [file closeAndReturnError:nil] && data.length == length ? data : nil;
}

@interface YTNextAppearanceStudio : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic, strong) NSURL *exportFolder;
@property(nonatomic) BOOL importing;
@end

@implementation YTNextAppearanceStudio

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Appearance Studio");
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"theme"];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    YTNextApplySettingsTheme(self.navigationController);
    YTNextStyleStudioTable(self.tableView);
}

- (void)dealloc {
    if (_exportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:_exportFolder error:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 6;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return 4;
    if (section == 5) return 3;
    return (NSInteger)Choices((NSUInteger)section).count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized((@[@"Preview and Presets", @"Appearance", @"Accent Color", @"Interface Density",
        @"Navigation", @"Theme Files"])[(NSUInteger)section]);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 0) return YTKACELocalized(@"Changes appear immediately in the YTNext settings. Density applies to Studio lists.");
    if (section == 5) return YTKACELocalized(@"Theme files contain only appearance preferences.");
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"theme" forIndexPath:path];
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    cell.backgroundView = nil;
    cell.accessibilityTraits = UIAccessibilityTraitButton;
    NSDictionary *selected = CurrentAppearance();
    NSUInteger row = (NSUInteger)path.row;
    if (path.section == 0 && row == 0) {
        cell.contentConfiguration = YTNextStudioRow(@"Studio Preview", @"Example title and supporting text", @"play.rectangle.fill");
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessibilityTraits = UIAccessibilityTraitStaticText;
        if (@available(iOS 26.0, *)) {
            if (!UIAccessibilityIsReduceTransparencyEnabled() && ![selected[@"mode"] isEqual:@"oled"]) {
                UIGlassEffect *effect = [UIGlassEffect effectWithStyle:UIGlassEffectStyleRegular];
                cell.backgroundView = [[UIVisualEffectView alloc] initWithEffect:effect];
            }
        }
        return cell;
    }
    if (path.section == 5) {
        cell.contentConfiguration = YTNextStudioRow((@[@"Export Theme", @"Import Theme", @"Reset Appearance"])[row], @"",
            (@[@"square.and.arrow.up", @"square.and.arrow.down", @"arrow.counterclockwise"])[row]);
        return cell;
    }
    BOOL isSelected;
    if (path.section == 0) {
        cell.contentConfiguration = YTNextStudioRow((@[@"System Default", @"Daylight", @"Midnight"])[row - 1], @"", @"swatchpalette");
        isSelected = [selected isEqual:ThemePresets()[row - 1]];
    } else {
        NSDictionary *option = Choices((NSUInteger)path.section)[row];
        NSString *key = (@[@"mode", @"accent", @"density", @"navigation"])[(NSUInteger)path.section - 1];
        cell.contentConfiguration = YTNextStudioRow(option[@"title"], @"", path.section == 2 ? @"circle.fill" : @"");
        if (path.section == 2) {
            UIListContentConfiguration *content = (UIListContentConfiguration *)cell.contentConfiguration;
            content.imageProperties.tintColor = Accent(option[@"value"]);
            cell.contentConfiguration = content;
        }
        isSelected = [selected[key] isEqual:option[@"value"]];
    }
    if (isSelected) {
        cell.accessoryType = UITableViewCellAccessoryCheckmark;
        cell.accessibilityTraits |= UIAccessibilityTraitSelected;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    NSUInteger row = (NSUInteger)path.row;
    if (self.importing) return;
    if (path.section == 0) {
        if (row != 0) [self applyTheme:ThemePresets()[row - 1]];
    } else if (path.section == 5) {
        if (row == 0) [self exportTheme];
        if (row == 1) {
            UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
                initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
            picker.delegate = self;
            [self presentViewController:picker animated:YES completion:nil];
        }
        if (row == 2) [self applyTheme:YTNextDefaultAppearance()];
    } else {
        NSMutableDictionary *next = [CurrentAppearance() mutableCopy];
        NSString *key = (@[@"mode", @"accent", @"density", @"navigation"])[(NSUInteger)path.section - 1];
        next[key] = Choices((NSUInteger)path.section)[row][@"value"];
        [self applyTheme:next];
    }
}

- (void)applyTheme:(NSDictionary<NSString *, NSString *> *)theme {
    YTKACESetPreferenceObject(YTNextAppearancePreferenceKey, theme);
    YTNextApplySettingsTheme(self.navigationController);
    YTNextStyleStudioTable(self.tableView);
    [self.tableView reloadData];
}

- (void)exportTheme {
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *folder = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    NSURL *file = [folder URLByAppendingPathComponent:@"YTNext-Theme.json"];
    NSData *data = YTNextExportAppearance(CurrentAppearance());
    if (data == nil || ![files createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:nil] ||
        ![data writeToURL:file options:NSDataWritingAtomic error:nil]) {
        [files removeItemAtURL:folder error:nil];
        YTKACEShowNotice(YTKACELocalized(@"Theme could not be exported."));
        return;
    }
    self.exportFolder = folder;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    (void)picker;
    if (self.exportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:self.exportFolder error:nil];
    self.exportFolder = nil;
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (self.exportFolder != nil) {
        [self documentPickerWasCancelled:picker];
        return;
    }
    NSURL *url = urls.firstObject;
    if (!url.isFileURL || self.importing) return;
    self.importing = YES;
    __weak YTNextAppearanceStudio *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL scoped = [url startAccessingSecurityScopedResource];
        __block NSDictionary *theme = nil;
        NSFileCoordinator *coordinator = [[NSFileCoordinator alloc] initWithFilePresenter:nil];
        [coordinator coordinateReadingItemAtURL:url options:0 error:nil byAccessor:^(NSURL *copy) {
            theme = YTNextImportAppearance(ReadTheme(copy));
        }];
        if (scoped) [url stopAccessingSecurityScopedResource];
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextAppearanceStudio *page = weakSelf;
            page.importing = NO;
            if (page.viewIfLoaded.window == nil) return;
            if (theme != nil) [page applyTheme:theme];
            else YTKACEShowNotice(YTKACELocalized(@"Theme is invalid or unsupported."));
        });
    });
}

@end

UIViewController *YTNextMakeAppearanceStudio(void) {
    return [[YTNextAppearanceStudio alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
