#import "YTNextViewingProfilesController.h"
#import "../Product/YTNextViewingProfileStore.h"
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
    self.profiles = self.store.profiles;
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
        if (!builtin) {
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
    YTNextViewingProfile *profile = data.length <= 32 * 1024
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
