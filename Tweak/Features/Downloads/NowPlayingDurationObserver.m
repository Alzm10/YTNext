#import "NowPlayingDurationObserver.h"

#import <AVFoundation/AVFoundation.h>

static char YTNextDurationContext;

@implementation YTNextNowPlayingDurationObserver {
    AVPlayerItem *_item;
    void (^_handler)(AVPlayerItem *item);
}

- (instancetype)initWithHandler:(void (^)(AVPlayerItem *))handler {
    self = [super init];
    if (self != nil) {
        _handler = [handler copy];
    }
    return self;
}

- (void)observeItem:(AVPlayerItem *)item {
    if (item == _item) return;
    [_item removeObserver:self forKeyPath:@"duration" context:&YTNextDurationContext];
    _item = item;
    // The caller already reads the current duration after attaching the observer.
    [_item addObserver:self forKeyPath:@"duration" options:0 context:&YTNextDurationContext];
}

- (void)dealloc {
    [_item removeObserver:self forKeyPath:@"duration" context:&YTNextDurationContext];
}

- (void)observeValueForKeyPath:(NSString *)keyPath
                      ofObject:(id)object
                        change:(NSDictionary<NSKeyValueChangeKey, id> *)change
                       context:(void *)context {
    if (context != &YTNextDurationContext) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }
    __weak YTNextNowPlayingDurationObserver *weakSelf = self;
    __weak AVPlayerItem *changedItem = object;
    dispatch_async(dispatch_get_main_queue(), ^{
        YTNextNowPlayingDurationObserver *observer = weakSelf;
        AVPlayerItem *item = changedItem;
        if (observer != nil && item != nil && observer->_item == item) {
            observer->_handler(item);
        }
    });
}

@end
