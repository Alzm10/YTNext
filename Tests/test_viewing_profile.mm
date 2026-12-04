#import "../Tweak/Product/YTNextViewingProfile.h"
#import "../Tweak/Product/YTNextViewingProfileStore.h"
#include <cassert>
#include <cstdio>

static NSMutableDictionary *example() {
    return [@{@"schema": @1, @"id": @"5701C90D-6850-4DAC-A21F-CAC3460C0501", @"name": @" Quiet ",
        @"rules": [@{@"allowlistOnly": @NO, @"allowedChannels": @[@"@Owned", @"CaseSensitive"],
            @"blockedChannels": @[@"@NoThanks"], @"blockedTitles": @[@"Entire Title"],
            @"keywords": @[@"Café", @"word"]} mutableCopy]} mutableCopy];
}

static YTNextViewingProfile *read(NSDictionary *value) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:value options:0 error:nil];
    NSError *error = nil;
    YTNextViewingProfile *profile = [YTNextViewingProfile profileWithJSON:data error:&error];
    assert((error == nil) == (profile != nil));
    return profile;
}

static void testPlaybackStore(YTNextViewingProfile *legacy) {
    NSString *domain = [@"org.ytnext.profiles.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:domain];
    [defaults setDouble:1.5 forKey:@"YTKACE.Preference.Player.CustomRate"];
    YTNextViewingProfileStore *store = [[YTNextViewingProfileStore alloc] initWithDefaults:defaults];
    assert(store.profiles.count == 9);
    assert(store.activeProfile.playback.count == 0 && [store.activeProfile.name isEqual:@"Everyday"]);
    YTNextViewingProfile *learning = store.profiles[1];
    assert([store activateProfile:learning.identifier]);
    assert([store setFavorite:YES forProfile:learning.identifier]);
    assert(![store setFavorite:YES forProfile:NSUUID.UUID]);
    assert([store.activeProfile.playback[@"captions"] isEqual:@1]);
    assert(![store activateTemporaryProfile:NSUUID.UUID duration:1800]);
    assert(![store activateTemporaryProfile:store.profiles.firstObject.identifier duration:0]);
    assert([store activateTemporaryProfile:store.profiles.firstObject.identifier duration:1800]);
    assert(store.hasTemporaryProfile && [store.activeProfile.name isEqual:@"Everyday"]);
    YTNextViewingProfileStore *persisted = [[YTNextViewingProfileStore alloc] initWithDefaults:defaults];
    assert([persisted.favoriteIdentifiers containsObject:learning.identifier]);
    assert(!persisted.hasTemporaryProfile && [persisted.activeProfile.identifier isEqual:learning.identifier]);
    [store endTemporaryProfile];
    assert(!store.hasTemporaryProfile && [store.activeProfile.identifier isEqual:learning.identifier]);
    assert([defaults doubleForKey:@"YTKACE.Preference.Player.CustomRate"] == 1.5);
    assert(![store removeProfile:learning.identifier]);

    YTNextViewingProfile *custom = [legacy profileWithIdentifier:NSUUID.UUID name:@"Fixture Custom"
        playback:@{@"speed": @1.1, @"captions": @2, @"stopAutoplay": @NO} error:nil];
    assert(custom != nil);
    assert([custom decisionForChannel:nil title:@"word"] == YTNextContentBlockedKeyword);
    assert([store saveProfile:custom]);
    assert([store setFavorite:YES forProfile:custom.identifier]);
    assert([store activateProfile:custom.identifier]);
    YTNextViewingProfileStore *reopened = [[YTNextViewingProfileStore alloc] initWithDefaults:defaults];
    assert([reopened.activeProfile.identifier isEqual:custom.identifier]);
    assert([reopened.activeProfile.playback isEqual:custom.playback]);
    assert([reopened.favoriteIdentifiers containsObject:custom.identifier]);
    assert([reopened removeProfile:custom.identifier]);
    assert(![reopened.favoriteIdentifiers containsObject:custom.identifier]);
    assert([reopened.favoriteIdentifiers containsObject:learning.identifier]);
    assert([reopened setFavorite:NO forProfile:learning.identifier]);
    YTNextViewingProfileStore *favoritesReopened = [[YTNextViewingProfileStore alloc] initWithDefaults:defaults];
    assert(favoritesReopened.favoriteIdentifiers.count == 0);
    assert([reopened.activeProfile.name isEqual:@"Everyday"]);
    assert([legacy profileWithIdentifier:NSUUID.UUID name:@"Bad" playback:@{@"speed": @YES} error:nil] == nil);
    assert([legacy profileWithIdentifier:NSUUID.UUID name:@"Bad" playback:@{@"captions": @1.5} error:nil] == nil);
    assert([legacy profileWithIdentifier:NSUUID.UUID name:@"Bad" playback:@{@"stopAutoplay": @1} error:nil] == nil);

    NSDictionary *future = @{@"schema": @99, @"unknown": @"preserve"};
    [defaults setObject:future forKey:YTNextViewingProfileStateKey];
    YTNextViewingProfileStore *unsupported = [[YTNextViewingProfileStore alloc] initWithDefaults:defaults];
    assert(!unsupported.canModify);
    assert(![unsupported activateProfile:learning.identifier]);
    assert(![unsupported setFavorite:YES forProfile:learning.identifier]);
    assert([[defaults objectForKey:YTNextViewingProfileStateKey] isEqual:future]);
    [defaults removePersistentDomainForName:domain];
}

int main() {
    @autoreleasepool {
        YTNextViewingProfile *profile = read(example());
        assert(profile != nil && [profile.name isEqual:@"Quiet"]);
        assert([profile decisionForChannel:@"@OWNED" title:@"WORD"] == YTNextContentAllowlistedChannel);
        assert([profile decisionForChannel:@"@nothanks" title:nil] == YTNextContentBlockedChannel);
        assert([profile decisionForChannel:@"casesensitive" title:@"WORD"] == YTNextContentBlockedKeyword);
        assert([profile decisionForChannel:nil title:@"CAFE\u0301 only"] == YTNextContentBlockedKeyword);
        assert([profile decisionForChannel:nil title:@"ENTIRE TITLE"] == YTNextContentBlockedTitle);
        assert([profile decisionForChannel:nil title:@"Longer than the entire title"] == YTNextContentShow);
        NSArray *sample = @[@{@"title": @"Word here"}, @{@"channel": @"@Owned"}, @{}];
        assert(([[profile previewItems:sample] isEqual:@[@(YTNextContentBlockedKeyword),
            @(YTNextContentAllowlistedChannel), @(YTNextContentShow)]]));
        NSData *data = [profile JSONDataWithError:nil];
        YTNextViewingProfile *copy = [YTNextViewingProfile profileWithJSON:data error:nil];
        assert([copy.identifier isEqual:profile.identifier]);
        assert([[copy JSONDataWithError:nil] isEqual:data]);
        testPlaybackStore(profile);

        NSMutableDictionary *invalid = example();
        invalid[@"schema"] = @YES;
        assert(read(invalid) == nil);
        invalid = example();
        invalid[@"schema"] = @2;
        assert(read(invalid) == nil);
        invalid = example();
        invalid[@"secret"] = @"unused";
        assert(read(invalid) == nil);
        invalid = example();
        invalid[@"rules"][@"blockedChannels"] = @[@"@OWNED"];
        assert(read(invalid) == nil);
        invalid = example();
        invalid[@"rules"][@"keywords"] = @[@"Café", @"CAFE\u0301"];
        assert(read(invalid) == nil);
        invalid = example();
        invalid[@"rules"][@"allowlistOnly"] = @YES;
        assert([read(invalid) decisionForChannel:nil title:nil] == YTNextContentOutsideAllowlist);
        invalid[@"rules"][@"allowedChannels"] = @[];
        assert(read(invalid) == nil);
        std::puts("Viewing profile JSON and normalization fixtures passed");
    }
}
