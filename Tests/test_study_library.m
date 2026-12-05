#import "../Tweak/Product/YTNextStudyLibrary.h"
#include <assert.h>

static void CheckCaptionEvidence(void) {
    NSDictionary *firstCue = @{@"text": @"Café evidence", @"start": @3.5};
    NSDictionary *secondCue = @{@"text": @"Café closes", @"start": @3700.2};
    NSDictionary *transcript = @{@"kind": @"transcript", @"title": @"First Lesson", @"rows": @[firstCue]};
    NSDictionary *insight = @{@"kind": @"insight", @"title": @"Saved Notes", @"rows": @[
        @{@"text": @"The model mentioned a café and a unicorn.", @"start": @0}, secondCue]};
    NSArray *sources = @[transcript, insight];
    NSArray *evidence = YTNextSearchSavedCaptionEvidence(sources, @"  CAFE  ", nil);
    assert(evidence.count == 2);
    assert([evidence[0][@"source"] isEqual:transcript]);
    assert([evidence[1][@"source"] isEqual:insight]);
    assert([evidence[0][@"cues"][0] isEqual:firstCue]);
    assert([evidence[1][@"cues"][0] isEqual:secondCue]);
    assert([evidence[1][@"cues"] count] == 1);
    assert(YTNextSearchSavedCaptionEvidence(sources, @"unicorn", nil).count == 0);
    assert(YTNextSearchSavedCaptionEvidence(sources, @"Saved Notes", nil).count == 0);
    assert(YTNextSearchSavedCaptionEvidence(sources, @" ", nil).count == 0);
    NSMutableArray *dense = [NSMutableArray array];
    for (NSUInteger i = 0; i < 51; i++) [dense addObject:firstCue];
    evidence = YTNextSearchSavedCaptionEvidence(@[@{@"kind": @"transcript", @"rows": dense}], @"café", nil);
    assert([evidence[0][@"truncated"] boolValue] && [evidence[0][@"cues"] count] == 50);
    NSProgress *cancelled = [NSProgress progressWithTotalUnitCount:0];
    [cancelled cancel];
    assert(YTNextSearchSavedCaptionEvidence(sources, @"café", cancelled) == nil);
}

