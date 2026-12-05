#import "YTNextAudioStudio.h"
#import "YTNextAppearanceStudio.h"
#import "YTNextDataCenter.h"
#import "../Runtime/Localization.h"
#import "../Features/Downloads/LocalAudioProcessing.h"
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>

@interface YTNextAudioStudio : UITableViewController
@property(nonatomic, weak) UITableViewCell *routeCell;
@property(nonatomic, copy) NSString *routeText;
@property(nonatomic, strong) AVRoutePickerView *picker;
@property(nonatomic, copy) NSDictionary<NSString *, id> *audioSettings;
@end

typedef NS_ENUM(NSInteger, AudioStudioSection) {
    AudioStudioOutput, AudioStudioProcessing, AudioStudioEqualizer, AudioStudioLibrary
};

static NSArray<NSString *> *AudioPresetNames(void) {
    return @[@"Flat", @"Balanced", @"Bass Boost", @"Voice", @"Bright"];
}

static NSArray<NSArray<NSNumber *> *> *AudioPresetBands(void) {
    return @[@[@0, @0, @0], @[@2, @0, @2], @[@6, @0, @(-2)],
        @[@(-3), @4, @2], @[@(-2), @1, @5]];
}

static NSArray<NSString *> *AudioProcessingKeys(void) {
    return @[@"enabled", @"normalize", @"speech", @"protectPeaks", @"smoothStart"];
}

@implementation YTNextAudioStudio

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Audio Studio");
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"audio-studio"];
    self.picker = [AVRoutePickerView new];
    self.picker.accessibilityLabel = YTKACELocalized(@"Choose Output");
    self.picker.activeTintColor = self.view.tintColor;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    YTNextStyleStudioTable(self.tableView);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(routeChanged:)
        name:AVAudioSessionRouteChangeNotification object:nil];
    self.audioSettings = YTNextLocalAudioSettings(
        [NSUserDefaults.standardUserDefaults objectForKey:YTNextLocalAudioSettingsKey]);
    [self.tableView reloadData];
    [self updateRouteLabel];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [NSNotificationCenter.defaultCenter removeObserver:self name:AVAudioSessionRouteChangeNotification object:nil];
}

- (void)routeChanged:(NSNotification *)notification {
    (void)notification;
    __weak YTNextAudioStudio *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf updateRouteLabel];
    });
}

- (void)updateRouteLabel {
    NSMutableOrderedSet<NSString *> *outputs = [NSMutableOrderedSet orderedSet];
    for (AVAudioSessionPortDescription *port in AVAudioSession.sharedInstance.currentRoute.outputs) {
        if (port.portName.length > 0) [outputs addObject:port.portName];
    }
    self.routeText = outputs.count > 0 ? [outputs.array componentsJoinedByString:@", "]
        : YTKACELocalized(@"No audio output reported");
    self.routeCell.contentConfiguration = YTNextStudioRow(@"Current Output", self.routeText, @"speaker.wave.2");
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 4;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    switch (section) {
        case AudioStudioOutput: return 2;
        case AudioStudioProcessing: return AudioProcessingKeys().count;
        case AudioStudioEqualizer: return 4;
        default: return 2;
    }
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(@[@"Audio Output", @"Local Processing", @"Equalizer", @"Local Playback"][(NSUInteger)section]);
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == AudioStudioOutput) {
        return YTKACELocalized(@"Connect Bluetooth devices in Settings or Control Center. AirPlay destinations appear in the system picker.");
    }
    if (section == AudioStudioProcessing) {
        return YTKACELocalized(@"Applies to supported files with one audio track. External playback uses the original sound.");
    }
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"audio-studio" forIndexPath:path];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (path.section == 0 && path.row == 0) {
        self.routeCell = cell;
        cell.contentConfiguration = YTNextStudioRow(@"Current Output", self.routeText ?: @"", @"speaker.wave.2");
        return cell;
    }
    if (self.routeCell == cell) self.routeCell = nil;
    if (path.section == AudioStudioOutput) {
        cell.contentConfiguration = YTNextStudioRow(@"Choose Output", @"", @"");
        self.picker.frame = CGRectMake(0, 0, 44, 44);
        cell.accessoryView = self.picker;
        return cell;
    }
    if (path.section == AudioStudioProcessing) {
        NSString *key = AudioProcessingKeys()[(NSUInteger)path.row];
        NSArray *titles = @[@"Audio Processing", @"Volume Leveling", @"Speech Clarity", @"Peak Protection", @"Smooth Starts"];
        NSArray *details = @[@"Turn off to hear the original sound.", @"Gently adjusts quieter and louder passages.",
            @"Emphasizes speech frequencies.", @"Reduces sample peaks before they clip.",
            @"Softens the start of a decoded audio segment."];
        NSArray *icons = @[@"waveform", @"waveform.path", @"quote.bubble", @"shield", @"waveform.path.ecg"];
        NSString *title = titles[(NSUInteger)path.row];
        cell.contentConfiguration = YTNextStudioRow(title, details[(NSUInteger)path.row], icons[(NSUInteger)path.row]);
        UISwitch *control = [UISwitch new];
        control.on = [self.audioSettings[key] boolValue];
        control.enabled = path.row == 0 || [self.audioSettings[@"enabled"] boolValue];
        control.accessibilityLabel = YTKACELocalized(title);
        control.tag = path.row;
        [control addTarget:self action:@selector(changeProcessing:) forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = control;
        return cell;
    }
    if (path.section == AudioStudioEqualizer) {
        NSArray<NSNumber *> *bands = self.audioSettings[@"bands"];
        NSUInteger preset = [AudioPresetBands() indexOfObject:bands];
        NSString *name = preset == NSNotFound ? @"Custom" : AudioPresetNames()[preset];
        NSArray *titles = @[@"Preset", @"Bass · 120 Hz", @"Presence · 1.6 kHz", @"Treble · 3.2 kHz"];
        NSString *detail = path.row == 0 ? YTKACELocalized(name) :
            [NSString stringWithFormat:YTKACELocalized(@"%+ld dB"), (long)bands[(NSUInteger)path.row - 1].integerValue];
        cell.contentConfiguration = YTNextStudioRow(titles[(NSUInteger)path.row], detail, @"slider.horizontal.3");
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else if (path.row == 0) {
        cell.contentConfiguration = YTNextStudioRow(@"Personal Library", @"Open saved audio and video.", @"books.vertical");
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.contentConfiguration = YTNextStudioRow(@"Reset to Original Sound", @"Turn off processing and reset its settings.", @"arrow.counterclockwise");
    }
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)applyAudioSettings:(NSDictionary<NSString *, id> *)settings {
    self.audioSettings = YTNextLocalAudioSettings(settings);
    YTNextSaveLocalAudioSettings(self.audioSettings);
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndexesInRange:NSMakeRange(AudioStudioProcessing, 2)]
                  withRowAnimation:UITableViewRowAnimationNone];
}

