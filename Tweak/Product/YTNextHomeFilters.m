#import "YTNextHomeFilters.h"
#import "YTNextViewingProfileStore.h"
#import "../Runtime/ModuleRegistry.h"

#import <CoreFoundation/CoreFoundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#include <math.h>

NSString *const YTNextHomeFiltersKey = @"YTKACE.Preference.Feed.LocalFilters";

static BOOL IsASCIIIdentifier(id value, NSUInteger length) {
    if (![value isKindOfClass:NSString.class] || [value length] != length) return NO;
    for (NSUInteger index = 0; index < length; index++) {
        unichar c = [value characterAtIndex:index];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) return NO;
    }
    return YES;
}

NSString *YTNextChannelIdentifier(NSString *value) {
    if (![value isKindOfClass:NSString.class] || value.length > 256) return nil;
    NSString *candidate = [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (IsASCIIIdentifier(candidate, 24) && [candidate hasPrefix:@"UC"]) return candidate;
    NSURLComponents *url = [NSURLComponents componentsWithString:candidate];
    NSString *host = url.host.lowercaseString;
    if (![url.scheme.lowercaseString isEqual:@"https"] || url.user != nil || url.password != nil ||
        url.port != nil || ![@[@"youtube.com", @"www.youtube.com", @"m.youtube.com"] containsObject:host ?: @""]) return nil;
    NSArray *path = url.path.pathComponents;
    if (path.count != 3 || ![path[1] isEqual:@"channel"]) return nil;
    candidate = path[2];
    return IsASCIIIdentifier(candidate, 24) && [candidate hasPrefix:@"UC"] ? candidate : nil;
}

static id Property(id receiver, NSString *name) {
    if (receiver == nil ||
        !YTNextMethodMatches(NSStringFromClass(object_getClass(receiver)), name, NO, "@@:")) return nil;
    return ((id (*)(id, SEL))objc_msgSend)(receiver, NSSelectorFromString(name));
}

static BOOL HasClass(id object, NSString *name) {
    return object != nil && [NSStringFromClass(object_getClass(object)) isEqual:name];
}

static BOOL VideoRenderer(id object) {
    return HasClass(object, @"YTIVideoRenderer") || HasClass(object, @"YTICompactVideoRenderer")
        || HasClass(object, @"YTIVideoWithContextRenderer");
}

static id CardRenderer(id section) {
    id item = Property(section, @"itemSectionRenderer");
    if (HasClass(section, @"YTIItemSectionRenderer")) item = section;
    if (HasClass(item, @"YTIItemSectionRenderer")) {
        id contents = Property(item, @"contentsArray");
        // Keep mixed sections, continuation tokens and shelves intact.
        if (![contents isKindOfClass:NSArray.class] || [contents count] != 1) return nil;
        section = [contents firstObject];
    }
    id rich = HasClass(section, @"YTIRichItemRenderer") ? section : Property(section, @"richItemRenderer");
    if (HasClass(rich, @"YTIRichItemRenderer")) section = Property(rich, @"content");
    if (VideoRenderer(section) || HasClass(section, @"YTILockupViewModel")) return section;
    for (NSString *key in @[@"videoRenderer", @"compactVideoRenderer", @"videoWithContextRenderer", @"lockupViewModel"]) {
        id child = Property(section, key);
        if (VideoRenderer(child) || HasClass(child, @"YTILockupViewModel")) return child;
    }
    return nil;
}

static NSString *RendererText(id text) {
    if ([text isKindOfClass:NSString.class]) return [text length] <= 4096 ? text : nil;
    for (NSString *key in @[@"simpleText", @"content", @"text", @"string"]) {
        id value = Property(text, key);
        if ([value isKindOfClass:NSString.class] && [value length] != 0 && [value length] <= 4096) return value;
    }
    id runs = Property(text, @"runsArray");
    if (![runs isKindOfClass:NSArray.class] || [runs count] > 32) return nil;
    NSMutableString *result = [NSMutableString string];
    for (id run in runs) {
        id word = Property(run, @"text");
        if (![word isKindOfClass:NSString.class] || [word length] > 4096 - result.length) return nil;
        [result appendString:word];
    }
    return result.length != 0 ? result : nil;
}

static NSString *EndpointChannel(id endpoint) {
    id browse = Property(endpoint, @"browseEndpoint");
    id channel = Property(browse, @"browseId") ?: Property(browse, @"browseID");
    return IsASCIIIdentifier(channel, 24) && [channel hasPrefix:@"UC"] ? channel : nil;
}

static NSString *BylineChannel(id renderer) {
    id direct = Property(renderer, @"channelId") ?: Property(renderer, @"channelID");
    if (IsASCIIIdentifier(direct, 24) && [direct hasPrefix:@"UC"]) return direct;
    for (NSString *key in @[@"ownerText", @"shortBylineText", @"longBylineText"]) {
        id runs = Property(Property(renderer, key), @"runsArray");
        if (![runs isKindOfClass:NSArray.class] || [runs count] != 1) continue;
        NSString *channel = EndpointChannel(Property([runs firstObject], @"navigationEndpoint"));
        if (channel != nil) return channel;
    }
    return nil;
}

static NSString *LockupChannel(id metadata) {
    id rows = Property(Property(Property(metadata, @"metadata"), @"contentMetadataViewModel"), @"metadataRowsArray");
    id parts = [rows isKindOfClass:NSArray.class] ? Property([rows firstObject], @"metadataPartsArray") : nil;
    id text = [parts isKindOfClass:NSArray.class] ? Property([parts firstObject], @"text") : nil;
    id style = Property(text, @"commandRunsArray");
    if (![style isKindOfClass:NSArray.class] || [style count] != 1) return nil;
    return EndpointChannel(Property(Property([style firstObject], @"onTap"), @"innertubeCommand"));
}

static NSUInteger DurationLabelSeconds(NSString *label) {
    if (label.length == 0 || label.length > 8) return 0;
    NSArray<NSString *> *parts = [label componentsSeparatedByString:@":"];
    if (parts.count < 2 || parts.count > 3) return 0;
    NSUInteger total = 0;
    for (NSUInteger index = 0; index < parts.count; index++) {
        NSString *part = parts[index];
        if (part.length == 0 || part.length > 2 || (index != 0 && part.length != 2)) return 0;
        NSUInteger number = 0;
        for (NSUInteger digit = 0; digit < part.length; digit++) {
            unichar letter = [part characterAtIndex:digit];
            if (letter < '0' || letter > '9') return 0;
            number = number * 10 + letter - '0';
        }
        if (index != 0 && number >= 60) return 0;
        total = total * 60 + number;
    }
    return total <= 86400 ? total : 0;
}

static BOOL ReadCard(id section, NSString **title, NSString **channel, NSUInteger *duration) {
    id renderer = CardRenderer(section);
    if (HasClass(renderer, @"YTILockupViewModel")) {
        id videoID = Property(renderer, @"contentId");
        id tap = Property(Property(renderer, @"rendererContext"), @"commandContext");
        id endpoint = Property(Property(Property(tap, @"onTap"), @"innertubeCommand"), @"watchEndpoint");
        id watchID = Property(endpoint, @"videoId");
        if (!IsASCIIIdentifier(videoID, 11) || ![videoID isEqual:watchID]) return NO;
        id metadata = Property(Property(renderer, @"metadata"), @"lockupMetadataViewModel");
        *title = RendererText(Property(metadata, @"title"));
        *channel = LockupChannel(metadata);
    } else if (VideoRenderer(renderer)) {
        if (!IsASCIIIdentifier(Property(renderer, @"videoId"), 11)) return NO;
        *title = RendererText(Property(renderer, @"title"));
        *channel = BylineChannel(renderer);
        if (duration != NULL) *duration = DurationLabelSeconds(RendererText(Property(renderer, @"lengthText")));
    } else {
        return NO;
    }
    return (*title).length != 0 || (*channel).length != 0 || (duration != NULL && *duration != 0);
}

static void InvalidRules(NSError **error) {
    if (error) *error = [NSError errorWithDomain:@"YTNextHomeFilters" code:1
        userInfo:@{NSLocalizedDescriptionKey: @"A channel or phrase is invalid, duplicated, or exceeds its limit."}];
}

static NSString *CleanMutedTopic(NSString *phrase) {
    if (![phrase isKindOfClass:NSString.class] || phrase.length > 100 ||
        [phrase rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
    NSString *clean = [phrase stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
    return clean.length > 0 ? clean : nil;
}

@implementation YTNextHomeFilterPolicy {
    YTNextViewingProfile *_globalRules;
    YTNextViewingProfile *_viewingProfile;
    BOOL _canEnforceProfileAllowlist;
    NSString *_mutedTopic;
    NSRegularExpression *_wholeWordMatcher;
    NSUInteger _minimumDuration;
    NSUInteger _maximumDuration;
}

static BOOL IsDurationLimit(id value) {
    if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return NO;
    double seconds = [value doubleValue];
    return isfinite(seconds) && seconds >= 0 && seconds <= 86400 && floor(seconds) == seconds;
}

- (instancetype)initWithConfiguration:(NSDictionary *)configuration error:(NSError **)error {
    return [self initWithConfiguration:configuration viewingProfile:nil error:error];
}

- (instancetype)initWithConfiguration:(NSDictionary *)configuration
    viewingProfile:(YTNextViewingProfile *)viewingProfile error:(NSError **)error {
    return [self initWithConfiguration:configuration viewingProfile:viewingProfile temporaryTopic:nil error:error];
}

- (instancetype)initWithConfiguration:(NSDictionary *)configuration viewingProfile:(YTNextViewingProfile *)viewingProfile
    temporaryTopic:(NSString *)topic error:(NSError **)error {
    if (![configuration isKindOfClass:NSDictionary.class]) {
        InvalidRules(error);
        return nil;
    }
    NSArray *channels = configuration[@"channels"] ?: @[];
    NSArray *exceptions = configuration[@"allowedChannels"] ?: @[];
    NSArray *phrases = configuration[@"phrases"] ?: @[];
    if (![channels isKindOfClass:NSArray.class] || channels.count > 100 ||
        ![exceptions isKindOfClass:NSArray.class] || exceptions.count > 100 ||
        ![phrases isKindOfClass:NSArray.class] || phrases.count > 100) {
        InvalidRules(error);
        return nil;
    }
    for (id item in [channels arrayByAddingObjectsFromArray:exceptions]) {
        if (![YTNextChannelIdentifier(item) isEqual:item]) {
            InvalidRules(error);
            return nil;
        }
    }
    id whole = configuration[@"wholeWords"] ?: @NO;
    id enabled = configuration[@"enabled"] ?: @NO;
    id useProfile = configuration[@"useProfileRules"] ?: @NO;
    if (CFGetTypeID((__bridge CFTypeRef)useProfile) != CFBooleanGetTypeID() ||
        CFGetTypeID((__bridge CFTypeRef)whole) != CFBooleanGetTypeID() ||
        CFGetTypeID((__bridge CFTypeRef)enabled) != CFBooleanGetTypeID()) {
        InvalidRules(error);
        return nil;
    }
    id minimum = configuration[@"minimumDuration"] ?: @0;
    id maximum = configuration[@"maximumDuration"] ?: @0;
    if (!IsDurationLimit(minimum) || !IsDurationLimit(maximum) ||
        ([maximum unsignedIntegerValue] != 0 && [minimum unsignedIntegerValue] > [maximum unsignedIntegerValue])) {
        if (error != NULL) *error = [NSError errorWithDomain:@"YTNextHomeFilters" code:2
            userInfo:@{NSLocalizedDescriptionKey: @"Enter a valid duration range."}];
        return nil;
    }
    NSDictionary *record = @{@"schema": @1, @"id": @"93959f3d-20ec-4e82-9777-e87ee428260a",
        @"name": @"Home", @"rules": @{@"allowlistOnly": @NO, @"allowedChannels": exceptions,
            @"blockedChannels": channels, @"blockedTitles": @[], @"keywords": phrases}};
    if (![NSJSONSerialization isValidJSONObject:record]) {
        InvalidRules(error);
        return nil;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:record options:0 error:error];
    YTNextViewingProfile *profile = data == nil ? nil : [YTNextViewingProfile profileWithJSON:data error:error];
    if (profile == nil) return nil;
    self = [super init];
    if (self) {
        _globalRules = profile;
        _mutedTopic = [CleanMutedTopic(topic) copy];
        _viewingProfile = [useProfile boolValue] ? viewingProfile : nil;
        NSArray<NSString *> *allowed = _viewingProfile.contentRules[@"allowedChannels"];
        _canEnforceProfileAllowlist = allowed.count != 0;
        for (NSString *entry in allowed) {
            if (![entry isEqual:YTNextChannelIdentifier(entry)]) {
                _canEnforceProfileAllowlist = NO;
                break;
            }
        }
        _minimumDuration = [minimum unsignedIntegerValue];
        _maximumDuration = [maximum unsignedIntegerValue];
        if ([whole boolValue] && phrases.count != 0) {
            NSMutableArray *escaped = [NSMutableArray arrayWithCapacity:phrases.count];
            for (NSString *phrase in phrases) {
                NSString *trimmed = [phrase stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
                [escaped addObject:[NSRegularExpression escapedPatternForString:trimmed.precomposedStringWithCanonicalMapping]];
            }
            NSString *pattern = [NSString stringWithFormat:@"(?<![\\p{L}\\p{M}\\p{N}\\p{Pc}])(?:%@)(?![\\p{L}\\p{M}\\p{N}\\p{Pc}])",
                [escaped componentsJoinedByString:@"|"]];
            _wholeWordMatcher = [NSRegularExpression regularExpressionWithPattern:pattern
                options:NSRegularExpressionCaseInsensitive error:error];
            if (_wholeWordMatcher == nil) return nil;
        }
    }
    return self;
}

- (NSArray *)filterSections:(NSArray *)sections browseID:(NSString *)browseID removed:(NSUInteger *)removed {
    if (removed != NULL) *removed = 0;
    if (![browseID isEqual:@"FEwhat_to_watch"] || ![sections isKindOfClass:NSArray.class]) return sections;
    NSMutableIndexSet *drop = [NSMutableIndexSet indexSet];
    [sections enumerateObjectsUsingBlock:^(id section, NSUInteger index, __unused BOOL *stop) {
        NSString *title = nil;
        NSString *channel = nil;
        NSUInteger duration = 0;
        BOOL usesDuration = self->_minimumDuration != 0 || self->_maximumDuration != 0;
        if (!ReadCard(section, &title, &channel, usesDuration ? &duration : NULL)) return;
        YTNextContentDecision decision = [self decisionForTitle:title channel:channel durationSeconds:duration];
        if (decision == YTNextContentBlockedChannel || decision == YTNextContentBlockedKeyword ||
            decision == YTNextContentBlockedDuration || decision == YTNextContentBlockedTitle ||
            decision == YTNextContentOutsideAllowlist || decision == YTNextContentMutedTopic) [drop addIndex:index];
    }];
    if (drop.count == 0) return sections;
    if (removed != NULL) *removed = drop.count;
    NSMutableArray *result = [sections mutableCopy];
    [result removeObjectsAtIndexes:drop];
    return result;
}

- (YTNextContentDecision)decisionForTitle:(NSString *)title channel:(NSString *)channel {
    return [self decisionForTitle:title channel:channel durationSeconds:0];
}

- (YTNextContentDecision)decisionForTitle:(NSString *)title channel:(NSString *)channel durationSeconds:(NSUInteger)duration {
    NSString *channelID = YTNextChannelIdentifier(channel);
    NSString *boundedTitle = title.length <= 4096 ? title : nil;
    YTNextContentDecision decision = [_globalRules decisionForChannel:channelID
        title:_wholeWordMatcher != nil ? nil : boundedTitle];
    if (decision != YTNextContentShow) return decision;
    if (_wholeWordMatcher != nil && title.length != 0 && title.length <= 4096) {
        NSString *normalized = title.precomposedStringWithCanonicalMapping;
        if ([_wholeWordMatcher rangeOfFirstMatchInString:normalized options:0
            range:NSMakeRange(0, normalized.length)].location != NSNotFound) return YTNextContentBlockedKeyword;
    }
    if (duration > 0 && duration <= 86400 &&
        (duration < _minimumDuration || (_maximumDuration != 0 && duration > _maximumDuration))) {
        return YTNextContentBlockedDuration;
    }
    if (_viewingProfile != nil) {
        decision = [_viewingProfile decisionForChannel:channelID title:boundedTitle];
        // A renderer without canonical channel metadata cannot be excluded by an allowlist.
        if (decision == YTNextContentOutsideAllowlist && (channelID == nil || !_canEnforceProfileAllowlist)) {
            decision = YTNextContentShow;
        }
        if (decision != YTNextContentShow) return decision;
    }
    if (_mutedTopic != nil && boundedTitle.length > 0 && [boundedTitle rangeOfString:_mutedTopic
        options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch].location != NSNotFound) {
        return YTNextContentMutedTopic;
    }
    return YTNextContentShow;
}

@end

NSDictionary *YTNextHomeFilterConfiguration(void) {
    id value = [NSUserDefaults.standardUserDefaults objectForKey:YTNextHomeFiltersKey];
    return [value isKindOfClass:NSDictionary.class] ? value : @{};
}

YTNextViewingProfile *YTNextHomeFilterProfile(NSDictionary *configuration) {
    id enabled = configuration[@"useProfileRules"];
    if (![enabled isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)enabled) != CFBooleanGetTypeID() || ![enabled boolValue]) return nil;
    YTNextViewingProfile *profile = YTNextViewingProfileStore.sharedStore.activeProfile;
    return profile.hasContentRules ? profile : nil;
}

BOOL YTNextValidateHomeFilters(NSDictionary *configuration, NSError **error) {
    return [[YTNextHomeFilterPolicy alloc] initWithConfiguration:configuration error:error] != nil;
}

const NSUInteger YTNextMaximumHomeRuleArchiveBytes = 128 * 1024;
static NSString *const HomeRuleArchiveFormat = @"org.ytnext.home-rules.v1";

static NSDictionary *HomeRuleFields(void) {
    return @{@"channels": @[], @"allowedChannels": @[], @"phrases": @[], @"wholeWords": @NO,
        @"minimumDuration": @0, @"maximumDuration": @0};
}

NSData *YTNextExportHomeRules(NSDictionary *configuration) {
    if (!YTNextValidateHomeFilters(configuration, nil)) return nil;
    NSMutableDictionary *rules = [HomeRuleFields() mutableCopy];
    for (NSString *key in rules.allKeys) {
        if (configuration[key] != nil) rules[key] = configuration[key];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"format": HomeRuleArchiveFormat, @"rules": rules}
        options:NSJSONWritingSortedKeys error:nil];
    return data.length > YTNextMaximumHomeRuleArchiveBytes ? nil : data;
}

NSDictionary *YTNextImportHomeRules(NSData *data, NSDictionary *configuration) {
    if (data.length == 0 || data.length > YTNextMaximumHomeRuleArchiveBytes) return nil;
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![root isKindOfClass:NSDictionary.class] || [root count] != 2 || ![HomeRuleArchiveFormat isEqual:root[@"format"]]) return nil;
    id rules = root[@"rules"];
    NSDictionary *fields = HomeRuleFields();
    if (![rules isKindOfClass:NSDictionary.class] || [rules count] != fields.count) return nil;
    for (NSString *key in fields) {
        if (rules[key] == nil) return nil;
    }
    NSMutableDictionary *updated = [configuration mutableCopy];
    [updated addEntriesFromDictionary:rules];
    return YTNextValidateHomeFilters(updated, nil) ? [updated copy] : nil;
}

static NSUInteger lastCount;
static NSTimeInterval revealUntil;
static NSString *mutedTopic;
static NSTimeInterval muteUntil;

NSString *YTNextHomeMutedTopic(void) {
    return YTNextHomeMutedTopicWithRemaining(NULL);
}

NSString *YTNextHomeMutedTopicWithRemaining(NSTimeInterval *seconds) {
    @synchronized (YTNextHomeFilterPolicy.class) {
        NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
        if (mutedTopic != nil && muteUntil <= now) {
            mutedTopic = nil;
            muteUntil = 0;
        }
        if (seconds != NULL) *seconds = mutedTopic != nil ? muteUntil - now : 0;
        return mutedTopic;
    }
}

BOOL YTNextSetHomeMutedTopic(NSString *phrase, NSTimeInterval seconds) {
    NSString *clean = CleanMutedTopic(phrase);
    if (phrase != nil && (clean == nil || !isfinite(seconds) || seconds < 60 || seconds > 4 * 3600)) return NO;
    @synchronized (YTNextHomeFilterPolicy.class) {
        mutedTopic = [clean copy];
        muteUntil = clean == nil ? 0 : NSProcessInfo.processInfo.systemUptime + seconds;
        lastCount = 0;
    }
    return YES;
}

BOOL YTNextHomeFiltersTemporarilyRevealed(void) {
    @synchronized (YTNextHomeFilterPolicy.class) {
        return revealUntil > NSProcessInfo.processInfo.systemUptime;
    }
}

void YTNextSetHomeFiltersTemporarilyRevealed(BOOL reveal) {
    @synchronized (YTNextHomeFilterPolicy.class) {
        revealUntil = reveal ? NSProcessInfo.processInfo.systemUptime + 600 : 0;
        lastCount = 0;
    }
}

NSUInteger YTNextLastHomeFilterCount(void) {
    @synchronized (YTNextHomeFilterPolicy.class) { return lastCount; }
}

void YTNextResetHomeFilterCount(void) {
    @synchronized (YTNextHomeFilterPolicy.class) { lastCount = 0; }
}

static NSString *CurrentHomeBrowseID(id receiver) {
    id walk = receiver;
    for (NSUInteger depth = 0; walk != nil && depth < 12; depth++) {
        if (HasClass(walk, @"YTSearchResultsViewController")) return nil;
        id browse = Property(walk, @"browseID") ?: Property(walk, @"browseIdentifier");
        if ([browse isKindOfClass:NSString.class] && [browse length] != 0) return browse;
        id parent = Property(walk, @"parentViewController");
        if (parent == walk) return nil;
        walk = parent;
    }
    return nil;
}

NSArray *YTNextApplyHomeFilters(id receiver, NSArray *sections) {
    NSDictionary *configuration = YTNextHomeFilterConfiguration();
    id enabled = configuration[@"enabled"];
    if (enabled == nil || CFGetTypeID((__bridge CFTypeRef)enabled) != CFBooleanGetTypeID() ||
        ![enabled boolValue] || ![sections isKindOfClass:NSArray.class] || YTNextHomeFiltersTemporarilyRevealed()) {
        return sections;
    }
    // Require a current Home identifier. Never reuse the existing Shorts surface cache.
    id channels = configuration[@"channels"];
    id phrases = configuration[@"phrases"];
    id minimum = configuration[@"minimumDuration"];
    id maximum = configuration[@"maximumDuration"];
    BOOL durationRules = (IsDurationLimit(minimum) && [minimum unsignedIntegerValue] > 0) ||
        (IsDurationLimit(maximum) && [maximum unsignedIntegerValue] > 0);
    NSString *browse = CurrentHomeBrowseID(receiver);
    if (![browse isEqual:@"FEwhat_to_watch"]) return sections;
    YTNextViewingProfile *profile = YTNextHomeFilterProfile(configuration);
    NSString *topic = YTNextHomeMutedTopic();
    if (profile == nil && topic == nil && (![channels isKindOfClass:NSArray.class] || [channels count] == 0) &&
        (![phrases isKindOfClass:NSArray.class] || [phrases count] == 0) && !durationRules) return sections;
    static NSDictionary *previous;
    static YTNextViewingProfile *previousProfile;
    static NSString *previousTopic;
    static YTNextHomeFilterPolicy *cached;
    YTNextHomeFilterPolicy *policy;
    @synchronized (YTNextHomeFilterPolicy.class) {
        if (![previous isEqual:configuration] || previousProfile != profile || previousTopic != topic) {
            previous = [configuration copy];
            previousProfile = profile;
            previousTopic = topic;
            cached = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:configuration
                viewingProfile:profile temporaryTopic:topic error:nil];
        }
        policy = cached;
    }
    if (policy == nil) return sections;
    NSUInteger removed = 0;
    NSArray *results = [policy filterSections:sections browseID:browse removed:&removed];
    if (![configuration isEqual:YTNextHomeFilterConfiguration()] ||
        profile != YTNextHomeFilterProfile(configuration)) return sections;
    @synchronized (YTNextHomeFilterPolicy.class) {
        if (revealUntil > NSProcessInfo.processInfo.systemUptime || topic != YTNextHomeMutedTopic()) return sections;
        lastCount = removed;
    }
    return results;
}
