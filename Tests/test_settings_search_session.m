#import <Foundation/Foundation.h>
#import <assert.h>
#import <stdio.h>

#import "../Tweak/Settings/SettingsSearchSession.h"

static NSDictionary *Record(NSString *title, NSString *english, NSString *subtitle,
                            NSString *section, NSString *page) {
    return @{@"title": title, @"en": english, @"subtitle": subtitle, @"header": section, @"pageTitle": page};
}

int main(void) {
    @autoreleasepool {
        __block NSUInteger builds = 0;
        __block NSArray<NSDictionary *> *records = @[
            Record(@"Custom Speed", @"Custom Speed", @"", @"Playback", @"Player Studio"),
            Record(@"Speed Button", @"Speed Button", @"Open from the overlay", @"Buttons", @"Player Studio"),
            Record(@"Éclairage", @"Brightness", @"Adjust display", @"Gestures", @"Player Studio")
        ];
        YTNextSettingsSearchSession *session = [[YTNextSettingsSearchSession alloc]
            initWithRecords:^NSArray<NSDictionary *> *{ builds++; return records; }];
        assert([session matchesForQuery:@" \n"].count == 0 && builds == 0);
        NSString *tooLong = [@"" stringByPaddingToLength:129 withString:@"a" startingAtIndex:0];
        assert([session matchesForQuery:tooLong].count == 0 && builds == 0);
        assert([session matchesForQuery:@"a b c d e f g h i"].count == 0 && builds == 0);
        for (NSUInteger index = 0; index < 100; index++) {
            NSArray<NSDictionary *> *results = [session matchesForQuery:@"speed"];
            assert(results.count == 2);
            assert([results.firstObject[@"title"] isEqual:@"Speed Button"]);
        }
        assert(builds == 1);
        printf("Settings search fixture: 100 valid queries, %lu index build\n", (unsigned long)builds);
        assert([session matchesForQuery:@"overlay speed"].count == 1);
        assert([session matchesForQuery:@"eclairage"].count == 1);
        assert([session matchesForQuery:@"brightness"].count == 1);

        records = @[Record(@"Play Rate", @"Play Rate", @"", @"Playback", @"Player Studio")];
        assert([session matchesForQuery:@"play rate"].count == 0);
        [session invalidate];
        assert([session matchesForQuery:@"play rate"].count == 1 && builds == 2);

        NSObject *directAction = [NSObject new];
        records = @[
            @{@"title": @"Caption Language", @"pageTitle": @"Captions", @"row": @1},
            @{@"title": @"Language", @"action": directAction},
            @{@"title": @"Gesture Studio"},
            @{@"title": @1}
        ];
        [session invalidate];
        NSArray *language = [session matchesForQuery:@"language"];
        assert(language.count == 2);
        assert([language.firstObject[@"action"] isEqual:directAction]);
        assert([language.lastObject[@"row"] isEqual:@1]);
        assert([session matchesForQuery:@"missing"].count == 0);
        assert([session matchesForQuery:@"captions"].count == 1);
    }
    return 0;
}
