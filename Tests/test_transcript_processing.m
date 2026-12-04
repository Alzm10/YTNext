#import "../Tweak/Product/YTNextTranscriptProcessing.h"
#import "../Tweak/Features/Playback/CaptionCues.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSData *captions = [NSJSONSerialization dataWithJSONObject:@{@"events": @[
            @{@"tStartMs": @1250, @"dDurationMs": @2000, @"segs": @[@{@"utf8": @"  Café "}, @{@"utf8": @"notes"}]},
            @{@"tStartMs": @83000, @"segs": @[@{@"utf8": @"Another line"}]},
            @{@"tStartMs": @(-1), @"segs": @[@{@"utf8": @"Invalid time"}]},
            @{@"tStartMs": @"1200", @"segs": @[@{@"utf8": @"Invalid type"}]},
            @{@"tStartMs": @YES, @"segs": @[@{@"utf8": @"Boolean timestamp"}]}
        ]} options:0 error:nil];
        NSArray<NSDictionary *> *cues = YTKACEParseCaptionCues(captions);
        assert(cues.count == 2 && [cues[0][@"start"] doubleValue] == 1.25);
        assert([cues[0][@"end"] doubleValue] == 3.25);
        assert([YTNextFilterCaptionCues(cues, @"  CAFE ") isEqual:@[cues[0]]]);
        assert(YTNextFilterCaptionCues(cues, @"  ") == cues);
        assert(YTNextFilterCaptionCues(cues, @"missing").count == 0);
        assert(YTKACEParseCaptionCues([NSMutableData dataWithLength:8 * 1024 * 1024 + 1]) == nil);
        assert(YTKACEParseCaptionCues([@"[]" dataUsingEncoding:NSUTF8StringEncoding]) == nil);
        NSProgress *progress = [NSProgress progressWithTotalUnitCount:0];
        NSDictionary *excerpt = YTNextTranscriptStudyExcerpts(cues, @"  CAFE ", 8, progress).firstObject;
        assert([excerpt[@"text"] isEqual:cues[0][@"text"]]);
        assert([excerpt[@"start"] doubleValue] == 1.25);
        assert(progress.completedUnitCount == (int64_t)cues.count);
        NSArray *owned = @[@{@"start": @12.75, @"text": @"An electrolyte carries electric current through its ions."}];
        NSDictionary *card = YTNextTranscriptStudyCards(owned, @"electric", 5, nil).firstObject;
        assert([card[@"answer"] isEqual:@"electrolyte"]);
        assert([card[@"prompt"] isEqual:@"An […] carries electric current through its ions."]);
        assert([card[@"start"] isEqual:@12.75]);
        assert([card[@"text"] isEqual:owned.firstObject[@"text"]]);
        assert(YTNextTranscriptStudyCards(owned, @"missing", 5, nil).count == 0);
        [progress cancel];
        assert(YTNextTranscriptStudyCards(owned, @"", 5, progress) == nil);
        assert(YTNextTranscriptStudyExcerpts(cues, @"outside the transcript", 8, nil).count == 0);
        assert(YTNextTranscriptStudyExcerpts(@[cues[0], cues[0]], @"", 8, nil).count == 1);
        [progress cancel];
        assert(YTNextTranscriptStudyExcerpts(cues, @"", 8, progress) == nil);

        NSArray *evidenceCues = @[
            @{@"start": @1, @"text": @"Café batteries are available."},
            @{@"start": @2, @"text": @"Café batteries use lithium."},
            @{@"start": @3, @"text": @"Café batteries use lithium."},
            @{@"start": @4, @"text": @"Lithium batteries use decaf."},
            @{@"start": @YES, @"text": @"Café batteries use lithium."}
        ];
        NSProgress *evidenceProgress = [NSProgress progressWithTotalUnitCount:0];
        NSArray *evidence = YTNextTranscriptFindEvidence(evidenceCues, @"How do CAFE batteries use lithium?", 8, evidenceProgress);
        assert(evidence.count == 3);
        assert([evidence.firstObject isEqual:evidenceCues[1]]);
        assert([evidence[1][@"start"] isEqual:@4]);
        assert([evidence[2][@"start"] isEqual:@1]);
        assert(evidenceProgress.completedUnitCount == (int64_t)evidenceCues.count);
        assert(YTNextTranscriptFindEvidence(evidenceCues, @"What are the", 8, nil).count == 0);
        assert(YTNextTranscriptFindEvidence(evidenceCues, @"battery", 8, nil).count == 0);
        assert(YTNextTranscriptFindEvidence(evidenceCues, @"CAFE lithium", 1, nil).count == 1);
        [evidenceProgress cancel];
        assert(YTNextTranscriptFindEvidence(evidenceCues, @"lithium", 8, evidenceProgress) == nil);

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
    puts("Transcript cue validation, search, provider and consent fixtures passed");
    return 0;
}
