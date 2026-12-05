#import <AVFoundation/AVFoundation.h>
#import "LocalAudioDSP.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextLocalAudioSettingsKey;
FOUNDATION_EXPORT NSNotificationName const YTNextLocalAudioSettingsChanged;
FOUNDATION_EXPORT NSDictionary<NSString *, id> *YTNextLocalAudioSettings(id _Nullable stored);
FOUNDATION_EXPORT void YTNextSaveLocalAudioSettings(NSDictionary<NSString *, id> *settings);
FOUNDATION_EXPORT BOOL YTNextLocalAudioProcessingEnabled(NSDictionary<NSString *, id> *settings);
FOUNDATION_EXPORT AVAudioMix * _Nullable YTNextLocalAudioMix(
    AVAssetTrack *track, NSDictionary<NSString *, id> *settings);

NS_ASSUME_NONNULL_END
