#import "PlaybackArtworkLoader.h"

@implementation YTNextPlaybackArtworkLoader {
    id (^_reader)(NSURL *);
    dispatch_block_t _update;
    NSOperationQueue *_queue;
    NSBlockOperation *_operation;
    NSURL *_url;
    id _artwork;
}

- (instancetype)initWithReader:(id (^)(NSURL *))reader update:(dispatch_block_t)update {
    self = [super init];
    if (self != nil) {
        _reader = [reader copy];
        _update = [update copy];
        _queue = [NSOperationQueue new];
        _queue.maxConcurrentOperationCount = 1;
        _queue.qualityOfService = NSQualityOfServiceUserInitiated;
    }
    return self;
}

- (void)observeURL:(NSURL *)url {
    if (_url == url || [_url isEqual:url]) return;
    [_operation cancel];
    _operation = nil;
    _url = [url copy];
    _artwork = nil;
    if (url == nil) return;

    NSBlockOperation *operation = [NSBlockOperation new];
    __weak NSBlockOperation *weakOperation = operation;
    __weak YTNextPlaybackArtworkLoader *weakSelf = self;
    id (^reader)(NSURL *) = _reader;
    [operation addExecutionBlock:^{
        if (weakOperation.isCancelled) return;
        id artwork;
        @autoreleasepool {
            artwork = reader(url);
        }
        if (weakOperation.isCancelled) return;
        dispatch_async(dispatch_get_main_queue(), ^{
            YTNextPlaybackArtworkLoader *loader = weakSelf;
            NSBlockOperation *finished = weakOperation;
            if (loader == nil || finished == nil || loader->_operation != finished) return;
            loader->_operation = nil;
            loader->_artwork = artwork;
            if (artwork != nil) loader->_update();
        });
    }];
    _operation = operation;
    [_queue addOperation:operation];
}

- (id)artworkForURL:(NSURL *)url {
    return [_url isEqual:url] ? _artwork : nil;
}

- (void)dealloc {
    [_operation cancel];
}

@end
