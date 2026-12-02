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

NS_ASSUME_NONNULL_END
