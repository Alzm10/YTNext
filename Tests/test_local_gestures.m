#import "../Tweak/Product/YTNextLocalGestureSettings.h"
#include <assert.h>
#include <math.h>

int main(void) {
    @autoreleasepool {
        NSDictionary *defaults = YTNextLocalGestureSettings(nil);
        assert([defaults[@"doubleTap"] isEqual:@(YTNextLocalGestureDirectionalSeek)]);
        assert([defaults[@"tripleTap"] isEqual:@(YTNextLocalGestureOff)]);
        assert([defaults[@"longPress"] isEqual:@(YTNextLocalGestureOff)]);
        assert([YTNextLocalGestureSettings(@[@1]) isEqual:defaults]);
        NSDictionary *malformed = @{@"doubleTap": @YES, @"tripleTap": @6, @"longPress": @-1,
            @"seekInterval": @(NAN), @"sensitivity": @1.5};
        assert([YTNextLocalGestureSettings(malformed) isEqual:defaults]);
        NSDictionary *edited = YTNextLocalGestureSettings(@{@"doubleTap": @0, @"tripleTap": @4,
            @"longPress": @5, @"seekInterval": @3, @"sensitivity": @2});
        assert([edited[@"doubleTap"] isEqual:@(YTNextLocalGestureOff)]);
        assert([edited[@"tripleTap"] isEqual:@(YTNextLocalGestureCaptions)]);
        assert([edited[@"longPress"] isEqual:@(YTNextLocalGesturePlayerOptions)]);
        assert([edited[@"seekInterval"] isEqual:@3]);
        assert([edited[@"sensitivity"] isEqual:@2]);
    }
    return 0;
}
