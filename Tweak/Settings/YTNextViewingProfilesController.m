#import "YTNextViewingProfilesController.h"
#import "../Product/YTNextViewingProfileStore.h"
#import "../Product/YTNextHomeFilters.h"
#import "../Runtime/Localization.h"
#import "../UI/Notice.h"

#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include <math.h>

static NSString *ProfileName(YTNextViewingProfile *profile, YTNextViewingProfileStore *store) {
    return [store isBuiltIn:profile.identifier] ? YTKACELocalized(profile.name) : profile.name;
}

static NSString *ProfileDetail(YTNextViewingProfile *profile) {
    NSDictionary *playback = profile.playback;
    NSMutableArray *parts = [NSMutableArray array];
    if (playback[@"speed"]) {
        NSString *rate = [NSNumberFormatter localizedStringFromNumber:playback[@"speed"] numberStyle:NSNumberFormatterDecimalStyle];
        [parts addObject:[rate stringByAppendingString:@"×"]];
    }
    if (playback[@"captions"]) {
        NSArray *labels = @[@"YouTube caption default", @"Captions on", @"Captions off"];
        [parts addObject:YTKACELocalized(labels[[playback[@"captions"] unsignedIntegerValue]])];
    }
    if (playback[@"stopAutoplay"]) {
        [parts addObject:YTKACELocalized([playback[@"stopAutoplay"] boolValue] ? @"Stop autoplay" : @"Use YouTube autoplay")];
    }
    if (profile.hasContentRules) [parts addObject:YTKACELocalized(@"Home rules")];
    return parts.count > 0 ? [parts componentsJoinedByString:@" · "] : YTKACELocalized(@"Use global preferences");
}

@interface YTNextViewingProfilesController : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, strong) YTNextViewingProfileStore *store;
@property (nonatomic, copy) NSArray<YTNextViewingProfile *> *profiles;
@end

