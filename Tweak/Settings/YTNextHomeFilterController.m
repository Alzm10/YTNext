#import "YTNextHomeFilterController.h"
#import "YTNextAppearanceStudio.h"
#import "../Runtime/YTNextConfigurationFile.h"
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import "../Product/YTNextHomeFilters.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"
#import "../UI/Notice.h"
#include <math.h>

static NSNumber *MinutesToSeconds(NSString *value) {
    NSString *text = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (text.length == 0) return @0;
    if (text.length > 4 || [text rangeOfCharacterFromSet:
        [NSCharacterSet characterSetWithCharactersInString:@"0123456789"].invertedSet].location != NSNotFound) return nil;
    NSUInteger minutes = (NSUInteger)text.integerValue;
    return minutes <= 1440 ? @(minutes * 60) : nil;
}

@interface YTNextHomeFilterController : UITableViewController <UIDocumentPickerDelegate>
@property(nonatomic, copy) NSDictionary *configuration;
@property(nonatomic, strong) NSURL *ruleExportFolder;
@property(nonatomic) BOOL importingRules;
@end

@implementation YTNextHomeFilterController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Home Filters");
    YTNextStyleStudioTable(self.tableView);
    __weak YTNextHomeFilterController *weakSelf = self;
    UIAction *export = [UIAction actionWithTitle:YTKACELocalized(@"Export Home Rules")
        image:[UIImage systemImageNamed:@"square.and.arrow.up"] identifier:nil
        handler:^(__unused UIAction *action) { [weakSelf exportRules]; }];
    UIAction *import = [UIAction actionWithTitle:YTKACELocalized(@"Import Home Rules")
        image:[UIImage systemImageNamed:@"square.and.arrow.down"] identifier:nil
        handler:^(__unused UIAction *action) { [weakSelf pickRuleFile]; }];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithImage:[UIImage systemImageNamed:@"ellipsis.circle"] menu:[UIMenu menuWithChildren:@[export, import]]];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = YTKACELocalized(@"Home Rule Files");
    self.configuration = YTNextHomeFilterConfiguration();
    if (!YTNextValidateHomeFilters(self.configuration, nil)) self.configuration = @{};
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (NSString *)ruleKeyForSection:(NSInteger)section {
    return @[@"channels", @"phrases", @"allowedChannels"][(NSUInteger)section - 1];
}

- (NSArray *)rulesForSection:(NSInteger)section {
    return self.configuration[[self ruleKeyForSection:section]] ?: @[];
}

- (NSString *)addTitleForSection:(NSInteger)section {
    return YTKACELocalized(@[@"Block a Channel", @"Add a Title Phrase", @"Add a Channel Exception"][(NSUInteger)section - 1]);
}

- (BOOL)save:(NSDictionary *)configuration {
    NSError *error = nil;
    if (!YTNextValidateHomeFilters(configuration, &error)) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:self.title
            message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK") style:UIAlertActionStyleDefault handler:nil]];
        UIViewController *presenter = self;
        if (presenter.presentedViewController != nil && !presenter.presentedViewController.isBeingDismissed) {
            presenter = presenter.presentedViewController;
        }
        [presenter presentViewController:alert animated:YES completion:nil];
        return NO;
    }
    self.configuration = configuration;
    YTNextResetHomeFilterCount();
    YTKACESetPreferenceObject(YTNextHomeFiltersKey, configuration);
    [self.tableView reloadData];
    return YES;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 7 : (NSInteger)[self rulesForSection:section].count + 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) return YTKACELocalized(@"Blocked Channels");
    if (section == 2) return YTKACELocalized(@"Title Phrases");
    if (section == 3) return YTKACELocalized(@"Channel Exceptions");
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) return YTKACELocalized(@"Use a channel ID or a YouTube /channel/ link.");
    if (section == 2) return YTKACELocalized(@"Rules match video titles without regard to capitalization.");
    if (section == 3) return YTKACELocalized(@"Home keeps videos from these channels even when their titles match a phrase. Remove a channel from Blocked Channels before adding it here.");
    if (![self.configuration[@"enabled"] boolValue]) {
        return YTKACELocalized(@"Filters are paused. Refresh Home after changing rules.");
    }
    if (YTNextHomeFiltersTemporarilyRevealed()) {
        return YTKACELocalized(@"Refresh Home to reveal filtered cards.");
    }
    return [NSString stringWithFormat:YTKACELocalized(@"Last Home update hid %lu cards. Refresh Home after changing rules."),
            (unsigned long)YTNextLastHomeFilterCount()];
}

