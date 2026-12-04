#import "PlayerTimeline.h"
#import "../../Runtime/ModuleRegistry.h"
#import "../../Product/YTNextChannelPlayback.h"

#import <math.h>
#import <objc/message.h>
#import <objc/runtime.h>

static BOOL MethodMatches(id object, NSString *name, const char *signature) {
    if (object == nil) return NO;
    return YTNextMethodMatches(NSStringFromClass(object_getClass(object)), name, NO, signature);
}

static id ObjectResult(id object, NSString *name) {
    return MethodMatches(object, name, "@@:")
        ? ((id (*)(id, SEL))objc_msgSend)(object, NSSelectorFromString(name)) : nil;
}

static double NumberResult(id object, NSString *name) {
    SEL selector = NSSelectorFromString(name);
    if (MethodMatches(object, name, "d@:")) return ((double (*)(id, SEL))objc_msgSend)(object, selector);
    if (MethodMatches(object, name, "f@:")) return ((float (*)(id, SEL))objc_msgSend)(object, selector);
    return NAN;
}

static NSString *VideoID(id value) {
    if (![value isKindOfClass:NSString.class] || [value length] != 11) return nil;
    for (NSUInteger index = 0; index < [value length]; index++) {
        unichar c = [value characterAtIndex:index];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) return nil;
    }
    return value;
}

static id VideoDetails(id player) {
    id response = ObjectResult(player, @"contentPlayerResponse") ?: ObjectResult(player, @"playerResponse");
    return ObjectResult(ObjectResult(response, @"playerData"), @"videoDetails");
}

NSString *YTNextPlayerBookmarkID(id player) {
    for (NSString *name in @[@"currentVideoID", @"contentVideoID", @"videoID"]) {
        NSString *result = VideoID(ObjectResult(player, name));
        if (result != nil) return result;
    }
    id video = ObjectResult(player, @"activeVideo");
    id details = VideoDetails(player);
    return VideoID(ObjectResult(video, @"videoID")) ?: VideoID(ObjectResult(video, @"videoId"))
        ?: VideoID(ObjectResult(details, @"videoId"));
}

static NSString *YTNextCurrentPlaybackID(id player) {
    NSString *current = VideoID(ObjectResult(player, @"currentVideoID"));
    id active = ObjectResult(player, @"activeVideo");
    NSString *activeID = VideoID(ObjectResult(active, @"videoID")) ?: VideoID(ObjectResult(active, @"videoId"));
    if (current != nil && activeID != nil && ![current isEqualToString:activeID]) return nil;
    return current ?: activeID;
}

NSString *YTNextVerifiedPlayerChannelID(id player, NSString *videoID) {
    if (VideoID(videoID) == nil || ![videoID isEqualToString:YTNextCurrentPlaybackID(player)]) return nil;
    id details = VideoDetails(player);
    NSString *metadataID = VideoID(ObjectResult(details, @"videoId"));
    if (![videoID isEqualToString:metadataID]) return nil;
    NSString *channel = YTNextCanonicalPlaybackChannelID(ObjectResult(details, @"channelId"));
    return [videoID isEqualToString:YTNextCurrentPlaybackID(player)] ? channel : nil;
}

NSString *YTNextPlayerBookmarkTitle(id player) {
    id details = VideoDetails(player);
    id title = ObjectResult(details, @"title") ?: ObjectResult(ObjectResult(player, @"activeVideo"), @"title");
    if (![title isKindOfClass:NSString.class] || [title length] == 0 || [title length] > 240
        || [title rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
    return title;
}

static double BookmarkDuration(id player) {
    for (NSString *name in @[@"currentVideoTotalMediaTime", @"currentVideoTotalTime", @"currentVideoDuration", @"totalMediaTime",
                              @"maximumSeekableTime"]) {
        double duration = NumberResult(player, name);
        if (isfinite(duration) && duration > 0.0) return duration;
    }
    return NAN;
}

BOOL YTNextPlayerReadTimeline(id player, double *position, double *total) {
    double duration = BookmarkDuration(player);
    double current = NumberResult(player, @"currentVideoMediaTime");
    if (!isfinite(current)) current = NumberResult(player, @"mediaTime");
    if (!isfinite(duration) || !isfinite(current) || current < 0.0 || current > duration
        || current > 9007199254740.0) return NO;
    if (position != NULL) *position = current;
    if (total != NULL) *total = duration;
    return YES;
}

BOOL YTNextPlayerBookmarkPosition(id player, uint64_t *milliseconds) {
    double current;
    if (!YTNextPlayerReadTimeline(player, &current, NULL)) return NO;
    if (milliseconds != NULL) *milliseconds = (uint64_t)llround(current * 1000.0);
    return YES;
}

BOOL YTNextPlayerSupportsSeek(id player) {
    return MethodMatches(player, @"seekToTime:", "v@:d")
        || MethodMatches(player, @"seekToTime:seekSource:", "v@:dq")
        || MethodMatches(player, @"didSeekToTime:toleranceBefore:toleranceAfter:", "v@:ddd");
}

static BOOL CanBookmarkPlayer(id player) {
    return YTNextPlayerSupportsSeek(player) && YTNextPlayerBookmarkPosition(player, NULL)
        && YTNextPlayerBookmarkID(player) != nil;
}

id YTNextPlayerBookmarkSource(id source) {
    if (source == nil) return nil;
    if (CanBookmarkPlayer(source)) return source;
    // Limit the fallback to known player relationships on this responder.
    for (NSString *name in @[@"playerViewController", @"playerController", @"eventsDelegate"]) {
        id candidate = ObjectResult(source, name);
        if (candidate != source && CanBookmarkPlayer(candidate)) return candidate;
    }
    return nil;
}

BOOL YTNextSeekPlayer(id player, double seconds, BOOL preferDetailed) {
    if (!isfinite(seconds) || seconds < 0.0) return NO;
    BOOL simple = MethodMatches(player, @"seekToTime:", "v@:d");
    if ((preferDetailed || !simple) && MethodMatches(player, @"seekToTime:seekSource:", "v@:dq")) {
        ((void (*)(id, SEL, double, NSInteger))objc_msgSend)(player, NSSelectorFromString(@"seekToTime:seekSource:"), seconds, 0);
        return YES;
    }
    if (simple) {
        ((void (*)(id, SEL, double))objc_msgSend)(player, NSSelectorFromString(@"seekToTime:"), seconds);
        return YES;
    }
    if (MethodMatches(player, @"didSeekToTime:toleranceBefore:toleranceAfter:", "v@:ddd")) {
        ((void (*)(id, SEL, double, double, double))objc_msgSend)(player,
            NSSelectorFromString(@"didSeekToTime:toleranceBefore:toleranceAfter:"), seconds, 0.0, 0.0);
        return YES;
    }
    return NO;
}

BOOL YTNextSeekToBookmark(id player, NSString *videoID, uint64_t milliseconds) {
    if (![videoID isEqualToString:YTNextPlayerBookmarkID(player)]) return NO;
    double duration = BookmarkDuration(player);
    double time = (double)milliseconds / 1000.0;
    if (!isfinite(duration) || time > duration + 0.001) return NO;
    return YTNextSeekPlayer(player, fmin(time, duration), NO);
}
