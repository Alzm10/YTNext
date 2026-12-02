#import "../YTKACE.h"
#import "../Runtime/Hooking.h"
#import "../Runtime/Localization.h"
#import "../Runtime/StartupRecovery.h"
#import "../Features/Interface/NavigationVisibility.h"
#import "../UI/Assets.h"
#import "YTKACERootOptionsController.h"

#import <objc/runtime.h>
#include <stdlib.h>
#include <string.h>

static IMP OriginalPivotViewDidAppear;
static IMP OriginalRightButtonsLayoutSubviews;
static const void *YTKACESettingsButtonAssociation = &YTKACESettingsButtonAssociation;

static UIViewController *YTKACETopViewController(UIViewController *controller) {
    if (controller.presentedViewController != nil) {
        return YTKACETopViewController(controller.presentedViewController);
    }
    if ([controller isKindOfClass:UINavigationController.class]) {
        return YTKACETopViewController(((UINavigationController *)controller).visibleViewController);
    }
    if ([controller isKindOfClass:UITabBarController.class]) {
        return YTKACETopViewController(((UITabBarController *)controller).selectedViewController);
    }
    return controller;
}

@interface YTKACESettingsPresenter : NSObject
+ (instancetype)sharedPresenter;
- (void)openSettings:(id)sender;
- (void)presentRecoveryOnActivation:(NSNotification *)notification;
@end

@implementation YTKACESettingsPresenter

+ (instancetype)sharedPresenter {
    static YTKACESettingsPresenter *presenter;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        presenter = [YTKACESettingsPresenter new];
    });
    return presenter;
}

- (void)presentRecoveryOnActivation:(NSNotification *)notification {
    (void)notification;
    [NSNotificationCenter.defaultCenter removeObserver:self
        name:UIApplicationDidBecomeActiveNotification object:nil];
    dispatch_async(dispatch_get_main_queue(), ^{ [self openSettings:nil]; });
}

- (void)openSettings:(id)sender {
    UIWindow *window = [sender isKindOfClass:UIView.class] ? ((UIView *)sender).window : nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (window != nil) break;
        if (![scene isKindOfClass:UIWindowScene.class] ||
            scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *candidate in ((UIWindowScene *)scene).windows) {
            if (candidate.isKeyWindow) {
                window = candidate;
                break;
            }
        }
    }
    UIViewController *presenter = YTKACETopViewController(window.rootViewController);
    if (presenter == nil || YTKACEOwnsNavigationController(presenter.navigationController)) return;
    [presenter presentViewController:YTKACEMakeSettingsNavigationController()
                            animated:YES
                          completion:nil];
}

@end

static UIBarButtonItem *YTKACESettingsBarButton(void) {
    UIImage *image = YTNextStartupSafeMode() ? [UIImage systemImageNamed:@"gearshape"] : YTKACEGearImage();
    UIBarButtonItem *button = [[UIBarButtonItem alloc]
        initWithImage:[image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]
        style:UIBarButtonItemStylePlain target:YTKACESettingsPresenter.sharedPresenter
        action:@selector(openSettings:)];
    button.accessibilityLabel = YTKACELocalized(@"YTKACE Settings");
    return button;
}

