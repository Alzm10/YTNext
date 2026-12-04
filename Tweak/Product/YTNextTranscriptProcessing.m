#import "YTNextTranscriptProcessing.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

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
                       provider:(YTNextTranscriptProvider *)provider expiresAt:(NSTimeInterval)expiry;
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
    return [[self alloc] initForRequest:request provider:provider
        expiresAt:NSProcessInfo.processInfo.systemUptime + YTNextTranscriptConsentDuration];
}

- (instancetype)initForRequest:(YTNextTranscriptRequest *)request
                       provider:(YTNextTranscriptProvider *)provider expiresAt:(NSTimeInterval)expiry {
    self = [super init];
    if (self != nil) {
        _request = request;
        _providerIdentifier = provider.identifier;
        _endpoint = provider.endpoint;
        _expiresAt = expiry;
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

NSArray<NSDictionary *> *YTNextTranscriptStudyExcerpts(NSArray<NSDictionary *> *cues,
    NSString *query, NSUInteger limit, NSProgress *progress) {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    const NSUInteger count = MIN(cues.count, 20000);
    const NSUInteger slots = MIN(MIN(limit, 12), count);
    if (slots == 0 || term.length > 256) return @[];
    progress.totalUnitCount = (int64_t)count;
    NSMutableArray<NSDictionary *> *results = [NSMutableArray arrayWithCapacity:slots];
    NSMutableSet<NSString *> *chosen = [NSMutableSet setWithCapacity:slots];
    for (NSUInteger slot = 0; slot < slots; slot++) {
        @autoreleasepool {
            NSDictionary *best = nil;
            NSString *bestKey = nil;
            NSUInteger bestScore = NSUIntegerMax;
            NSUInteger end = count * (slot + 1) / slots;
            for (NSUInteger index = count * slot / slots; index < end; index++) {
                if (progress.isCancelled) return nil;
                id cue = cues[index];
                if (![cue isKindOfClass:NSDictionary.class]) continue;
                id text = cue[@"text"];
                id time = cue[@"start"];
                if (![text isKindOfClass:NSString.class] || [text length] == 0 || [text length] > 640 ||
                    ![time isKindOfClass:NSNumber.class] ||
                    CFGetTypeID((__bridge CFTypeRef)time) == CFBooleanGetTypeID()) continue;
                double start = [time doubleValue];
                if (!isfinite(start) || start < 0 || start > 8640000.0 ||
                    (term.length != 0 && ![text localizedStandardContainsString:term])) continue;
                NSString *clean = [text stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                if (clean.length == 0) continue;
                NSUInteger score = clean.length > 120 ? clean.length - 120 : 120 - clean.length;
                if (score >= bestScore) continue;
                NSString *folded = [clean.precomposedStringWithCanonicalMapping
                    stringByFoldingWithOptions:NSCaseInsensitiveSearch locale:nil];
                if ([chosen containsObject:folded]) continue;
                best = @{@"text": [text copy], @"start": [time copy]};
                bestKey = folded;
                bestScore = score;
            }
            progress.completedUnitCount = (int64_t)end;
            if (best != nil) {
                [chosen addObject:bestKey];
                [results addObject:best];
            }
        }
    }
    if (progress.isCancelled) return nil;
    return [results sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *left, NSDictionary *right) {
        return [left[@"start"] compare:right[@"start"]];
    }];
}

NSArray<NSDictionary *> *YTNextTranscriptStudyCards(NSArray<NSDictionary *> *cues,
    NSString *query, NSUInteger limit, NSProgress *progress) {
    NSArray<NSDictionary *> *excerpts = YTNextTranscriptStudyExcerpts(cues, query, limit, progress);
    if (excerpts == nil) return nil;
    NSSet *stopWords = [NSSet setWithArray:@[@"about", @"actually", @"after", @"another", @"because",
        @"before", @"being", @"between", @"could", @"every", @"first", @"going", @"really", @"something",
        @"their", @"there", @"these", @"thing", @"things", @"think", @"those", @"through", @"under",
        @"very", @"where", @"which", @"while", @"would"]];
    NSMutableArray *cards = [NSMutableArray array];
    for (NSDictionary *cue in excerpts) {
        if (progress.isCancelled) return nil;
        NSString *text = cue[@"text"];
        if (text.length < 24) continue;
        NSMutableArray<NSValue *> *ranges = [NSMutableArray array];
        NSMutableDictionary<NSString *, NSNumber *> *frequency = [NSMutableDictionary dictionary];
        [text enumerateSubstringsInRange:NSMakeRange(0, text.length)
            options:NSStringEnumerationByWords
            usingBlock:^(NSString *word, NSRange range, __unused NSRange enclosing, __unused BOOL *stop) {
                if (word.length < 4 || word.length > 24 ||
                    [word rangeOfCharacterFromSet:NSCharacterSet.letterCharacterSet.invertedSet].location != NSNotFound) return;
                NSString *key = [word stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch locale:nil];
                frequency[key] = @([frequency[key] unsignedIntegerValue] + 1);
                if (![stopWords containsObject:key]) [ranges addObject:[NSValue valueWithRange:range]];
            }];
        NSRange best = NSMakeRange(NSNotFound, 0);
        NSString *answer = nil;
        for (NSValue *value in ranges) {
            NSRange candidate = value.rangeValue;
            if (candidate.length <= best.length) continue;
            NSString *word = [text substringWithRange:candidate];
            NSString *key = [word stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch locale:nil];
            if ([frequency[key] unsignedIntegerValue] != 1) continue;
            best = candidate;
            answer = word;
        }
        if (answer == nil) continue;
        [cards addObject:@{@"start": cue[@"start"], @"text": text, @"answer": answer,
            @"prompt": [text stringByReplacingCharactersInRange:best withString:@"[…]"]}];
    }
    return [cards copy];
}

static NSString *EvidenceTerm(NSString *text) {
    static NSLocale *locale;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; });
    return [text.precomposedStringWithCanonicalMapping
        stringByFoldingWithOptions:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch locale:locale];
}

