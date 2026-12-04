#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, YTNextLocalGestureAction) {
    YTNextLocalGestureOff,
    YTNextLocalGestureDirectionalSeek,
    YTNextLocalGesturePlayPause,
    YTNextLocalGestureSpeedMenu,
    YTNextLocalGestureCaptions,
    YTNextLocalGesturePlayerOptions,
};

FOUNDATION_EXPORT NSString *const YTNextLocalGestureSettingsKey;
FOUNDATION_EXPORT NSDictionary<NSString *, NSNumber *> *YTNextLocalGestureSettings(id _Nullable stored);

NS_ASSUME_NONNULL_END
