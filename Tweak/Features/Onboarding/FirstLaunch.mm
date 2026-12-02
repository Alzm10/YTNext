#import "../../YTKACE.h"
#import "../../Runtime/Localization.h"

#import <UIKit/UIKit.h>

static NSString * const YTKACEOnboardingKey = @"YTKACE.Preference.Onboarding.Shown";

@interface YTKACEFirstLaunchFlow : NSObject
@property(nonatomic, assign) NSInteger attempts;
@end

static YTKACEFirstLaunchFlow *YTKACEFirstLaunchInstance;

static UIViewController *YTKACEFirstLaunchPresenter(void) {
    UIWindow *window = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
            if (candidate.isKeyWindow) {
                window = candidate;
                break;
            }
        }
    }
    UIViewController *controller = window.rootViewController;
    while (controller.presentedViewController != nil) {
        controller = controller.presentedViewController;
    }
    return controller;
}

@implementation YTKACEFirstLaunchFlow

- (void)show {
    UIViewController *presenter = YTKACEFirstLaunchPresenter();
    if (presenter == nil || presenter.view.window == nil) {
        self.attempts += 1;
        if (self.attempts < 20) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 500 * NSEC_PER_MSEC),
                dispatch_get_main_queue(), ^{ [self show]; });
        }
        return;
    }
    UIAlertController *welcome = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Welcome to YTNext")
        message:YTKACELocalized(@"Open the gear or the host settings to find YTNext. System Health includes launch recovery, compatibility and a redacted report.")
        preferredStyle:UIAlertControllerStyleAlert];
    [welcome addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Continue")
        style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:welcome animated:YES completion:^{
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:YTKACEOnboardingKey];
    }];
}

@end

void YTKACEScheduleFirstLaunch(void) {
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        if ([NSUserDefaults.standardUserDefaults boolForKey:YTKACEOnboardingKey]) return;
        YTKACEFirstLaunchInstance = [YTKACEFirstLaunchFlow new];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
            dispatch_get_main_queue(), ^{ [YTKACEFirstLaunchInstance show]; });
    });
}
