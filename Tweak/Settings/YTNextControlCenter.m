#import "YTNextControlCenter.h"
#import "YTNextAppearanceStudio.h"
#import "YTNextAudioStudio.h"
#import "YTNextSubtitleStudio.h"
#import "YTKACERootOptionsController.h"
#import "YTKACESettingsPages.h"
#import "YTNextDataCenter.h"
#import "YTNextLibraryBackupController.h"
#import "../Product/YTNextLocalSpeedPresets.h"
#import "../Product/YTNextLocalGestureSettings.h"
#import "../Product/YTNextChannelPlayback.h"
#import "../Product/YTNextHomeFilters.h"
#import "../Product/YTNextViewingProfileStore.h"
#import "../Runtime/Localization.h"
#import "../Runtime/StartupRecovery.h"
#import "../Runtime/Preferences.h"
#import "../UI/Notice.h"

static NSString *const CenterModeKey = @"YTKACE.Preference.ControlCenter.Mode";
typedef void (^YTNextCenterAction)(UIViewController *);

static NSDictionary *CenterRow(NSString *title, NSString *detail, NSString *icon, YTNextCenterAction action) {
    return @{@"title": title, @"detail": detail, @"icon": icon, @"action": [action copy]};
}

static void OpenCenterPage(UIViewController *source, UIViewController *destination) {
    if (destination != nil) [source.navigationController pushViewController:destination animated:YES];
}

static NSDictionary *PageRow(NSString *page, NSString *title, NSString *detail, NSString *icon) {
    return CenterRow(title, detail, icon, ^(UIViewController *source) {
        OpenCenterPage(source, YTKACEMakeSettingsPage(page));
    });
}

@interface YTNextCenterList : UITableViewController
@property(nonatomic, copy) NSArray<NSDictionary *> *sections;
@end

@implementation YTNextCenterList

- (void)viewDidLoad {
    [super viewDidLoad];
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"center-row"];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    YTNextApplySettingsTheme(self.navigationController);
    YTNextStyleStudioTable(self.tableView);
    [self.tableView reloadData];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return (NSInteger)self.sections.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return (NSInteger)[self.sections[(NSUInteger)section][@"rows"] count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(self.sections[(NSUInteger)section][@"title"]);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"center-row" forIndexPath:indexPath];
    NSDictionary *row = self.sections[(NSUInteger)indexPath.section][@"rows"][(NSUInteger)indexPath.row];
    cell.contentConfiguration = YTNextStudioRow(row[@"title"], row[@"detail"], row[@"icon"]);
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    YTNextCenterAction action = self.sections[(NSUInteger)indexPath.section][@"rows"][(NSUInteger)indexPath.row][@"action"];
    if (action != nil) action(self);
}

@end

static void PresentSpeedPresets(UIViewController *source) {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Local Speed Presets")
        message:YTKACELocalized(@"Enter up to 12 speeds from 0.25 to 5, separated by spaces. For example, 0.75 1 1.25 1.5 2.")
        preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        NSArray *saved = YTNextValidateLocalSpeedPresets(YTKACEPreferenceObject(YTNextLocalSpeedPresetsKey))
            ?: YTNextDefaultLocalSpeedPresets();
        field.text = YTNextLocalSpeedPresetText(saved);
        field.accessibilityLabel = YTKACELocalized(@"Local Speed Presets");
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak UIAlertController *weakEditor = editor;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSArray *presets = YTNextParseLocalSpeedPresets(weakEditor.textFields.firstObject.text ?: @"");
            if (presets == nil) {
                YTKACEShowNotice(YTKACELocalized(@"Enter distinct speeds from 0.25 to 5 using at most two decimal places."));
                return;
            }
            YTKACESetPreferenceObject(YTNextLocalSpeedPresetsKey, presets);
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Use Default Speeds") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) { YTKACESetPreferenceObject(YTNextLocalSpeedPresetsKey, nil); }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [source presentViewController:editor animated:YES completion:nil];
}

