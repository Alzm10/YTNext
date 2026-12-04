#import "../Tweak/Features/Downloads/LocalChapterMarkers.h"
#include <assert.h>
#include <math.h>

int main(void) {
    @autoreleasepool {
        NSArray *input = @[
            @{@"time": @20, @"title": @"Summary"}, @{@"time": @0, @"title": @" Introduction "},
            @{@"time": @20, @"title": @"Duplicate"}, @{@"time": @30, @"title": @"At end"},
            @{@"time": @YES, @"title": @"Boolean"}, @{@"time": @(-1), @"title": @"Before start"},
            @{@"time": @10, @"title": @"Bad\nLabel"}, @"unsupported"
        ];
        NSArray *chapters = YTNextLocalChapterMarkers(input, 30);
        assert(chapters.count == 3);
        assert([chapters[0][@"title"] isEqual:@"Introduction"]);
        assert([chapters[1][@"title"] isEqual:@""]);
        assert([chapters[2][@"title"] isEqual:@"Summary"]);
        assert(YTNextLocalChapterMarkers(input, NAN).count == 0);
        assert(!YTNextLocalChapterTimeIsValid(INFINITY, 30));
        assert(!YTNextLocalChapterTimeIsValid(30, 30));
        assert(YTNextLocalChapterEnd(chapters, 0, 30) == 10);
        assert(YTNextLocalChapterEnd(chapters, 10, 30) == 20);
        assert(YTNextLocalChapterEnd(chapters, 20, 30) == 30);
        assert(isnan(YTNextLocalChapterEnd(@[chapters[1]], 5, 30)));
        assert(isnan(YTNextLocalChapterEnd(chapters, 30, 30)));
        assert(isnan(YTNextLocalChapterEnd(@[], 0, 30)));
    }
    return 0;
}
