#import "YTNextChannelPlayback.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextChannelSpeedPreferenceKey = @"YTKACE.Preference.Player.ChannelSpeeds";

NSString *YTNextCanonicalPlaybackChannelID(id candidate) {
    if (![candidate isKindOfClass:NSString.class] || [candidate length] != 24 || ![candidate hasPrefix:@"UC"]) return nil;
    for (NSUInteger index = 2; index < [candidate length]; index++) {
        unichar c = [candidate characterAtIndex:index];
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) return nil;
    }
    return candidate;
}

NSNumber *YTNextValidatedChannelSpeed(id value) {
    if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) return nil;
    double speed = [value doubleValue];
    return isfinite(speed) && speed >= 0.25 && speed <= 2 ? @(speed) : nil;
}

NSDictionary<NSString *, NSNumber *> *YTNextValidatedChannelSpeeds(id value) {
    if (value == nil) return @{};
    if (value == nil) return @{};
    if (![value isKindOfClass:NSDictionary.class] || [value count] > 200) return nil;
    NSMutableDictionary *speeds = [NSMutableDictionary dictionary];
    for (id key in value) {
        NSString *channel = YTNextCanonicalPlaybackChannelID(key);
        NSNumber *speed = YTNextValidatedChannelSpeed(value[key]);
        if (channel == nil || speed == nil) return nil;
        speeds[channel] = speed;
    }
    return [speeds copy];
}
