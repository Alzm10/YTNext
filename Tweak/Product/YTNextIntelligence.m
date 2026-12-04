#import "YTNextIntelligence.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextIntelligenceErrorDomain = @"YTNextIntelligence";
NSString *const YTNextOpenAIModel = @"gpt-5-mini";
static const NSUInteger MaximumContextBytes = 24576;
static const NSUInteger MaximumCues = 120;
static const NSUInteger MaximumSections = 16;

NSURL *YTNextOpenAIEndpoint(void) { return [NSURL URLWithString:@"https://api.openai.com/v1/responses"]; }

NSIndexSet *YTNextOpenAICapabilities(void) {
    return [NSIndexSet indexSetWithIndexesInRange:NSMakeRange(YTNextIntelligenceSummary, YTNextIntelligenceTranslation + 1)];
}

NSError *YTNextIntelligenceError(YTNextIntelligenceFailure code) {
    return [NSError errorWithDomain:YTNextIntelligenceErrorDomain code:code userInfo:nil];
}

NSString *YTNextIntelligenceOperationName(YTNextIntelligenceOperation operation) {
    switch (operation) {
        case YTNextIntelligenceSummary: return @"Concise Summary";
        case YTNextIntelligenceDetailedSummary: return @"Detailed Summary";
        case YTNextIntelligenceTakeaways: return @"Key Takeaways";
        case YTNextIntelligenceQuestion: return @"Ask About the Transcript";
        case YTNextIntelligenceKeyMoments: return @"Key Moments";
        case YTNextIntelligenceChapters: return @"Suggested Chapters";
        case YTNextIntelligenceStudyNotes: return @"Study Notes";
        case YTNextIntelligenceFlashcards: return @"Flashcards";
        case YTNextIntelligenceQuiz: return @"Practice Quiz";
        case YTNextIntelligenceActions: return @"Action Items";
        case YTNextIntelligenceTranslation: return @"Translate Excerpt";
    }
    return @"Intelligence";
}

@interface YTNextIntelligenceRequest ()
@property(nonatomic, readonly) YTNextTranscriptRequest *consentRequest;
- (instancetype)initWithOperation:(YTNextIntelligenceOperation)operation preview:(NSString *)preview
    sources:(NSDictionary *)sources nextIndex:(NSUInteger)nextIndex hasMore:(BOOL)hasMore;
@end

@implementation YTNextIntelligenceRequest
+ (instancetype)requestWithCues:(NSArray *)cues startIndex:(NSUInteger)start
    operation:(YTNextIntelligenceOperation)operation detail:(NSString *)detail {
    if (![YTNextOpenAICapabilities() containsIndex:operation] || start >= cues.count) return nil;
    BOOL needsDetail = operation == YTNextIntelligenceQuestion || operation == YTNextIntelligenceTranslation;
    if (needsDetail && (![detail isKindOfClass:NSString.class] || detail.length > 400)) return nil;
    NSString *argument = needsDetail
        ? [detail stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : @"";
    if (needsDetail && argument.length == 0) return nil;

    NSMutableArray *rows = [NSMutableArray array];
    NSMutableDictionary *sources = [NSMutableDictionary dictionary];
    NSUInteger next = start;
    NSUInteger bytesUsed = 0;
    // Limit traversal as well as the number of eligible rows.
    NSUInteger end = start + MIN(cues.count - start, MaximumCues);
    for (; next < end; next++) {
        id cue = cues[next];
        if (![cue isKindOfClass:NSDictionary.class]) continue;
        id rawText = cue[@"text"];
        id time = cue[@"start"];
        if (![rawText isKindOfClass:NSString.class] || [rawText length] > 4096 ||
            ![time isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)time) == CFBooleanGetTypeID()) continue;
        NSString *value = [rawText copy];
        if ([value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet].length == 0) continue;
        double position = [time doubleValue];
        if (!isfinite(position) || position < 0 || position > 8640000.0) continue;
        NSString *identifier = [NSString stringWithFormat:@"c%lu", (unsigned long)next + 1];
        NSDictionary *row = @{@"id": identifier, @"text": value};
        NSData *encoded = [NSJSONSerialization dataWithJSONObject:row options:0 error:nil];
        if (encoded == nil || encoded.length > MaximumContextBytes) continue;
        if (encoded.length + 1 > MaximumContextBytes - bytesUsed) break;
        bytesUsed += encoded.length + 1;
        [rows addObject:row];
        sources[identifier] = @{@"id": identifier, @"text": value, @"start": @(position)};
    }
    if (rows.count == 0) return nil;
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"operation": YTNextIntelligenceOperationName(operation),
        @"detail": argument, @"cues": rows} options:NSJSONWritingSortedKeys error:nil];
    if (data == nil || data.length > MaximumContextBytes + 4096) return nil;
    NSString *preview = [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
    if (preview == nil) return nil;
    return [[self alloc] initWithOperation:operation preview:preview sources:sources nextIndex:next hasMore:next < cues.count];
}

