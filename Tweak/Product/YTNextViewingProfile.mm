#import "YTNextViewingProfile.h"
#import "LocalContentRules.hpp"
#import "YTNextAppearance.h"
#import "YTNextLocalGestureSettings.h"
#import "YTNextLocalSubtitleStyle.h"
#import <CoreFoundation/CoreFoundation.h>
#include <utility>
#include <cmath>

static NSString *const ProfileErrorDomain = @"YTNextViewingProfile";
static const NSUInteger MaximumProfileBytes = 1024 * 1024;
static const NSUInteger MaximumRulesPerList = 500;
static const NSUInteger MaximumPreviewItems = 1000;

static void ProfileError(NSError **error, NSString *description) {
    if (error) *error = [NSError errorWithDomain:ProfileErrorDomain code:1
        userInfo:@{NSLocalizedDescriptionKey: description}];
}

static NSString *Trimmed(NSString *value) {
    return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static NSString *Fold(NSString *value) {
    NSLocale *locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    return [[Trimmed(value) precomposedStringWithCanonicalMapping]
        stringByFoldingWithOptions:NSCaseInsensitiveSearch locale:locale];
}

static NSString *CanonicalChannel(NSString *value) {
    NSString *trimmed = Trimmed(value);
    return [trimmed hasPrefix:@"@"] ? Fold(trimmed) : trimmed;
}

static bool ValidText(id text, NSUInteger limit) {
    return [text isKindOfClass:NSString.class] && [text length] > 0 && [text length] <= limit &&
        [text UTF8String] != NULL &&
        [text rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound;
}

static bool ExactKeys(NSDictionary *value, NSArray<NSString *> *keys) {
    return [value isKindOfClass:NSDictionary.class] &&
        [[NSSet setWithArray:value.allKeys] isEqualToSet:[NSSet setWithArray:keys]];
}

static bool IsBoolean(id value) {
    return [value isKindOfClass:NSNumber.class] &&
        CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID();
}

static BOOL ValidPlayback(id value) {
    if (![value isKindOfClass:NSDictionary.class] || [value count] > 3) return NO;
    for (NSString *key in value) {
        id number = value[key];
        if (![number isKindOfClass:NSNumber.class]) return NO;
        double raw = [number doubleValue];
        if ([key isEqual:@"speed"]) {
            if (IsBoolean(number) || !std::isfinite(raw) || raw < 0.25 || raw > 5.0) return NO;
        } else if ([key isEqual:@"captions"]) {
            if (IsBoolean(number) || raw != [number integerValue] || raw < 0 || raw > 2) return NO;
        } else if ([key isEqual:@"stopAutoplay"]) {
            if (!IsBoolean(number)) return NO;
        } else {
            return NO;
        }
    }
    return YES;
}

static BOOL MatchesStudioChoices(id input, NSDictionary *normalized) {
    if (![input isKindOfClass:NSDictionary.class] || ![input isEqual:normalized]) return NO;
    for (id value in [input allValues]) if (IsBoolean(value)) return NO;
    return YES;
}

static BOOL ValidOverrides(id value) {
    if (![value isKindOfClass:NSDictionary.class] || [value count] > 7) return NO;
    for (NSString *key in value) {
        id choice = value[key];
        if ([key isEqual:@"appearance"]) {
            if (YTNextValidateAppearance(choice) == nil) return NO;
        } else if ([key isEqual:@"gestures"]) {
            if (!MatchesStudioChoices(choice, YTNextLocalGestureSettings(choice))) return NO;
        } else if ([key isEqual:@"subtitles"]) {
            if (!MatchesStudioChoices(choice, YTNextLocalSubtitleStyle(choice))) return NO;
        } else if ([key isEqual:@"localAutoplay"] || [key isEqual:@"localRepeat"]) {
            if (!IsBoolean(choice)) return NO;
        } else if ([key isEqual:@"sleepMinutes"] || [key isEqual:@"sessionMinutes"]) {
            if (![choice isKindOfClass:NSNumber.class] || IsBoolean(choice)) return NO;
            double minutes = [choice doubleValue];
            if (!std::isfinite(minutes) || minutes != std::floor(minutes) ||
                minutes < 1 || minutes > ([key isEqual:@"sleepMinutes"] ? 720 : 240)) return NO;
        } else {
            return NO;
        }
    }
    return YES;
}

static NSArray<NSString *> *ParseRules(id value, bool channel, std::vector<std::string> &output) {
    if (![value isKindOfClass:NSArray.class] || [value count] > MaximumRulesPerList) return nil;
    NSMutableArray *clean = [NSMutableArray arrayWithCapacity:[value count]];
    NSMutableSet *seen = [NSMutableSet set];
    for (id candidate in value) {
        if (!ValidText(candidate, channel ? 128 : 200)) return nil;
        NSString *entry = Trimmed(candidate);
        NSString *canonical = channel ? CanonicalChannel(entry) : Fold(entry);
        if (canonical.length == 0 || [seen containsObject:canonical] ||
            (channel && ([canonical isEqual:@"@"] ||
            [canonical rangeOfCharacterFromSet:NSCharacterSet.whitespaceCharacterSet].location != NSNotFound))) {
            return nil;
        }
        [seen addObject:canonical];
        [clean addObject:entry];
        output.emplace_back(canonical.UTF8String);
    }
    return clean;
}

static std::string UTF8(NSString *value) {
    NSData *bytes = [value dataUsingEncoding:NSUTF8StringEncoding];
    return bytes.length == 0 ? std::string() :
        std::string(static_cast<const char *>(bytes.bytes), bytes.length);
}

static YTNextContentDecision Decision(ytnext::FilterDecision decision) {
    switch (decision) {
        case ytnext::FilterDecision::show: return YTNextContentShow;
        case ytnext::FilterDecision::allowlistedChannel: return YTNextContentAllowlistedChannel;
        case ytnext::FilterDecision::blockedChannel: return YTNextContentBlockedChannel;
        case ytnext::FilterDecision::outsideAllowlist: return YTNextContentOutsideAllowlist;
        case ytnext::FilterDecision::blockedTitle: return YTNextContentBlockedTitle;
        case ytnext::FilterDecision::blockedKeyword: return YTNextContentBlockedKeyword;
    }
    return YTNextContentShow;
}

@implementation YTNextViewingProfile {
    NSDictionary *_record;
    ytnext::LocalContentRules _filters;
}

- (instancetype)initWithIdentifier:(NSUUID *)identifier name:(NSString *)name
                           record:(NSDictionary *)record filters:(ytnext::LocalContentRules)filters {
    self = [super init];
    if (self) {
        _identifier = identifier;
        _name = [name copy];
        _record = [record copy];
        _contentRules = [_record[@"rules"] copy];
        _playback = [_record[@"playback"] copy] ?: @{};
        _overrides = [_record[@"overrides"] copy] ?: @{};
        _filters = std::move(filters);
    }
    return self;
}

+ (instancetype)profileWithJSON:(NSData *)data error:(NSError **)error {
    if (data.length == 0 || data.length > MaximumProfileBytes) {
        ProfileError(error, @"The profile file is empty or exceeds the size limit.");
        return nil;
    }
    id raw = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (raw == nil) return nil;
    id schema = [raw isKindOfClass:NSDictionary.class] ? raw[@"schema"] : nil;
    BOOL legacy = [schema isEqual:@1] && !IsBoolean(schema);
    BOOL versionTwo = [schema isEqual:@2] &&
        ExactKeys(raw, @[@"schema", @"id", @"name", @"rules", @"playback"]);
    BOOL versionThree = [schema isEqual:@3] &&
        ExactKeys(raw, @[@"schema", @"id", @"name", @"rules", @"playback", @"overrides"]) &&
        ValidOverrides(raw[@"overrides"]);
    BOOL current = (versionTwo || versionThree) && ValidPlayback(raw[@"playback"]);
    if ((!legacy && !current) || (legacy && !ExactKeys(raw, @[@"schema", @"id", @"name", @"rules"])) ||
        !ValidText(raw[@"id"], 36) || !ValidText(raw[@"name"], 80)) {
        ProfileError(error, @"The viewing profile version or fields are invalid.");
        return nil;
    }
    NSUUID *identifier = [[NSUUID alloc] initWithUUIDString:raw[@"id"]];
    NSString *name = Trimmed(raw[@"name"]);
    NSDictionary *input = raw[@"rules"];
    if (identifier == nil || name.length == 0 ||
        !ExactKeys(input, @[@"allowlistOnly", @"allowedChannels", @"blockedChannels", @"blockedTitles", @"keywords"]) ||
        !IsBoolean(input[@"allowlistOnly"])) {
        ProfileError(error, @"The viewing profile rules are invalid.");
        return nil;
    }
    ytnext::LocalContentRules filters;
    filters.allowlistOnly = [input[@"allowlistOnly"] boolValue];
    NSArray *allowed = ParseRules(input[@"allowedChannels"], true, filters.allowedChannels);
    NSArray *blocked = ParseRules(input[@"blockedChannels"], true, filters.blockedChannels);
    NSArray *titles = ParseRules(input[@"blockedTitles"], false, filters.blockedTitles);
    NSArray *keywords = ParseRules(input[@"keywords"], false, filters.keywords);
    if (!allowed || !blocked || !titles || !keywords || (filters.allowlistOnly && allowed.count == 0)) {
        ProfileError(error, @"A viewing rule is blank, invalid, duplicated, or missing.");
        return nil;
    }
    NSMutableSet *channelKeys = [NSMutableSet set];
    for (NSString *channel in allowed) [channelKeys addObject:CanonicalChannel(channel)];
    for (NSString *channel in blocked) {
        if ([channelKeys containsObject:CanonicalChannel(channel)]) {
            ProfileError(error, @"A channel appears in both the allowlist and blocklist.");
            return nil;
        }
    }
    NSMutableDictionary *record = [@{@"schema": schema, @"id": identifier.UUIDString, @"name": name,
        @"rules": @{@"allowlistOnly": @(filters.allowlistOnly), @"allowedChannels": allowed,
            @"blockedChannels": blocked, @"blockedTitles": titles, @"keywords": keywords}} mutableCopy];
    if (current) record[@"playback"] = raw[@"playback"];
    if (versionThree) record[@"overrides"] = raw[@"overrides"];
    return [[self alloc] initWithIdentifier:identifier name:name record:record filters:std::move(filters)];
}

- (instancetype)profileWithIdentifier:(NSUUID *)identifier name:(NSString *)name
    playback:(NSDictionary<NSString *, NSNumber *> *)playback error:(NSError **)error {
    if (!ValidPlayback(playback) || !ValidText(name, 80) || identifier == nil) {
        ProfileError(error, @"The viewing profile preferences are invalid.");
        return nil;
    }
    NSMutableDictionary *updated = [_record mutableCopy];
    updated[@"schema"] = _record[@"overrides"] == nil ? @2 : @3;
    updated[@"id"] = identifier.UUIDString;
    updated[@"name"] = name;
    updated[@"playback"] = playback;
    NSData *data = [NSJSONSerialization dataWithJSONObject:updated options:0 error:error];
    return data == nil ? nil : [YTNextViewingProfile profileWithJSON:data error:error];
}

- (instancetype)profileWithOverrides:(NSDictionary<NSString *, id> *)overrides error:(NSError **)error {
    if (!ValidOverrides(overrides)) {
        ProfileError(error, @"The viewing profile Studio settings are invalid.");
        return nil;
    }
    NSMutableDictionary *updated = [_record mutableCopy];
    updated[@"schema"] = @3;
    updated[@"playback"] = self.playback;
    updated[@"overrides"] = overrides;
    NSData *data = [NSJSONSerialization dataWithJSONObject:updated options:0 error:error];
    return data == nil ? nil : [YTNextViewingProfile profileWithJSON:data error:error];
}

- (instancetype)profileWithContentRules:(NSDictionary<NSString *, id> *)rules error:(NSError **)error {
    NSMutableDictionary *updated = [_record mutableCopy];
    updated[@"rules"] = rules;
    if (![NSJSONSerialization isValidJSONObject:updated]) {
        ProfileError(error, @"The viewing profile rules are invalid.");
        return nil;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:updated options:0 error:error];
    return data == nil ? nil : [YTNextViewingProfile profileWithJSON:data error:error];
}

- (NSData *)JSONDataWithError:(NSError **)error {
    return [NSJSONSerialization dataWithJSONObject:_record options:NSJSONWritingSortedKeys error:error];
}

- (BOOL)hasContentRules {
    return !_filters.allowedChannels.empty() || !_filters.blockedChannels.empty() ||
        !_filters.blockedTitles.empty() || !_filters.keywords.empty();
}

- (YTNextContentDecision)decisionForChannel:(NSString *)channel title:(NSString *)title {
    return Decision(_filters.evaluate(UTF8(CanonicalChannel(channel)), UTF8(Fold(title))));
}

- (NSArray<NSNumber *> *)previewItems:(NSArray<NSDictionary<NSString *, NSString *> *> *)items {
    NSUInteger count = MIN(items.count, MaximumPreviewItems);
    NSMutableArray<NSNumber *> *result = [NSMutableArray arrayWithCapacity:count];
    for (NSUInteger index = 0; index < count; index++) {
        NSDictionary *item = items[index];
        id channel = [item isKindOfClass:NSDictionary.class] ? item[@"channel"] : nil;
        id title = [item isKindOfClass:NSDictionary.class] ? item[@"title"] : nil;
        [result addObject:@([self decisionForChannel:[channel isKindOfClass:NSString.class] ? channel : nil
            title:[title isKindOfClass:NSString.class] ? title : nil])];
    }
    return [result copy];
}

@end
