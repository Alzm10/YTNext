#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Owns a lazily built index for a single settings search. Use on the UI thread.
@interface YTNextSettingsSearchSession : NSObject
- (instancetype)initWithRecords:(NSArray<NSDictionary *> *(^)(void))records;
- (NSArray<NSDictionary *> *)matchesForQuery:(NSString *)query;
- (void)invalidate;
- (instancetype)init NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
