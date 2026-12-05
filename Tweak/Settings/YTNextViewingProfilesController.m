#import "YTNextViewingProfilesController.h"
#import "YTNextAppearanceStudio.h"
#import "YTNextSubtitleStudio.h"
#import "YTNextControlCenter.h"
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
    if (profile.overrides.count > 0) [parts addObject:YTKACELocalized(@"Personalized Studios")];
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
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(profileDidChange:)
        name:YTNextViewingProfileDidChangeNotification object:self.store];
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

- (void)profileDidChange:(NSNotification *)notification {
    (void)notification;
    if (self.navigationController.topViewController == self && self.viewIfLoaded.window != nil) [self refresh];
}

- (void)refresh {
    YTNextApplySettingsTheme(self.navigationController);
    YTNextStyleStudioTable(self.tableView);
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
    BOOL favorite = [self.store.favoriteIdentifiers containsObject:profile.identifier];
    BOOL scheduled = [self.store.dailySchedule[@"profile"] isEqual:profile.identifier.UUIDString];
    UIListContentConfiguration *content = YTNextStudioRow(ProfileName(profile, self.store), ProfileDetail(profile),
        favorite ? @"star.fill" : (scheduled ? @"clock" : @"person.crop.circle"));
    NSMutableArray *status = [NSMutableArray array];
    if (active) [status addObject:YTKACELocalized(@"Active")];
    if (scheduled) [status addObject:YTKACELocalized(@"Scheduled")];
    if (favorite) [status addObject:YTKACELocalized(@"Favorite Profile")];
    cell.accessibilityValue = status.count > 0 ? [status componentsJoinedByString:@", "] : nil;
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
        [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Daily Schedule")
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { [weakSelf editSchedule:profile]; }]];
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
            [actions addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Studio Preferences")
                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) { [weakSelf editStudios:profile]; }]];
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

static NSInteger ScheduleMinute(NSString *input) {
    NSArray<NSString *> *parts = [input componentsSeparatedByString:@":"];
    if (parts.count != 2 || parts[0].length < 1 || parts[0].length > 2 || parts[1].length != 2) return -1;
    NSCharacterSet *notDigits = [[NSCharacterSet characterSetWithCharactersInString:@"0123456789"] invertedSet];
    for (NSString *part in parts) if ([part rangeOfCharacterFromSet:notDigits].location != NSNotFound) return -1;
    NSInteger hour = parts[0].integerValue;
    NSInteger minute = parts[1].integerValue;
    return hour < 24 && minute < 60 ? hour * 60 + minute : -1;
}

- (void)editSchedule:(YTNextViewingProfile *)profile {
    BOOL scheduled = [self.store.dailySchedule[@"profile"] isEqual:profile.identifier.UUIDString];
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Daily Schedule")
        message:YTKACELocalized(@"Enter start and end in 24-hour time. The daily profile takes over during this window and restores your selection afterward.")
        preferredStyle:UIAlertControllerStyleAlert];
    NSArray *fields = @[@"start", @"end"];
    NSArray *labels = @[@"Start time", @"End time"];
    for (NSUInteger index = 0; index < fields.count; index++) {
        [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = YTKACELocalized(labels[index]);
            field.accessibilityLabel = field.placeholder;
            field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
            if (scheduled) {
                NSInteger minutes = [self.store.dailySchedule[fields[index]] integerValue];
                field.text = [NSString stringWithFormat:@"%02ld:%02ld", (long)(minutes / 60), (long)(minutes % 60)];
            }
        }];
    }
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextViewingProfilesController *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSInteger start = ScheduleMinute(weakEditor.textFields.firstObject.text);
            NSInteger end = ScheduleMinute(weakEditor.textFields.lastObject.text);
            if (start < 0 || end < 0 || start == end ||
                ![weakSelf.store setDailyScheduleForProfile:profile.identifier startMinute:(NSUInteger)start endMinute:(NSUInteger)end]) {
                YTKACEShowNotice(YTKACELocalized(@"Schedule could not be saved. Enter two different times."));
                return;
            }
            [weakSelf refresh];
        }]];
    if (scheduled) {
        [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Remove Schedule") style:UIAlertActionStyleDestructive
            handler:^(__unused UIAlertAction *action) {
                if ([weakSelf.store clearDailySchedule]) [weakSelf refresh];
            }]];
    }
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (BOOL)saveOverride:(id)value key:(NSString *)key identifier:(NSUUID *)identifier {
    for (YTNextViewingProfile *current in self.store.profiles) {
        if (![current.identifier isEqual:identifier]) continue;
        NSMutableDictionary *overrides = [current.overrides mutableCopy];
        overrides[key] = value;
        YTNextViewingProfile *updated = [current profileWithOverrides:overrides error:nil];
        return updated != nil && [self.store saveProfile:updated];
    }
    return NO;
}