static void YTKACEPivotViewDidAppear(id receiver, SEL selector, BOOL animated) {
    if (OriginalPivotViewDidAppear != NULL) {
        ((void (*)(id, SEL, BOOL))OriginalPivotViewDidAppear)(receiver, selector, animated);
    }

    if (![receiver isKindOfClass:UIViewController.class]) {
        return;
    }
    UIViewController *controller = receiver;
    if (objc_getAssociatedObject(controller, YTKACESettingsButtonAssociation) != nil) {
        return;
    }

    NSMutableArray<UIBarButtonItem *> *items =
        [controller.navigationItem.rightBarButtonItems mutableCopy] ?: [NSMutableArray array];
    [items insertObject:YTKACESettingsBarButton() atIndex:0];
    controller.navigationItem.rightBarButtonItems = items;
    objc_setAssociatedObject(controller,
                             YTKACESettingsButtonAssociation,
                             @YES,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

static void YTKACERightButtonsLayoutSubviews(UIView *receiver, SEL selector) {
    if (OriginalRightButtonsLayoutSubviews != NULL) {
        ((void (*)(id, SEL))OriginalRightButtonsLayoutSubviews)(receiver, selector);
    }
    if (objc_getAssociatedObject(receiver, YTKACESettingsButtonAssociation) != nil) {
        if (!YTNextStartupSafeMode()) {
            YTKACEApplyRightNavigationVisibility(receiver);
            YTKACEApplyTopNavigationGlass(receiver);
        }
        return;
    }

    UIStackView *stack = nil;
    for (UIView *subview in receiver.subviews) {
        if ([subview isKindOfClass:UIStackView.class]) {
            stack = (UIStackView *)subview;
            break;
        }
    }
    if (stack == nil) {
        if (!YTNextStartupSafeMode()) YTKACEApplyTopNavigationGlass(receiver);
        return;
    }

    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImage *image = YTNextStartupSafeMode() ? [UIImage systemImageNamed:@"gearshape"] : YTKACEGearImage();
    [button setImage:[image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate]
             forState:UIControlStateNormal];
    button.accessibilityIdentifier = @"YTKACESettingsButton";
    button.accessibilityLabel = YTKACELocalized(@"YTKACE Settings");
    [button addTarget:YTKACESettingsPresenter.sharedPresenter
               action:@selector(openSettings:)
     forControlEvents:UIControlEventTouchUpInside];
    [button.widthAnchor constraintEqualToConstant:32.0].active = YES;
    [button.heightAnchor constraintEqualToConstant:32.0].active = YES;
    [stack insertArrangedSubview:button atIndex:0];

    objc_setAssociatedObject(receiver,
                             YTKACESettingsButtonAssociation,
                             button,
                             OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    if (!YTNextStartupSafeMode()) {
        YTKACEApplyRightNavigationVisibility(receiver);
        YTKACEApplyTopNavigationGlass(receiver);
    }
}

static BOOL YTNextMatchesSettingsMethod(NSString *className, NSString *selectorName,
                                        const char *argumentType) {
    Method method = class_getInstanceMethod(NSClassFromString(className),
                                             NSSelectorFromString(selectorName));
    if (method == NULL || method_getNumberOfArguments(method) != (argumentType ? 3u : 2u)) {
        return NO;
    }
    char *result = method_copyReturnType(method);
    char *argument = argumentType == NULL ? NULL : method_copyArgumentType(method, 2);
    BOOL matches = result != NULL && strcmp(result, @encode(void)) == 0 &&
        (argumentType == NULL || (argument != NULL && strcmp(argument, argumentType) == 0));
    free(result);
    free(argument);
    return matches;
}

void YTKACEInstallSettingsEntryHooks(void) {
    NSString *pivotClass = @"YTPivotBarViewController";
    NSString *pivotSelector = @"viewDidAppear:";
    BOOL pivotAvailable = YTNextMatchesSettingsMethod(pivotClass, pivotSelector, @encode(BOOL)) &&
        YTKACEInstallInstanceHook(pivotClass, pivotSelector, (IMP)YTKACEPivotViewDidAppear,
                                 &OriginalPivotViewDidAppear);
    NSString *buttonsClass = @"YTRightNavigationButtons";
    NSString *buttonsSelector = @"layoutSubviews";
    BOOL buttonsAvailable = YTNextMatchesSettingsMethod(buttonsClass, buttonsSelector, NULL) &&
        YTKACEInstallInstanceHook(buttonsClass, buttonsSelector,
                                 (IMP)YTKACERightButtonsLayoutSubviews,
                                 &OriginalRightButtonsLayoutSubviews);
    if (YTNextStartupSafeMode() && !pivotAvailable && !buttonsAvailable) {
        YTKACESettingsPresenter *presenter = YTKACESettingsPresenter.sharedPresenter;
        [NSNotificationCenter.defaultCenter addObserver:presenter
            selector:@selector(presentRecoveryOnActivation:)
            name:UIApplicationDidBecomeActiveNotification object:nil];
        dispatch_async(dispatch_get_main_queue(), ^{
            if (UIApplication.sharedApplication.applicationState == UIApplicationStateActive) {
                [presenter presentRecoveryOnActivation:nil];
            }
        });
    }
}
