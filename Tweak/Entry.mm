#import "Features/Playback/VideoBookmarks.h"
#import "YTKACE.h"
#import "Features/Downloads/SABRDownloader.h"
#import "Features/Downloads/BackupRestoreTransaction.h"
#import "Product/YTNextLibraryBackup.h"
#import "Features/Downloads/DownloadLog.h"
#import "Features/SponsorBlock/DeArrow.h"
#import "Runtime/Preferences.h"
#import "Runtime/StartupRecovery.h"
#import "Runtime/Localization.h"
#import "Runtime/ModuleRegistry.h"
#import "UI/Notice.h"

#import <UIKit/UIKit.h>

#ifndef YTKACE_COMBINED_SABR
#define YTKACE_COMBINED_SABR 0
#endif
#ifndef YTNEXT_SOURCE_REVISION
#define YTNEXT_SOURCE_REVISION "unrecorded"
#endif

NSString * const YTKACEVersion = @YTKACE_VERSION_STRING;
NSString * const YTNextDisplayVersion = @"2.0 Ultimate Edition Preview";
NSString * const YTNextSourceRevision = @YTNEXT_SOURCE_REVISION;

static NSString *const YTNextRecoveryModuleID = @"settings.recovery";
static NSString *const YTNextOLEDModuleID = @"appearance.oled";
static NSString *const YTNextHapticsModuleID = @"interface.haptics";
static NSString *const YTNextTranscriptModuleID = @"player.transcript";
static NSString *const YTNextBookmarksModuleID = @"player.bookmarks";
static NSString *const YTNextSleepTimerModuleID = @"player.sleep-timer";
static NSString *const YTNextNativeShareModuleID = @"interface.native-share";

static YTNextMethodRequirement *YTNextHookRequirement(NSString *className, NSString *selector,
                                                     NSString *types) {
    return [[YTNextMethodRequirement alloc] initWithClassName:className selector:selector
        classMethod:NO types:types];
}

static YTNextModuleRegistry *YTNextRegisterStartupModules(BOOL safeMode) {
    YTNextModuleRegistry *registry = YTNextStartModuleRegistry(safeMode);
    YTNextModule *recovery = [[YTNextModule alloc] initWithIdentifier:YTNextRecoveryModuleID
        initialize:^{ return YTKACEInstallSettingsEntryHooks(); }];
    recovery.displayName = @"Settings Recovery";
    recovery.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    recovery.deferredCapabilities = @[@"settings-entry-or-safe-mode-fallback"];
    recovery.safeModeAllowed = YES;
    [registry registerModule:recovery];
    YTNextModule *haptics = [[YTNextModule alloc] initWithIdentifier:YTNextHapticsModuleID
        initialize:^{ return YTKACEInstallHapticHooks(); }];
    haptics.displayName = @"Haptics Module";
    haptics.preferenceKey = @"YTKACE.Preference.Module.HapticsEnabled";
    haptics.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    haptics.requiredMethods = @{@"feedback-generator": @[
        YTNextHookRequirement(@"UIImpactFeedbackGenerator", @"impactOccurred", @"v@:"),
        YTNextHookRequirement(@"UISelectionFeedbackGenerator", @"selectionChanged", @"v@:")
    ]};
    [registry registerModule:haptics];
    YTNextModule *oled = [[YTNextModule alloc] initWithIdentifier:YTNextOLEDModuleID
        initialize:^{ return YTKACEInstallOLEDHooks(); }];
    oled.displayName = @"OLED Module";
    oled.preferenceKey = @"YTKACE.Preference.Module.OLEDEnabled";
    oled.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    oled.deferredCapabilities = @[@"color-or-controller-hook"];
    oled.compatible = ^BOOL{
        return NSClassFromString(@"YTColor") != Nil || NSClassFromString(@"YTCommonColorPalette") != Nil ||
            NSClassFromString(@"YTActionSheetDialogViewController") != Nil || NSClassFromString(@"YTAppViewController") != Nil;
    };
    [registry registerModule:oled];
    YTNextModule *transcript = [[YTNextModule alloc] initWithIdentifier:YTNextTranscriptModuleID
        initialize:^{ return YTKACEInstallTranscriptHooks(); }];
    transcript.registrationOnly = YES;
    transcript.displayName = @"Transcript";
    transcript.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    transcript.preferenceKey = @"YTKACE.Preference.Module.TranscriptEnabled";
    transcript.deferredCapabilities = @[@"active-video", @"caption-track", @"timestamp-seek"];
    [registry registerModule:transcript];
    YTNextModule *bookmarks = [[YTNextModule alloc] initWithIdentifier:YTNextBookmarksModuleID
        initialize:^{ return YTNextInstallVideoBookmarks(); }];
    bookmarks.registrationOnly = YES;
    bookmarks.displayName = @"Timestamp Bookmarks";
    bookmarks.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    bookmarks.preferenceKey = @"YTKACE.Preference.Module.BookmarksEnabled";
    bookmarks.deferredCapabilities = @[@"active-video", @"playback-position", @"timestamp-seek"];
    [registry registerModule:bookmarks];
    YTNextModule *sleepTimer = [[YTNextModule alloc] initWithIdentifier:YTNextSleepTimerModuleID
        initialize:^{ return YTKACEInstallSleepTimerHooks(); }];
    sleepTimer.registrationOnly = YES;
    sleepTimer.displayName = @"Sleep Timer";
    sleepTimer.version = @"2";
    sleepTimer.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    sleepTimer.preferenceKey = @"YTKACE.Preference.Module.SleepTimerEnabled";
    sleepTimer.deferredCapabilities = @[@"overlay", @"active-video", @"timeline", @"pause-playback"];
    [registry registerModule:sleepTimer];
    YTNextModule *nativeShare = [[YTNextModule alloc] initWithIdentifier:YTNextNativeShareModuleID
        initialize:^{ return YTKACEInstallNativeShareHooks(); }];
    nativeShare.displayName = @"Native Share";
    nativeShare.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    nativeShare.preferenceKey = @"YTKACE.Preference.Module.NativeShareEnabled";
    nativeShare.deferredCapabilities = @[@"share-sheet-presentation"];
    nativeShare.compatible = ^BOOL {
        return NSClassFromString(@"ELMPBShowActionSheetCommand") != Nil ||
            NSClassFromString(@"YTShareEntityEndpointCommandHandlerImpl") != Nil ||
            NSClassFromString(@"YTShareEntityEndpointCommandHandler") != Nil;
    };
    [registry registerModule:nativeShare];
    return registry;
}

