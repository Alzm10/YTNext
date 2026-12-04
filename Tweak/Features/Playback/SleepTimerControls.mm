#import "../../YTKACE.h"
#import "../../Runtime/Hooking.h"
#import "../../Runtime/Localization.h"
#import "../../Runtime/ModuleRegistry.h"
#import "../../Runtime/Preferences.h"
#import "../../UI/Assets.h"
#import "../../UI/Notice.h"
#import "../../UI/OverlayButtonHost.h"
#import "PlayerTimeline.h"

#import <AVFoundation/AVFoundation.h>
#import <mach/mach_time.h>
#import <math.h>
#import <objc/runtime.h>
#import <objc/message.h>

static NSString *const YTNextSleepTimerQuietKey = @"YTKACE.Preference.Player.SleepTimerQuiet";

static NSTimeInterval YTNextSleepTimerClock(void) {
    static mach_timebase_info_data_t timebase;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ mach_timebase_info(&timebase); });
    return (double)mach_continuous_time() * timebase.numer / timebase.denom / NSEC_PER_SEC;
}

static BOOL YTNextSleepTimerMethod(id receiver, NSString *selector, const char *types) {
    return receiver != nil &&
        YTNextMethodMatches(NSStringFromClass(object_getClass(receiver)), selector, NO, types);
}

static NSString *YTKACEPadUnit(void) {
    unichar space = 0x2007;
    return [NSString stringWithCharacters:&space length:1];
}

static NSString *YTKACEPaddedTitle(NSString *title) {
    NSMutableString *padded = [title mutableCopy];
    for (NSUInteger index = 0; index < 6; index++) {
        [padded appendString:YTKACEPadUnit()];
    }
    return padded;
}

static NSString *YTKACESelectedRowTitle;
static const NSInteger YTKACECheckmarkTag = 0x5943484B;

static NSString *YTKACEClockText(double seconds) {
    NSInteger total = (NSInteger)ceil(seconds);
    if (total < 0) total = 0;
    if (total >= 3600) {
        return [NSString stringWithFormat:@"%ld:%02ld:%02ld",
            (long)(total / 3600), (long)((total % 3600) / 60), (long)(total % 60)];
    }
    return [NSString stringWithFormat:@"%ld:%02ld",
        (long)(total / 60), (long)(total % 60)];
}

@interface YTKACESleepTimerCoordinator : NSObject
+ (instancetype)sharedCoordinator;
@property(nonatomic, weak) UIView *overlay;
@property(nonatomic, weak) UIButton *button;
@property(nonatomic, weak) id playerController;
@property(nonatomic, weak) id statusBarController;
@property(nonatomic, copy) NSString *endVideoID;
@property(nonatomic, weak) id endVideoPlayer;
@property(nonatomic) NSTimeInterval deadline;
@property(nonatomic) NSInteger selectedMinutes;
@property(nonatomic, strong) NSTimer *tick;
- (BOOL)isActive;
- (NSString *)statusText;
- (void)refreshStatusBar;
- (void)presentSleepTimer;
- (void)updateButton;
@end

@implementation YTKACESleepTimerCoordinator

+ (instancetype)sharedCoordinator {
    static YTKACESleepTimerCoordinator *coordinator;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        coordinator = [YTKACESleepTimerCoordinator new];
    });
    return coordinator;
}

- (instancetype)init {
    self = [super init];
    if (self != nil) {
        [NSNotificationCenter.defaultCenter
            addObserver:self
               selector:@selector(playbackTimeChanged:)
                   name:@"YTKACEPlaybackTimeDidChange"
                 object:nil];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(applicationDidBecomeActive:)
            name:UIApplicationDidBecomeActiveNotification object:nil];
    }
    return self;
}

- (BOOL)isActive {
    return self.deadline > 0.0 || self.endVideoID != nil;
}

- (double)videoTimeRemaining {
    double current, duration;
    id player = self.endVideoID != nil ? self.endVideoPlayer : self.playerController;
    if (!YTNextPlayerReadTimeline(player, &current, &duration) || duration > 9007199254740.0) return NAN;
    return duration - current;
}

- (NSString *)statusText {
    if (self.endVideoID != nil) {
        double left = [self videoTimeRemaining];
        return isfinite(left) ? YTKACEClockText(left) : YTKACELocalized(@"End of video");
    }
    if (self.deadline <= 0.0) return nil;
    return YTKACEClockText(MAX(0.0, self.deadline - YTNextSleepTimerClock()));
}

