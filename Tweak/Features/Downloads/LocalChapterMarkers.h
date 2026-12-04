#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSArray<NSDictionary<NSString *, id> *> *YTNextLocalChapterMarkers(
    NSArray *markers, NSTimeInterval duration);
FOUNDATION_EXPORT BOOL YTNextLocalChapterTimeIsValid(NSTimeInterval time, NSTimeInterval duration);

// Uses normalized markers. Returns NaN before the first chapter or when the item cannot be timed.
FOUNDATION_EXPORT NSTimeInterval YTNextLocalChapterEnd(NSArray<NSDictionary<NSString *, id> *> *chapters,
    NSTimeInterval position, NSTimeInterval duration);

NS_ASSUME_NONNULL_END
