#import <UIKit/UIKit.h>
#import "SettingsSearchSession.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT YTNextSettingsSearchSession *YTKACEMakeSettingsSearchSession(void);
FOUNDATION_EXPORT NSArray<NSDictionary *> *YTKACESettingsSearchRecordsForPages(NSSet<NSString *> *_Nullable pageIDs);
FOUNDATION_EXPORT void YTKACEPresentSettingsSearchOverlay(UIViewController *host);
FOUNDATION_EXPORT NSArray<NSArray<NSDictionary *> *> *YTKACESearchResultSections(
    NSArray<NSDictionary *> *matches, NSArray<NSString *> *_Nullable *_Nullable sectionTitles);
FOUNDATION_EXPORT void YTKACEOpenSettingsRecord(NSDictionary *record,
                                                UIViewController *presenter);

NS_ASSUME_NONNULL_END
