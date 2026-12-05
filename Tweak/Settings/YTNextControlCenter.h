#import <UIKit/UIKit.h>

FOUNDATION_EXPORT UIViewController *YTNextMakeControlCenter(void);
FOUNDATION_EXPORT UIViewController *YTNextMakeProfileGestureStudio(NSDictionary * _Nullable settings,
    BOOL (^save)(NSDictionary * _Nullable settings));

FOUNDATION_EXPORT NSArray<NSDictionary *> *YTNextControlCenterSearchRecords(void);
