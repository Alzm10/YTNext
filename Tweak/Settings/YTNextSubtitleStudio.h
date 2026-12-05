#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT UIViewController *YTNextMakeSubtitleStudio(void);
FOUNDATION_EXPORT UIViewController *YTNextMakeProfileSubtitleStudio(NSDictionary * _Nullable style,
    BOOL (^save)(NSDictionary * _Nullable style));
FOUNDATION_EXPORT void YTNextApplyLocalSubtitleStyle(UILabel *label, NSDictionary<NSString *, NSNumber *> *style);

NS_ASSUME_NONNULL_END
