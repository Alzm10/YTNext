#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextViewingHistoryEnabledKey;
FOUNDATION_EXPORT NSString *const YTNextViewingHistoryRetentionKey;
FOUNDATION_EXPORT NSUInteger YTNextViewingHistoryRetentionDays(NSUserDefaults *defaults);

// History stores one timestamp per played item. IDs are relative to the catalog, never absolute paths.
@interface YTNextViewingHistory : NSObject
@property(nonatomic, readonly, copy) NSURL *fileURL;
- (instancetype)initWithFileURL:(NSURL *)url defaults:(NSUserDefaults *)defaults NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (nullable NSDictionary<NSString *, NSNumber *> *)recentItemsAtDate:(NSDate *)date;
- (void)setRecordingEnabled:(BOOL)enabled;
- (BOOL)recordLocalItem:(NSString *)identifier atDate:(NSDate *)date;
- (BOOL)clearHistory;
@end

FOUNDATION_EXPORT YTNextViewingHistory * _Nullable YTNextLocalViewingHistory(void);
FOUNDATION_EXPORT NSString * _Nullable YTNextHistoryMediaIdentifier(NSURL *file, NSURL *downloads);

NS_ASSUME_NONNULL_END