- (void)toggleChanged:(UISwitch *)sender {
    NSMutableDictionary *updated = [self.configuration mutableCopy];
    NSString *key = sender.tag == 5 ? @"useProfileRules" : sender.tag == 0 ? @"enabled" : @"wholeWords";
    updated[key] = @(sender.isOn);
    if (![self save:updated]) sender.on = !sender.on;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"home-filter"];
    if (cell == nil) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"home-filter"];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.textProperties.numberOfLines = 0;
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (path.section == 0 && (path.row < 2 || path.row == 5)) {
        NSString *key = path.row == 5 ? @"useProfileRules" : path.row == 0 ? @"enabled" : @"wholeWords";
        content.text = YTKACELocalized(path.row == 5 ? @"Use Active Profile Rules" :
            path.row == 0 ? @"Enable Home Filters" : @"Match Whole Words");
        if (path.row == 5) {
            content.secondaryText = YTKACELocalized(@"Apply imported profile rules after global Home rules.");
            content.secondaryTextProperties.numberOfLines = 0;
        }
        UISwitch *toggle = [UISwitch new];
        toggle.tag = path.row;
        toggle.on = [self.configuration[key] boolValue];
        toggle.accessibilityLabel = content.text;
        [toggle addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (path.section == 0) {
        if (path.row == 6) {
            content.text = YTKACELocalized(@"Temporary Topic Mute");
            NSTimeInterval remaining = 0;
            NSString *topic = YTNextHomeMutedTopicWithRemaining(&remaining);
            if (topic != nil) {
                content.secondaryText = [NSString localizedStringWithFormat:YTKACELocalized(@"%@ · %lu min left"),
                    topic, (unsigned long)ceil(remaining / 60.0)];
            }
            content.secondaryTextProperties.numberOfLines = 0;
        } else {
            content.text = YTKACELocalized(path.row == 4 ? @"Video Duration" : path.row == 2 ? @"Preview Rules" :
                (YTNextHomeFiltersTemporarilyRevealed() ? @"End Temporary Reveal" : @"Reveal for 10 Minutes"));
        }
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        NSArray *rules = [self rulesForSection:path.section];
        if ((NSUInteger)path.row == rules.count) {
            content.text = [self addTitleForSection:path.section];
            content.image = [UIImage systemImageNamed:@"plus.circle"];
            content.imageProperties.tintColor = UIColor.systemBlueColor;
        } else {
            content.text = rules[(NSUInteger)path.row];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    }
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 0) {
        if (path.row == 2) {
            [self previewRules];
        } else if (path.row == 3) {
            YTNextSetHomeFiltersTemporarilyRevealed(!YTNextHomeFiltersTemporarilyRevealed());
            [self.tableView reloadData];
        } else if (path.row == 4) {
            [self editDuration];
        } else if (path.row == 6) {
            [self editTemporaryTopic];
        }
        return;
    }
    BOOL channel = path.section != 2;
    NSArray *rules = [self rulesForSection:path.section];
    BOOL editing = (NSUInteger)path.row < rules.count;
    NSString *key = [self ruleKeyForSection:path.section];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:
        [self addTitleForSection:path.section]
        message:channel ? YTKACELocalized(@"Use a channel ID or a YouTube /channel/ link.") : nil
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = editing ? rules[(NSUInteger)path.row] : nil;
        field.placeholder = YTKACELocalized(channel ? @"Channel ID or link" : @"Keyword or phrase");
        field.accessibilityLabel = field.placeholder;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    __weak YTNextHomeFilterController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            YTNextHomeFilterController *controller = weakSelf;
            if (controller == nil) return;
            NSString *entered = weakAlert.textFields.firstObject.text ?: @"";
            NSString *value = channel ? YTNextChannelIdentifier(entered) :
                [entered stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            NSMutableArray *next = [rules mutableCopy];
            if (editing) next[(NSUInteger)path.row] = value ?: @"";
            else [next addObject:value ?: @""];
            NSMutableDictionary *updated = [controller.configuration mutableCopy];
            updated[key] = next;
            [controller save:updated];
        }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)editTemporaryTopic {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Temporary Topic Mute")
        message:YTKACELocalized(@"Hide matching Home titles for 1 to 240 minutes while Home Filters are on. Refresh Home to apply.")
        preferredStyle:UIAlertControllerStyleAlert];
    NSTimeInterval remaining = 0;
    NSString *current = YTNextHomeMutedTopicWithRemaining(&remaining);
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = current;
        field.placeholder = YTKACELocalized(@"Keyword or phrase");
        field.accessibilityLabel = field.placeholder;
    }];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        unsigned long minutes = current != nil ? (unsigned long)ceil(remaining / 60.0) : 30;
        field.text = [NSString stringWithFormat:@"%lu", minutes];
        field.placeholder = YTKACELocalized(@"Minutes");
        field.accessibilityLabel = field.placeholder;
        field.keyboardType = UIKeyboardTypeNumberPad;
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextHomeFilterController *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Mute Topic")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            NSTimeInterval seconds = [MinutesToSeconds(weakEditor.textFields.lastObject.text) doubleValue];
            if (seconds < 60 || seconds > 4 * 3600) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a duration from 1 to 240 minutes."));
                return;
            }
            if (!YTNextSetHomeMutedTopic(weakEditor.textFields.firstObject.text ?: @"", seconds)) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a topic phrase from 1 to 100 characters."));
                return;
            }
            [weakSelf.tableView reloadData];
        }]];
    if (current != nil) {
        [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"End Topic Mute") style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                YTNextSetHomeMutedTopic(nil, 0);
                [weakSelf.tableView reloadData];
            }]];
    }
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)editDuration {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Video Duration")
        message:YTKACELocalized(@"Enter whole minutes from 1 to 1440. Leave either limit blank to clear it.")
        preferredStyle:UIAlertControllerStyleAlert];
    NSArray *keys = @[@"minimumDuration", @"maximumDuration"];
    NSArray *titles = @[@"Minimum minutes", @"Maximum minutes"];
    for (NSUInteger index = 0; index < keys.count; index++) {
        NSUInteger seconds = [self.configuration[keys[index]] unsignedIntegerValue];
        [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = YTKACELocalized(titles[index]);
            field.accessibilityLabel = field.placeholder;
            field.keyboardType = UIKeyboardTypeNumberPad;
            if (seconds > 0) field.text = [NSString stringWithFormat:@"%lu", (unsigned long)(seconds / 60)];
        }];
    }
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextHomeFilterController *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSNumber *minimum = MinutesToSeconds(weakEditor.textFields.firstObject.text);
            NSNumber *maximum = MinutesToSeconds(weakEditor.textFields.lastObject.text);
            if (minimum == nil || maximum == nil ||
                (maximum.unsignedIntegerValue != 0 && [minimum compare:maximum] == NSOrderedDescending)) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a valid duration range."));
                return;
            }
            NSMutableDictionary *updated = [weakSelf.configuration mutableCopy];
            updated[@"minimumDuration"] = minimum;
            updated[@"maximumDuration"] = maximum;
            [weakSelf save:updated];
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)previewRules {
    YTNextHomeFilterPolicy *policy = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:self.configuration viewingProfile:YTNextHomeFilterProfile(self.configuration)
        temporaryTopic:YTNextHomeMutedTopic() error:nil];
    if (policy == nil) return;
    UIAlertController *preview = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Preview Rules")
        message:YTKACELocalized(@"Check a sample title, channel or duration against saved rules.")
        preferredStyle:UIAlertControllerStyleAlert];
    [preview addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Sample video title");
        field.accessibilityLabel = field.placeholder;
    }];
    [preview addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Channel ID or link");
        field.accessibilityLabel = field.placeholder;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [preview addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Duration in minutes");
        field.accessibilityLabel = field.placeholder;
        field.keyboardType = UIKeyboardTypeNumberPad;
    }];
    [preview addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakPreview = preview;
    [preview addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Check Rules")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            NSString *title = weakPreview.textFields.firstObject.text;
            NSArray<UITextField *> *fields = weakPreview.textFields;
            NSString *channel = fields.count == 3 ? fields[1].text : nil;
            if (channel.length > 0 && YTNextChannelIdentifier(channel) == nil) {
                YTKACEShowNotice(YTKACELocalized(@"Use a channel ID or a YouTube /channel/ link."));
                return;
            }
            if (title.length > 4096) {
                YTKACEShowNotice(YTKACELocalized(@"Sample title exceeds the length limit."));
                return;
            }
            NSNumber *duration = MinutesToSeconds(fields.lastObject.text);
            if (duration == nil) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a valid duration range."));
                return;
            }
            NSString *result = @"Visible. No rule matched.";
            switch ([policy decisionForTitle:title channel:channel durationSeconds:duration.unsignedIntegerValue]) {
                case YTNextContentAllowlistedChannel: result = @"Visible by channel exception."; break;
                case YTNextContentBlockedChannel: result = @"Hidden by blocked channel."; break;
                case YTNextContentOutsideAllowlist: result = @"Hidden by the profile channel allowlist."; break;
                case YTNextContentMutedTopic: result = @"Hidden by the temporary topic mute."; break;
                case YTNextContentBlockedTitle: result = @"Hidden by a profile title rule."; break;
                case YTNextContentBlockedKeyword: result = @"Hidden by title phrase."; break;
                case YTNextContentBlockedDuration: result = @"Hidden by the duration rule."; break;
                default: break;
            }
            YTKACEShowNotice(YTKACELocalized(result));
        }]];
    [self presentViewController:preview animated:YES completion:nil];
}

