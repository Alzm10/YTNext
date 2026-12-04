#import "YTNextViewingProfileStore.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextViewingProfileStateKey = @"YTKACE.Preference.ViewingProfiles";
static const NSUInteger MaximumCustomProfiles = 16;
static const NSUInteger MaximumSavedProfileBytes = 32 * 1024;

static NSArray<YTNextViewingProfile *> *BuiltInProfiles(void) {
    static NSArray<YTNextViewingProfile *> *profiles;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSArray *definitions = @[
            @[@"Everyday", @{}],
            @[@"Learning", @{@"speed": @1.25, @"captions": @1, @"stopAutoplay": @YES}],
            @[@"Focus", @{@"captions": @2, @"stopAutoplay": @YES}],
            @[@"Music", @{@"speed": @1, @"captions": @2}],
            @[@"Cinema", @{@"speed": @1, @"stopAutoplay": @YES}],
            @[@"Bedtime", @{@"speed": @0.85, @"stopAutoplay": @YES}],
            @[@"Minimal", @{@"captions": @2}],
            @[@"Family", @{@"speed": @1, @"stopAutoplay": @YES}],
            @[@"Custom", @{}]
        ];
        NSMutableArray *result = [NSMutableArray arrayWithCapacity:definitions.count];
        [definitions enumerateObjectsUsingBlock:^(NSArray *definition, NSUInteger index, __unused BOOL *stop) {
            NSString *identifier = [NSString stringWithFormat:@"C29C05DC-6659-4789-87A1-%012lu", (unsigned long)index + 1];
            NSDictionary *record = @{@"schema": @2, @"id": identifier, @"name": definition[0],
                @"playback": definition[1], @"rules": @{@"allowlistOnly": @NO, @"allowedChannels": @[],
                    @"blockedChannels": @[], @"blockedTitles": @[], @"keywords": @[]}};
            NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:nil];
            YTNextViewingProfile *profile = [YTNextViewingProfile profileWithJSON:data error:nil];
            if (profile != nil) [result addObject:profile];
        }];
        profiles = [result copy];
    });
    return profiles;
}

@implementation YTNextViewingProfileStore {
    NSUserDefaults *_defaults;
    NSArray<YTNextViewingProfile *> *_customProfiles;
    NSSet<NSUUID *> *_favoriteIdentifiers;
    YTNextViewingProfile *_activeProfile;
    YTNextViewingProfile *_temporaryProfile;
    NSTimeInterval _temporaryDeadline;
    BOOL _canModify;
}

+ (instancetype)sharedStore {
    static YTNextViewingProfileStore *store;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        store = [[self alloc] initWithDefaults:NSUserDefaults.standardUserDefaults];
    });
    return store;
}

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) {
        _defaults = defaults;
        _customProfiles = @[];
        _favoriteIdentifiers = [NSSet set];
        _activeProfile = BuiltInProfiles().firstObject;
        id record = [defaults objectForKey:YTNextViewingProfileStateKey];
        _canModify = record == nil || [self loadRecord:record];
    }
    return self;
}

- (BOOL)loadRecord:(id)record {
    if (![record isKindOfClass:NSDictionary.class] || ![record[@"schema"] isEqual:@1]
        || CFGetTypeID((__bridge CFTypeRef)record[@"schema"]) == CFBooleanGetTypeID()
        || ![record[@"active"] isKindOfClass:NSString.class] || [record[@"active"] length] != 36) return NO;
    id rows = record[@"profiles"];
    if (![rows isKindOfClass:NSArray.class] || [rows count] > MaximumCustomProfiles) return NO;
    NSMutableArray *profiles = [NSMutableArray array];
    NSMutableSet *identifiers = [NSMutableSet set];
    for (id data in rows) {
        if (![data isKindOfClass:NSData.class] || [data length] > MaximumSavedProfileBytes) return NO;
        YTNextViewingProfile *profile = [YTNextViewingProfile profileWithJSON:data error:nil];
        if (profile == nil || [self isBuiltIn:profile.identifier] || [identifiers containsObject:profile.identifier]) return NO;
        [identifiers addObject:profile.identifier];
        [profiles addObject:profile];
    }
    NSArray<YTNextViewingProfile *> *all = [BuiltInProfiles() arrayByAddingObjectsFromArray:profiles];
    id rawFavorites = record[@"favorites"];
    NSArray *favorites = [rawFavorites isKindOfClass:NSArray.class] && [rawFavorites count] <= all.count
        ? rawFavorites : @[];
    NSSet *savedFavorites = [NSSet setWithArray:favorites];
    NSMutableSet<NSUUID *> *eligibleFavorites = [NSMutableSet set];
    for (YTNextViewingProfile *profile in all) {
        if ([savedFavorites containsObject:profile.identifier.UUIDString]) [eligibleFavorites addObject:profile.identifier];
    }
    for (YTNextViewingProfile *profile in all) {
        if ([profile.identifier.UUIDString isEqual:record[@"active"]]) {
            _activeProfile = profile;
            _customProfiles = [profiles copy];
            _favoriteIdentifiers = [eligibleFavorites copy];
            return YES;
        }
    }
    return NO;
}

- (NSArray<YTNextViewingProfile *> *)profiles {
    @synchronized (self) { return [BuiltInProfiles() arrayByAddingObjectsFromArray:_customProfiles]; }
}

- (YTNextViewingProfile *)activeProfile {
    @synchronized (self) {
        [self expireTemporaryProfile];
        return _temporaryProfile ?: _activeProfile;
    }
}

- (NSSet<NSUUID *> *)favoriteIdentifiers {
    @synchronized (self) { return _favoriteIdentifiers; }
}

