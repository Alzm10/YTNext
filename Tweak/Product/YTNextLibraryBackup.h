#import <Foundation/Foundation.h>
#import "YTNextBookmarkStore.h"

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT const NSUInteger YTNextMaximumLibraryBackupBytes;

@interface YTNextLibraryBackup : NSObject
@property(nonatomic, readonly, copy) NSData *bookmarkData;
@property(nonatomic, readonly) NSUInteger bookmarkCount;
@property(nonatomic, readonly, copy) NSDictionary *organization;
+ (nullable NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization
    error:(NSError **)error;
+ (nullable instancetype)inspectData:(NSData *)data error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end
FOUNDATION_EXPORT BOOL YTNextLibraryRestorePending(YTNextBookmarkStore *_Nullable store);
FOUNDATION_EXPORT BOOL YTNextRecoverLibraryRestore(YTNextBookmarkStore *store, NSUserDefaults *defaults, NSError **error);
FOUNDATION_EXPORT NSDictionary<NSString *, NSNumber *> *_Nullable YTNextRestoreLibrarySections(
    YTNextLibraryBackup *backup, YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization,
    NSProgress *_Nullable progress, NSError **error);

NS_ASSUME_NONNULL_END