static void PresentChannelSpeed(UIViewController *source) {
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Per-Channel Speed")
        message:YTKACELocalized(@"Enter a channel ID or channel link and a speed from 0.25 to 2. Leave speed blank to remove the rule.")
        preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Channel ID or link");
        field.accessibilityLabel = field.placeholder;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.keyboardType = UIKeyboardTypeURL;
    }];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(@"Playback Speed");
        field.accessibilityLabel = field.placeholder;
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
    }];
    __weak UIAlertController *weakEditor = editor;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *identifier = YTNextChannelIdentifier(weakEditor.textFields.firstObject.text ?: @"");
            NSString *text = [weakEditor.textFields.lastObject.text
                stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            NSArray *values = YTNextParseLocalSpeedPresets(text ?: @"");
            NSNumber *rate = values.count == 1 ? YTNextValidatedChannelSpeed(values.firstObject) : nil;
            NSDictionary *saved = YTNextValidatedChannelSpeeds(YTKACEPreferenceObject(YTNextChannelSpeedPreferenceKey));
            if (identifier == nil || saved == nil || (text.length != 0 && rate == nil)) {
                YTKACEShowNotice(YTKACELocalized(@"Check the channel ID and playback speed."));
                return;
            }
            NSMutableDictionary *updated = [saved mutableCopy];
            if (rate != nil) updated[identifier] = rate;
            else [updated removeObjectForKey:identifier];
            if (YTNextValidatedChannelSpeeds(updated) == nil) {
                YTKACEShowNotice(YTKACELocalized(@"Channel speed rule limit reached."));
                return;
            }
            if (![updated isEqual:saved]) YTKACESetPreferenceObject(YTNextChannelSpeedPreferenceKey, updated);
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [source presentViewController:editor animated:YES completion:nil];
}

static void PresentLocalGestureChoice(UIViewController *source, NSString *key, NSString *title,
    NSArray<NSString *> *options, NSDictionary *settings, BOOL (^save)(NSDictionary *)) {
    NSUInteger selected = [settings[key] unsignedIntegerValue];
    NSString *message = [key isEqual:@"tripleTap"] ?
        YTKACELocalized(@"Triple tap takes priority over double tap, which can slightly delay the double-tap action.") : nil;
    UIAlertController *choices = [UIAlertController alertControllerWithTitle:YTKACELocalized(title)
        message:message preferredStyle:UIAlertControllerStyleAlert];
    [options enumerateObjectsUsingBlock:^(NSString *option, NSUInteger index, __unused BOOL *stop) {
        UIAlertAction *action = [UIAlertAction actionWithTitle:YTKACELocalized(option) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *entry) {
                NSMutableDictionary *next = [settings mutableCopy];
                if ([next[key] isEqual:@(index)]) return;
                next[key] = @(index);
                if (!save(YTNextLocalGestureSettings(next))) {
                    YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
                }
            }];
        [choices addAction:action];
        if (selected == index) choices.preferredAction = action;
    }];
    [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [source presentViewController:choices animated:YES completion:nil];
}