static void YTKACEInstallModules(YTNextModuleRegistry *registry) {
    YTKACEInstallSideloadCompatibilityHooks();
    YTKACEInstallCastCompatibilityHooks();
    YTKACEInstallAdsHooks();
    YTKACEInstallPromoHooks();
    YTKACEInstallSponsorBlockHooks();
    YTKACEInstallDeArrow();
    [registry initializeModule:YTNextOLEDModuleID];
    YTKACEInstallStartupHooks();
    YTKACEInstallPremiumLogoHooks();
    YTKACEInstallBackgroundPlaybackHooks();
    YTKACEInstallSpeedHooks();
    YTKACEInstallLoopHooks();
    YTKACEInstallQualityButtonHooks();
    YTKACEInstallFullscreenHooks();
    YTKACEInstallPreviousNextSeekHooks();
    YTKACEInstallSponsorMenu();
    YTKACEInstallLinkCleaningHooks();
    [registry initializeModule:YTNextHapticsModuleID];
    YTKACEInstallAutoplayHooks();
    YTKACEInstallCaptionHooks();
    YTKACEInstallAirPlayCaptionHooks();
    [registry initializeModule:YTNextTranscriptModuleID];
    [registry initializeModule:YTNextBookmarksModuleID];
    [registry initializeModule:YTNextSleepTimerModuleID];
    YTKACEInstallPiPHooks();
    YTKACEInstallPlaybackFixHooks();
    YTKACEInstallDownloadHooks();
    YTKACESABRRestoreSeed();
    YTKACERestorePlayerRequest();
    YTKACEInstallPlaylistDownloaderHooks();
    YTKACEInstallFeedDownloadHooks();
    YTKACEInstallQueueHooks();
    YTKACEInstallGlobalDownloadMiniPlayer();
    YTKACEInstallDoubleTapHooks();
    YTKACEInstallVideoZoomHooks();
    YTKACEInstallShortsLimitHooks();
    YTKACEInstallShortsStartupHooks();
    YTKACEInstallShortsPinchHooks();
    YTKACEInstallShortsPiPHooks();
    YTKACEInstallProgressBarHooks();
    YTKACEInstallStreamingHooks();
    YTKACEInstallHLSPlaybackHooks();
    YTKACEInstallShortsHooks();
    YTKACEInstallShortsFeedFilterHooks();
    YTKACEInstallTabBarHooks();
    YTKACEInstallDuoTabBarHooks();
    YTKACEInstallDuoDeskPlayerHooks();
    YTKACEInstallDuoStatusBarHooks();
    YTKACEInstallNavigationBehaviorHooks();
    YTKACEInstallPlayerGestureHooks();
    YTKACEInstallOverlayVisibilityHooks();
    YTKACEInstallContentVisibilityHooks();
    YTKACEInstallNavigationVisibilityHooks();
    YTKACEInstallMiscellaneousHooks();
    YTKACEInstallCopyCommentHooks();
    YTKACEInstallProfilePictureHooks();
    YTKACEInstallPostImageSaverHooks();
    [registry initializeModule:YTNextNativeShareModuleID];
    YTKACEInstallReturnDislikeHooks();
    [registry initializeModule:YTNextRecoveryModuleID];
    YTKACEInstallNativeSettingsHooks();
}

