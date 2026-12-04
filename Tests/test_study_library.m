#import "../Tweak/Product/YTNextStudyLibrary.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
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
        assert(YTNextFindStudyRecords(records, @"CAFE", nil).count == 1);
        assert(YTNextFindStudyRecords(records, @"absent", nil).count == 0);
        NSProgress *cancelled = [NSProgress progressWithTotalUnitCount:0];
        [cancelled cancel];
        assert(YTNextFindStudyRecords(records, @"", cancelled) == nil);
        assert(![store saveKind:@"insight" mediaID:@"invalid/id!" title:@"Owned" rows:cues error:nil]);
        assert([store removeRecord:records[0][@"id"] error:nil]);
        assert([reopened recordsWithError:nil].count == 0);

        NSData *future = [@"{\"schema\":2,\"records\":[]}" dataUsingEncoding:NSUTF8StringEncoding];
        assert([future writeToURL:url options:NSDataWritingAtomic error:nil]);
        assert([reopened recordsWithError:nil] == nil);
        assert(![store saveKind:@"transcript" mediaID:@"AbcD_123-xy" title:@"Owned fixture" rows:cues error:nil]);
        assert([[NSData dataWithContentsOfURL:url] isEqual:future]);
        assert([NSFileManager.defaultManager removeItemAtURL:folder error:nil]);
    }
    return 0;
}