- (void)dealloc {
    if (_ruleExportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:_ruleExportFolder error:nil];
}

- (void)exportRules {
    if (self.importingRules || self.ruleExportFolder != nil) return;
    NSData *data = YTNextExportHomeRules(self.configuration);
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *folder = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    NSURL *file = [folder URLByAppendingPathComponent:@"YTNext-Home-Rules.json"];
    if (data == nil || ![files createDirectoryAtURL:folder withIntermediateDirectories:NO attributes:nil error:nil] ||
        ![data writeToURL:file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:nil]) {
        [files removeItemAtURL:folder error:nil];
        YTKACEShowNotice(YTKACELocalized(@"Home rules could not be exported."));
        return;
    }
    self.ruleExportFolder = folder;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[file] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)pickRuleFile {
    if (self.importingRules || self.ruleExportFolder != nil) return;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)picker {
    (void)picker;
    if (self.ruleExportFolder != nil) [NSFileManager.defaultManager removeItemAtURL:self.ruleExportFolder error:nil];
    self.ruleExportFolder = nil;
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (self.ruleExportFolder != nil) {
        [self documentPickerWasCancelled:picker];
        return;
    }
    NSURL *url = urls.firstObject;
    if (self.importingRules || !url.isFileURL) return;
    self.importingRules = YES;
    __weak YTNextHomeFilterController *weakSelf = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSData *data = YTNextReadConfigurationFile(url, YTNextMaximumHomeRuleArchiveBytes);
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextHomeFilterController *page = weakSelf;
            page.importingRules = NO;
            if (page.viewIfLoaded.window == nil) return;
            NSDictionary *saved = YTNextHomeFilterConfiguration();
            NSDictionary *updated = YTNextImportHomeRules(data, saved);
            if (updated == nil) {
                YTKACEShowNotice(YTKACELocalized(@"Home rule file is invalid or unsupported."));
                return;
            }
            if ([saved isEqual:updated]) {
                YTKACEShowNotice(YTKACELocalized(@"Those Home rules are already saved."));
                return;
            }
            [page confirmImportOfRules:updated replacing:saved];
        });
    });
}