static UIViewController *MakeGestureStudio(NSDictionary *initial, BOOL (^saveProfile)(NSDictionary *)) {
    NSArray *actions = @[@"Off", @"Directional Seek and Play/Pause", @"Play or Pause", @"Playback Speed",
        @"Captions", @"Player Options"];
    __block NSDictionary *profileSettings = initial == nil ? nil : YTNextLocalGestureSettings(initial);
    BOOL (^save)(NSDictionary *) = ^BOOL(NSDictionary *settings) {
        if (saveProfile != nil) {
            if (!saveProfile(settings)) return NO;
            profileSettings = settings;
        } else {
            YTKACESetPreferenceObject(YTNextLocalGestureSettingsKey, settings);
        }
        return YES;
    };
    NSDictionary *(^current)(void) = ^NSDictionary *{
        return profileSettings ?: YTNextLocalGestureSettings(YTKACEPreferenceObject(YTNextLocalGestureSettingsKey));
    };
    YTNextCenterList *page = [[YTNextCenterList alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.title = YTKACELocalized(saveProfile == nil ? @"Local Gesture Studio" : @"Profile Gestures");
    page.sections = @[@{@"title": @"Local Video", @"rows": @[
        CenterRow(@"Double Tap", @"Choose what happens after two taps.", @"hand.tap",
            ^(UIViewController *source) { PresentLocalGestureChoice(source, @"doubleTap", @"Double Tap", actions, current(), save); }),
        CenterRow(@"Triple Tap", @"Three taps can take priority over two taps.", @"hand.tap",
            ^(UIViewController *source) { PresentLocalGestureChoice(source, @"tripleTap", @"Triple Tap", actions, current(), save); }),
        CenterRow(@"Long Press", @"Choose what happens when you hold on the video.", @"hand.point.up",
            ^(UIViewController *source) { PresentLocalGestureChoice(source, @"longPress", @"Long Press", actions, current(), save); }),
        CenterRow(@"Seek Interval", @"Choose how far directional taps seek.", @"gobackward",
            ^(UIViewController *source) { PresentLocalGestureChoice(source, @"seekInterval", @"Seek Interval",
                @[@"5 Seconds", @"10 Seconds", @"15 Seconds", @"30 Seconds"], current(), save); }),
        CenterRow(@"Swipe Sensitivity", @"Adjust swipe movement when player gestures are on.", @"slider.horizontal.3",
            ^(UIViewController *source) { PresentLocalGestureChoice(source, @"sensitivity", @"Swipe Sensitivity",
                @[@"Low", @"Standard", @"High"], current(), save); }),
        CenterRow(@"Reset Gestures", saveProfile == nil ? @"Restore the default tap and swipe behavior." : @"Use global gestures.",
            @"arrow.counterclockwise", ^(__unused UIViewController *source) {
                NSString *message = save(nil) ? @"Local gestures reset." : @"Could Not Save Profile";
                YTKACEShowNotice(YTKACELocalized(message));
            })
    ]}];
    return page;
}

static UIViewController *MakeLocalGestureStudio(void) {
    return MakeGestureStudio(nil, nil);
}

UIViewController *YTNextMakeProfileGestureStudio(NSDictionary *settings, BOOL (^save)(NSDictionary *)) {
    return MakeGestureStudio(settings, save);
}

static NSArray<NSDictionary *> *PlayerStudioSections(void) {
    return @[
        @{@"title": @"Local Playback", @"rows": @[
            CenterRow(@"Audio Studio", @"View the active output and choose an AirPlay destination.", @"waveform",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakeAudioStudio()); }),
            CenterRow(@"Local Speed Presets", @"Choose the rates shown in your audio and video players.", @"speedometer",
                ^(UIViewController *source) { PresentSpeedPresets(source); }),
            PageRow(@"media-library", @"Media Library", @"Play saved media and set an A–B repeat range in player options.", @"play.rectangle"),
            CenterRow(@"Local Gesture Studio", @"Assign video taps, touch and hold, and swipe sensitivity.", @"hand.tap",
                ^(UIViewController *source) { OpenCenterPage(source, MakeLocalGestureStudio()); }),
            PageRow(@"gestures", @"Playback Gestures", @"Set the seek, double-tap and screen-edge controls.", @"hand.draw"),
            CenterRow(@"Subtitle Studio", @"Style sidecar subtitles for local video.", @"captions.bubble",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakeSubtitleStudio()); })
        ]},
        @{@"title": @"Viewing Preferences", @"rows": @[
            CenterRow(@"Per-Channel Speed", @"Set a starting speed for a verified channel.", @"speedometer",
                ^(UIViewController *source) { PresentChannelSpeed(source); }),
            PageRow(@"viewing-profiles", @"Viewing Profiles", @"Choose speed, captions and autoplay for the viewing session.", @"person.crop.rectangle"),
            PageRow(@"captions", @"Captions", @"Set caption language and appearance where supported.", @"captions.bubble")
        ]}
    ];
}

