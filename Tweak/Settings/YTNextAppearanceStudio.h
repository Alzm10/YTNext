#import <UIKit/UIKit.h>

FOUNDATION_EXPORT UIViewController *YTNextMakeAppearanceStudio(void);
FOUNDATION_EXPORT UIViewController *YTNextMakeProfileAppearanceStudio(NSDictionary *theme,
    BOOL (^save)(NSDictionary *theme));
FOUNDATION_EXPORT void YTNextApplySettingsTheme(UINavigationController *navigation);
FOUNDATION_EXPORT void YTNextStyleStudioTable(UITableView *tableView);
FOUNDATION_EXPORT UIListContentConfiguration *YTNextStudioRow(NSString *title, NSString *detail, NSString *symbol);