int main(void) {
    @autoreleasepool {
        CheckCaptionEvidence();
        NSURL *folder = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString
            isDirectory:YES];
        NSURL *url = [folder URLByAppendingPathComponent:@"SavedStudy.json"];
        YTNextStudyLibrary *store = [[YTNextStudyLibrary alloc] initWithFileURL:url];
        NSArray *cues = @[@{@"start": @1.5, @"end": @4, @"text": @"The café is open."}];
        assert([store recordsWithError:nil].count == 0);
        assert([store saveKind:@"transcript" mediaID:@"AbcD_123-xy" title:@"Owned fixture" rows:cues error:nil]);
        assert([store saveKind:@"transcript" mediaID:@"AbcD_123-xy" title:@"Owned fixture" rows:cues error:nil]);
        YTNextStudyLibrary *reopened = [[YTNextStudyLibrary alloc] initWithFileURL:url];
        NSArray *records = [reopened recordsWithError:nil];
        assert(records.count == 1);
        assert([records[0][@"rows"][0][@"start"] isEqual:@1.5]);
        assert(records[0][@"rows"][0][@"end"] == nil);
        assert(YTNextFindStudyRecords(records, @"CAFE", YTNextStudyAnyKind, nil).count == 1);
        assert(YTNextFindStudyRecords(records, @"absent", YTNextStudyAnyKind, nil).count == 0);
        NSProgress *cancelled = [NSProgress progressWithTotalUnitCount:0];
        [cancelled cancel];
        assert(YTNextFindStudyRecords(records, @"", YTNextStudyAnyKind, cancelled) == nil);
        NSArray *captionRows = @[@{@"text": @"Café hours", @"start": @3.5},
            @{@"text": @"The daily schedule", @"start": @52}, @{@"text": @"CAFE closes", @"start": @3700.2}];
        NSArray *matches = YTNextFindStudyCues(captionRows, @"  cafe  ", nil);
        assert(matches.count == 2 && [matches[0][@"start"] isEqual:@3.5] && [matches[1][@"start"] isEqual:@3700.2]);
        assert([YTNextFindStudyCues(captionRows, @" ", nil) isEqual:captionRows]);
        assert(YTNextFindStudyCues(captionRows, @"cafe", cancelled) == nil);
        assert(YTNextFindStudyCues(captionRows, @"absent", nil).count == 0);
        NSString *longQuery = [@"" stringByPaddingToLength:257 withString:@"x" startingAtIndex:0];
        assert(YTNextFindStudyCues(captionRows, longQuery, nil).count == 0);
        NSArray *other = @[@{@"text": @"Café menu", @"start": @0.25}, @{@"text": @"A second lesson", @"start": @40}];
        NSArray<NSArray *> *comparison = YTNextCompareStudyCues(captionRows, other, @"cafe", nil);
        assert(comparison.count == 2 && comparison[0].count == 2 && comparison[1].count == 1);
        assert([comparison[0][0][@"start"] isEqual:@3.5] && [comparison[1][0][@"start"] isEqual:@0.25]);
        assert([comparison[1][0][@"text"] isEqual:@"Café menu"]);
        comparison = YTNextCompareStudyCues(captionRows, other, @"schedule", nil);
        assert(comparison[0].count == 1 && comparison[1].count == 0);
        assert(([YTNextCompareStudyCues(captionRows, other, @" ", nil) isEqual:@[@[], @[]]]));
        assert(([YTNextCompareStudyCues(captionRows, other, longQuery, nil) isEqual:@[@[], @[]]]));
        assert(YTNextCompareStudyCues(captionRows, other, @"cafe", cancelled) == nil);
        assert(![store saveKind:@"insight" mediaID:@"invalid/id!" title:@"Owned" rows:cues error:nil]);
        assert([store saveKind:@"insight" mediaID:@"AbcD_123-xy" title:@"Fixture insight" rows:cues error:nil]);
        NSString *identifier = records[0][@"id"];
        assert(![store renameRecord:identifier title:@"  " error:nil]);
        assert(![store renameRecord:identifier title:@"two\nlines" error:nil]);
        assert(![store renameRecord:NSUUID.UUID.UUIDString title:@"Missing entry" error:nil]);
        assert([store renameRecord:identifier.lowercaseString title:@"  Updated Cafe\u0301  " error:nil]);
        records = [reopened recordsWithError:nil];
        assert(YTNextFindStudyRecords(records, @"CAFE", YTNextStudyAnyKind, nil).count == 2);
        NSArray *transcripts = YTNextFindStudyRecords(records, @"CAFE", YTNextStudyTranscripts, nil);
        assert(transcripts.count == 1 && [transcripts[0][@"id"] isEqual:identifier]);
        assert([transcripts[0][@"title"] isEqual:@"Updated Café"] && [transcripts[0][@"rows"][0][@"start"] isEqual:@1.5]);
        assert(YTNextFindStudyRecords(records, @"updated", YTNextStudyInsights, nil).count == 0);
        assert([store removeRecord:identifier error:nil]);
        assert([reopened recordsWithError:nil].count == 1);
        assert([reopened removeAllRecordsWithError:nil]);
        assert([store recordsWithError:nil].count == 0);
        assert([reopened removeAllRecordsWithError:nil]);

        NSString *docOne = NSUUID.UUID.UUIDString;
        NSString *docTwo = NSUUID.UUID.UUIDString;
        NSArray *comparisonRows = @[@{@"text": @"AI comparison", @"start": @1},
            @{@"text": @"Owned quote one", @"start": @1, @"documentID": docOne, @"documentTitle": @"First"},
            @{@"text": @"Owned quote two", @"start": @6, @"documentID": docTwo, @"documentTitle": @"Second"}];
        assert([store saveKind:@"insight" mediaID:@"AbcD_123-xy" title:@"Synthesis" rows:comparisonRows error:nil]);
        NSData *protectedEvidence = [store backupDataWithError:nil];
        NSDictionary *archive = [NSJSONSerialization JSONObjectWithData:protectedEvidence options:0 error:nil];
        assert([archive[@"schema"] isEqual:@2]);
        NSArray *restored = YTNextDecodeStudyBackup(protectedEvidence, nil);
        assert([restored.firstObject[@"rows"][1][@"documentID"] isEqual:docOne]);
        assert([restored.firstObject[@"rows"][2][@"documentID"] isEqual:docTwo]);
        assert(YTNextSearchSavedCaptionEvidence(restored, @"comparison", nil).count == 0);
        NSArray *quotes = YTNextSearchSavedCaptionEvidence(restored, @"owned quote", nil);
        assert([quotes.firstObject[@"cues"][1][@"documentTitle"] isEqual:@"Second"]);

        NSData *future = [@"{\"schema\":3,\"records\":[]}" dataUsingEncoding:NSUTF8StringEncoding];
        assert([future writeToURL:url options:NSDataWritingAtomic error:nil]);
        assert([reopened recordsWithError:nil] == nil);
        assert(![store saveKind:@"transcript" mediaID:@"AbcD_123-xy" title:@"Owned fixture" rows:cues error:nil]);
        assert(![reopened removeAllRecordsWithError:nil]);
        assert([[NSData dataWithContentsOfURL:url] isEqual:future]);
        NSURL *journal = [folder URLByAppendingPathComponent:@"restore"];
        YTNextStudyLibrary *sanitary = [[YTNextStudyLibrary alloc]
            initWithFileURL:[folder URLByAppendingPathComponent:@"separate.json"] restoreJournalURL:journal];
        assert([sanitary saveKind:@"transcript" mediaID:@"AbcD_123-xy" title:@"Owned" rows:cues error:nil]);
        assert([[@"" dataUsingEncoding:NSUTF8StringEncoding] writeToURL:journal atomically:YES]);
        assert(![sanitary removeAllRecordsWithError:nil]);
        assert([NSFileManager.defaultManager removeItemAtURL:journal error:nil]);
        assert([sanitary recordsWithError:nil].count == 1);
        assert([NSFileManager.defaultManager removeItemAtURL:folder error:nil]);
    }
    return 0;
}
