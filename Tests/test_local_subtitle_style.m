#import "../Tweak/Product/YTNextLocalSubtitleStyle.h"
#include <assert.h>
#include <math.h>

int main(void) {
    @autoreleasepool {
        NSDictionary *defaults = YTNextLocalSubtitleStyle(nil);
        assert([defaults[@"size"] isEqual:@1]);
        assert([defaults[@"background"] isEqual:@1]);
        assert([YTNextLocalSubtitleStyle(@[]) isEqual:defaults]);
        assert([YTNextLocalSubtitleStyle(@{@"size": @YES, @"color": @(INFINITY), @"font": @0.5,
            @"background": @5, @"position": @"1"}) isEqual:defaults]);
        NSDictionary *custom = YTNextLocalSubtitleStyle(@{@"size": @2, @"font": @1, @"position": @1, @"extra": @1});
        assert([custom[@"size"] isEqual:@2]);
        assert([custom[@"font"] isEqual:@1]);
        assert([custom[@"position"] isEqual:@1]);
        assert(custom[@"extra"] == nil);
    }
    return 0;
}
