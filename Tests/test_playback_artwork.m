#import <Foundation/Foundation.h>
#import <assert.h>

#import "../Tweak/Features/Downloads/PlaybackArtworkLoader.h"

static void WaitFor(BOOL (^condition)(void)) {
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
    while (!condition() && deadline.timeIntervalSinceNow > 0.0) {
        [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode
                           beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.01]];
    }
    assert(condition());
}

static void WaitForWorker(dispatch_semaphore_t signal) {
    assert(dispatch_semaphore_wait(signal, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)) == 0);
}

int main(void) {
    @autoreleasepool {
        NSURL *first = [NSURL fileURLWithPath:@"/owned/first.m4a"];
        NSURL *stale = [NSURL fileURLWithPath:@"/owned/stale.m4a"];
        NSURL *next = [NSURL fileURLWithPath:@"/owned/next.m4a"];
        NSURL *missing = [NSURL fileURLWithPath:@"/owned/missing.m4a"];
        dispatch_semaphore_t staleStarted = dispatch_semaphore_create(0);
        dispatch_semaphore_t releaseStale = dispatch_semaphore_create(0);
        dispatch_semaphore_t missingStarted = dispatch_semaphore_create(0);
        NSLock *lock = [NSLock new];
        NSMutableDictionary<NSURL *, NSNumber *> *reads = [NSMutableDictionary dictionary];
        NSUInteger (^readCount)(NSURL *) = ^NSUInteger(NSURL *url) {
            [lock lock];
            NSUInteger count = reads[url].unsignedIntegerValue;
            [lock unlock];
            return count;
        };
        __block NSUInteger updates = 0;
        YTNextPlaybackArtworkLoader<NSString *> *loader = [[YTNextPlaybackArtworkLoader alloc]
            initWithReader:^NSString *(NSURL *url) {
                assert(!NSThread.isMainThread);
                [lock lock];
                reads[url] = @(reads[url].unsignedIntegerValue + 1);
                [lock unlock];
                if ([url isEqual:stale]) {
                    dispatch_semaphore_signal(staleStarted);
                    WaitForWorker(releaseStale);
                }
                if ([url isEqual:missing]) {
                    dispatch_semaphore_signal(missingStarted);
                    return nil;
                }
                return url.lastPathComponent;
            } update:^{
                assert(NSThread.isMainThread);
                updates++;
            }];

        for (NSUInteger index = 0; index < 100; index++) [loader observeURL:first];
        WaitFor(^BOOL { return updates == 1; });
        assert([[loader artworkForURL:first] isEqualToString:@"first.m4a"]);
        assert(readCount(first) == 1);
        printf("Artwork fixture: 100 refreshes for one track, %lu background read\n", (unsigned long)readCount(first));

        [loader observeURL:stale];
        assert([loader artworkForURL:first] == nil);
        WaitForWorker(staleStarted);
        [loader observeURL:next];
        dispatch_semaphore_signal(releaseStale);
        WaitFor(^BOOL { return updates == 2; });
        assert([loader artworkForURL:stale] == nil);
        assert([[loader artworkForURL:next] isEqualToString:@"next.m4a"]);

        [loader observeURL:missing];
        WaitForWorker(missingStarted);
        for (NSUInteger index = 0; index < 100; index++) [loader observeURL:missing];
        [loader observeURL:nil];
        assert([loader artworkForURL:missing] == nil);
        assert(readCount(missing) == 1 && updates == 2);

        [loader observeURL:next];
        WaitFor(^BOOL { return updates == 3; });
        assert(readCount(next) == 2);
    }
    return 0;
}