@implementation YTNextViewingProfilesController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.store = YTNextViewingProfileStore.sharedStore;
    self.title = YTKACELocalized(@"Viewing Profiles");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"profile"];
    if (self.store.canModify) {
        __weak YTNextViewingProfilesController *weakSelf = self;
        UIAction *create = [UIAction actionWithTitle:YTKACELocalized(@"New Custom Profile")
            image:[UIImage systemImageNamed:@"plus"] identifier:nil handler:^(__unused UIAction *action) {
                YTNextViewingProfilesController *controller = weakSelf;
                [controller editProfile:controller.store.profiles.firstObject duplicate:YES];
            }];
        UIAction *import = [UIAction actionWithTitle:YTKACELocalized(@"Import Viewing Profile")
            image:[UIImage systemImageNamed:@"folder"] identifier:nil handler:^(__unused UIAction *action) {
                [weakSelf importProfile];
            }];
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithImage:[UIImage systemImageNamed:@"plus.circle"] menu:[UIMenu menuWithChildren:@[create, import]]];
        self.navigationItem.rightBarButtonItem.accessibilityLabel = YTKACELocalized(@"Add Viewing Profile");
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)refresh {
    NSMutableArray *favorites = [NSMutableArray array];
    NSMutableArray *others = [NSMutableArray array];
    NSSet *selected = self.store.favoriteIdentifiers;
    for (YTNextViewingProfile *profile in self.store.profiles) {
        NSMutableArray *group = [selected containsObject:profile.identifier] ? favorites : others;
        [group addObject:profile];
    }
    self.profiles = [favorites arrayByAddingObjectsFromArray:others];
    [self.tableView reloadData];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.profiles.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return YTKACELocalized(self.store.canModify
        ? @"Profiles apply supported playback preferences. Speed applies to the next video. Family is a viewing preference."
        : @"The saved profile data could not be loaded. Your saved data is preserved.");
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"profile" forIndexPath:path];
    YTNextViewingProfile *profile = self.profiles[(NSUInteger)path.row];
    BOOL active = [self.store.activeProfile.identifier isEqual:profile.identifier];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = ProfileName(profile, self.store);
    content.secondaryText = ProfileDetail(profile);
    BOOL favorite = [self.store.favoriteIdentifiers containsObject:profile.identifier];
    content.image = favorite ? [UIImage systemImageNamed:@"star.fill"] : nil;
    content.imageProperties.tintColor = UIColor.systemOrangeColor;
    cell.accessibilityValue = favorite ? YTKACELocalized(@"Favorite Profile") : nil;
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    cell.accessoryType = active ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryDisclosureIndicator;
    cell.accessibilityTraits = UIAccessibilityTraitButton | (active ? UIAccessibilityTraitSelected : 0);
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    YTNextViewingProfile *profile = self.profiles[(NSUInteger)path.row];
    BOOL builtin = [self.store isBuiltIn:profile.identifier];
    UIAlertController *actions = [UIAlertController alertControllerWithTitle:ProfileName(profile, self.store)
        message:ProfileDetail(profile) preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingProfilesController *weakSelf = self;
    if (self.store.canModify) {
        [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Use for 30 Minutes")
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                if ([weakSelf.store activateTemporaryProfile:profile.identifier duration:30 * 60]) [weakSelf refresh];
            }]];
        if (self.store.hasTemporaryProfile && [self.store.activeProfile.identifier isEqual:profile.identifier]) {
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"End Temporary Profile")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [weakSelf.store endTemporaryProfile];
                    [weakSelf refresh];
                }]];
        }
        [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Use Profile") style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                if ([weakSelf.store activateProfile:profile.identifier]) [weakSelf refresh];
            }]];
        [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(builtin ? @"Duplicate Profile" : @"Edit Profile")
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                [weakSelf editProfile:profile duplicate:builtin];
            }]];
        BOOL favorite = [self.store.favoriteIdentifiers containsObject:profile.identifier];
        [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(favorite ? @"Remove Favorite Profile" : @"Favorite Profile")
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                if ([weakSelf.store setFavorite:!favorite forProfile:profile.identifier]) [weakSelf refresh];
            }]];
        if (!builtin) {
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Duplicate Profile")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [weakSelf editProfile:profile duplicate:YES];
                }]];
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Edit Home Rules")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [weakSelf editContentRules:profile];
                }]];

            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Caption Preference")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [weakSelf editPreference:@"captions" profile:profile title:@"Caption Preference"
                        labels:@[@"Use global preferences", @"YouTube caption default", @"Captions on", @"Captions off"]
                        values:@[NSNull.null, @0, @1, @2]];
                }]];
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Autoplay Preference")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                    [weakSelf editPreference:@"stopAutoplay" profile:profile title:@"Autoplay Preference"
                        labels:@[@"Use global preferences", @"Stop autoplay", @"Use YouTube autoplay"]
                        values:@[NSNull.null, @YES, @NO]];
                }]];
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Delete Profile")
                style:UIAlertActionStyleDestructive handler:^(__unused UIAlertAction *action) {
                    if ([weakSelf.store removeProfile:profile.identifier]) [weakSelf refresh];
                }]];
        }
    }
    [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Export Viewing Profile")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            [weakSelf exportProfile:profile];
        }]];
    [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:actions animated:YES completion:nil];
}

- (void)editContentRules:(YTNextViewingProfile *)profile {
    UIAlertController *groups = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Edit Home Rules")
        message:YTKACELocalized(@"To apply these rules, enable Use Active Profile Rules in Home Filters.")
        preferredStyle:UIAlertControllerStyleAlert];
    NSArray *keys = @[@"allowedChannels", @"blockedChannels", @"blockedTitles", @"keywords"];
    NSArray *labels = @[@"Allowed Channels", @"Blocked Channels", @"Exact Blocked Titles", @"Blocked Keywords"];
    __weak YTNextViewingProfilesController *weakSelf = self;
    [labels enumerateObjectsUsingBlock:^(NSString *label, NSUInteger index, __unused BOOL *stop) {
        [groups addAction:[UIAlertAction actionWithTitle:YTKACELocalized(label) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                [weakSelf editContentList:keys[index] label:label profile:profile channels:index < 2];
            }]];
    }];
    BOOL exclusive = [profile.contentRules[@"allowlistOnly"] boolValue];
    [groups addAction:[UIAlertAction actionWithTitle:YTKACELocalized(exclusive ? @"Stop Restricting to Allowed Channels"
        : @"Show Only Allowed Channels") style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            NSMutableDictionary *rules = [profile.contentRules mutableCopy];
            rules[@"allowlistOnly"] = @(!exclusive);
            if (!exclusive && [rules[@"allowedChannels"] count] == 0) {
                YTKACEShowNotice(YTKACELocalized(@"Add at least one allowed channel first."));
                return;
            }
            [weakSelf saveContentRules:rules profile:profile];
        }]];
    [groups addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:groups animated:YES completion:nil];
}

