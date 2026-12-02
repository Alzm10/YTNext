#import <Foundation/Foundation.h>

// Uses a private workspace on the same volume as the live library.
FOUNDATION_EXPORT NSURL *YTNextRestoreWorkspace(void);
FOUNDATION_EXPORT BOOL YTNextRestoreIsPending(NSURL *workspace);
FOUNDATION_EXPORT BOOL YTNextQueueRestore(NSURL *workspace, BOOL hasSettings, BOOL hasMedia,
                                         NSError **error);
FOUNDATION_EXPORT BOOL YTNextFinishPendingRestore(NSURL *workspace, NSURL *library,
    NSString *preferencesDomain, BOOL allowQueuedRestore, NSString **notice, NSError **error);
