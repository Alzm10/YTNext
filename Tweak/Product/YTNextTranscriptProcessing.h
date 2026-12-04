#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, YTNextTranscriptOperation) {
    YTNextTranscriptSummary,
    YTNextTranscriptStudyGuide
};

@interface YTNextTranscriptProvider : NSObject
@property (nonatomic, readonly) NSUUID *identifier;
@property (nonatomic, readonly, nullable) NSURL *endpoint;

- (nullable instancetype)initWithIdentifier:(NSUUID *)identifier
                                    endpoint:(nullable NSURL *)endpoint;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextTranscriptRequest : NSObject
- (nullable instancetype)initWithSelectedText:(NSString *)text
                                    operation:(YTNextTranscriptOperation)operation;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextTranscriptConsent : NSObject
// Call from the confirmation action for this specific request and remote destination.
+ (nullable instancetype)consentForConfirmedRequest:(YTNextTranscriptRequest *)request
                                           provider:(YTNextTranscriptProvider *)provider;
- (instancetype)init NS_UNAVAILABLE;
@end

// The local processor receives this payload in-process. A remote processor may obtain it
// only with a receipt for the same request and provider. This API performs no I/O.
FOUNDATION_EXPORT NSData * _Nullable YTNextTranscriptProcessingPayload(
    YTNextTranscriptRequest *request, YTNextTranscriptProvider *provider,
    YTNextTranscriptConsent * _Nullable consent);

// Returns verbatim source cues with original timestamps, in playback order.
// nil means cancelled. An empty result means there were no eligible excerpts.
FOUNDATION_EXPORT NSArray<NSDictionary *> * _Nullable YTNextTranscriptStudyExcerpts(
    NSArray<NSDictionary *> *cues, NSString *query, NSUInteger limit, NSProgress * _Nullable progress);

FOUNDATION_EXPORT NSArray<NSDictionary *> * _Nullable YTNextTranscriptStudyCards(
    NSArray<NSDictionary *> *cues, NSString *query, NSUInteger limit, NSProgress * _Nullable progress);

// Ranks literal caption evidence for a question. Each result keeps its original text and timestamp.
FOUNDATION_EXPORT NSArray<NSDictionary *> * _Nullable YTNextTranscriptFindEvidence(
    NSArray<NSDictionary *> *cues, NSString *question, NSUInteger limit, NSProgress * _Nullable progress);

NS_ASSUME_NONNULL_END
