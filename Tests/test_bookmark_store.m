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

        YTNextBookmark *duplicate = [YTNextBookmark bookmarkForMediaKey:@"concurrent-fixture"
            title:@"Duplicate" note:@"Do not replace" milliseconds:1];
        assert(![store saveBookmark:duplicate error:&error]);
        assert(![store updateBookmark:mark error:&error]);

        NSURL *backup = [root URLByAppendingPathComponent:@"backup.json"];
        NSData *exported = [store backupDataWithError:nil];
        assert([exported writeToURL:backup options:NSDataWritingAtomic error:nil]);
        NSURL *destination = [root URLByAppendingPathComponent:@"restored.json"];
        YTNextBookmarkStore *restore = [[YTNextBookmarkStore alloc] initWithFileURL:destination];
        assert([restore saveBookmark:duplicate error:nil]);
        NSDictionary *receipt = [restore mergeBackupFromURL:backup error:nil];
        assert(([receipt isEqual:@{@"imported": @11, @"skipped": @1}]));
        assert([restore search:@"Do not replace" mediaKey:nil error:nil].count == 1);
        assert(([[restore mergeBackupFromURL:backup error:nil] isEqual:@{@"imported": @0, @"skipped": @12}]));

        NSData *before = [NSData dataWithContentsOfURL:destination];
        NSMutableDictionary *archive = [NSJSONSerialization JSONObjectWithData:exported
            options:NSJSONReadingMutableContainers error:nil];
        NSMutableArray *rows = archive[@"bookmarks"];
        [rows addObject:rows.firstObject];
        NSData *invalid = [NSJSONSerialization dataWithJSONObject:archive options:0 error:nil];
        assert([invalid writeToURL:backup options:NSDataWritingAtomic error:nil]);
        assert([restore mergeBackupFromURL:backup error:nil] == nil);
        assert([[NSData dataWithContentsOfURL:destination] isEqual:before]);
        archive = [NSJSONSerialization JSONObjectWithData:before options:NSJSONReadingMutableContainers error:nil];
        rows = archive[@"bookmarks"];
        rows.firstObject[@"milliseconds"] = @999999;
        NSData *conflict = [NSJSONSerialization dataWithJSONObject:archive options:0 error:nil];
        assert([conflict writeToURL:backup options:NSDataWritingAtomic error:nil]);
        assert([restore mergeBackupFromURL:backup error:nil] == nil);
        assert([[NSData dataWithContentsOfURL:destination] isEqual:before]);
        NSURL *alias = [root URLByAppendingPathComponent:@"alias.json"];
        assert([NSFileManager.defaultManager createSymbolicLinkAtURL:alias withDestinationURL:backup error:nil]);
        assert([restore mergeBackupFromURL:alias error:nil] == nil);
        assert([[NSData dataWithContentsOfURL:destination] isEqual:before]);
        puts("Bookmark backup fixture: merge, duplicates and invalid import rollback passed");

        NSData *corrupt = [@"fixture corrupt JSON" dataUsingEncoding:NSUTF8StringEncoding];
        assert([corrupt writeToURL:file options:NSDataWritingAtomic error:nil]);
        assert(![second saveBookmark:mark error:&error] && error != nil);
        assert([[NSData dataWithContentsOfURL:file] isEqual:corrupt]);
        assert([NSFileManager.defaultManager removeItemAtURL:root error:nil]);
        puts("Bookmark storage, search and redacted export fixtures passed");
    }
}
