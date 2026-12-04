#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT void YTNextBeginStartup(void);
FOUNDATION_EXPORT void YTNextMarkStartupWorkComplete(void);
FOUNDATION_EXPORT NSNumber * _Nullable YTNextStartupWorkMilliseconds(void);
FOUNDATION_EXPORT BOOL YTNextStartupSafeMode(void);
FOUNDATION_EXPORT void YTNextSetRestoreStartupState(BOOL blocked, BOOL finished);
FOUNDATION_EXPORT BOOL YTNextNextLaunchSafeMode(void);
FOUNDATION_EXPORT BOOL YTNextSetNextLaunchSafeMode(BOOL enabled);
FOUNDATION_EXPORT NSString *YTNextPreviousLaunchStatus(void);
FOUNDATION_EXPORT NSString *YTNextStartupReport(void);

NS_ASSUME_NONNULL_END
