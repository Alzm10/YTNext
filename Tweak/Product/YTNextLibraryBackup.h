#import <Foundation/Foundation.h>
#import "YTNextBookmarkStore.h"
#import "YTNextStudyLibrary.h"

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT const NSUInteger YTNextMaximumLibraryBackupBytes;
FOUNDATION_EXPORT NSData *_Nullable YTNextReadLibraryBackupDocument(NSURL *url, NSError **error);

@interface YTNextLibraryBackup : NSObject
@property(nonatomic, readonly, copy) NSData *bookmarkData;
@property(nonatomic, readonly) NSUInteger bookmarkCount;
@property(nonatomic, readonly, copy) NSDictionary *organization;
@property(nonatomic, readonly, copy, nullable) NSArray<NSDictionary *> *studyRecords;
+ (nullable NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization
    error:(NSError **)error;
+ (nullable NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization
    studyData:(nullable NSData *)studyData error:(NSError **)error;
+ (nullable instancetype)inspectData:(NSData *)data error:(NSError **)error;
+ (nullable instancetype)inspectFileAtURL:(NSURL *)url error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end
@interface YTNextLibraryRestorePreview : NSObject
@property(nonatomic, readonly, copy) NSDictionary<NSString *, NSNumber *> *counts;
- (nullable NSDictionary<NSString *, NSNumber *> *)applyWithProgress:(nullable NSProgress *)progress error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT YTNextLibraryRestorePreview *_Nullable YTNextPreviewLibraryRestore(
    YTNextLibraryBackup *backup, YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization,
    YTNextStudyLibrary *_Nullable study, NSProgress *_Nullable progress, NSError **error);

FOUNDATION_EXPORT BOOL YTNextLibraryRestorePending(YTNextBookmarkStore *_Nullable store);
FOUNDATION_EXPORT BOOL YTNextRecoverLibraryRestore(YTNextBookmarkStore *store, NSUserDefaults *defaults, NSError **error);
FOUNDATION_EXPORT BOOL YTNextRecoverLibraryRestoreWithStudy(YTNextBookmarkStore *store, NSUserDefaults *defaults,
    YTNextStudyLibrary *_Nullable study, NSError **error);
FOUNDATION_EXPORT NSData *_Nullable YTNextExportLibraryBackup(YTNextBookmarkStore *store, NSUserDefaults *defaults,
    YTNextStudyLibrary *_Nullable study, NSError **error);
FOUNDATION_EXPORT NSDictionary<NSString *, NSNumber *> *_Nullable YTNextRestoreLibrarySections(
    YTNextLibraryBackup *backup, YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization,
    NSProgress *_Nullable progress, NSError **error);

FOUNDATION_EXPORT NSDictionary<NSString *, NSNumber *> *_Nullable YTNextRestoreLibrarySectionsWithStudy(
    YTNextLibraryBackup *backup, YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization,
    YTNextStudyLibrary *_Nullable study, NSProgress *_Nullable progress, NSError **error);

NS_ASSUME_NONNULL_END
