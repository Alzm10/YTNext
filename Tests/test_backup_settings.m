#import "../Tweak/Features/Downloads/BackupSettingsValidation.h"

#include <assert.h>

int main(void) {
    @autoreleasepool {
        assert(YTNextBackupSettingsAreValid(@{}));
        assert(YTNextBackupSettingsAreValid(@{
            @"YTKACE.Preference.Gestures.Enabled": @YES,
            @"YTKACE.Preference.Tabs.Order": @[@"home", @"ytkace"]
        }));
        assert(!YTNextBackupSettingsAreValid(@{
            @"YTKACE.Preference.Gestures.Enabled": @YES,
            @"AppleLanguages": @[@"en"]
        }));
        assert(!YTNextBackupSettingsAreValid(@{@"YTKACE.Preference.": @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@42: @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@"YTNext.Launch.SafeMode": @YES}));
        assert(!YTNextBackupSettingsAreValid(@{@"YTKACE.Preference.Gestures.Enabled": [NSObject new]}));
        assert(!YTNextBackupSettingsAreValid(@[]));
        assert(!YTNextBackupSettingsAreValid(nil));
    }
    return 0;
}