- (void)refreshStatusBar {
    id controller = self.statusBarController;
    NSString *activeTypes = [NSString stringWithFormat:@"v@:%s", @encode(BOOL)];
    if (YTNextSleepTimerMethod(controller, @"updateWithSleepTimerActiveStatus:", activeTypes.UTF8String)) {
        ((void (*)(id, SEL, BOOL))objc_msgSend)(controller,
            NSSelectorFromString(@"updateWithSleepTimerActiveStatus:"), [self isActive]);
    }
    if (YTNextSleepTimerMethod(controller, @"updateSleepTimerSlimStatusBarLatestText", "v@:")) {
        ((void (*)(id, SEL))objc_msgSend)(controller,
            NSSelectorFromString(@"updateSleepTimerSlimStatusBarLatestText"));
    }
}

- (void)playbackTimeChanged:(NSNotification *)notification {
    // Hosts can publish a tick during loading while the timeline is unavailable.
    if (!NSThread.isMainThread) return;
    self.playerController = notification.object;
    if (self.endVideoID == nil) return;
    if (self.endVideoPlayer == nil) {
        [self cancelTimer];
        return;
    }
    if (notification.object != self.endVideoPlayer) return;
    NSString *currentVideo = YTNextPlayerBookmarkID(self.endVideoPlayer);
    if (currentVideo == nil) return;
    if (![self.endVideoID isEqualToString:currentVideo]) {
        [self cancelTimer];
        return;
    }
    double remaining = [self videoTimeRemaining];
    if (isfinite(remaining) && remaining <= 0.75) {
        [self finish];
        return;
    }
    [self updateButton];
    [self refreshStatusBar];
}

- (void)checkCountdown {
    if (self.deadline <= 0.0) return;
    if (YTNextSleepTimerClock() >= self.deadline) {
        [self finish];
        return;
    }
    [self updateButton];
    [self refreshStatusBar];
}

- (void)applicationDidBecomeActive:(NSNotification *)notification {
    (void)notification;
    [self checkCountdown];
}

- (void)timerFired:(NSTimer *)timer {
    if (timer == self.tick) [self checkCountdown];
}

- (void)updateButton {
    self.button.tintColor = [self isActive] ? YTKACEAccentColor() : UIColor.whiteColor;
    self.button.accessibilityLabel = YTKACELocalized(@"Sleep Timer");
    self.button.accessibilityValue = self.endVideoID != nil ? YTKACELocalized(@"End of video") :
        [self statusText] ?: YTKACELocalized(@"Off");
}

- (AVPlayer *)playerInLayer:(CALayer *)layer {
    if ([layer isKindOfClass:AVPlayerLayer.class]) {
        AVPlayer *player = ((AVPlayerLayer *)layer).player;
        if (player != nil) return player;
    }
    for (CALayer *child in layer.sublayers) {
        AVPlayer *player = [self playerInLayer:child];
        if (player != nil) return player;
    }
    return nil;
}

- (BOOL)pausePlayback {
    id controller = self.endVideoID != nil ? self.endVideoPlayer : self.playerController;
    if (YTNextSleepTimerMethod(controller, @"pause", "v@:")) {
        ((void (*)(id, SEL))objc_msgSend)(controller, NSSelectorFromString(@"pause"));
        return YES;
    }
    if (self.endVideoID != nil) return NO;
    UIView *root = self.overlay;
    // Restrict the fallback to the current player overlay subtree.
    AVPlayer *player = [self playerInLayer:root.superview.layer];
    if (player == nil) return NO;
    [player pause];
    return YES;
}

- (void)finish {
    BOOL paused = [self pausePlayback];
    [self cancelTimer];
    if (!paused) {
        YTKACEShowNotice(YTKACELocalized(@"Sleep timer ended. Playback could not be paused."));
    } else if (![YTKACEPreferenceObject(YTNextSleepTimerQuietKey) boolValue]) {
        YTKACEShowNotice(YTKACELocalized(@"Sleep timer ended. Playback has been paused."));
    }
}

- (void)cancelTimer {
    self.deadline = 0.0;
    self.selectedMinutes = 0;
    [self.tick invalidate];
    self.tick = nil;
    self.endVideoID = nil;
    self.endVideoPlayer = nil;
    [self updateButton];
    [self refreshStatusBar];
}

- (void)startForMinutes:(NSInteger)minutes {
    if (minutes < 1 || minutes > 720) return;
    [self cancelTimer];
    self.selectedMinutes = minutes;
    self.deadline = YTNextSleepTimerClock() + minutes * 60.0;
    self.tick = [NSTimer timerWithTimeInterval:1.0 target:self selector:@selector(timerFired:)
                                    userInfo:nil repeats:YES];
    self.tick.tolerance = 0.15;
    [NSRunLoop.mainRunLoop addTimer:self.tick forMode:NSRunLoopCommonModes];
    [self updateButton];
    [self refreshStatusBar];
}

