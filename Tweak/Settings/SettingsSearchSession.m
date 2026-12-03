#import "SettingsSearchSession.h"

static NSInteger YTKACEMatchScore(NSDictionary *record, NSString *query) {
    NSStringCompareOptions options = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
    NSRange inTitle = [record[@"title"] rangeOfString:query options:options];
    if (inTitle.location == 0) return 0;
    if (inTitle.location != NSNotFound) return 1;
    NSRange inEnglish = [record[@"en"] rangeOfString:query options:options];
    if (inEnglish.location == 0) return 1;
    if (inEnglish.location != NSNotFound) return 2;
    if ([record[@"subtitle"] rangeOfString:query options:options].location != NSNotFound) return 2;
    if ([record[@"header"] rangeOfString:query options:options].location != NSNotFound ||
        [record[@"pageTitle"] rangeOfString:query options:options].location != NSNotFound) return 3;
    return NSNotFound;
}

@implementation YTNextSettingsSearchSession {
    NSArray<NSDictionary *> *(^_provider)(void);
    NSArray<NSDictionary *> *_records;
}

- (instancetype)initWithRecords:(NSArray<NSDictionary *> *(^)(void))records {
    self = [super init];
    if (self) _provider = [records copy];
    return self;
}

- (void)invalidate {
    _records = nil;
}

- (NSArray<NSDictionary *> *)matchesForQuery:(NSString *)query {
    NSString *trimmed = [query stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (trimmed.length == 0 || trimmed.length > 128) return @[];
    NSMutableArray<NSString *> *tokens = [NSMutableArray array];
    for (NSString *token in [trimmed componentsSeparatedByCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet]) {
        if (token.length != 0) [tokens addObject:token];
    }
    if (tokens.count > 8) return @[];
    if (_records == nil) _records = [_provider() copy];
    NSMutableArray<NSDictionary *> *scored = [NSMutableArray array];
    for (NSDictionary *record in _records) {
        NSInteger score = YTKACEMatchScore(record, trimmed);
        if (score == NSNotFound && tokens.count > 1) {
            score = 4;
            for (NSString *token in tokens) {
                NSInteger match = YTKACEMatchScore(record, token);
                if (match == NSNotFound) {
                    score = NSNotFound;
                    break;
                }
                score += match;
            }
        }
        if (score == NSNotFound) continue;
        NSMutableDictionary *entry = [record mutableCopy];
        entry[@"score"] = @(score);
        [scored addObject:entry];
    }
    [scored sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        NSComparisonResult order = [a[@"score"] compare:b[@"score"]];
        return order != NSOrderedSame ? order : [a[@"title"] compare:b[@"title"]];
    }];
    return scored;
}

@end
