#import "ModuleRegistry.h"
#import <objc/runtime.h>
#include <string.h>

@interface YTNextMethodRequirement ()
- (BOOL)isAvailable;
@end

@implementation YTNextMethodRequirement {
    NSString *_className;
    NSString *_selector;
    NSString *_types;
    BOOL _classMethod;
}

- (instancetype)initWithClassName:(NSString *)className selector:(NSString *)selector
                       classMethod:(BOOL)classMethod types:(NSString *)types {
    self = [super init];
    if (self) {
        _className = [className copy];
        _selector = [selector copy];
        _types = [types copy];
        _classMethod = classMethod;
    }
    return self;
}

- (BOOL)isAvailable {
    return YTNextMethodMatches(_className, _selector, _classMethod, _types.UTF8String);
}

@end

@interface YTNextModule () <NSCopying>
@property (nonatomic, readonly, copy) BOOL (^initialize)(void);
@end

@implementation YTNextModule

- (instancetype)initWithIdentifier:(NSString *)identifier initialize:(BOOL (^)(void))initialize {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _displayName = _identifier;
        _version = @"1";
        _dependencies = @[];
        _conflicts = @[];
        _requiredMethods = @{};
        _deferredCapabilities = @[];
        _initialize = [initialize copy];
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    YTNextModule *copy = [[[self class] allocWithZone:zone] initWithIdentifier:self.identifier
        initialize:self.initialize];
    copy.displayName = self.displayName;
    copy.version = self.version;
    copy.dependencies = self.dependencies;
    copy.conflicts = self.conflicts;
    copy.requiredMethods = [[NSDictionary alloc] initWithDictionary:self.requiredMethods copyItems:YES];
    copy.deferredCapabilities = self.deferredCapabilities;
    copy.preferenceKey = self.preferenceKey;
    copy.safeModeAllowed = self.safeModeAllowed;
    copy.experimental = self.experimental;
    copy.registrationOnly = self.registrationOnly;
    copy.minimumOS = self.minimumOS;
    copy.compatible = self.compatible;
    return copy;
}

@end

@implementation YTNextModuleRegistry {
    NSUserDefaults *_defaults;
    BOOL _safeMode;
    NSMutableDictionary<NSString *, YTNextModule *> *_modules;
    NSMutableDictionary<NSString *, NSDictionary<NSString *, id> *> *_results;
}

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults safeMode:(BOOL)safeMode {
    self = [super init];
    if (self) {
        _defaults = defaults;
        _safeMode = safeMode;
        _modules = [NSMutableDictionary dictionary];
        _results = [NSMutableDictionary dictionary];
    }
    return self;
}

- (BOOL)registerModule:(YTNextModule *)module {
    @synchronized (self) {
        if (module.identifier.length == 0 || module.initialize == nil || _modules[module.identifier]) {
            return NO;
        }
        _modules[module.identifier] = [module copy];
        return YES;
    }
}

- (YTNextModuleStatus)setStatus:(YTNextModuleStatus)status module:(YTNextModule *)module
                          fault:(nullable NSString *)fault {
    NSMutableDictionary *result = [@{@"status": @(status),
        @"experimental": @(module.experimental)} mutableCopy];
    if (fault != nil) result[@"fault"] = fault;
    _results[module.identifier] = result;
    return status;
}

