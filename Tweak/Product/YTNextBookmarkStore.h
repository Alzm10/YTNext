#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface YTNextBookmark : NSObject
@property (nonatomic, readonly) NSUUID *identifier;
@property (nonatomic, readonly, copy) NSString *mediaKey;
@property (nonatomic, readonly, copy) NSString *title;
@property (nonatomic, readonly, copy) NSString *note;
@property (nonatomic, readonly) uint64_t milliseconds;

+ (nullable instancetype)bookmarkForMediaKey:(NSString *)mediaKey title:(NSString *)title
    note:(NSString *)note milliseconds:(uint64_t)milliseconds;
- (nullable instancetype)bookmarkByUpdatingTitle:(NSString *)title note:(NSString *)note;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextBookmarkMergePlan : NSObject
@property(nonatomic, readonly, copy) NSData *snapshot;
@property(nonatomic, readonly, copy) NSDictionary<NSString *, NSString *> *destinationIdentifiers;
@property(nonatomic, readonly, copy) NSDictionary<NSString *, NSNumber *> *counts;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT YTNextBookmarkMergePlan *_Nullable YTNextPlanBookmarkMerge(
    NSData *current, NSData *incoming, BOOL addNew, NSError **error);

// Methods perform a synchronous local read or atomic write. UI callers can use a worker queue.
@interface YTNextBookmarkStore : NSObject
@property(nonatomic, readonly, copy) NSURL *restoreJournalURL;
- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error;
- (instancetype)initWithFileURL:(NSURL *)fileURL NS_DESIGNATED_INITIALIZER;
- (BOOL)saveBookmark:(YTNextBookmark *)bookmark error:(NSError **)error;
- (BOOL)updateBookmark:(YTNextBookmark *)bookmark error:(NSError **)error;
- (nullable NSData *)backupDataWithError:(NSError **)error;
- (nullable NSDictionary<NSString *, NSNumber *> *)mergeBackupFromURL:(NSURL *)fileURL error:(NSError **)error;
- (nullable NSDictionary<NSString *, NSNumber *> *)mergeBackupData:(NSData *)data error:(NSError **)error;
- (BOOL)removeBookmark:(NSUUID *)identifier error:(NSError **)error;
- (nullable NSArray<YTNextBookmark *> *)search:(NSString *)query
                                      mediaKey:(nullable NSString *)mediaKey error:(NSError **)error;
- (nullable NSDictionary<NSString *, NSNumber *> *)redactedSummaryWithError:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT YTNextBookmarkStore *_Nullable YTNextLocalBookmarkStore(void);
FOUNDATION_EXPORT NSNumber *_Nullable YTNextBookmarkBackupCount(NSData *data, NSError **error);

NS_ASSUME_NONNULL_END
