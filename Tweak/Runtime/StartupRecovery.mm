#import "StartupRecovery.h"
#import "StartupState.h"

#import <UIKit/UIKit.h>
#import <CoreFoundation/CoreFoundation.h>
#import <os/signpost.h>

static NSString *const YTNextLaunchStateVersion = @"version";
static NSURL *YTNextLaunchStateURL;
static YTNextStartupState YTNextLaunchState;
static BOOL YTNextIsSafeLaunch;
static BOOL YTNextLaunchStorageAvailable;
static NSString *YTNextRestoreStartupStatus = @"None";
static NSString *YTNextPreviousStartupStatus = @"No saved launch record";
static id YTNextActiveObserver;
static id YTNextBackgroundObserver;
static NSTimeInterval YTNextStartupStarted;
static NSNumber *YTNextStartupElapsed;
static BOOL YTNextReachedLifecycleCheckpoint;
static os_log_t YTNextStartupLog;
static os_signpost_id_t YTNextStartupSignpost;

static BOOL YTNextWriteLaunchState(YTNextStartupState state) {
    if (YTNextLaunchStateURL == nil) return NO;
    NSDictionary *record = @{
        YTNextLaunchStateVersion: @1,
        @"interrupted": @(state.interruptedLaunches),
        @"pending": @(state.pending),
        @"automatic": @(state.automaticSafeMode),
        @"manual": @(state.manualSafeMode)
    };
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:record
        format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
    return [data writeToURL:YTNextLaunchStateURL
                    options:NSDataWritingAtomic | NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication
                      error:nil];
}

static BOOL YTNextIsBoolean(id value) {
    return [value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

static YTNextStartupState YTNextReadLaunchState(void) {
    NSDictionary *record = [NSDictionary dictionaryWithContentsOfURL:YTNextLaunchStateURL];
    id count = record[@"interrupted"];
    id pending = record[@"pending"];
    id automatic = record[@"automatic"];
    id manual = record[@"manual"];
    if (![record[YTNextLaunchStateVersion] isEqual:@1] ||
        ![count isKindOfClass:NSNumber.class] || YTNextIsBoolean(count) ||
        [count unsignedIntegerValue] > YTNextInterruptedLaunchLimit ||
        ![count isEqual:@([count unsignedIntegerValue])] ||
        !YTNextIsBoolean(pending) || !YTNextIsBoolean(automatic) || !YTNextIsBoolean(manual)) {
        return {};
    }
    YTNextPreviousStartupStatus = [pending boolValue]
        ? @"Ended before the startup checkpoint" : @"Reached the startup checkpoint";
    return {(unsigned)[count unsignedIntegerValue], [pending boolValue] != NO,
            [automatic boolValue] != NO, [manual boolValue] != NO};
}

static void YTNextFinishStartup(void) {
    if (!YTNextReachedLifecycleCheckpoint || YTNextStartupElapsed == nil) return;
    if (YTNextActiveObserver != nil) {
        [NSNotificationCenter.defaultCenter removeObserver:YTNextActiveObserver];
        YTNextActiveObserver = nil;
    }
    if (YTNextBackgroundObserver != nil) {
        [NSNotificationCenter.defaultCenter removeObserver:YTNextBackgroundObserver];
        YTNextBackgroundObserver = nil;
    }
    if (!YTNextLaunchState.pending) return;
    YTNextStartupStateFinish(&YTNextLaunchState);
    YTNextLaunchStorageAvailable = YTNextWriteLaunchState(YTNextLaunchState);
}

static void YTNextReachLifecycleCheckpoint(void) {
    YTNextReachedLifecycleCheckpoint = YES;
    YTNextFinishStartup();
}

void YTNextMarkStartupWorkComplete(void) {
    // Keep launch-state transitions on the main queue, including when loaded by a worker.
    NSTimeInterval elapsed = MAX(0, NSProcessInfo.processInfo.systemUptime - YTNextStartupStarted);
    if (YTNextStartupSignpost != OS_SIGNPOST_ID_INVALID) {
        os_signpost_interval_end(YTNextStartupLog, YTNextStartupSignpost, "Enhancement startup");
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        if (YTNextStartupElapsed == nil) YTNextStartupElapsed = @(elapsed * 1000);
        YTNextFinishStartup();
    });
}

NSNumber *YTNextStartupWorkMilliseconds(void) {
    NSCAssert(NSThread.isMainThread, @"Launch diagnostics require the main thread");
    return YTNextStartupElapsed;
}

void YTNextBeginStartup(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        YTNextStartupStarted = NSProcessInfo.processInfo.systemUptime;
        YTNextStartupLog = os_log_create("org.ytnext", "Startup");
        YTNextStartupSignpost = OS_SIGNPOST_ID_INVALID;
        if (os_signpost_enabled(YTNextStartupLog)) {
            YTNextStartupSignpost = os_signpost_id_generate(YTNextStartupLog);
            os_signpost_interval_begin(YTNextStartupLog, YTNextStartupSignpost, "Enhancement startup");
        }
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *support = [files URLsForDirectory:NSApplicationSupportDirectory
                                       inDomains:NSUserDomainMask].firstObject;
        NSURL *folder = [support URLByAppendingPathComponent:@"YTNext" isDirectory:YES];
        if (folder != nil && [files createDirectoryAtURL:folder
                            withIntermediateDirectories:YES attributes:nil error:nil]) {
            [folder setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil];
            YTNextLaunchStateURL = [folder URLByAppendingPathComponent:@"launch-state.plist"];
            YTNextLaunchState = YTNextReadLaunchState();
        }
        YTNextStartupStateBegin(&YTNextLaunchState);
        YTNextIsSafeLaunch = YTNextStartupStateIsSafe(YTNextLaunchState);
        YTNextLaunchStorageAvailable = YTNextWriteLaunchState(YTNextLaunchState);
        YTNextActiveObserver = [NSNotificationCenter.defaultCenter
            addObserverForName:UIApplicationDidBecomeActiveNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *notification) {
                dispatch_async(dispatch_get_main_queue(), ^{ YTNextReachLifecycleCheckpoint(); });
            }];
        YTNextBackgroundObserver = [NSNotificationCenter.defaultCenter
            addObserverForName:UIApplicationDidEnterBackgroundNotification object:nil
            queue:NSOperationQueue.mainQueue usingBlock:^(__unused NSNotification *notification) {
                YTNextReachLifecycleCheckpoint();
            }];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
                YTNextReachLifecycleCheckpoint();
            }
        });
    });
}