NSArray<NSDictionary *> *YTNextTranscriptFindEvidence(NSArray<NSDictionary *> *cues,
    NSString *question, NSUInteger limit, NSProgress *progress) {
    if (progress.isCancelled) return nil;
    if (question.length == 0 || question.length > 256 || limit == 0) return @[];
    NSSet *common = [NSSet setWithArray:@[@"a", @"an", @"and", @"are", @"can", @"did", @"do",
        @"does", @"for", @"from", @"how", @"in", @"is", @"me", @"of", @"on", @"the", @"this",
        @"to", @"was", @"were", @"what", @"when", @"where", @"which", @"who", @"why", @"with"]];
    NSMutableSet<NSString *> *terms = [NSMutableSet set];
    NSString *normalizedQuestion = EvidenceTerm(question);
    [normalizedQuestion enumerateSubstringsInRange:NSMakeRange(0, normalizedQuestion.length) options:NSStringEnumerationByWords
        usingBlock:^(NSString *term, __unused NSRange wordRange, __unused NSRange sentence, BOOL *stop) {
            if (term.length > 1 && ![common containsObject:term]) [terms addObject:term];
            if (terms.count == 12) *stop = YES;
        }];
    if (terms.count == 0) return @[];

    const NSUInteger count = MIN(cues.count, 20000);
    const NSUInteger maximum = MIN(limit, 8);
    const NSUInteger minimumMatches = MIN(terms.count, MAX(2, (terms.count + 1) / 2));
    progress.totalUnitCount = (int64_t)count;
    NSMutableArray<NSDictionary *> *results = [NSMutableArray arrayWithCapacity:maximum];
    for (NSUInteger index = 0; index < count; index++) {
        @autoreleasepool {
            if (progress.isCancelled) return nil;
            if (index % 256 == 0) progress.completedUnitCount = (int64_t)index;
            id cue = cues[index];
            if (![cue isKindOfClass:NSDictionary.class]) continue;
            id text = cue[@"text"];
            id time = cue[@"start"];
            if (![text isKindOfClass:NSString.class] || [text length] == 0 || [text length] > 640 ||
                ![time isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)time) == CFBooleanGetTypeID()) continue;
            double seconds = [time doubleValue];
            if (!isfinite(seconds) || seconds < 0 || seconds > 8640000.0) continue;
            NSMutableSet *matches = [NSMutableSet setWithCapacity:terms.count];
            NSString *normalizedText = EvidenceTerm(text);
            [normalizedText enumerateSubstringsInRange:NSMakeRange(0, normalizedText.length) options:NSStringEnumerationByWords
                usingBlock:^(NSString *term, __unused NSRange wordRange, __unused NSRange sentence, BOOL *stop) {
                    if ([terms containsObject:term]) [matches addObject:term];
                    if (matches.count == terms.count) *stop = YES;
                }];
            NSUInteger score = matches.count;
            if (score < minimumMatches) continue;
            if (results.count == maximum && score <= [results.lastObject[@"score"] unsignedIntegerValue]) continue;
            NSString *key = [normalizedText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
            NSUInteger position = 0;
            BOOL duplicate = NO;
            for (NSDictionary *result in results) {
                if ([result[@"key"] isEqual:key]) {
                    duplicate = YES;
                    break;
                }
                if ([result[@"score"] unsignedIntegerValue] >= score) position++;
            }
            if (duplicate) continue;
            [results insertObject:@{@"start": [time copy], @"text": [text copy], @"score": @(score), @"key": key}
                atIndex:position];
            if (results.count > maximum) [results removeLastObject];
        }
    }
    if (progress.isCancelled) return nil;
    progress.completedUnitCount = (int64_t)count;
    NSMutableArray *evidence = [NSMutableArray arrayWithCapacity:results.count];
    for (NSDictionary *match in results) [evidence addObject:@{@"start": match[@"start"], @"text": match[@"text"]}];
    return [evidence copy];
}