static void YTNextCompleteStartup(void) {
    YTKACERegisterDefaults();
    BOOL safeMode = YTNextStartupSafeMode();
    YTNextModuleRegistry *registry = YTNextRegisterStartupModules(safeMode);
    if (safeMode) {
        [registry initializeModule:YTNextRecoveryModuleID];
        for (NSString *identifier in @[YTNextHapticsModuleID, YTNextOLEDModuleID,
            YTNextTranscriptModuleID, YTNextBookmarksModuleID, YTNextSleepTimerModuleID, YTNextNativeShareModuleID]) {
            [registry initializeModule:identifier];
        }
    } else {
        YTKACEQueueStartupDownloadLogReset();
        YTKACEPerformStartupMaintenance();
        YTKACEScheduleFirstLaunch();
        YTKACEInstallModules(registry);
    }
    YTNextMarkStartupWorkComplete();
}

static void YTNextShowRestoreNotice(NSString *message) {
    if (message.length == 0) return;
    if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
        YTKACEShowNotice(YTKACELocalized(message));
        return;
    }
    __block id observer;
    observer = [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification
        object:nil queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *notification) {
            [NSNotificationCenter.defaultCenter removeObserver:observer];
            observer = nil;
            YTKACEShowNotice(YTKACELocalized(message));
        }];
}

__attribute__((constructor))
static void YTKACEEntryPoint(void) {
    @autoreleasepool {
        YTNextBeginStartup();
        NSURL *workspace = YTNextRestoreWorkspace();
        YTNextBookmarkStore *bookmarkStore = YTNextLocalBookmarkStore();
        BOOL libraryPending = YTNextLibraryRestorePending(bookmarkStore);
        BOOL mediaPending = YTNextRestoreIsPending(workspace);
        if (!mediaPending && !libraryPending) {
            YTNextCompleteStartup();
            return;
        }

        // Resolve a prior transaction before starting modules that use the library.
        BOOL allowQueuedRestore = !YTNextStartupSafeMode();
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSString *notice = nil;
            NSError *error = nil;
            NSURL *library = [YTKACEStorageRootURL() URLByAppendingPathComponent:@"Downloads"
                                                                    isDirectory:YES];
            BOOL libraryRestored = !libraryPending || YTNextRecoverLibraryRestore(bookmarkStore,
                NSUserDefaults.standardUserDefaults, &error);
            BOOL restored = libraryRestored && (!mediaPending || YTNextFinishPendingRestore(workspace, library,
                NSBundle.mainBundle.bundleIdentifier, allowQueuedRestore, &notice, &error));
            if (libraryRestored && libraryPending && notice == nil) {
                notice = @"An interrupted library restore was rolled back.";
            }
            BOOL pending = YTNextRestoreIsPending(workspace) || YTNextLibraryRestorePending(bookmarkStore);
            dispatch_async(dispatch_get_main_queue(), ^{
                BOOL blocked = !restored && pending;
                YTNextSetRestoreStartupState(blocked, restored && !pending);
                YTNextCompleteStartup();
                if (blocked) {
                    YTNextShowRestoreNotice(@"Restore recovery needs attention. Reopen the app to retry.");
                } else {
                    YTNextShowRestoreNotice(notice ?: error.localizedDescription);
                }
            });
        });
    }
}
