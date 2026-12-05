#import <UIKit/UIKit.h>
#import "../Product/YTNextIntelligence.h"

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT UIViewController *YTNextMakeIntelligenceController(NSArray *cues, NSUInteger startIndex,
    id<YTNextIntelligenceProvider> provider, BOOL (^isCurrent)(void), BOOL (^seek)(double),
    void (^save)(NSString *text, double timestamp), void (^saveStudy)(NSArray *rows));
FOUNDATION_EXPORT UIViewController *YTNextMakeSavedTranscriptIntelligencePicker(NSArray<NSDictionary *> *records);
NS_ASSUME_NONNULL_END
