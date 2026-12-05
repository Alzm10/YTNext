#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT UIViewController *YTNextMakeControlCenter(void);
FOUNDATION_EXPORT UIViewController *YTNextMakeProfileGestureStudio(NSDictionary * _Nullable settings,
    BOOL (^save)(NSDictionary * _Nullable settings));

FOUNDATION_EXPORT NSArray<NSDictionary *> *YTNextControlCenterSearchRecords(void);

NS_ASSUME_NONNULL_END
