#import "YTNextAppearance.h"

NSString *const YTNextAppearancePreferenceKey = @"YTKACE.Preference.Appearance.Studio";
const NSUInteger YTNextMaximumThemeBytes = 4096;
static NSString *const ThemeFormat = @"org.ytnext.appearance.v1";

NSDictionary<NSString *, NSString *> *YTNextDefaultAppearance(void) {
    return @{@"mode": @"system", @"accent": @"blue", @"density": @"comfortable", @"navigation": @"large"};
}

NSDictionary<NSString *, NSString *> *YTNextValidateAppearance(id value) {
    NSDictionary<NSString *, NSArray<NSString *> *> *choices = @{
        @"mode": @[@"system", @"light", @"dark", @"oled"],
        @"accent": @[@"blue", @"teal", @"indigo", @"orange"],
        @"density": @[@"comfortable", @"compact"],
        @"navigation": @[@"large", @"inline"]
    };
    if (![value isKindOfClass:NSDictionary.class] || [value count] != choices.count) return nil;
    NSMutableDictionary *validated = [NSMutableDictionary dictionaryWithCapacity:choices.count];
    for (NSString *key in choices) {
        id entry = value[key];
        if (![entry isKindOfClass:NSString.class] || ![choices[key] containsObject:entry]) return nil;
        validated[key] = [entry copy];
    }
    return [validated copy];
}

NSData *YTNextExportAppearance(NSDictionary<NSString *, NSString *> *appearance) {
    NSDictionary *validated = YTNextValidateAppearance(appearance);
    if (validated == nil) return nil;
    return [NSJSONSerialization dataWithJSONObject:@{@"format": ThemeFormat, @"appearance": validated}
        options:NSJSONWritingSortedKeys error:nil];
}

NSDictionary<NSString *, NSString *> *YTNextImportAppearance(NSData *data) {
    if (data.length == 0 || data.length > YTNextMaximumThemeBytes) return nil;
    id document = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![document isKindOfClass:NSDictionary.class] || [document count] != 2 ||
        ![ThemeFormat isEqual:document[@"format"]]) return nil;
    return YTNextValidateAppearance(document[@"appearance"]);
}
