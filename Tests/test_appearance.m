#import "../Tweak/Product/YTNextAppearance.h"
#include <assert.h>

int main(void) {
    @autoreleasepool {
        NSDictionary *defaults = YTNextDefaultAppearance();
        assert([YTNextImportAppearance(YTNextExportAppearance(defaults)) isEqual:defaults]);
        NSMutableDictionary *theme = [defaults mutableCopy];
        theme[@"mode"] = @"oled";
        theme[@"density"] = @"compact";
        theme[@"navigation"] = @"inline";
        theme[@"accent"] = @"teal";
        assert([YTNextImportAppearance(YTNextExportAppearance(theme)) isEqual:theme]);
        theme[@"accent"] = @YES;
        assert(YTNextExportAppearance(theme) == nil);
        theme[@"accent"] = @"orange";
        theme[@"other"] = @"unexpected";
        assert(YTNextValidateAppearance(theme) == nil);
        [theme removeObjectForKey:@"other"];
        [theme removeObjectForKey:@"mode"];
        assert(YTNextValidateAppearance(theme) == nil);
        NSData *foreign = [NSJSONSerialization dataWithJSONObject:@{
            @"format": @"org.ytnext.appearance.v2", @"appearance": defaults} options:0 error:nil];
        assert(YTNextImportAppearance(foreign) == nil);
        assert(YTNextImportAppearance([NSMutableData dataWithLength:YTNextMaximumThemeBytes + 1]) == nil);
        assert(YTNextImportAppearance(nil) == nil);
    }
    return 0;
}
