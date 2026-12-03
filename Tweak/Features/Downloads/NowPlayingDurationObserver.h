#import <Foundation/Foundation.h>

@class AVPlayerItem;

NS_ASSUME_NONNULL_BEGIN

@interface YTNextNowPlayingDurationObserver : NSObject

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithHandler:(void (^)(AVPlayerItem *item))handler;

// Update the observed item on the main thread. The handler also runs there.
- (void)observeItem:(nullable AVPlayerItem *)item;

@end

NS_ASSUME_NONNULL_END