- (BOOL)canModify { return _canModify; }

- (void)expireTemporaryProfile {
    if (_temporaryProfile != nil && NSProcessInfo.processInfo.systemUptime >= _temporaryDeadline) {
        _temporaryProfile = nil;
    }
}

- (BOOL)hasTemporaryProfile {
    @synchronized (self) {
        [self expireTemporaryProfile];
        return _temporaryProfile != nil;
    }
}

- (BOOL)isBuiltIn:(NSUUID *)identifier {
    for (YTNextViewingProfile *profile in BuiltInProfiles()) {
        if ([profile.identifier isEqual:identifier]) return YES;
    }
    return NO;
}

// The caller holds the store lock. One defaults record commits the list, selection and favorites together.
- (BOOL)commitProfiles:(NSArray<YTNextViewingProfile *> *)profiles active:(YTNextViewingProfile *)active
    favorites:(NSSet<NSUUID *> *)favorites {
    if (!_canModify || profiles.count > MaximumCustomProfiles) return NO;
    NSMutableArray *records = [NSMutableArray arrayWithCapacity:profiles.count];
    for (YTNextViewingProfile *profile in profiles) {
        NSData *data = [profile JSONDataWithError:nil];
        if (data == nil || data.length > MaximumSavedProfileBytes) return NO;
        [records addObject:data];
    }
    NSMutableArray *favoriteIDs = [NSMutableArray arrayWithCapacity:favorites.count];
    for (YTNextViewingProfile *profile in [BuiltInProfiles() arrayByAddingObjectsFromArray:profiles]) {
        if ([favorites containsObject:profile.identifier]) [favoriteIDs addObject:profile.identifier.UUIDString];
    }
    [_defaults setObject:@{@"schema": @1, @"profiles": records, @"active": active.identifier.UUIDString,
        @"favorites": favoriteIDs}
                 forKey:YTNextViewingProfileStateKey];
    _customProfiles = [profiles copy];
    _activeProfile = active;
    _favoriteIdentifiers = [favorites copy];
    return YES;
}

- (BOOL)activateProfile:(NSUUID *)identifier {
    @synchronized (self) {
        for (YTNextViewingProfile *profile in self.profiles) {
            if ([profile.identifier isEqual:identifier]) {
                BOOL applied = _canModify && (profile == _activeProfile ||
                    [self commitProfiles:_customProfiles active:profile favorites:_favoriteIdentifiers]);
                if (applied) _temporaryProfile = nil;
                return applied;
            }
        }
        return NO;
    }
}

- (BOOL)activateTemporaryProfile:(NSUUID *)identifier duration:(NSTimeInterval)seconds {
    if (!_canModify || !isfinite(seconds) || seconds <= 0.0 || seconds > 4 * 60 * 60) return NO;
    @synchronized (self) {
        for (YTNextViewingProfile *profile in self.profiles) {
            if (![profile.identifier isEqual:identifier]) continue;
            _temporaryDeadline = NSProcessInfo.processInfo.systemUptime + seconds;
            _temporaryProfile = profile;
            return YES;
        }
        return NO;
    }
}

- (void)endTemporaryProfile {
    @synchronized (self) { _temporaryProfile = nil; }
}

- (BOOL)saveProfile:(YTNextViewingProfile *)profile {
    if ([self isBuiltIn:profile.identifier]) return NO;
    @synchronized (self) {
        NSMutableArray *profiles = [_customProfiles mutableCopy];
        NSUInteger existing = [profiles indexOfObjectPassingTest:^BOOL(YTNextViewingProfile *candidate,
            __unused NSUInteger index, __unused BOOL *stop) {
            return [candidate.identifier isEqual:profile.identifier];
        }];
        if (existing == NSNotFound) [profiles addObject:profile];
        else profiles[existing] = profile;
        BOOL saved = [self commitProfiles:profiles active:[_activeProfile.identifier isEqual:profile.identifier]
            ? profile : _activeProfile favorites:_favoriteIdentifiers];
        if (saved && [_temporaryProfile.identifier isEqual:profile.identifier]) _temporaryProfile = profile;
        return saved;
    }
}

- (BOOL)setFavorite:(BOOL)favorite forProfile:(NSUUID *)identifier {
    @synchronized (self) {
        if (!_canModify) return NO;
        for (YTNextViewingProfile *profile in self.profiles) {
            if (![profile.identifier isEqual:identifier]) continue;
            if ([_favoriteIdentifiers containsObject:identifier] == favorite) return YES;
            NSMutableSet *updated = [_favoriteIdentifiers mutableCopy];
            if (favorite) [updated addObject:identifier];
            else [updated removeObject:identifier];
            return [self commitProfiles:_customProfiles active:_activeProfile favorites:updated];
        }
        return NO;
    }
}

- (BOOL)removeProfile:(NSUUID *)identifier {
    @synchronized (self) {
        NSMutableArray *profiles = [_customProfiles mutableCopy];
        for (YTNextViewingProfile *profile in _customProfiles) {
            if (![profile.identifier isEqual:identifier]) continue;
            [profiles removeObject:profile];
            NSMutableSet *favorites = [_favoriteIdentifiers mutableCopy];
            [favorites removeObject:identifier];
            BOOL removed = [self commitProfiles:profiles active:[_activeProfile.identifier isEqual:identifier]
                ? BuiltInProfiles().firstObject : _activeProfile favorites:favorites];
            if (removed && [_temporaryProfile.identifier isEqual:identifier]) _temporaryProfile = nil;
            return removed;
        }
        return NO;
    }
}

@end