- (instancetype)initWithOperation:(YTNextIntelligenceOperation)operation preview:(NSString *)preview
    sources:(NSDictionary *)sources nextIndex:(NSUInteger)nextIndex hasMore:(BOOL)hasMore {
    self = [super init];
    if (self != nil) {
        _operation = operation;
        _preview = [preview copy];
        _sourceCues = [sources copy];
        _nextIndex = nextIndex;
        _hasMore = hasMore;
        _consentRequest = [[YTNextTranscriptRequest alloc] initWithSelectedText:preview
            operation:YTNextTranscriptStudyGuide];
        if (_consentRequest == nil) return nil;
    }
    return self;
}
@end

@interface YTNextIntelligenceResponse ()
- (instancetype)initWithAnswerable:(BOOL)answerable sections:(NSArray *)sections;
@end

@implementation YTNextIntelligenceResponse
- (instancetype)initWithAnswerable:(BOOL)answerable sections:(NSArray *)sections {
    self = [super init];
    if (self != nil) {
        _answerable = answerable;
        _sections = [sections copy];
    }
    return self;
}
@end

YTNextIntelligenceResponse *YTNextValidateIntelligenceResponse(YTNextIntelligenceRequest *request, NSData *json) {
    if (json.length == 0 || json.length > 32768) return nil;
    id response = [NSJSONSerialization JSONObjectWithData:json options:0 error:nil];
    if (![response isKindOfClass:NSDictionary.class] || [response count] != 2) return nil;
    id flag = response[@"answerable"];
    id sections = response[@"sections"];
    if (![flag isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)flag) != CFBooleanGetTypeID() ||
        ![sections isKindOfClass:NSArray.class] || [sections count] > MaximumSections ||
        ([flag boolValue] != ([sections count] > 0))) return nil;
    NSMutableArray *checked = [NSMutableArray array];
    for (id section in sections) {
        if (![section isKindOfClass:NSDictionary.class] || [section count] != 2) return nil;
        id rawText = section[@"text"];
        id references = section[@"cue_ids"];
        if (![rawText isKindOfClass:NSString.class] || [rawText length] > 1800 ||
            ![references isKindOfClass:NSArray.class] || [references count] == 0 || [references count] > 6) return nil;
        NSString *content = [rawText stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (content.length == 0) return nil;
        NSMutableArray *evidence = [NSMutableArray array];
        NSMutableSet *seen = [NSMutableSet set];
        for (id reference in references) {
            if (![reference isKindOfClass:NSString.class] || [seen containsObject:reference]) return nil;
            NSDictionary *cue = request.sourceCues[reference];
            if (cue == nil) return nil;
            [seen addObject:reference];
            [evidence addObject:cue];
        }
        [checked addObject:@{@"text": content, @"sourceCues": [evidence copy]}];
    }
    return [[YTNextIntelligenceResponse alloc] initWithAnswerable:[flag boolValue] sections:checked];
}

YTNextIntelligenceResponse *YTNextDecodeOpenAIResponse(YTNextIntelligenceRequest *request, NSData *envelope) {
    if (envelope.length == 0 || envelope.length > 131072) return nil;
    id response = [NSJSONSerialization JSONObjectWithData:envelope options:0 error:nil];
    if (![response isKindOfClass:NSDictionary.class] || ![response[@"status"] isEqual:@"completed"]) return nil;
    id items = response[@"output"];
    if (![items isKindOfClass:NSArray.class] || [items count] > 8) return nil;
    NSString *json = nil;
    for (id item in items) {
        if (![item isKindOfClass:NSDictionary.class]) return nil;
        if ([item[@"type"] isEqual:@"reasoning"]) continue;
        id content = item[@"content"];
        if (json != nil || ![item[@"type"] isEqual:@"message"] || ![item[@"role"] isEqual:@"assistant"] ||
            ![content isKindOfClass:NSArray.class] || [content count] != 1) return nil;
        id part = [content firstObject];
        if (![part isKindOfClass:NSDictionary.class] || ![part[@"type"] isEqual:@"output_text"] ||
            ![part[@"text"] isKindOfClass:NSString.class]) return nil;
        json = part[@"text"];
    }
    NSData *data = [json dataUsingEncoding:NSUTF8StringEncoding];
    return data != nil ? YTNextValidateIntelligenceResponse(request, data) : nil;
}
