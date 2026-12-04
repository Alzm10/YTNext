#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextLocalSpeedPresetsKey;
FOUNDATION_EXPORT NSArray<NSNumber *> *YTNextDefaultLocalSpeedPresets(void);
FOUNDATION_EXPORT NSArray<NSNumber *> *_Nullable YTNextValidateLocalSpeedPresets(id _Nullable value);
FOUNDATION_EXPORT NSArray<NSNumber *> *_Nullable YTNextParseLocalSpeedPresets(NSString *text);
FOUNDATION_EXPORT NSString *YTNextLocalSpeedPresetText(NSArray<NSNumber *> *presets);
FOUNDATION_EXPORT NSArray<NSNumber *> *YTNextLocalSpeedMenu(NSUserDefaults *defaults, double currentRate);

NS_ASSUME_NONNULL_END
