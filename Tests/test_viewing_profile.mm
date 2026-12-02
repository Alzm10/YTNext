#import "../Tweak/Product/YTNextViewingProfile.h"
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
