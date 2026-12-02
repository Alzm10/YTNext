#import <Foundation/Foundation.h>

static NSString *const YTNextFavoritesKey = @"YTNext.Settings.Favorites";
static NSString *const YTNextRecentSettingsKey = @"YTNext.Settings.RecentChanges";
static const NSUInteger YTNextFavoritesLimit = 64;
static const NSUInteger YTNextRecentSettingsLimit = 20;

static inline BOOL YTNextIsOrganizableSetting(id key) {
    NSString *prefix = @"YTKACE.Preference.";
    return [key isKindOfClass:NSString.class] && [key hasPrefix:prefix] &&
        [key length] > prefix.length && [key length] <= 160;
}

static inline NSArray<NSString *> *YTNextOrderedSettings(NSUserDefaults *defaults,
                                                         NSString *storageKey, NSUInteger limit) {
    id stored = [defaults objectForKey:storageKey];
    if (![stored isKindOfClass:NSArray.class] || limit == 0) return @[];
    NSMutableOrderedSet<NSString *> *result = [NSMutableOrderedSet orderedSet];
    for (id key in stored) {
        if (YTNextIsOrganizableSetting(key)) [result addObject:key];
        if (result.count >= limit) break;
    }
    return [result.array copy];
}

static inline BOOL YTNextSetFavoriteSetting(NSUserDefaults *defaults, NSString *key, BOOL favorite) {
    if (!YTNextIsOrganizableSetting(key)) return NO;
    @synchronized (defaults) {
        NSArray<NSString *> *current = YTNextOrderedSettings(defaults, YTNextFavoritesKey, YTNextFavoritesLimit);
        if ([current containsObject:key] == favorite) return YES;
        if (favorite && current.count >= YTNextFavoritesLimit) return NO;
        NSMutableArray<NSString *> *updated = [current mutableCopy];
        if (favorite) [updated addObject:key];
        else [updated removeObject:key];
        [defaults setObject:updated forKey:YTNextFavoritesKey];
        return YES;
    }
}

static inline void YTNextRecordSettingsChange(NSUserDefaults *defaults, NSString *key, id before, id after) {
    if (!YTNextIsOrganizableSetting(key) || before == after || [before isEqual:after]) return;
    @synchronized (defaults) {
        NSArray<NSString *> *current = YTNextOrderedSettings(defaults, YTNextRecentSettingsKey,
                                                            YTNextRecentSettingsLimit);
        if ([current.firstObject isEqualToString:key]) return;
        NSMutableArray<NSString *> *updated = [current mutableCopy];
        [updated removeObject:key];
        [updated insertObject:key atIndex:0];
        if (updated.count > YTNextRecentSettingsLimit) [updated removeLastObject];
        [defaults setObject:updated forKey:YTNextRecentSettingsKey];
    }
}
