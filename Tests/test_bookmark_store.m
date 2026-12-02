#import "../Tweak/Product/YTNextBookmarkStore.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSURL *root = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
            URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *file = [root URLByAppendingPathComponent:@"bookmarks.json"];
        YTNextBookmarkStore *store = [[YTNextBookmarkStore alloc] initWithFileURL:file];
        YTNextBookmarkStore *second = [[YTNextBookmarkStore alloc] initWithFileURL:file];
        NSError *error = nil;
        assert([store search:@"" mediaKey:nil error:&error].count == 0 && error == nil);
        assert([YTNextBookmark bookmarkForMediaKey:@"" title:@"Fixture" note:@"" milliseconds:1] == nil);
        assert([YTNextBookmark bookmarkForMediaKey:@"sample" title:@"Fixture" note:@""
            milliseconds:UINT64_MAX] == nil);
        YTNextBookmark *mark = [YTNextBookmark bookmarkForMediaKey:@"owned-video-a" title:@"Café"
            note:@"Opening\nPrivate note" milliseconds:1250];
        assert(mark != nil && [store saveBookmark:mark error:&error]);
        assert([second search:@"CAFE" mediaKey:@"owned-video-a" error:&error].firstObject.milliseconds == 1250);
        assert([second search:@"private note" mediaKey:nil error:&error].count == 1);
        assert([second search:@"private note" mediaKey:@"owned-video-b" error:&error].count == 0);
        YTNextBookmark *edited = [mark bookmarkByUpdatingTitle:@"Introduction" note:@"Updated"];
        assert([edited.identifier isEqual:mark.identifier] && [second saveBookmark:edited error:&error]);
        assert([store search:@"private note" mediaKey:nil error:&error].count == 0);
        assert([store search:@"updated" mediaKey:nil error:&error].count == 1);

        dispatch_apply(12, dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^(size_t index) {
            @autoreleasepool {
                YTNextBookmark *another = [YTNextBookmark bookmarkForMediaKey:@"concurrent-fixture"
                    title:@"Second sample" note:@"" milliseconds:index];
                YTNextBookmarkStore *destination = index % 2 ? store : second;
                assert([destination saveBookmark:another error:nil]);
            }
        });
        NSArray<YTNextBookmark *> *matches = [store search:@"" mediaKey:@"concurrent-fixture" error:&error];
        assert(matches.count == 12);
        for (NSUInteger index = 0; index < matches.count; index++) {
            assert(matches[index].milliseconds == index);
        }
        assert([store removeBookmark:mark.identifier error:&error]);
        assert([store removeBookmark:mark.identifier error:&error]);
        NSDictionary *summary = [store redactedSummaryWithError:&error];
        assert(([summary isEqual:@{@"schema": @1, @"count": @12}]));

        NSData *corrupt = [@"fixture corrupt JSON" dataUsingEncoding:NSUTF8StringEncoding];
        assert([corrupt writeToURL:file options:NSDataWritingAtomic error:nil]);
        assert(![second saveBookmark:mark error:&error] && error != nil);
        assert([[NSData dataWithContentsOfURL:file] isEqual:corrupt]);
        assert([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
        puts("Bookmark storage, search and redacted export fixtures passed");
    }
}
