#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTKACEParseCaptionCues(NSData *data);
FOUNDATION_EXPORT NSArray<NSDictionary *> *YTNextFilterCaptionCues(NSArray<NSDictionary *> *cues, NSString *query);

NS_ASSUME_NONNULL_END
