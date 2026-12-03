#import <Foundation/Foundation.h>
#import <assert.h>

#import "../Tweak/Features/Downloads/NowPlayingDurationObserver.h"

// An owned KVO fixture. The observer uses the duration key without reading its value.
@interface DurationSource : NSObject
@property(nonatomic) NSTimeInterval duration;
@end

@implementation DurationSource
@end

static void DrainMainQueue(void) {
    __block BOOL drained = NO;
    dispatch_async(dispatch_get_main_queue(), ^{ drained = YES; });
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5.0];
    while (!drained && [deadline timeIntervalSinceNow] > 0.0) {
        [NSRunLoop.mainRunLoop runMode:NSDefaultRunLoopMode beforeDate:deadline];
    }
    assert(drained);
}

int main(void) {
    @autoreleasepool {
        DurationSource *first = [DurationSource new];
        DurationSource *second = [DurationSource new];
        AVPlayerItem *firstItem = (AVPlayerItem *)(id)first;
        AVPlayerItem *secondItem = (AVPlayerItem *)(id)second;
        NSMutableArray<AVPlayerItem *> *updates = [NSMutableArray array];
        YTNextNowPlayingDurationObserver *observer = [[YTNextNowPlayingDurationObserver alloc]
            initWithHandler:^(AVPlayerItem *item) {
                assert(NSThread.isMainThread);
                [updates addObject:item];
            }];

        [observer observeItem:firstItem];
        [observer observeItem:firstItem];
        DrainMainQueue();
        assert(updates.count == 0);

        dispatch_semaphore_t changed = dispatch_semaphore_create(0);
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_DEFAULT, 0), ^{
            first.duration = 60.0;
            dispatch_semaphore_signal(changed);
        });
        assert(dispatch_semaphore_wait(changed, dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC)) == 0);
        DrainMainQueue();
        assert(updates.count == 1 && updates.firstObject == firstItem);

        first.duration = 90.0;
        [observer observeItem:secondItem];
        first.duration = 100.0;
        second.duration = 35.0;
        DrainMainQueue();
        assert(updates.count == 2 && updates.lastObject == secondItem);

        second.duration = 40.0;
        [observer observeItem:nil];
        second.duration = 45.0;
        DrainMainQueue();
        assert(updates.count == 2);

        [observer observeItem:firstItem];
        first.duration = 110.0;
        __weak YTNextNowPlayingDurationObserver *releasedObserver = observer;
        observer = nil;
        assert(releasedObserver == nil);
        first.duration = 120.0;
        DrainMainQueue();
        assert(updates.count == 2);
    }
    return 0;
}