- (void)editLimit:(NSString *)key title:(NSString *)title maximum:(NSInteger)maximum profile:(YTNextViewingProfile *)profile {
    BOOL session = [key isEqual:@"sessionMinutes"];
    NSString *message = session ? @"A local session runs from the first play across pauses and track changes. Leave blank to turn off the limit."
        : @"Prefills the local sleep timer. Leave blank to use its standard choices.";
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(title)
        message:YTKACELocalized(message) preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = [profile.overrides[key] stringValue];
        field.placeholder = YTKACELocalized(@"Minutes");
        field.accessibilityLabel = field.placeholder;
        field.keyboardType = UIKeyboardTypeNumberPad;
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextViewingProfilesController *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *text = weakEditor.textFields.firstObject.text ?: @"";
            NSScanner *scanner = [NSScanner scannerWithString:text];
            NSInteger minutes = 0;
            if (text.length > 0 && (text.length > 3 || ![scanner scanInteger:&minutes] || !scanner.isAtEnd ||
                minutes < 1 || minutes > maximum)) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a valid duration in minutes."));
                return;
            }
            if (![weakSelf saveOverride:text.length == 0 ? nil : @(minutes) key:key identifier:profile.identifier]) {
                YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
            }
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)editLocalPlayback:(YTNextViewingProfile *)profile {
    UIAlertController *choices = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Local Playback")
        message:YTKACELocalized(@"Repeat takes precedence over advancing to the next item.") preferredStyle:UIAlertControllerStyleAlert];
    NSDictionary *labels = @{@"localAutoplay": @"Autoplay next item", @"localRepeat": @"Repeat current item"};
    __weak YTNextViewingProfilesController *weakSelf = self;
    for (NSString *key in @[@"localAutoplay", @"localRepeat"]) {
        NSNumber *current = profile.overrides[key];
        NSString *detail = current == nil ? @"Default" : (current.boolValue ? @"On" : @"Off");
        NSString *label = [NSString stringWithFormat:@"%@ · %@", YTKACELocalized(labels[key]), YTKACELocalized(detail)];
        [choices addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            id next = current == nil ? @YES : (current.boolValue ? @NO : nil);
            if (![weakSelf saveOverride:next key:key identifier:profile.identifier]) {
                YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
            } else {
                for (YTNextViewingProfile *updated in weakSelf.store.profiles) {
                    if ([updated.identifier isEqual:profile.identifier]) [weakSelf editLocalPlayback:updated];
                }
            }
        }]];
    }
    [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Done") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:choices animated:YES completion:nil];
}

- (void)editStudios:(YTNextViewingProfile *)profile {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Studio Preferences")
        message:YTKACELocalized(@"Set preferences for this profile. Unsaved preferences use your global settings.")
        preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingProfilesController *weakSelf = self;
    NSArray *keys = @[@"appearance", @"gestures", @"subtitles"];
    NSArray *labels = @[@"Appearance", @"Gestures", @"Subtitles"];
    [keys enumerateObjectsUsingBlock:^(NSString *key, NSUInteger index, __unused BOOL *stop) {
        [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(labels[index]) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                BOOL (^save)(NSDictionary *) = ^BOOL(NSDictionary *value) {
                    return [weakSelf saveOverride:value key:key identifier:profile.identifier];
                };
                NSDictionary *settings = profile.overrides[key];
                UIViewController *studio = index == 0 ? YTNextMakeProfileAppearanceStudio(settings, save)
                    : (index == 1 ? YTNextMakeProfileGestureStudio(settings, save) : YTNextMakeProfileSubtitleStudio(settings, save));
                [weakSelf.navigationController pushViewController:studio animated:YES];
            }]];
    }];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Sleep Timer Preference") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) { [weakSelf editLimit:@"sleepMinutes" title:@"Sleep Timer Preference" maximum:720 profile:profile]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Local Session Limit") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) { [weakSelf editLimit:@"sessionMinutes" title:@"Local Session Limit" maximum:240 profile:profile]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Local Playback") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) { [weakSelf editLocalPlayback:profile]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Reset Profile Preferences") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) { [weakSelf confirmReset:profile]; }]];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)confirmReset:(YTNextViewingProfile *)profile {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Reset Profile Preferences")
        message:YTKACELocalized(@"Remove this profile’s playback preferences, Home rules and Studio overrides.")
        preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextViewingProfilesController *weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Reset") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) {
            for (YTNextViewingProfile *current in weakSelf.store.profiles) {
                if (![current.identifier isEqual:profile.identifier]) continue;
                NSDictionary *rules = @{@"allowlistOnly": @NO, @"allowedChannels": @[], @"blockedChannels": @[],
                    @"blockedTitles": @[], @"keywords": @[]};
                YTNextViewingProfile *reset = [[current profileWithIdentifier:current.identifier name:current.name
                    playback:@{} error:nil] profileWithOverrides:@{} error:nil];
                reset = [reset profileWithContentRules:rules error:nil];
                if (reset == nil || ![weakSelf.store saveProfile:reset]) YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
                [weakSelf refresh];
                return;
            }
        }]];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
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