- (void)confirmImportOfRules:(NSDictionary *)updated replacing:(NSDictionary *)saved {
    NSString *message = [NSString localizedStringWithFormat:YTKACELocalized(
        @"Replace your global Home rules with %lu blocked channels, %lu channel exceptions and %lu title phrases. Filter activation stays as set."),
        (unsigned long)[updated[@"channels"] count], (unsigned long)[updated[@"allowedChannels"] count],
        (unsigned long)[updated[@"phrases"] count]];
    UIAlertController *confirmation = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Replace Home Rules?")
        message:message preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextHomeFilterController *weakSelf = self;
    [confirmation addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Replace")
        style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
            if (![YTNextHomeFilterConfiguration() isEqual:saved]) {
                YTKACEShowNotice(YTKACELocalized(@"Home rules changed. Import the file again to review the replacement."));
                return;
            }
            [weakSelf save:updated];
        }]];
    [confirmation addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirmation animated:YES completion:nil];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)path {
    (void)tableView;
    return path.section != 0 && (NSUInteger)path.row < [self rulesForSection:path.section].count;
}

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)style
 forRowAtIndexPath:(NSIndexPath *)path {
    if (style != UITableViewCellEditingStyleDelete || ![self tableView:tableView canEditRowAtIndexPath:path]) return;
    NSMutableArray *next = [[self rulesForSection:path.section] mutableCopy];
    [next removeObjectAtIndex:(NSUInteger)path.row];
    NSMutableDictionary *updated = [self.configuration mutableCopy];
    updated[[self ruleKeyForSection:path.section]] = next;
    [self save:updated];
}

@end

UIViewController *YTNextMakeHomeFilterController(void) {
    return [[YTNextHomeFilterController alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