- (nullable NSString *)enabledConflictForModule:(YTNextModule *)module {
    for (NSString *identifier in [_results.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSUInteger status = [_results[identifier][@"status"] unsignedIntegerValue];
        if (status != YTNextModuleEnabled && status != YTNextModuleRegisteredRuntimePending) continue;
        if ([module.conflicts containsObject:identifier] ||
            [_modules[identifier].conflicts containsObject:module.identifier]) return identifier;
    }
    return nil;
}

- (BOOL)preferenceEnabledForModule:(YTNextModule *)module {
    id preference = module.preferenceKey == nil ? nil : [_defaults objectForKey:module.preferenceKey];
    return preference == nil ? !module.experimental :
        [preference isKindOfClass:NSNumber.class] && [preference boolValue];
}

- (BOOL)setEnabledForNextLaunch:(BOOL)enabled module:(NSString *)identifier {
    @synchronized (self) {
        NSString *key = _modules[identifier].preferenceKey;
        if (key.length == 0) return NO;
        if (![[_defaults objectForKey:key] isEqual:@(enabled)]) [_defaults setBool:enabled forKey:key];
        return YES;
    }
}

- (YTNextModuleStatus)finishModule:(YTNextModule *)module status:(YTNextModuleStatus)status
                            fault:(nullable NSString *)fault detail:(nullable NSString *)detail
                          started:(NSTimeInterval)started {
    [self setStatus:status module:module fault:fault];
    NSMutableDictionary *result = [_results[module.identifier] mutableCopy];
    result[@"durationMilliseconds"] = @(MAX(0, NSProcessInfo.processInfo.systemUptime - started) * 1000);
    if (detail != nil) result[@"detail"] = detail;
    _results[module.identifier] = [result copy];
    return status;
}

- (YTNextModuleStatus)initializeModule:(NSString *)identifier {
    @synchronized (self) {
        YTNextModule *module = _modules[identifier];
        if (module == nil) return YTNextModuleNotStarted;
        NSDictionary *previous = _results[identifier];
        if (previous != nil) return [previous[@"status"] unsignedIntegerValue];
        if (_safeMode && !module.safeModeAllowed) {
            return [self setStatus:YTNextModuleSkippedInSafeMode module:module fault:nil];
        }
        if (![self preferenceEnabledForModule:module]) {
            return [self setStatus:YTNextModuleDisabled module:module fault:nil];
        }
        NSTimeInterval started = NSProcessInfo.processInfo.systemUptime;
        [self setStatus:YTNextModuleInitializing module:module fault:nil];
        BOOL invoked = NO;
        @try {
            NSOperatingSystemVersion minimum = module.minimumOS;
            if (minimum.majorVersion > 0 && ![NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:minimum]) {
                return [self finishModule:module status:YTNextModuleIncompatible
                    fault:@"minimum-os" detail:nil started:started];
            }
            if (module.compatible != nil && !module.compatible()) {
                return [self finishModule:module status:YTNextModuleIncompatible
                    fault:@"runtime-requirement" detail:nil started:started];
            }
            for (NSString *capability in [module.requiredMethods.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
                BOOL available = NO;
                for (YTNextMethodRequirement *method in module.requiredMethods[capability]) {
                    if ((available = method.isAvailable)) break;
                }
                if (!available) {
                    return [self finishModule:module status:YTNextModuleIncompatible
                        fault:@"method-requirement" detail:capability started:started];
                }
            }
            NSString *conflict = [self enabledConflictForModule:module];
            if (conflict != nil) {
                return [self finishModule:module status:YTNextModuleConflict
                    fault:@"module-conflict" detail:conflict started:started];
            }
            for (NSString *dependency in module.dependencies) {
                YTNextModuleStatus status = [self initializeModule:dependency];
                if (status != YTNextModuleEnabled) {
                    NSString *fault = status == YTNextModuleInitializing ? @"dependency-cycle" : @"dependency-unavailable";
                    return [self finishModule:module status:YTNextModuleDependencyUnavailable
                        fault:fault detail:dependency started:started];
                }
            }
            conflict = [self enabledConflictForModule:module];
            if (conflict != nil) {
                return [self finishModule:module status:YTNextModuleConflict
                    fault:@"module-conflict" detail:conflict started:started];
            }
            // Time each installer separately from its dependencies.
            started = NSProcessInfo.processInfo.systemUptime;
            invoked = YES;
            BOOL initialized = module.initialize();
            YTNextModuleStatus outcome = initialized ? (module.registrationOnly ? YTNextModuleRegisteredRuntimePending
                : YTNextModuleEnabled) : YTNextModuleInitializationFailed;
            [self finishModule:module status:outcome fault:initialized ? nil : @"installer-failed" detail:nil started:started];
            NSMutableDictionary *result = [_results[identifier] mutableCopy];
            result[@"installerInvoked"] = @YES;
            result[@"setupConfirmed"] = @(initialized);
            _results[identifier] = [result copy];
            return outcome;
        } @catch (__unused NSException *exception) {
            [self finishModule:module status:YTNextModuleInitializationFailed
                fault:@"exception" detail:nil started:started];
            NSMutableDictionary *result = [_results[identifier] mutableCopy];
            result[@"installerInvoked"] = @(invoked);
            result[@"setupConfirmed"] = @NO;
            _results[identifier] = [result copy];
            return YTNextModuleInitializationFailed;
        }
    }
}

- (NSDictionary<NSString *, NSDictionary<NSString *, id> *> *)snapshot {
    @synchronized (self) {
        NSMutableDictionary *snapshot = [NSMutableDictionary dictionaryWithCapacity:_modules.count];
        [_modules enumerateKeysAndObjectsUsingBlock:^(NSString *identifier, YTNextModule *module, BOOL *stop) {
            (void)stop;
            NSMutableDictionary *result = [self->_results[identifier] mutableCopy] ?:
                [@{@"status": @(YTNextModuleNotStarted), @"experimental": @(module.experimental)} mutableCopy];
            NSOperatingSystemVersion os = module.minimumOS;
            [result addEntriesFromDictionary:@{
                @"name": module.displayName,
                @"version": module.version,
                @"safeModeAllowed": @(module.safeModeAllowed),
                @"nextLaunchEnabled": @([self preferenceEnabledForModule:module]),
                @"canChangeNextLaunch": @(module.preferenceKey.length > 0),
                @"minimumOS": [NSString stringWithFormat:@"%ld.%ld.%ld", (long)os.majorVersion,
                    (long)os.minorVersion, (long)os.patchVersion],
                @"dependencies": module.dependencies,
                @"conflicts": module.conflicts,
                @"requiredCapabilities": [module.requiredMethods.allKeys sortedArrayUsingSelector:@selector(compare:)],
                @"deferredCapabilities": module.deferredCapabilities
            }];
            snapshot[identifier] = [result copy];
        }];
        return [snapshot copy];
    }
}

@end

static const char *YTNextUnqualifiedType(const char *type) {
    while (*type != '\0' && strchr("rnNoORV", *type) != NULL) type++;
    return type;
}

static BOOL YTNextTypesMatch(const char *actual, const char *expected) {
    actual = YTNextUnqualifiedType(actual);
    expected = YTNextUnqualifiedType(expected);
    BOOL objectActual = actual[0] == '@' && (actual[1] == '\0' || actual[1] == '"');
    BOOL objectExpected = expected[0] == '@' && (expected[1] == '\0' || expected[1] == '"');
    return (objectActual && objectExpected) || strcmp(actual, expected) == 0;
}

BOOL YTNextMethodMatches(NSString *className, NSString *selectorName, BOOL classMethod,
                         const char *expectedTypes) {
    if (className.length == 0 || selectorName.length == 0 || expectedTypes == NULL ||
        *expectedTypes == '\0') return NO;
    Class runtimeClass = NSClassFromString(className);
    if (runtimeClass == Nil) return NO;
    SEL selector = NSSelectorFromString(selectorName);
    Method method = classMethod ? class_getClassMethod(runtimeClass, selector) :
        class_getInstanceMethod(runtimeClass, selector);
    if (method == NULL) return NO;
    const char *actualTypes = method_getTypeEncoding(method);
    if (actualTypes == NULL) return NO;
    @try {
        NSMethodSignature *actual = [NSMethodSignature signatureWithObjCTypes:actualTypes];
        NSMethodSignature *expected = [NSMethodSignature signatureWithObjCTypes:expectedTypes];
        if (!actual || !expected || actual.numberOfArguments != expected.numberOfArguments ||
            !YTNextTypesMatch(actual.methodReturnType, expected.methodReturnType)) return NO;
        for (NSUInteger index = 0; index < expected.numberOfArguments; index++) {
            if (!YTNextTypesMatch([actual getArgumentTypeAtIndex:index],
                                 [expected getArgumentTypeAtIndex:index])) return NO;
        }
        return YES;
    } @catch (__unused NSException *exception) {
        return NO;
    }
}

NSString *YTNextModuleStatusLabel(YTNextModuleStatus status) {
    switch (status) {
        case YTNextModuleNotStarted: return @"Pending";
        case YTNextModuleInitializing: return @"Starting";
        case YTNextModuleEnabled: return @"Enabled";
        case YTNextModuleDisabled: return @"Disabled";
        case YTNextModuleSkippedInSafeMode: return @"Skipped in Safe Mode";
        case YTNextModuleIncompatible: return @"Incompatible";
        case YTNextModuleDependencyUnavailable: return @"Dependency unavailable";
        case YTNextModuleConflict: return @"Conflict";
        case YTNextModuleInitializationFailed: return @"Initialization failed";
        case YTNextModuleRegisteredRuntimePending: return @"Registered · runtime checks pending";
    }
    return @"Unknown";
}

static YTNextModuleRegistry *YTNextRegistry;

YTNextModuleRegistry *YTNextStartModuleRegistry(BOOL safeMode) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        YTNextRegistry = [[YTNextModuleRegistry alloc]
            initWithDefaults:NSUserDefaults.standardUserDefaults safeMode:safeMode];
    });
    return YTNextRegistry;
}

NSDictionary<NSString *, NSDictionary<NSString *, id> *> *YTNextModuleSnapshot(void) {
    return [YTNextRegistry snapshot] ?: @{};
}

BOOL YTNextSetModuleEnabledForNextLaunch(NSString *identifier, BOOL enabled) {
    return [YTNextRegistry setEnabledForNextLaunch:enabled module:identifier];
}