static UIViewController *MakePlayerStudio(void) {
    YTNextCenterList *page = [[YTNextCenterList alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.title = YTKACELocalized(@"Player Studio");
    page.sections = PlayerStudioSections();
    return page;
}

static UIViewController *MakeIntelligenceCenter(void) {
    YTNextCenterList *page = [[YTNextCenterList alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.title = YTKACELocalized(@"Intelligence");
    page.sections = @[
        @{@"title": @"Model-Powered Study", @"rows": @[
            PageRow(@"captions", @"AI with OpenAI", @"Open a caption track and choose AI Intelligence. Review each excerpt before sending.", @"sparkles")
        ]},
        @{@"title": @"Local Transcript Tools", @"rows": @[
            PageRow(@"captions", @"Transcript Settings", @"Enable the transcript control. Open a caption track and choose Study Excerpts or Study Cards.", @"text.bubble"),
            CenterRow(@"Personal Library", @"Find notes and study cards you saved from transcripts.", @"books.vertical",

                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakePersonalLibrary()); }),
            CenterRow(@"Saved Study", @"Read and search saved transcripts and AI insights.", @"text.book.closed",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakeStudyLibrary()); })
        ]}
    ];
    return page;
}

@interface YTNextControlCenter : YTNextCenterList
@property(nonatomic) NSInteger mode;
@end

@implementation YTNextControlCenter

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"YTNext Control Center");
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(closeCenter)];
    id saved = YTKACEPreferenceObject(CenterModeKey);
    self.mode = [saved isKindOfClass:NSNumber.class] ? MAX(0, MIN([saved integerValue], 2)) : 0;
    [self updateRoutes];
}

- (void)closeCenter {
    [self dismissViewControllerAnimated:YES completion:nil];
}

static NSArray<NSDictionary *> *ControlCenterSections(NSInteger mode) {
    NSMutableArray *sections = [NSMutableArray arrayWithArray:@[
        @{@"title": @"Watch", @"rows": @[
            CenterRow(@"Player Studio", @"Local speed presets, playback gestures and caption preferences.", @"play.rectangle",
                ^(UIViewController *source) { OpenCenterPage(source, MakePlayerStudio()); }),
            PageRow(@"viewing-profiles", @"Viewing Profiles", @"Switch preferences for your current session.", @"person.crop.rectangle"),
            PageRow(@"home-filters", @"Content Control", @"Preview Home filters and manage channel and title rules.", @"line.3.horizontal.decrease.circle")
        ]},
        @{@"title": @"Library and Privacy", @"rows": @[
            CenterRow(@"Intelligence", @"Use offline study tools or generate transcript-grounded material with OpenAI.", @"text.book.closed",
                ^(UIViewController *source) { OpenCenterPage(source, MakeIntelligenceCenter()); }),
            CenterRow(@"Personal Library", @"Find saved media, bookmarks and study notes.", @"books.vertical",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakePersonalLibrary()); }),
            CenterRow(@"Privacy Center", @"Review local data and optional service controls.", @"hand.raised",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakePrivacyCenter()); }),
            PageRow(@"backup", @"Backup and Restore", @"Manage preferences and authorized media backups.", @"arrow.clockwise.icloud"),
            CenterRow(@"Library Backup", @"Preview and merge notes and library organization through Apple Files.", @"doc.badge.arrow.up",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakeLibraryBackupController()); })
        ]}
    ]];
    if (mode >= 1) {
        [sections addObject:@{@"title": @"Customize", @"rows": @[
            PageRow(@"gestures", @"Gesture Studio", @"Adjust supported gestures and seek behavior.", @"hand.draw"),
            CenterRow(@"Appearance Studio", @"Preview themes, accent colors and navigation.", @"circle.lefthalf.filled",
                ^(UIViewController *source) { OpenCenterPage(source, YTNextMakeAppearanceStudio()); }),
            PageRow(@"appearance", @"Host Appearance Controls", @"Open the existing host appearance and layout settings.", @"rectangle.3.group"),
            PageRow(@"organized-settings", @"Favorites and Recent Changes", @"Find pinned and recently edited settings.", @"star")
        ]}];
    }
    NSMutableArray *support = [NSMutableArray arrayWithObjects:
        PageRow(@"system-health", @"System Health", @"Inspect compatibility, performance timings and recovery controls.", @"heart.text.square"),
        CenterRow(@"What’s New", @"Read the changes in this development build.", @"sparkles",
            ^(UIViewController *source) {
                NSString *content = YTKACELocalized(@"Practice with caption-based study cards, organize your library, set local playback loops and speed presets, and verify backups in Apple Files.");
                UIAlertController *notes = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"What’s New")
                    message:content preferredStyle:UIAlertControllerStyleAlert];
                [notes addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Done") style:UIAlertActionStyleCancel handler:nil]];
                [source presentViewController:notes animated:YES completion:nil];
            }),
        PageRow(@"about", @"About and Updates", @"Read version and project information.", @"info.circle"), nil];
    [support addObject:CenterRow(@"Existing Settings", @"Open the original settings pages and settings search.", @"gearshape",
        ^(UIViewController *source) { OpenCenterPage(source, [YTKACERootOptionsController new]); })];
    if (mode >= 2) {
        [support addObject:CenterRow(@"Performance", @"Review startup work measured on this launch.", @"gauge.with.dots.needle.50percent",
            ^(UIViewController *source) {
                NSNumber *duration = YTNextStartupWorkMilliseconds();
                NSString *message = duration == nil ? YTKACELocalized(@"Startup timing is unavailable.")
                    : [NSString localizedStringWithFormat:YTKACELocalized(@"Startup work took %.2f ms on this launch."), duration.doubleValue];
                UIAlertController *report = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Performance")
                    message:message preferredStyle:UIAlertControllerStyleAlert];
                [report addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Done") style:UIAlertActionStyleCancel handler:nil]];
                [source presentViewController:report animated:YES completion:nil];
            })];
    }
    [sections addObject:@{@"title": @"Support", @"rows": support}];
    return [sections copy];
}

