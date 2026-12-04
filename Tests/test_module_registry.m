#import "../Tweak/Runtime/ModuleRegistry.h"
#include <assert.h>
#include <stdio.h>

@interface YTNextOwnedRuntimeFixture : NSObject
+ (id)sharedValue;
- (BOOL)acceptValue:(NSInteger)value;
- (void)registerHandler:(void (^)(void))handler;
@end

@implementation YTNextOwnedRuntimeFixture
+ (id)sharedValue { return @"fixture"; }
- (BOOL)acceptValue:(NSInteger)value { return value > 0; }
- (void)registerHandler:(void (^)(void))handler { handler(); }
@end

static YTNextModule *module(NSString *name, BOOL (^start)(void)) {
    return [[YTNextModule alloc] initWithIdentifier:name initialize:start];
}

static void testRuntime(void) {
    NSString *name = NSStringFromClass(YTNextOwnedRuntimeFixture.class);
    NSString *types = [NSString stringWithFormat:@"%s@:%s", @encode(BOOL), @encode(NSInteger)];
    assert(YTNextMethodMatches(name, @"acceptValue:", NO, types.UTF8String));
    assert(!YTNextMethodMatches(name, @"acceptValue:", YES, types.UTF8String));
    assert(!YTNextMethodMatches(name, @"acceptValue:", NO, "v@:@"));
    assert(!YTNextMethodMatches(name, @"acceptValue:", NO, "v@:"));
    assert(!YTNextMethodMatches(name, @"missing:", NO, types.UTF8String));
    assert(!YTNextMethodMatches(@"YTNextAbsentFixture", @"acceptValue:", NO, types.UTF8String));
    assert(YTNextMethodMatches(name, @"sharedValue", YES, "@@:"));
    assert(YTNextMethodMatches(name, @"registerHandler:", NO, "v@:@?"));
    assert(!YTNextMethodMatches(name, @"registerHandler:", NO, "v@:@"));
}

static void testRegistry(NSUserDefaults *defaults) {
    YTNextModuleRegistry *registry = [[YTNextModuleRegistry alloc] initWithDefaults:defaults safeMode:NO];
    NSMutableArray *order = [NSMutableArray array];
    YTNextModule *parent = module(@"parent", ^BOOL{ [order addObject:@"parent"]; return YES; });
    parent.displayName = @"Fixture Parent";
    parent.version = @"2";
    parent.preferenceKey = @"parent-enabled";
    YTNextModule *child = module(@"child", ^BOOL{ [order addObject:@"child"]; return YES; });
    child.dependencies = @[@"parent"];
    child.conflicts = @[@"other"];
    assert([registry registerModule:child]);
    assert([registry registerModule:parent]);
    assert(![registry registerModule:parent]);
    child.dependencies = @[];
    assert([registry initializeModule:@"child"] == YTNextModuleEnabled);
    assert([registry initializeModule:@"child"] == YTNextModuleEnabled);
    assert(([order isEqual:@[@"parent", @"child"]]));
    NSDictionary *parentResult = [registry snapshot][@"parent"];
    assert([parentResult[@"name"] isEqual:@"Fixture Parent"]);
    assert([parentResult[@"version"] isEqual:@"2"]);
    assert([parentResult[@"durationMilliseconds"] isKindOfClass:NSNumber.class]);
    assert([parentResult[@"durationMilliseconds"] doubleValue] >= 0);
    assert([parentResult[@"nextLaunchEnabled"] boolValue]);
    assert(![registry setEnabledForNextLaunch:NO module:@"child"]);
    assert(![registry setEnabledForNextLaunch:NO module:@"missing"]);
    assert([registry setEnabledForNextLaunch:NO module:@"parent"]);
    assert(![[registry snapshot][@"parent"][@"nextLaunchEnabled"] boolValue]);
    assert([registry initializeModule:@"parent"] == YTNextModuleEnabled);
    YTNextModuleRegistry *relaunched = [[YTNextModuleRegistry alloc] initWithDefaults:defaults safeMode:NO];
    assert([relaunched registerModule:parent]);
    assert([relaunched initializeModule:@"parent"] == YTNextModuleDisabled);
    assert([relaunched setEnabledForNextLaunch:YES module:@"parent"]);

    BOOL (^unexpected)(void) = ^BOOL{ assert(NO); return NO; };
    assert([registry registerModule:module(@"other", unexpected)]);
    assert([registry initializeModule:@"other"] == YTNextModuleConflict);
    assert([[registry snapshot][@"other"][@"detail"] isEqual:@"child"]);

    YTNextModule *incompatible = module(@"incompatible", unexpected);
    incompatible.compatible = ^BOOL{ return NO; };
    assert([registry registerModule:incompatible]);
    assert([registry initializeModule:@"incompatible"] == YTNextModuleIncompatible);

    YTNextModule *optIn = module(@"opt-in", unexpected);
    optIn.experimental = YES;
    optIn.preferenceKey = @"enabled";
    assert([registry registerModule:optIn]);
    assert([registry initializeModule:@"opt-in"] == YTNextModuleDisabled);
    assert([[registry snapshot][@"opt-in"][@"experimental"] boolValue]);
    [defaults setBool:NO forKey:@"enabled"];
    YTNextModule *stable = module(@"stable", unexpected);
    stable.preferenceKey = @"enabled";
    assert([registry registerModule:stable]);
    assert([registry initializeModule:@"stable"] == YTNextModuleDisabled);

    YTNextModule *first = module(@"first-cycle", unexpected);
    YTNextModule *second = module(@"second-cycle", unexpected);
    first.dependencies = @[@"second-cycle"];
    second.dependencies = @[@"first-cycle"];
    assert([registry registerModule:first]);
    assert([registry registerModule:second]);
    assert([registry initializeModule:@"first-cycle"] == YTNextModuleDependencyUnavailable);
    assert([[registry snapshot][@"second-cycle"][@"fault"] isEqual:@"dependency-cycle"]);
    assert([registry registerModule:module(@"failed", ^BOOL{ return NO; })]);
    assert([registry initializeModule:@"failed"] == YTNextModuleInitializationFailed);
    assert([registry registerModule:module(@"exception", ^BOOL{
        [NSException raise:@"Fixture" format:@"private fixture details"];
        return NO;
    })]);
    assert([registry initializeModule:@"exception"] == YTNextModuleInitializationFailed);
    assert([[registry snapshot][@"exception"][@"fault"] isEqual:@"exception"]);
}