- (void)changeProcessing:(UISwitch *)control {
    NSMutableDictionary *settings = [self.audioSettings mutableCopy];
    settings[AudioProcessingKeys()[(NSUInteger)control.tag]] = @(control.on);
    [self applyAudioSettings:settings];
}

- (void)choosePreset {
    UIAlertController *picker = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Equalizer Preset")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextAudioStudio *weakSelf = self;
    [AudioPresetNames() enumerateObjectsUsingBlock:^(NSString *name, NSUInteger index, BOOL *stop) {
        (void)stop;
        [picker addAction:[UIAlertAction actionWithTitle:YTKACELocalized(name) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                YTNextAudioStudio *studio = weakSelf;
                NSMutableDictionary *settings = [studio.audioSettings mutableCopy];
                settings[@"bands"] = AudioPresetBands()[index];
                [studio applyAudioSettings:settings];
            }]];
    }];
    [picker addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:picker animated:YES completion:nil];
}

- (void)editBand:(NSUInteger)band {
    NSArray<NSNumber *> *bands = self.audioSettings[@"bands"];
    NSArray *titles = @[@"Bass · 120 Hz", @"Presence · 1.6 kHz", @"Treble · 3.2 kHz"];
    UIAlertController *editor = [UIAlertController alertControllerWithTitle:YTKACELocalized(titles[band])
        message:YTKACELocalized(@"Enter a gain between −9 and +9 dB.") preferredStyle:UIAlertControllerStyleAlert];
    [editor addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = bands[band].stringValue;
        field.keyboardType = UIKeyboardTypeNumbersAndPunctuation;
        field.accessibilityLabel = YTKACELocalized(@"Gain in decibels");
    }];
    __weak UIAlertController *weakEditor = editor;
    __weak YTNextAudioStudio *weakSelf = self;
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            NSString *text = weakEditor.textFields.firstObject.text ?: @"";
            NSScanner *scanner = [NSScanner scannerWithString:text];
            NSInteger value = 0;
            YTNextAudioStudio *studio = weakSelf;
            if (![scanner scanInteger:&value] || !scanner.isAtEnd || value < -9 || value > 9) {
                UIAlertController *error = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Invalid Gain")
                    message:YTKACELocalized(@"Enter a gain between −9 and +9 dB.") preferredStyle:UIAlertControllerStyleAlert];
                [error addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK") style:UIAlertActionStyleDefault handler:nil]];
                [studio presentViewController:error animated:YES completion:nil];
                return;
            }
            NSMutableDictionary *settings = [studio.audioSettings mutableCopy];
            NSMutableArray *updated = [settings[@"bands"] mutableCopy];
            updated[band] = @(value);
            settings[@"bands"] = updated;
            [studio applyAudioSettings:settings];
        }]];
    [editor addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:editor animated:YES completion:nil];
}

- (void)resetAudioSettings {
    UIAlertController *confirm = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Reset to Original Sound")
        message:YTKACELocalized(@"Turn off processing and reset its settings.") preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextAudioStudio *weakSelf = self;
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Reset") style:UIAlertActionStyleDestructive
        handler:^(__unused UIAlertAction *action) { [weakSelf applyAudioSettings:@{}]; }]];
    [confirm addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:confirm animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == AudioStudioEqualizer) {
        if (path.row == 0) [self choosePreset];
        else [self editBand:(NSUInteger)path.row - 1];
    } else if (path.section == AudioStudioLibrary) {
        if (path.row == 0) [self.navigationController pushViewController:YTNextMakePersonalLibrary() animated:YES];
        else [self resetAudioSettings];
    }
}

@end

UIViewController *YTNextMakeAudioStudio(void) {
    return [[YTNextAudioStudio alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
