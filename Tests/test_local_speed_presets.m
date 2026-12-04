#import "../Tweak/Product/YTNextLocalSpeedPresets.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSArray *presets = YTNextParseLocalSpeedPresets(@" 1.25 0.75 1.50 \n 2");
        assert(([presets isEqual:@[@1.25, @0.75, @1.5, @2]]));
        assert([YTNextParseLocalSpeedPresets(YTNextLocalSpeedPresetText(presets)) isEqual:presets]);
        assert(YTNextParseLocalSpeedPresets(@"") == nil);
        assert(YTNextParseLocalSpeedPresets(@"0.2 1.0") == nil);
        assert(YTNextParseLocalSpeedPresets(@"1.5 1.50") == nil);
        assert(YTNextParseLocalSpeedPresets(@"1e0") == nil);
        assert(YTNextParseLocalSpeedPresets(@"1.055") == nil);
        assert(YTNextValidateLocalSpeedPresets(@[@YES]) == nil);
        NSString *suite = [@"org.ytnext.presets.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        assert([YTNextLocalSpeedMenu(defaults, 1) isEqual:YTNextDefaultLocalSpeedPresets()]);
        [defaults setObject:presets forKey:YTNextLocalSpeedPresetsKey];
        assert(YTNextLocalSpeedMenu(defaults, 1).count == presets.count + 1);
        assert([defaults arrayForKey:YTNextLocalSpeedPresetsKey].count == presets.count);
        [defaults removePersistentDomainForName:suite];
    }
}
