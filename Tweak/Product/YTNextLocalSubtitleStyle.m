#import "YTNextLocalSubtitleStyle.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextLocalSubtitleStyleKey = @"YTKACE.Preference.Player.LocalSubtitleStyle";

static NSNumber *Choice(id value, NSInteger maximum, NSInteger fallback) {
    if (![value isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)value) == CFBooleanGetTypeID()) {
        return @(fallback);
    }
    double number = [value doubleValue];
    return isfinite(number) && number >= 0 && number <= maximum && floor(number) == number ? value : @(fallback);
}

NSDictionary<NSString *, NSNumber *> *YTNextLocalSubtitleStyle(id stored) {
    NSDictionary *values = [stored isKindOfClass:NSDictionary.class] ? stored : @{};
    return @{@"size": Choice(values[@"size"], 2, 1), @"font": Choice(values[@"font"], 2, 0),
        @"color": Choice(values[@"color"], 2, 0), @"background": Choice(values[@"background"], 2, 1),
        @"position": Choice(values[@"position"], 1, 0)};
}
