#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, YTNextStudyKindFilter) {
    YTNextStudyAnyKind,
    YTNextStudyTranscripts,
    YTNextStudyInsights,
};

@interface YTNextStudyLibrary : NSObject
- (instancetype)initWithFileURL:(NSURL *)url;
- (instancetype)initWithFileURL:(NSURL *)url restoreJournalURL:(nullable NSURL *)journalURL NS_DESIGNATED_INITIALIZER;
- (nullable NSArray<NSDictionary *> *)recordsWithError:(NSError **)error;
- (BOOL)saveKind:(NSString *)kind mediaID:(NSString *)mediaID title:(NSString *)title rows:(NSArray *)rows error:(NSError **)error;
- (BOOL)renameRecord:(NSString *)identifier title:(NSString *)title error:(NSError **)error;
- (BOOL)removeRecord:(NSString *)identifier error:(NSError **)error;
- (BOOL)removeAllRecordsWithError:(NSError **)error;
- (nullable NSData *)backupDataWithError:(NSError **)error;
// For use by the coordinated restore journal, which already holds the study store lock.
- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextDecodeStudyBackup(NSData *data, NSError **error);
FOUNDATION_EXPORT NSData *_Nullable YTNextMergeStudyBackup(NSArray<NSDictionary *> *original,
    NSArray<NSDictionary *> *incoming, NSUInteger *imported, NSError **error);

FOUNDATION_EXPORT YTNextStudyLibrary *_Nullable YTNextLocalStudyLibrary(void);
FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextFindStudyRecords(
    NSArray<NSDictionary *> *records, NSString *query, YTNextStudyKindFilter filter, NSProgress *_Nullable progress);

FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextFindStudyCues(
    NSArray<NSDictionary *> *cues, NSString *query, NSProgress *_Nullable progress);

FOUNDATION_EXPORT NSArray<NSArray<NSDictionary *> *> *_Nullable YTNextCompareStudyCues(
    NSArray<NSDictionary *> *first, NSArray<NSDictionary *> *second, NSString *query, NSProgress *_Nullable progress);

// Each result preserves its source record and contains at most 50 matching caption cues.
FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextSearchSavedCaptionEvidence(
    NSArray<NSDictionary *> *records, NSString *query, NSProgress *_Nullable progress);
NS_ASSUME_NONNULL_END
