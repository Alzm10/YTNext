#import "YTNextHomeFilters.h"
#import "YTNextViewingProfile.h"
#import "../Runtime/ModuleRegistry.h"

#import <CoreFoundation/CoreFoundation.h>
#import <objc/message.h>
#import <objc/runtime.h>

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

static BOOL ReadCard(id section, NSString **title, NSString **channel) {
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
    } else {
        return NO;
    }
    return (*title).length != 0 || (*channel).length != 0;
}

static void InvalidRules(NSError **error) {
    if (error) *error = [NSError errorWithDomain:@"YTNextHomeFilters" code:1
        userInfo:@{NSLocalizedDescriptionKey: @"A channel or phrase is invalid, duplicated, or exceeds its limit."}];
}

@implementation YTNextHomeFilterPolicy {
    YTNextViewingProfile *_profile;
    NSRegularExpression *_wholeWordMatcher;
}

- (instancetype)initWithConfiguration:(NSDictionary *)configuration error:(NSError **)error {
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
    if (CFGetTypeID((__bridge CFTypeRef)whole) != CFBooleanGetTypeID() ||
        CFGetTypeID((__bridge CFTypeRef)enabled) != CFBooleanGetTypeID()) {
        InvalidRules(error);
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
        _profile = profile;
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
        if (!ReadCard(section, &title, &channel)) return;
        YTNextContentDecision decision = [self decisionForTitle:title channel:channel];
        if (decision == YTNextContentBlockedChannel || decision == YTNextContentBlockedKeyword) [drop addIndex:index];
    }];
    if (drop.count == 0) return sections;
    if (removed != NULL) *removed = drop.count;
    NSMutableArray *result = [sections mutableCopy];
    [result removeObjectsAtIndexes:drop];
    return result;
}

- (YTNextContentDecision)decisionForTitle:(NSString *)title channel:(NSString *)channel {
    YTNextContentDecision decision = [_profile decisionForChannel:YTNextChannelIdentifier(channel)
        title:_wholeWordMatcher != nil || title.length > 4096 ? nil : title];
    if (decision != YTNextContentShow || _wholeWordMatcher == nil || title.length == 0 || title.length > 4096) {
        return decision;
    }
    NSString *normalized = title.precomposedStringWithCanonicalMapping;
    return [_wholeWordMatcher rangeOfFirstMatchInString:normalized options:0
        range:NSMakeRange(0, normalized.length)].location == NSNotFound
        ? YTNextContentShow : YTNextContentBlockedKeyword;
}

@end

NSDictionary *YTNextHomeFilterConfiguration(void) {
    id value = [NSUserDefaults.standardUserDefaults objectForKey:YTNextHomeFiltersKey];
    return [value isKindOfClass:NSDictionary.class] ? value : @{};
}

BOOL YTNextValidateHomeFilters(NSDictionary *configuration, NSError **error) {
    return [[YTNextHomeFilterPolicy alloc] initWithConfiguration:configuration error:error] != nil;
}

static NSUInteger lastCount;
static NSTimeInterval revealUntil;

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
    if ((![channels isKindOfClass:NSArray.class] || [channels count] == 0) &&
        (![phrases isKindOfClass:NSArray.class] || [phrases count] == 0)) return sections;
    NSString *browse = CurrentHomeBrowseID(receiver);
    if (![browse isEqual:@"FEwhat_to_watch"]) return sections;
    static NSDictionary *previous;
    static YTNextHomeFilterPolicy *cached;
    YTNextHomeFilterPolicy *policy;
    @synchronized (YTNextHomeFilterPolicy.class) {
        if (![previous isEqual:configuration]) {
            previous = [configuration copy];
            cached = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:configuration error:nil];
        }
        policy = cached;
    }
    if (policy == nil) return sections;
    NSUInteger removed = 0;
    NSArray *results = [policy filterSections:sections browseID:browse removed:&removed];
    if (![configuration isEqual:YTNextHomeFilterConfiguration()]) return sections;
    @synchronized (YTNextHomeFilterPolicy.class) {
        if (revealUntil > NSProcessInfo.processInfo.systemUptime) return sections;
        lastCount = removed;
    }
    return results;
}
