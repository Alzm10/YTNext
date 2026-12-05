#import <Foundation/Foundation.h>
#import "YTNextViewingProfile.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextHomeFiltersKey;
FOUNDATION_EXPORT NSString *_Nullable YTNextChannelIdentifier(NSString *value);
FOUNDATION_EXPORT NSDictionary *YTNextHomeFilterConfiguration(void);
FOUNDATION_EXPORT YTNextViewingProfile *_Nullable YTNextHomeFilterProfile(NSDictionary *configuration);
FOUNDATION_EXPORT BOOL YTNextValidateHomeFilters(NSDictionary *configuration, NSError **error);
FOUNDATION_EXPORT const NSUInteger YTNextMaximumHomeRuleArchiveBytes;
FOUNDATION_EXPORT NSData *_Nullable YTNextExportHomeRules(NSDictionary *configuration);
FOUNDATION_EXPORT NSDictionary *_Nullable YTNextImportHomeRules(NSData *_Nullable data, NSDictionary *configuration);
FOUNDATION_EXPORT NSArray *_Nullable YTNextApplyHomeFilters(id receiver, NSArray *_Nullable sections);
FOUNDATION_EXPORT NSUInteger YTNextLastHomeFilterCount(void);
FOUNDATION_EXPORT void YTNextResetHomeFilterCount(void);
FOUNDATION_EXPORT BOOL YTNextHomeFiltersTemporarilyRevealed(void);
FOUNDATION_EXPORT NSString *_Nullable YTNextHomeMutedTopic(void);
FOUNDATION_EXPORT NSString *_Nullable YTNextHomeMutedTopicWithRemaining(NSTimeInterval *_Nullable seconds);
FOUNDATION_EXPORT BOOL YTNextSetHomeMutedTopic(NSString *_Nullable phrase, NSTimeInterval seconds);
FOUNDATION_EXPORT void YTNextSetHomeFiltersTemporarilyRevealed(BOOL reveal);

// Exposed to owned fixtures so they can exercise the same typed renderer adapter as the app.
@interface YTNextHomeFilterPolicy : NSObject
- (nullable instancetype)initWithConfiguration:(NSDictionary *)configuration error:(NSError **)error;
- (nullable instancetype)initWithConfiguration:(NSDictionary *)configuration
    viewingProfile:(nullable YTNextViewingProfile *)viewingProfile error:(NSError **)error;
- (nullable instancetype)initWithConfiguration:(NSDictionary *)configuration
    viewingProfile:(nullable YTNextViewingProfile *)viewingProfile temporaryTopic:(nullable NSString *)topic error:(NSError **)error;
- (NSArray *)filterSections:(NSArray *)sections browseID:(nullable NSString *)browseID
                    removed:(NSUInteger *_Nullable)removed;
- (YTNextContentDecision)decisionForTitle:(nullable NSString *)title channel:(nullable NSString *)channel;
- (YTNextContentDecision)decisionForTitle:(nullable NSString *)title channel:(nullable NSString *)channel
    durationSeconds:(NSUInteger)duration;
- (instancetype)init NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