- (void)startForEndOfVideo {
    id player = self.playerController;
    NSString *videoID = YTNextPlayerBookmarkID(player);
    if (videoID == nil || !YTNextPlayerReadTimeline(player, NULL, NULL) ||
        !YTNextSleepTimerMethod(player, @"pause", "v@:")) {
        YTKACEShowNotice(YTKACELocalized(@"End of video is unavailable for this player."));
        return;
    }
    [self cancelTimer];
    self.endVideoID = videoID;
    self.endVideoPlayer = player;
    [self updateButton];
    [self refreshStatusBar];
}

- (void)presentCustomTimer {
    UIViewController *presenter = self.overlay.window.rootViewController;
    while (presenter.presentedViewController != nil && !presenter.presentedViewController.isBeingDismissed) {
        presenter = presenter.presentedViewController;
    }
    if (presenter == nil || presenter.isBeingDismissed) return;
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Custom Sleep Timer")
        message:YTKACELocalized(@"Enter a whole number from 1 to 720 minutes.")
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.keyboardType = UIKeyboardTypeNumberPad;
        field.placeholder = YTKACELocalized(@"Minutes");
        field.accessibilityLabel = field.placeholder;
    }];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *weakAlert = alert;
    __weak YTKACESleepTimerCoordinator *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Start Timer")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            NSString *text = weakAlert.textFields.firstObject.text ?: @"";
            NSScanner *scanner = [NSScanner scannerWithString:text];
            NSInteger minutes = 0;
            if (text.length > 8 || ![scanner scanInteger:&minutes] || !scanner.isAtEnd ||
                minutes < 1 || minutes > 720) {
                YTKACEShowNotice(YTKACELocalized(@"Enter a whole number from 1 to 720 minutes."));
                return;
            }
            [weakSelf startForMinutes:minutes];
        }]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (NSArray<NSDictionary *> *)optionEntries {
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
    __weak YTKACESleepTimerCoordinator *weakSelf = self;
    YTKACESelectedRowTitle = nil;
    NSInteger activeMinutes = self.selectedMinutes;
    NSMutableDictionary *off = [@{
        @"title": YTKACEPaddedTitle(YTKACELocalized(@"Off")),
        @"selected": @(![self isActive]),
        @"handler": [^{ [weakSelf cancelTimer]; } copy]
    } mutableCopy];
    [entries addObject:off];
    for (NSNumber *value in @[@10, @15, @20, @30, @45, @60]) {
        NSInteger count = value.integerValue;
        NSString *title = count == 60
            ? YTKACELocalized(@"1 hour")
            : [NSString stringWithFormat:@"%ld %@", (long)count,
               YTKACELocalized(@"minutes")];
        NSMutableDictionary *entry = [@{
            @"title": YTKACEPaddedTitle(title),
            @"selected": @(activeMinutes == count),
            @"handler": [^{ [weakSelf startForMinutes:count]; } copy]
        } mutableCopy];
        [entries addObject:entry];
    }
    NSMutableDictionary *endOfVideo = [@{
        @"title": YTKACEPaddedTitle(YTKACELocalized(@"End of video")),
        @"selected": @(self.endVideoID != nil),
        @"handler": [^{ [weakSelf startForEndOfVideo]; } copy]
    } mutableCopy];
    double left = [self videoTimeRemaining];
    if (left > 0.0) endOfVideo[@"subtitle"] = YTKACEClockText(left);
    [entries addObject:endOfVideo];
    [entries addObject:@{@"title": YTKACELocalized(@"Custom Sleep Timer"),
        @"handler": ^{ [weakSelf presentCustomTimer]; }}];
    BOOL quiet = [YTKACEPreferenceObject(YTNextSleepTimerQuietKey) boolValue];
    [entries addObject:@{@"title": YTKACELocalized(quiet ? @"Pause and Show Notice" : @"Pause Quietly"),
        @"handler": ^{ YTKACESetPreference(YTNextSleepTimerQuietKey, !quiet); }}];
    for (NSDictionary *entry in entries) {
        if ([entry[@"selected"] boolValue]) {
            YTKACESelectedRowTitle = entry[@"title"];
            break;
        }
    }
    return entries;
}

- (void)presentSleepTimer {
    YTKACEPresentNativeSheet(YTKACELocalized(@"Sleep Timer"), [self statusText],
                             self.button, [self optionEntries]);
}

@end

static IMP OriginalShouldShowSleepStatus;
static IMP OriginalSleepStatusText;
static IMP OriginalSubtitledLayout;

