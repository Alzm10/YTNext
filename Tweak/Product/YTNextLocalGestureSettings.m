#import "YTNextLocalGestureSettings.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextLocalGestureSettingsKey = @"YTKACE.Preference.Player.LocalGestures";

static NSNumber *GestureChoice(id choice, NSUInteger maximum, NSUInteger fallback) {
    if (![choice isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)choice) == CFBooleanGetTypeID()) {
        return @(fallback);
    }
    double value = [choice doubleValue];
    return isfinite(value) && value >= 0 && value <= maximum && floor(value) == value ? choice : @(fallback);
}

NSDictionary<NSString *, NSNumber *> *YTNextLocalGestureSettings(id stored) {
    NSDictionary *settings = [stored isKindOfClass:NSDictionary.class] ? stored : @{};
    NSUInteger action = YTNextLocalGesturePlayerOptions;
    return @{
        @"doubleTap": GestureChoice(settings[@"doubleTap"], action, YTNextLocalGestureDirectionalSeek),
        @"tripleTap": GestureChoice(settings[@"tripleTap"], action, YTNextLocalGestureOff),
        @"longPress": GestureChoice(settings[@"longPress"], action, YTNextLocalGestureOff),
        @"seekInterval": GestureChoice(settings[@"seekInterval"], 3, 1),
        @"sensitivity": GestureChoice(settings[@"sensitivity"], 2, 1),
    };
}
