#import "ModuleRegistry.h"
#import <objc/runtime.h>
#include <string.h>

@interface YTNextModule () <NSCopying>
@property (nonatomic, readonly, copy) BOOL (^initialize)(void);
@end

@implementation YTNextModule

- (instancetype)initWithIdentifier:(NSString *)identifier initialize:(BOOL (^)(void))initialize {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _dependencies = @[];
        _conflicts = @[];
        _initialize = [initialize copy];
    }
    return self;
}

- (id)copyWithZone:(NSZone *)zone {
    YTNextModule *copy = [[[self class] allocWithZone:zone] initWithIdentifier:self.identifier
        initialize:self.initialize];
    copy.dependencies = self.dependencies;
    copy.conflicts = self.conflicts;
    copy.preferenceKey = self.preferenceKey;
    copy.safeModeAllowed = self.safeModeAllowed;
    copy.experimental = self.experimental;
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

- (BOOL)conflictsWithEnabledModule:(YTNextModule *)module {
    for (NSString *identifier in _modules) {
        if ([_results[identifier][@"status"] unsignedIntegerValue] != YTNextModuleEnabled) continue;
        if ([module.conflicts containsObject:identifier] ||
            [_modules[identifier].conflicts containsObject:module.identifier]) return YES;
    }
    return NO;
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
        id preference = module.preferenceKey == nil ? nil : [_defaults objectForKey:module.preferenceKey];
        if ((preference != nil && (![preference isKindOfClass:NSNumber.class] || ![preference boolValue])) ||
            (module.experimental && preference == nil)) {
            return [self setStatus:YTNextModuleDisabled module:module fault:nil];
        }
        [self setStatus:YTNextModuleInitializing module:module fault:nil];
        @try {
            NSOperatingSystemVersion minimum = module.minimumOS;
            if ((minimum.majorVersion > 0 && ![NSProcessInfo.processInfo isOperatingSystemAtLeastVersion:minimum]) ||
                (module.compatible != nil && !module.compatible())) {
                return [self setStatus:YTNextModuleIncompatible module:module fault:@"runtime-requirement"];
            }
            if ([self conflictsWithEnabledModule:module]) {
                return [self setStatus:YTNextModuleConflict module:module fault:@"module-conflict"];
            }
            for (NSString *dependency in module.dependencies) {
                YTNextModuleStatus status = [self initializeModule:dependency];
                if (status != YTNextModuleEnabled) {
                    NSString *fault = status == YTNextModuleInitializing ? @"dependency-cycle" : @"dependency-unavailable";
                    return [self setStatus:YTNextModuleDependencyUnavailable module:module fault:fault];
                }
            }
            if ([self conflictsWithEnabledModule:module]) {
                return [self setStatus:YTNextModuleConflict module:module fault:@"module-conflict"];
            }
            return module.initialize()
                ? [self setStatus:YTNextModuleEnabled module:module fault:nil]
                : [self setStatus:YTNextModuleInitializationFailed module:module fault:@"installer-failed"];
        } @catch (__unused NSException *exception) {
            return [self setStatus:YTNextModuleInitializationFailed module:module fault:@"exception"];
        }
    }
}

- (NSDictionary<NSString *, NSDictionary<NSString *, id> *> *)snapshot {
    @synchronized (self) {
        NSMutableDictionary *snapshot = [NSMutableDictionary dictionaryWithCapacity:_modules.count];
        [_modules enumerateKeysAndObjectsUsingBlock:^(NSString *identifier, YTNextModule *module, BOOL *stop) {
            (void)stop;
            snapshot[identifier] = [self->_results[identifier] copy] ?:
                @{@"status": @(YTNextModuleNotStarted), @"experimental": @(module.experimental)};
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
