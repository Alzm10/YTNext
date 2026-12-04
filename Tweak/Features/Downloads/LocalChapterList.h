#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT UIViewController *YTNextMakeLocalChapterList(
    NSArray<NSDictionary<NSString *, id> *> *chapters, BOOL (^selectChapter)(NSTimeInterval));

NS_ASSUME_NONNULL_END
