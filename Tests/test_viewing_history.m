#import "../Tweak/Product/YTNextViewingHistory.h"
#import <Foundation/Foundation.h>
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSURL *scratch = [NSFileManager.defaultManager.temporaryDirectory
            URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *files = [scratch URLByAppendingPathComponent:@"Downloads" isDirectory:YES];
        NSURL *video = [files URLByAppendingPathComponent:@"Video" isDirectory:YES];
        assert([NSFileManager.defaultManager createDirectoryAtURL:video withIntermediateDirectories:YES attributes:nil error:nil]);
        NSURL *media = [video URLByAppendingPathComponent:@"Owned Fixture.mp4"];
        NSURL *alias = [video URLByAppendingPathComponent:@"Alias.mp4"];
        assert([[NSData data] writeToURL:media options:NSDataWritingAtomic error:nil]);
        assert([NSFileManager.defaultManager createSymbolicLinkAtURL:alias withDestinationURL:media error:nil]);
        NSString *key = YTNextHistoryMediaIdentifier(media, files);
        assert([key isEqual:@"media:Video/Owned Fixture.mp4"]);
        assert(YTNextHistoryMediaIdentifier(alias, files) == nil);
        assert(YTNextHistoryMediaIdentifier(media, scratch) == nil);
        assert(YTNextHistoryMediaIdentifier([NSURL URLWithString:@"https://example.invalid/media"], files) == nil);

        NSString *domain = [@"org.ytnext.history.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:domain];
        NSURL *folder = [scratch URLByAppendingPathComponent:@"History" isDirectory:YES];
        NSURL *document = [folder URLByAppendingPathComponent:@"ViewingHistory.json"];
        YTNextViewingHistory *history = [[YTNextViewingHistory alloc] initWithFileURL:document defaults:defaults];
        NSDate *now = NSDate.date;
        assert(YTNextViewingHistoryRetentionDays(defaults) == 30);
        assert([history recentItemsAtDate:now].count == 0 && ![history recordLocalItem:key atDate:now]);
        assert(![NSFileManager.defaultManager fileExistsAtPath:document.path]);
        [history setRecordingEnabled:YES];
        NSDate *first = [now dateByAddingTimeInterval:10];
        NSDate *second = [now dateByAddingTimeInterval:20];
        assert(![history recordLocalItem:key atDate:now]);
        assert(![history recordLocalItem:@"media:Video/../../elsewhere" atDate:first]);
        assert([history recordLocalItem:key atDate:second]);
        assert([history recordLocalItem:key atDate:first]);
        NSDictionary *items = [history recentItemsAtDate:second];
        assert(items.count == 1 && [items[key] doubleValue] == second.timeIntervalSince1970);
        [history setRecordingEnabled:NO];
        assert(![history recordLocalItem:@"media:Audio/Owned.wav" atDate:second]);

        YTNextViewingHistory *reopened = [[YTNextViewingHistory alloc] initWithFileURL:document defaults:defaults];
        assert([[reopened recentItemsAtDate:second] isEqual:items]);
        [defaults setInteger:7 forKey:YTNextViewingHistoryRetentionKey];
        assert([reopened recentItemsAtDate:[second dateByAddingTimeInterval:8 * 86400]].count == 0);

        NSData *invalid = [@"Unsupported data" dataUsingEncoding:NSUTF8StringEncoding];
        assert([invalid writeToURL:document options:NSDataWritingAtomic error:nil]);
        [reopened setRecordingEnabled:YES];
        assert([reopened recentItemsAtDate:second] == nil);
        assert(![reopened recordLocalItem:key atDate:second]);
        assert([[NSData dataWithContentsOfURL:document] isEqual:invalid]);
        assert([reopened clearHistory] && [reopened clearHistory]);
        assert(![reopened recordLocalItem:key atDate:now]);
        assert([reopened recentItemsAtDate:second].count == 0);
        assert([NSFileManager.defaultManager removeItemAtURL:scratch error:nil]);
        [defaults removePersistentDomainForName:domain];
    }
}