void YTNextSetRestoreStartupState(BOOL blocked, BOOL finished) {
    NSCAssert(NSThread.isMainThread, @"Startup recovery updates require the main thread");
    YTNextRestoreStartupStatus = blocked ? @"Recovery required" : (finished ? @"Finished" : @"Pending or failed");
    if (blocked) YTNextIsSafeLaunch = YES;
}

BOOL YTNextStartupSafeMode(void) {
    return YTNextIsSafeLaunch;
}

BOOL YTNextNextLaunchSafeMode(void) {
    NSCAssert(NSThread.isMainThread, @"Launch settings require the main thread");
    return YTNextStartupStateIsSafe(YTNextLaunchState);
}

BOOL YTNextSetNextLaunchSafeMode(BOOL enabled) {
    NSCAssert(NSThread.isMainThread, @"Launch settings require the main thread");
    YTNextStartupState updated = YTNextLaunchState;
    YTNextStartupStateSetManualMode(&updated, enabled);
    YTNextLaunchStorageAvailable = YTNextWriteLaunchState(updated);
    if (YTNextLaunchStorageAvailable) YTNextLaunchState = updated;
    return YTNextLaunchStorageAvailable;
}

NSString *YTNextPreviousLaunchStatus(void) {
    return YTNextPreviousStartupStatus;
}

NSString *YTNextStartupReport(void) {
    NSCAssert(NSThread.isMainThread, @"Launch diagnostics require the main thread");
    return [NSString stringWithFormat:
        @"YTNext launch report\nSchema: 1\nSafe mode: %@\nNext launch safe mode: %@\n"
         @"Previous launch: %@\nInterrupted startups: %u\nStorage available: %@\nRestore: %@\nStartup work: %@",
        YTNextIsSafeLaunch ? @"yes" : @"no",
        YTNextNextLaunchSafeMode() ? @"yes" : @"no",
        YTNextPreviousLaunchStatus(),
        YTNextLaunchState.interruptedLaunches,
        YTNextLaunchStorageAvailable ? @"yes" : @"no", YTNextRestoreStartupStatus,
        YTNextStartupElapsed == nil ? @"pending" : [NSString stringWithFormat:@"%.2f ms",
            YTNextStartupElapsed.doubleValue]];
}
