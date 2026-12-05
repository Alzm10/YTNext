#import "SettingsSearchSession.h"

static NSRange YTKACESettingsMatch(id value, NSString *query, NSStringCompareOptions options) {
    return [value isKindOfClass:NSString.class] ? [value rangeOfString:query options:options]
        : NSMakeRange(NSNotFound, 0);
}

static NSInteger YTKACEMatchScore(NSDictionary *record, NSString *query) {
    NSStringCompareOptions options = NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch;
    NSRange inTitle = YTKACESettingsMatch(record[@"title"], query, options);
    if (inTitle.location == 0) return inTitle.length == [record[@"title"] length] ? 0 : 1;
    if (inTitle.location != NSNotFound) return 2;
    NSRange inEnglish = YTKACESettingsMatch(record[@"en"], query, options);
    if (inEnglish.location == 0) return 2;
    if (inEnglish.location != NSNotFound) return 3;
    if (YTKACESettingsMatch(record[@"subtitle"], query, options).location != NSNotFound) return 3;
    if (YTKACESettingsMatch(record[@"header"], query, options).location != NSNotFound ||
        YTKACESettingsMatch(record[@"pageTitle"], query, options).location != NSNotFound) return 4;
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
        if (![record[@"title"] isKindOfClass:NSString.class]) continue;
        NSInteger score = YTKACEMatchScore(record, trimmed);
        if (score == NSNotFound && tokens.count > 1) {
            score = 5;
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
