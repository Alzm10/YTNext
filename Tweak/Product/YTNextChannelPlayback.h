#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextChannelSpeedPreferenceKey;
FOUNDATION_EXPORT NSString *_Nullable YTNextCanonicalPlaybackChannelID(id _Nullable candidate);
FOUNDATION_EXPORT NSNumber *_Nullable YTNextValidatedChannelSpeed(id _Nullable value);
FOUNDATION_EXPORT NSDictionary<NSString *, NSNumber *> *_Nullable YTNextValidatedChannelSpeeds(id _Nullable value);

NS_ASSUME_NONNULL_END
