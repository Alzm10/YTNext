#import <Foundation/Foundation.h>
#import "YTNextTranscriptProcessing.h"

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, YTNextIntelligenceOperation) {
    YTNextIntelligenceSummary, YTNextIntelligenceDetailedSummary, YTNextIntelligenceTakeaways,
    YTNextIntelligenceQuestion, YTNextIntelligenceKeyMoments, YTNextIntelligenceChapters,
    YTNextIntelligenceStudyNotes, YTNextIntelligenceFlashcards, YTNextIntelligenceQuiz,
    YTNextIntelligenceActions, YTNextIntelligenceTranslation,
};

typedef NS_ENUM(NSInteger, YTNextIntelligenceFailure) {
    YTNextIntelligenceInvalidRequest = 1, YTNextIntelligenceConsentRequired,
    YTNextIntelligenceInvalidResponse, YTNextIntelligenceCancelled, YTNextIntelligenceTimeout,
    YTNextIntelligenceRateLimited, YTNextIntelligenceUnauthorized, YTNextIntelligenceUnavailable,
    YTNextIntelligenceBudgetReached,
};

FOUNDATION_EXPORT NSString *const YTNextIntelligenceErrorDomain;
FOUNDATION_EXPORT NSString *const YTNextOpenAIModel;
FOUNDATION_EXPORT NSURL *YTNextOpenAIEndpoint(void);
FOUNDATION_EXPORT NSString *YTNextIntelligenceOperationName(YTNextIntelligenceOperation operation);
FOUNDATION_EXPORT NSIndexSet *YTNextOpenAICapabilities(void);
FOUNDATION_EXPORT NSError *YTNextIntelligenceError(YTNextIntelligenceFailure code);

@interface YTNextIntelligenceRequest : NSObject
@property(nonatomic, readonly) YTNextIntelligenceOperation operation;
@property(nonatomic, readonly, copy) NSString *preview;
@property(nonatomic, readonly, copy) NSDictionary<NSString *, NSDictionary *> *sourceCues;
@property(nonatomic, readonly) NSUInteger nextIndex;
@property(nonatomic, readonly) BOOL hasMore;
@property(nonatomic, readonly, copy) NSArray<NSDictionary *> *documents;
+ (nullable instancetype)requestWithCues:(NSArray *)cues startIndex:(NSUInteger)start
    operation:(YTNextIntelligenceOperation)operation detail:(nullable NSString *)detail;
+ (nullable instancetype)requestWithSavedTranscripts:(NSArray<NSDictionary *> *)records
    operation:(YTNextIntelligenceOperation)operation detail:(nullable NSString *)detail;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextIntelligenceResponse : NSObject
@property(nonatomic, readonly) BOOL answerable;
// Entries contain text and sourceCues. Each source is copied from the original request.
@property(nonatomic, readonly, copy) NSArray<NSDictionary *> *sections;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT YTNextIntelligenceResponse *_Nullable YTNextValidateIntelligenceResponse(
    YTNextIntelligenceRequest *request, NSData *json);
FOUNDATION_EXPORT YTNextIntelligenceResponse *_Nullable YTNextDecodeOpenAIResponse(
    YTNextIntelligenceRequest *request, NSData *envelope);

@protocol YTNextIntelligenceProvider <NSObject>
@property(nonatomic, readonly) NSURL *endpoint;
@property(nonatomic, readonly) NSString *model;
@property(nonatomic, readonly) NSIndexSet *capabilities;
- (nullable YTNextTranscriptConsent *)confirmRequest:(YTNextIntelligenceRequest *)request;
- (NSProgress *)runRequest:(YTNextIntelligenceRequest *)request consent:(nullable YTNextTranscriptConsent *)consent
    credential:(NSString *)credential completion:(void (^)(YTNextIntelligenceResponse *_Nullable, NSError *_Nullable))completion;
@end

@protocol YTNextIntelligenceUsageBudget <NSObject>
@property(nonatomic, readonly) NSUInteger requestLimit;
@property(nonatomic, readonly) NSUInteger requestsRemaining;
@property(nonatomic, readonly) NSUInteger responseTokenLimit;
- (BOOL)setSessionRequestLimit:(NSUInteger)limit;
@end

@interface YTNextOpenAIProvider : NSObject <YTNextIntelligenceProvider, YTNextIntelligenceUsageBudget>
+ (instancetype)sharedProvider;
@end

NS_ASSUME_NONNULL_END
