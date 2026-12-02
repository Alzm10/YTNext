#import "YTNextTranscriptProcessing.h"

static const NSUInteger YTNextMaxTranscriptTextBytes = 256 * 1024;
static const NSTimeInterval YTNextTranscriptConsentDuration = 300;

@implementation YTNextTranscriptProvider

- (instancetype)initWithIdentifier:(NSUUID *)identifier endpoint:(NSURL *)endpoint {
    if (![identifier isKindOfClass:NSUUID.class]) return nil;
    NSURLComponents *components = nil;
    if (endpoint != nil) {
        components = [NSURLComponents componentsWithURL:endpoint resolvingAgainstBaseURL:NO];
        NSInteger port = components.port.integerValue;
        if (endpoint.baseURL != nil || ![components.scheme.lowercaseString isEqualToString:@"https"] ||
            components.host.length == 0 || components.user != nil || components.password != nil ||
            components.query != nil || components.fragment != nil ||
            (components.port != nil && (port < 1 || port > 65535))) return nil;
    }
    self = [super init];
    if (self != nil) {
        _identifier = [identifier copy];
        _endpoint = [endpoint copy];
    }
    return self;
}

@end

@interface YTNextTranscriptRequest ()
@property (nonatomic, readonly) NSData *payload;
@end

@implementation YTNextTranscriptRequest

- (instancetype)initWithSelectedText:(NSString *)text operation:(YTNextTranscriptOperation)operation {
    if (![text isKindOfClass:NSString.class] || text.length > YTNextMaxTranscriptTextBytes) return nil;
    NSString *selected = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSUInteger count = [selected lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
    if (count == 0 || count > YTNextMaxTranscriptTextBytes) return nil;
    NSString *operationName;
    switch (operation) {
        case YTNextTranscriptSummary: operationName = @"summary"; break;
        case YTNextTranscriptStudyGuide: operationName = @"study-guide"; break;
        default: return nil;
    }
    NSData *payload = [NSJSONSerialization dataWithJSONObject:@{
        @"schema": @1, @"operation": operationName, @"text": selected
    } options:0 error:nil];
    if (payload == nil) return nil;
    self = [super init];
    if (self != nil) _payload = payload;
    return self;
}

@end

@interface YTNextTranscriptConsent ()
- (instancetype)initForRequest:(YTNextTranscriptRequest *)request
                       provider:(YTNextTranscriptProvider *)provider;
- (BOOL)consumeForRequest:(YTNextTranscriptRequest *)request
                  provider:(YTNextTranscriptProvider *)provider;
@end

@implementation YTNextTranscriptConsent {
    __weak YTNextTranscriptRequest *_request;
    NSUUID *_providerIdentifier;
    NSURL *_endpoint;
    NSTimeInterval _expiresAt;
    BOOL _consumed;
}

+ (instancetype)consentForConfirmedRequest:(YTNextTranscriptRequest *)request
                                  provider:(YTNextTranscriptProvider *)provider {
    if (request == nil || provider.endpoint == nil) return nil;
    return [[self alloc] initForRequest:request provider:provider];
}

- (instancetype)initForRequest:(YTNextTranscriptRequest *)request
                       provider:(YTNextTranscriptProvider *)provider {
    self = [super init];
    if (self != nil) {
        _request = request;
        _providerIdentifier = provider.identifier;
        _endpoint = provider.endpoint;
        _expiresAt = NSProcessInfo.processInfo.systemUptime + YTNextTranscriptConsentDuration;
    }
    return self;
}

- (BOOL)consumeForRequest:(YTNextTranscriptRequest *)request
                  provider:(YTNextTranscriptProvider *)provider {
    @synchronized (self) {
        if (_consumed || _request != request || ![_providerIdentifier isEqual:provider.identifier] ||
            ![_endpoint isEqual:provider.endpoint] || NSProcessInfo.processInfo.systemUptime >= _expiresAt) return NO;
        _consumed = YES;
        return YES;
    }
}

@end

NSData *YTNextTranscriptProcessingPayload(YTNextTranscriptRequest *request,
                                          YTNextTranscriptProvider *provider,
                                          YTNextTranscriptConsent *consent) {
    if (request == nil || provider == nil) return nil;
    if (provider.endpoint != nil && ![consent consumeForRequest:request provider:provider]) return nil;
    return request.payload;
}
