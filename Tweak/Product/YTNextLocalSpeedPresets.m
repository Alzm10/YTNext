#import "YTNextLocalSpeedPresets.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

NSString *const YTNextLocalSpeedPresetsKey = @"YTKACE.Preference.Downloads.SpeedPresets";
static const NSUInteger MaximumPresets = 12;

NSArray<NSNumber *> *YTNextDefaultLocalSpeedPresets(void) {
    return @[@0.25, @0.5, @0.75, @1, @1.25, @1.5, @1.75, @2, @2.5, @3, @4, @5];
}

NSArray<NSNumber *> *YTNextValidateLocalSpeedPresets(id value) {
    if (![value isKindOfClass:NSArray.class] || [value count] == 0 || [value count] > MaximumPresets) return nil;
    NSMutableArray *presets = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (id entry in value) {
        if (![entry isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)entry) == CFBooleanGetTypeID()) return nil;
        double rate = [entry doubleValue];
        if (!isfinite(rate) || rate < 0.25 || rate > 5) return nil;
        double hundredths = round(rate * 100);
        if (fabs(rate * 100 - hundredths) > 0.0001) return nil;
        NSNumber *key = @((NSInteger)hundredths);
        if ([seen containsObject:key]) return nil;
        [seen addObject:key];
        [presets addObject:@(hundredths / 100)];
    }
    return [presets copy];
}

NSArray<NSNumber *> *YTNextParseLocalSpeedPresets(NSString *text) {
    if (text.length > 120) return nil;
    NSArray *tokens = [text componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSCharacterSet *allowed = [NSCharacterSet characterSetWithCharactersInString:@"0123456789."];
    NSMutableArray *values = [NSMutableArray array];
    for (NSString *token in tokens) {
        if (token.length == 0) continue;
        if (token.length > 4 || [token rangeOfCharacterFromSet:allowed.invertedSet].location != NSNotFound ||
            values.count >= MaximumPresets) return nil;
        NSScanner *scanner = [NSScanner scannerWithString:token];
        scanner.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        double rate;
        if (![scanner scanDouble:&rate] || !scanner.isAtEnd) return nil;
        [values addObject:@(rate)];
    }
    return YTNextValidateLocalSpeedPresets(values);
}

NSString *YTNextLocalSpeedPresetText(NSArray<NSNumber *> *presets) {
    NSMutableArray *values = [NSMutableArray arrayWithCapacity:presets.count];
    for (NSNumber *preset in presets) [values addObject:[NSString stringWithFormat:@"%g", preset.doubleValue]];
    return [values componentsJoinedByString:@" "];
}

NSArray<NSNumber *> *YTNextLocalSpeedMenu(NSUserDefaults *defaults, double currentRate) {
    NSArray<NSNumber *> *presets = YTNextValidateLocalSpeedPresets([defaults objectForKey:YTNextLocalSpeedPresetsKey])
        ?: YTNextDefaultLocalSpeedPresets();
    if (!isfinite(currentRate) || currentRate < 0.25 || currentRate > 5) return presets;
    for (NSNumber *preset in presets) {
        if (fabs(preset.doubleValue - currentRate) < 0.001) return presets;
    }
    return [presets arrayByAddingObject:@(currentRate)];
}
