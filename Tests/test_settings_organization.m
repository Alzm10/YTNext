#import "../Tweak/Settings/YTNextSettingsOrganization.h"
#include <assert.h>
#include <stdio.h>

int main(void) {
    @autoreleasepool {
        NSString *suite = [@"YTNext.Fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        NSString *first = @"YTKACE.Preference.Owned.First";
        NSString *second = @"YTKACE.Preference.Owned.Second";
        [defaults setObject:@[@2, @"other.app.private", first, first] forKey:YTNextFavoritesKey];
        assert([YTNextOrderedSettings(defaults, YTNextFavoritesKey, YTNextFavoritesLimit) isEqual:@[first]]);
        assert(!YTNextSetFavoriteSetting(defaults, @"other.app.private", YES));
        assert(YTNextSetFavoriteSetting(defaults, second, YES));
        assert(YTNextSetFavoriteSetting(defaults, first, YES));
        assert(([YTNextOrderedSettings(defaults, YTNextFavoritesKey, YTNextFavoritesLimit) isEqual:@[first, second]]));
        assert(YTNextSetFavoriteSetting(defaults, first, NO));
        assert([YTNextOrderedSettings(defaults, YTNextFavoritesKey, YTNextFavoritesLimit) isEqual:@[second]]);

        YTNextRecordSettingsChange(defaults, first, @1, @1);
        YTNextRecordSettingsChange(defaults, @"other.app.private", nil, @"owned fixture");
        assert([defaults objectForKey:YTNextRecentSettingsKey] == nil);
        YTNextRecordSettingsChange(defaults, first, nil, @1);
        YTNextRecordSettingsChange(defaults, second, @0, @1);
        assert(([YTNextOrderedSettings(defaults, YTNextRecentSettingsKey, YTNextRecentSettingsLimit) isEqual:@[second, first]]));
        YTNextRecordSettingsChange(defaults, first, @"old", @"new");
        assert(([YTNextOrderedSettings(defaults, YTNextRecentSettingsKey, YTNextRecentSettingsLimit) isEqual:@[first, second]]));

        for (NSUInteger index = 0; index < YTNextFavoritesLimit; index++) {
            NSString *key = [NSString stringWithFormat:@"YTKACE.Preference.Fixture.%lu", (unsigned long)index];
            BOOL added = YTNextSetFavoriteSetting(defaults, key, YES);
            assert(added == (index + 1 < YTNextFavoritesLimit));
            YTNextRecordSettingsChange(defaults, key, @0, @1);
        }
        assert(YTNextOrderedSettings(defaults, YTNextFavoritesKey, YTNextFavoritesLimit).count == YTNextFavoritesLimit);
        assert(YTNextOrderedSettings(defaults, YTNextRecentSettingsKey, YTNextRecentSettingsLimit).count == YTNextRecentSettingsLimit);
        assert(![[defaults arrayForKey:YTNextRecentSettingsKey] containsObject:@"old"]);
        [defaults removePersistentDomainForName:suite];
    }
    puts("Settings organization fixtures passed");
    return 0;
}
