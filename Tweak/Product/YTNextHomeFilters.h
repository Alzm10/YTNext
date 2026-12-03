#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextHomeFiltersKey;
FOUNDATION_EXPORT NSString *_Nullable YTNextChannelIdentifier(NSString *value);
FOUNDATION_EXPORT NSDictionary *YTNextHomeFilterConfiguration(void);
FOUNDATION_EXPORT BOOL YTNextValidateHomeFilters(NSDictionary *configuration, NSError **error);
FOUNDATION_EXPORT NSArray *_Nullable YTNextApplyHomeFilters(id receiver, NSArray *_Nullable sections);
FOUNDATION_EXPORT NSUInteger YTNextLastHomeFilterCount(void);
FOUNDATION_EXPORT void YTNextResetHomeFilterCount(void);

// Exposed to owned fixtures so they can exercise the same typed renderer adapter as the app.
@interface YTNextHomeFilterPolicy : NSObject
- (nullable instancetype)initWithConfiguration:(NSDictionary *)configuration error:(NSError **)error;
- (NSArray *)filterSections:(NSArray *)sections browseID:(nullable NSString *)browseID
                    removed:(NSUInteger *_Nullable)removed;
- (instancetype)init NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
