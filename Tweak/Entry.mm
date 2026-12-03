#import "Features/Playback/VideoBookmarks.h"
#import "YTKACE.h"
#import "Features/Downloads/SABRDownloader.h"
#import "Features/Downloads/BackupRestoreTransaction.h"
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

NSString * const YTKACEVersion = @YTKACE_VERSION_STRING;
NSString * const YTNextDisplayVersion = @"1.0 development";

static NSString *const YTNextRecoveryModuleID = @"settings.recovery";
static NSString *const YTNextOLEDModuleID = @"appearance.oled";
static NSString *const YTNextHapticsModuleID = @"interface.haptics";

static YTNextModuleRegistry *YTNextRegisterStartupModules(BOOL safeMode) {
    YTNextModuleRegistry *registry = YTNextStartModuleRegistry(safeMode);
    YTNextModule *recovery = [[YTNextModule alloc] initWithIdentifier:YTNextRecoveryModuleID
        initialize:^{ return YTKACEInstallSettingsEntryHooks(); }];
    recovery.safeModeAllowed = YES;
    [registry registerModule:recovery];
    YTNextModule *haptics = [[YTNextModule alloc] initWithIdentifier:YTNextHapticsModuleID
        initialize:^{ return YTKACEInstallHapticHooks(); }];
    haptics.preferenceKey = @"YTKACE.Preference.Module.HapticsEnabled";
    haptics.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    haptics.compatible = ^BOOL{
        return YTNextMethodMatches(@"UIImpactFeedbackGenerator", @"impactOccurred", NO, "v@:") ||
            YTNextMethodMatches(@"UISelectionFeedbackGenerator", @"selectionChanged", NO, "v@:");
    };
    [registry registerModule:haptics];
    YTNextModule *oled = [[YTNextModule alloc] initWithIdentifier:YTNextOLEDModuleID
        initialize:^{ return YTKACEInstallOLEDHooks(); }];
    oled.preferenceKey = @"YTKACE.Preference.Module.OLEDEnabled";
    oled.minimumOS = (NSOperatingSystemVersion){15, 0, 0};
    oled.compatible = ^BOOL{
        return NSClassFromString(@"YTColor") != Nil || NSClassFromString(@"YTCommonColorPalette") != Nil ||
            NSClassFromString(@"YTActionSheetDialogViewController") != Nil || NSClassFromString(@"YTAppViewController") != Nil;
    };
    [registry registerModule:oled];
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
    YTKACEInstallTranscriptHooks();
    YTNextInstallVideoBookmarks();
    YTKACEInstallSleepTimerHooks();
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
    YTKACEInstallNativeShareHooks();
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
        [registry initializeModule:YTNextHapticsModuleID];
        [registry initializeModule:YTNextOLEDModuleID];
        return;
    }
    YTKACEQueueStartupDownloadLogReset();
    YTKACEPerformStartupMaintenance();
    YTKACEScheduleFirstLaunch();
    YTKACEInstallModules(registry);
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
        if (!YTNextRestoreIsPending(workspace)) {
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
            BOOL restored = YTNextFinishPendingRestore(workspace, library,
                NSBundle.mainBundle.bundleIdentifier, allowQueuedRestore, &notice, &error);
            BOOL pending = YTNextRestoreIsPending(workspace);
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
