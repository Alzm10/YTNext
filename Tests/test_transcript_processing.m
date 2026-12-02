#import "../Tweak/Product/YTNextTranscriptProcessing.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSUUID *identifier = NSUUID.UUID;
        for (NSString *address in @[@"http://provider.example", @"https://user@provider.example",
                                    @"https://provider.example?token=example", @"https://provider.example#fragment"]) {
            assert([[YTNextTranscriptProvider alloc] initWithIdentifier:identifier
                endpoint:[NSURL URLWithString:address]] == nil);
        }
        YTNextTranscriptProvider *local = [[YTNextTranscriptProvider alloc] initWithIdentifier:identifier endpoint:nil];
        YTNextTranscriptProvider *external = [[YTNextTranscriptProvider alloc] initWithIdentifier:identifier
            endpoint:[NSURL URLWithString:@"https://provider.example/transcripts"]];
        YTNextTranscriptProvider *different = [[YTNextTranscriptProvider alloc] initWithIdentifier:identifier
            endpoint:[NSURL URLWithString:@"https://other.example/transcripts"]];
        YTNextTranscriptProvider *anotherProvider = [[YTNextTranscriptProvider alloc] initWithIdentifier:NSUUID.UUID
            endpoint:external.endpoint];
        assert(local != nil && external != nil && different != nil && anotherProvider != nil);

        YTNextTranscriptRequest *request = [[YTNextTranscriptRequest alloc] initWithSelectedText:@"  Owned text  "
            operation:YTNextTranscriptSummary];
        YTNextTranscriptRequest *differentRequest = [[YTNextTranscriptRequest alloc] initWithSelectedText:@"Owned text"
            operation:YTNextTranscriptSummary];
        assert(request != nil && differentRequest != nil);
        assert([[YTNextTranscriptRequest alloc] initWithSelectedText:@" " operation:YTNextTranscriptSummary] == nil);
        assert([[YTNextTranscriptRequest alloc] initWithSelectedText:@"Owned text"
            operation:(YTNextTranscriptOperation)99] == nil);
        NSString *large = [@"" stringByPaddingToLength:256 * 1024 withString:@"é" startingAtIndex:0];
        assert([[YTNextTranscriptRequest alloc] initWithSelectedText:large operation:YTNextTranscriptSummary] == nil);

        assert(YTNextTranscriptProcessingPayload(request, external, nil) == nil);
        assert([YTNextTranscriptConsent consentForConfirmedRequest:request provider:local] == nil);
        NSData *localPayload = YTNextTranscriptProcessingPayload(request, local, nil);
        NSDictionary *decoded = [NSJSONSerialization JSONObjectWithData:localPayload options:0 error:nil];
        assert(([decoded isEqual:@{@"schema": @1, @"operation": @"summary", @"text": @"Owned text"}]));

        YTNextTranscriptConsent *consent = [YTNextTranscriptConsent consentForConfirmedRequest:request provider:external];
        assert(consent != nil);
        assert(YTNextTranscriptProcessingPayload(differentRequest, external, consent) == nil);
        assert(YTNextTranscriptProcessingPayload(request, different, consent) == nil);
        assert(YTNextTranscriptProcessingPayload(request, anotherProvider, consent) == nil);
        assert([YTNextTranscriptProcessingPayload(request, external, consent) isEqual:localPayload]);
        assert(YTNextTranscriptProcessingPayload(request, external, consent) == nil);
    }
    puts("Transcript provider and consent fixtures passed");
    return 0;
}
