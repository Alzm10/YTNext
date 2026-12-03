#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

// Holds at most the current item's artwork. Call its public methods on the main thread.
@interface YTNextPlaybackArtworkLoader<__covariant ArtworkType> : NSObject

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithReader:(nullable ArtworkType (^)(NSURL *url))reader
                        update:(dispatch_block_t)update;
- (void)observeURL:(nullable NSURL *)url;
- (nullable ArtworkType)artworkForURL:(nullable NSURL *)url;

@end

NS_ASSUME_NONNULL_END
