#import "LocalChapterMarkers.h"
#import <CoreFoundation/CoreFoundation.h>
#include <math.h>

BOOL YTNextLocalChapterTimeIsValid(NSTimeInterval time, NSTimeInterval duration) {
    return isfinite(duration) && duration > 0 && isfinite(time) && time >= 0 && time < duration;
}

NSArray<NSDictionary<NSString *, id> *> *YTNextLocalChapterMarkers(NSArray *markers, NSTimeInterval duration) {
    if (!isfinite(duration) || duration <= 0) return @[];
    NSMutableArray<NSDictionary<NSString *, id> *> *chapters = [NSMutableArray array];
    NSMutableSet<NSNumber *> *positions = [NSMutableSet set];
    for (NSUInteger index = 0; index < MIN(markers.count, 256); index++) {
        id marker = markers[index];
        if (![marker isKindOfClass:NSDictionary.class]) continue;
        id time = marker[@"time"];
        id title = marker[@"title"];
        if (![time isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)time) == CFBooleanGetTypeID() ||
            !YTNextLocalChapterTimeIsValid([time doubleValue], duration)) continue;
        NSString *label = [title isKindOfClass:NSString.class] && [title length] <= 200 &&
            [title rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location == NSNotFound
            ? [title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] : @"";
        NSNumber *position = @([time doubleValue]);
        if ([positions containsObject:position]) continue;
        [positions addObject:position];
        [chapters addObject:@{@"time": position, @"title": label}];
    }
    return [chapters sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"time"] compare:b[@"time"]];
    }];
}
