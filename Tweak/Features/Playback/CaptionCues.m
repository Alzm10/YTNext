#import "CaptionCues.h"
#import <CoreFoundation/CoreFoundation.h>

#import <math.h>

NSArray<NSDictionary *> *YTKACEParseCaptionCues(NSData *data) {
    if (data.length == 0 || data.length > 8 * 1024 * 1024) return nil;
    NSDictionary *root = [NSJSONSerialization JSONObjectWithData:data
                                                         options:0 error:NULL];
    if (![root isKindOfClass:NSDictionary.class]) return nil;
    NSArray *events = root[@"events"];
    if (![events isKindOfClass:NSArray.class] || events.count > 20000) return nil;
    NSMutableArray<NSDictionary *> *cues = [NSMutableArray array];
    for (NSDictionary *event in events) {
        if (![event isKindOfClass:NSDictionary.class]) continue;
        NSArray *segments = event[@"segs"];
        if (![segments isKindOfClass:NSArray.class]) continue;
        NSMutableString *line = [NSMutableString string];
        for (NSDictionary *segment in segments) {
            if (![segment isKindOfClass:NSDictionary.class]) continue;
            NSString *piece = segment[@"utf8"];
            if (![piece isKindOfClass:NSString.class]) continue;
            if (piece.length > 4096 - line.length) return nil;
            [line appendString:piece];
        }
        NSString *trimmed = [line stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (trimmed.length == 0) continue;
        NSNumber *startMs = event[@"tStartMs"];
        NSNumber *durationMs = event[@"dDurationMs"];
        if (![startMs isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)startMs) == CFBooleanGetTypeID()) continue;
        const double start = startMs.doubleValue / 1000.0;
        const double duration = [durationMs isKindOfClass:NSNumber.class]
            ? durationMs.doubleValue / 1000.0 : 2.0;
        if (!isfinite(start) || start < 0.0 || start > 8640000.0 ||
            !isfinite(duration) || duration < 0.0 || duration > 8640000.0) continue;
        [cues addObject:@{ @"start": @(start),
                           @"end": @(start + MAX(duration, 0.4)),
                           @"text": trimmed }];
    }
    return cues.count != 0 ? cues : nil;
}

NSArray<NSDictionary *> *YTNextFilterCaptionCues(NSArray<NSDictionary *> *cues, NSString *query) {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) return cues;
    if (term.length > 4096) return @[];
    NSMutableArray<NSDictionary *> *matches = [NSMutableArray array];
    for (NSDictionary *cue in cues) {
        if ([cue[@"text"] localizedStandardContainsString:term]) [matches addObject:cue];
    }
    return matches;
}