static void YTKACESubtitledRowLayout(UIView *receiver, SEL selector) {
    if (OriginalSubtitledLayout != NULL) {
        ((void (*)(id, SEL))OriginalSubtitledLayout)(receiver, selector);
    }
    UILabel *title = nil;
    UIImageView *check = nil;
    for (UIView *subview in receiver.subviews) {
        if (subview.tag == YTKACECheckmarkTag &&
            [subview isKindOfClass:UIImageView.class]) {
            check = (UIImageView *)subview;
        } else if ([subview isKindOfClass:UILabel.class] &&
                   [((UILabel *)subview).text containsString:YTKACEPadUnit()]) {
            title = (UILabel *)subview;
        }
    }
    if (title == nil) return;
    BOOL selected = YTKACESelectedRowTitle.length != 0 &&
        [title.text isEqualToString:YTKACESelectedRowTitle];
    if (check == nil) {
        if (!selected) return;
        UIImage *glyph = YTKACEYouTubeImage(@[@"yt_outline_check_24pt"],
                                            @"checkmark");
        check = [[UIImageView alloc] initWithImage:
            [glyph imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]];
        check.tag = YTKACECheckmarkTag;
        check.contentMode = UIViewContentModeScaleAspectFit;
        [receiver addSubview:check];
    }
    check.hidden = !selected;
    check.tintColor = title.textColor;
    CGFloat side = 24.0;
    check.frame = CGRectMake(CGRectGetWidth(receiver.bounds) - 16.0 - side,
                             (CGRectGetHeight(receiver.bounds) - side) / 2.0,
                             side, side);
}

static BOOL YTKACEShouldShowSleepStatus(id receiver, SEL selector) {
    YTKACESleepTimerCoordinator *coordinator =
        YTKACESleepTimerCoordinator.sharedCoordinator;
    coordinator.statusBarController = receiver;
    if ([coordinator isActive]) return YES;
    return OriginalShouldShowSleepStatus == NULL
        ? NO
        : ((BOOL (*)(id, SEL))OriginalShouldShowSleepStatus)(receiver, selector);
}

static id YTKACESleepStatusText(id receiver, SEL selector) {
    NSString *text = [YTKACESleepTimerCoordinator.sharedCoordinator statusText];
    if (text.length != 0) return text;
    return OriginalSleepStatusText == NULL
        ? nil
        : ((id (*)(id, SEL))OriginalSleepStatusText)(receiver, selector);
}

BOOL YTKACEInstallSleepTimerHooks(void) {
    NSString *boolTypes = [NSString stringWithFormat:@"%s@:", @encode(BOOL)];
    if (YTNextMethodMatches(@"YTSlimStatusBarControllerImpl", @"shouldShowSleepTimerActiveStatus",
            NO, boolTypes.UTF8String)) YTKACEInstallInstanceHook(@"YTSlimStatusBarControllerImpl",
                              @"shouldShowSleepTimerActiveStatus",
                              (IMP)YTKACEShouldShowSleepStatus,
                              &OriginalShouldShowSleepStatus);
    if (YTNextMethodMatches(@"YTWatchSleepTimerController", @"sleepTimerStatusText",
            NO, "@@:")) YTKACEInstallInstanceHook(@"YTWatchSleepTimerController",
                              @"sleepTimerStatusText",
                              (IMP)YTKACESleepStatusText,
                              &OriginalSleepStatusText);
    if (YTNextMethodMatches(@"YTSubtitledDialogActionButton", @"layoutSubviews",
            NO, "v@:")) YTKACEInstallInstanceHook(@"YTSubtitledDialogActionButton",
                              @"layoutSubviews",
                              (IMP)YTKACESubtitledRowLayout,
                              &OriginalSubtitledLayout);
    return YTKACERegisterOverlayConfigurator(@"sleeptimer",
        ^(UIView *overlay, UIStackView *stack) {
        YTKACESleepTimerCoordinator *coordinator =
            YTKACESleepTimerCoordinator.sharedCoordinator;
        coordinator.overlay = overlay;
        UIButton *button = YTKACEOverlayButton(
            stack,
            @"YTKACE Sleep Timer",
            @"moon.zzz",
            coordinator,
            @selector(presentSleepTimer)
        );
        UIImageSymbolConfiguration *configuration =
            [UIImageSymbolConfiguration configurationWithPointSize:21.0
                                                            weight:UIImageSymbolWeightMedium];
        UIImage *glyph = YTKACEYouTubeImage(@[
            @"yt_outline_experimental_sleep_timer_vd_theme_24",
            @"yt_outline_experimental_sleep_timer_black_24",
            @"yt_outline_sleep_timer_24pt",
            @"yt_outline_moon_24pt"
        ], @"moon.zzz");
        [button setImage:[[glyph imageByApplyingSymbolConfiguration:configuration]
            imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]
                forState:UIControlStateNormal];
        coordinator.button = button;
        button.hidden = !YTKACEFeatureEnabled(YTKACESleepTimerKey);
        [coordinator updateButton];
    });
}