NSArray<NSDictionary *> *YTNextControlCenterSearchRecords(void) {
    NSArray *sections = [ControlCenterSections(2) arrayByAddingObjectsFromArray:PlayerStudioSections()];
    NSMutableArray *results = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (NSDictionary *section in sections) {
        for (NSDictionary *row in section[@"rows"]) {
            NSString *title = row[@"title"];
            if ([title isEqualToString:@"Existing Settings"] || [title isEqualToString:@"Personal Library"] ||
                [seen containsObject:title]) continue;
            [results addObject:@{@"en": title, @"title": YTKACELocalized(title),
                @"subtitle": YTKACELocalized(row[@"detail"]), @"icon": row[@"icon"], @"action": row[@"action"],
                @"header": YTKACELocalized(section[@"title"]), @"pageTitle": @""}];
            [seen addObject:title];
        }
    }
    return [results copy];
}

- (void)updateRoutes {
    self.sections = ControlCenterSections(self.mode);
    NSArray *titles = @[@"Essential", @"Advanced", @"Developer"];
    NSMutableArray *choices = [NSMutableArray array];
    __weak YTNextControlCenter *weakSelf = self;
    [titles enumerateObjectsUsingBlock:^(NSString *title, NSUInteger index, __unused BOOL *stop) {
        UIAction *choice = [UIAction actionWithTitle:YTKACELocalized(title) image:nil identifier:nil
            handler:^(__unused UIAction *action) {
                YTNextControlCenter *controller = weakSelf;
                if (controller == nil || controller.mode == (NSInteger)index) return;
                controller.mode = (NSInteger)index;
                YTKACESetPreferenceObject(CenterModeKey, @(index));
                [controller updateRoutes];
            }];
        choice.state = (NSUInteger)self.mode == index ? UIMenuElementStateOn : UIMenuElementStateOff;
        [choices addObject:choice];
    }];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"slider.horizontal.3"]
        menu:[UIMenu menuWithTitle:YTKACELocalized(@"Settings Mode") children:choices]];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = YTKACELocalized(@"Settings Mode");
    self.navigationItem.rightBarButtonItem.accessibilityValue = YTKACELocalized(titles[(NSUInteger)self.mode]);
    [self.tableView reloadData];
}

@end

UIViewController *YTNextMakeControlCenter(void) {
    return [[YTNextControlCenter alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
