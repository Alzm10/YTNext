#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSArray<NSDictionary<NSString *, id> *> *YTNextLocalChapterMarkers(
    NSArray *markers, NSTimeInterval duration);
FOUNDATION_EXPORT BOOL YTNextLocalChapterTimeIsValid(NSTimeInterval time, NSTimeInterval duration);

NS_ASSUME_NONNULL_END