static void testCapabilities(NSUserDefaults *defaults) {
    YTNextModuleRegistry *registry = [[YTNextModuleRegistry alloc] initWithDefaults:defaults safeMode:NO];
    NSString *name = NSStringFromClass(YTNextOwnedRuntimeFixture.class);
    YTNextMethodRequirement *wrongABI = [[YTNextMethodRequirement alloc] initWithClassName:name
        selector:@"sharedValue" classMethod:YES types:@"v@:"];
    YTNextMethodRequirement *supported = [[YTNextMethodRequirement alloc] initWithClassName:name
        selector:@"sharedValue" classMethod:YES types:@"@@:"];
    NSMutableArray *alternatives = [NSMutableArray arrayWithObjects:wrongABI, supported, nil];
    YTNextModule *available = module(@"available", ^BOOL{ return YES; });
    available.requiredMethods = @{@"lookup": alternatives};
    assert([registry registerModule:available]);
    [alternatives removeAllObjects];
    assert([registry initializeModule:@"available"] == YTNextModuleEnabled);

    YTNextModule *broken = module(@"broken", ^BOOL{ assert(NO); return NO; });
    broken.requiredMethods = @{@"callback": @[wrongABI], @"lookup": @[supported]};
    assert([registry registerModule:broken]);
    assert([registry initializeModule:@"broken"] == YTNextModuleIncompatible);
    assert([[registry snapshot][@"broken"][@"fault"] isEqual:@"method-requirement"]);
    assert([[registry snapshot][@"broken"][@"detail"] isEqual:@"callback"]);
    assert([registry initializeModule:@"available"] == YTNextModuleEnabled);
}

static void testDeferredRuntime(NSUserDefaults *defaults) {
    YTNextModuleRegistry *registry = [[YTNextModuleRegistry alloc] initWithDefaults:defaults safeMode:NO];
    YTNextModule *deferred = module(@"overlay", ^BOOL{ return YES; });
    deferred.registrationOnly = YES;
    deferred.deferredCapabilities = @[@"active-overlay"];
    assert([registry registerModule:deferred]);
    assert([registry initializeModule:@"overlay"] == YTNextModuleRegisteredRuntimePending);
    NSDictionary *result = [registry snapshot][@"overlay"];
    assert([result[@"installerInvoked"] boolValue] && [result[@"setupConfirmed"] boolValue]);
    YTNextModule *follower = module(@"follower", ^BOOL{ assert(NO); return NO; });
    follower.dependencies = @[@"overlay"];
    assert([registry registerModule:follower]);
    assert([registry initializeModule:@"follower"] == YTNextModuleDependencyUnavailable);
    YTNextModule *conflict = module(@"conflict", ^BOOL{ assert(NO); return NO; });
    conflict.conflicts = @[@"overlay"];
    assert([registry registerModule:conflict]);
    assert([registry initializeModule:@"conflict"] == YTNextModuleConflict);
}

static void testSafeMode(NSUserDefaults *defaults) {
    YTNextModuleRegistry *safe = [[YTNextModuleRegistry alloc] initWithDefaults:defaults safeMode:YES];
    YTNextModule *recovery = module(@"recovery", ^BOOL{ return YES; });
    recovery.safeModeAllowed = YES;
    assert([safe registerModule:recovery]);
    assert([safe registerModule:module(@"optional", ^BOOL{ assert(NO); return NO; })]);
    assert([safe initializeModule:@"optional"] == YTNextModuleSkippedInSafeMode);
    assert([safe initializeModule:@"recovery"] == YTNextModuleEnabled);
}

int main(void) {
    @autoreleasepool {
        NSString *suite = [@"com.ytnext.module-fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        testRuntime();
        testRegistry(defaults);
        testCapabilities(defaults);
        testSafeMode(defaults);
        testDeferredRuntime(defaults);
        [defaults removePersistentDomainForName:suite];
        puts("Runtime compatibility and module registry fixtures passed");
    }
}