- (void)editContentList:(NSString *)key label:(NSString *)label profile:(YTNextViewingProfile *)profile channels:(BOOL)channels {
    // Existing imported entries can contain commas. A multiline editor preserves their boundaries.
    UIViewController *editor = [UIViewController new];
    editor.title = YTKACELocalized(label);
    editor.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    UITextView *field = [UITextView new];
    field.translatesAutoresizingMaskIntoConstraints = NO;
    field.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    field.adjustsFontForContentSizeCategory = YES;
    field.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.accessibilityLabel = editor.title;
    UILabel *instruction = [UILabel new];
    instruction.translatesAutoresizingMaskIntoConstraints = NO;
    instruction.adjustsFontForContentSizeCategory = YES;
    instruction.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    instruction.textColor = UIColor.secondaryLabelColor;
    instruction.numberOfLines = 0;
    instruction.text = YTKACELocalized(channels ?
        @"One canonical channel ID or channel link per line." : @"Enter one rule per line.");
    field.text = [profile.contentRules[key] componentsJoinedByString:@"\n"];
    [editor.view addSubview:instruction];
    [editor.view addSubview:field];
    UILayoutGuide *safe = editor.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [instruction.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [instruction.leadingAnchor constraintEqualToAnchor:field.leadingAnchor],
        [instruction.trailingAnchor constraintEqualToAnchor:field.trailingAnchor],
        [field.topAnchor constraintEqualToAnchor:instruction.bottomAnchor constant:8],
        [field.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:16],
        [field.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-16],
        [field.bottomAnchor constraintEqualToAnchor:editor.view.keyboardLayoutGuide.topAnchor constant:-8],
    ]];
    __weak UITextView *weakField = field;
    __weak UIViewController *weakEditor = editor;
    __weak YTNextViewingProfilesController *weakSelf = self;
    UIAction *save = [UIAction actionWithTitle:YTKACELocalized(@"Save") image:nil identifier:nil
        handler:^(__unused UIAction *action) {
            NSString *input = weakField.text;
            if (input.length > 32768) {
                YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
                return;
            }
            NSMutableArray *entries = [NSMutableArray array];
            for (NSString *line in [input componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
                NSString *value = [line stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
                if (value.length == 0) continue;
                if (channels) value = YTNextChannelIdentifier(value);
                if (value == nil || entries.count >= 500) {
                    YTKACEShowNotice(YTKACELocalized(channels ? @"Use a channel ID or a YouTube /channel/ link." :
                        @"Could Not Save Profile"));
                    return;
                }
                [entries addObject:value];
            }
            NSMutableDictionary *rules = [profile.contentRules mutableCopy];
            rules[key] = entries;
            if ([key isEqual:@"allowedChannels"] && entries.count == 0) rules[@"allowlistOnly"] = @NO;
            if ([weakSelf saveContentRules:rules profile:profile]) {
                [weakEditor.navigationController popViewControllerAnimated:YES];
            }
        }];
    UIButton *saveButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [saveButton setTitle:save.title forState:UIControlStateNormal];
    [saveButton addAction:save forControlEvents:UIControlEventTouchUpInside];
    [saveButton.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [saveButton.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    editor.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:saveButton];
    [self.navigationController pushViewController:editor animated:YES];
}

- (BOOL)saveContentRules:(NSDictionary *)rules profile:(YTNextViewingProfile *)profile {
    YTNextViewingProfile *updated = [profile profileWithContentRules:rules error:nil];
    if (updated == nil || ![self.store saveProfile:updated]) {
        YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
        return NO;
    }
    [self refresh];
    return YES;
}

- (void)editPreference:(NSString *)key profile:(YTNextViewingProfile *)profile title:(NSString *)title
                labels:(NSArray<NSString *> *)labels values:(NSArray *)values {
    UIAlertController *choices = [UIAlertController alertControllerWithTitle:YTKACELocalized(title)
        message:ProfileDetail(profile) preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingProfilesController *weakSelf = self;
    [labels enumerateObjectsUsingBlock:^(NSString *label, NSUInteger index, __unused BOOL *stop) {
        [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(label) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                NSMutableDictionary *playback = [profile.playback mutableCopy];
                id value = values[index];
                if (value == NSNull.null) [playback removeObjectForKey:key];
                else playback[key] = value;
                YTNextViewingProfile *edited = [profile profileWithIdentifier:profile.identifier
                    name:profile.name playback:playback error:nil];
                if (edited == nil || ![weakSelf.store saveProfile:edited]) {
                    YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
                    return;
                }
                [weakSelf refresh];
            }]];
    }];
    [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:choices animated:YES completion:nil];
}

- (void)editProfile:(YTNextViewingProfile *)profile duplicate:(BOOL)duplicate {
    if (profile == nil) return;
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Edit Profile")
        message:YTKACELocalized(@"Leave speed empty to use the global setting. Supported speeds are 0.25× through 5×.")
        preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Profile Name");
        field.text = ProfileName(profile, self.store);
        field.accessibilityLabel = field.placeholder;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Playback Speed");
        field.accessibilityLabel = field.placeholder;
        field.keyboardType = UIKeyboardTypeDecimalPad;
        if (profile.playback[@"speed"]) field.text = [NSNumberFormatter
            localizedStringFromNumber:profile.playback[@"speed"] numberStyle:NSNumberFormatterDecimalStyle];
    }];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextViewingProfilesController *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSArray<UITextField *> *fields = weakEditor.textFields;
            NSString *name = fields.firstObject.text ?: @"";
            NSString *rate = fields.lastObject.text ?: @"";
            NSMutableDictionary *playback = [profile.playback mutableCopy];
            [playback removeObjectForKey:@"speed"];
            if (rate.length != 0) {
                NSScanner *scanner = [NSScanner scannerWithString:rate];
                scanner.locale = NSLocale.currentLocale;
                double speed;
                if (rate.length > 16 || ![scanner scanDouble:&speed] || !scanner.isAtEnd ||
                    !isfinite(speed) || speed < 0.25 || speed > 5.0) {
                    YTKACEShowNotice(YTKACELocalized(@"Enter a supported playback speed."));
                    return;
                }
                playback[@"speed"] = @(speed);
            }
            YTNextViewingProfile *edited = [profile profileWithIdentifier:duplicate ? NSUUID.UUID : profile.identifier
                name:name playback:playback error:nil];
            if (edited == nil || ![weakSelf.store saveProfile:edited]) {
                YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
                return;
            }
            [weakSelf refresh];
        }]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)importProfile {
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initForOpeningContentTypes:@[UTTypeJSON] asCopy:YES];
    picker.delegate = self;
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)picker didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    (void)picker;
    NSURL *URL = urls.firstObject;
    if (!URL.isFileURL) return;
    BOOL scoped = [URL startAccessingSecurityScopedResource];
    NSNumber *regular = nil;
    [URL getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil];
    NSFileHandle *file = regular.boolValue ? [NSFileHandle fileHandleForReadingFromURL:URL error:nil] : nil;
    NSData *data = [file readDataUpToLength:32 * 1024 + 1 error:nil];
    [file closeFile];
    if (scoped) [URL stopAccessingSecurityScopedResource];
    YTNextViewingProfile *profile = data != nil && data.length <= 32 * 1024
        ? [YTNextViewingProfile profileWithJSON:data error:nil] : nil;
    // A shared file cannot silently replace an existing profile or alter the active selection.
    profile = [profile profileWithIdentifier:NSUUID.UUID name:profile.name playback:profile.playback error:nil];
    if (profile == nil || ![self.store saveProfile:profile]) {
        YTKACEShowNotice(YTKACELocalized(@"Could Not Import Profile"));
        return;
    }
    [self refresh];
}

- (void)exportProfile:(YTNextViewingProfile *)profile {
    NSData *data = [profile JSONDataWithError:nil];
    NSURL *directory = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString
        isDirectory:YES];
    NSURL *file = [directory URLByAppendingPathComponent:@"YTNext-Viewing-Profile.json"];
    if (data == nil || ![NSFileManager.defaultManager createDirectoryAtURL:directory
        withIntermediateDirectories:NO attributes:nil error:nil]) return;
    if (![data writeToURL:file options:NSDataWritingAtomic | NSDataWritingFileProtectionComplete error:nil]) {
        [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
        return;
    }
    UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
    share.popoverPresentationController.sourceView = self.view;
    share.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), 44, 1, 1);
    share.completionWithItemsHandler = ^(__unused UIActivityType type, __unused BOOL completed,
                                         __unused NSArray *items, __unused NSError *error) {
        [NSFileManager.defaultManager removeItemAtURL:directory error:nil];
    };
    [self presentViewController:share animated:YES completion:nil];
}

@end

UIViewController *YTNextMakeViewingProfilesController(void) {
    return [[YTNextViewingProfilesController alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
