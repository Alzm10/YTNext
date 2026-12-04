#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSUInteger, YTNextModuleStatus) {
    YTNextModuleNotStarted,
    YTNextModuleInitializing,
    YTNextModuleEnabled,
    YTNextModuleDisabled,
    YTNextModuleSkippedInSafeMode,
    YTNextModuleIncompatible,
    YTNextModuleDependencyUnavailable,
    YTNextModuleConflict,
    YTNextModuleInitializationFailed,
    YTNextModuleRegisteredRuntimePending,
};

@interface YTNextMethodRequirement : NSObject
- (instancetype)initWithClassName:(NSString *)className selector:(NSString *)selector
    classMethod:(BOOL)classMethod types:(NSString *)types NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextModule : NSObject
@property (nonatomic, readonly, copy) NSString *identifier;
@property (nonatomic, copy) NSString *displayName;
@property (nonatomic, copy) NSString *version;
@property (nonatomic, copy) NSArray<NSString *> *dependencies;
@property (nonatomic, copy) NSArray<NSString *> *conflicts;
// Each capability requires at least one matching method. Capabilities are checked in name order.
@property (nonatomic, copy) NSDictionary<NSString *, NSArray<YTNextMethodRequirement *> *> *requiredMethods;
@property (nonatomic, copy) NSArray<NSString *> *deferredCapabilities;
@property (nonatomic, copy, nullable) NSString *preferenceKey;
@property (nonatomic) BOOL safeModeAllowed;
@property (nonatomic) BOOL experimental;
// A successful installer registers work whose host readiness can only be checked at runtime.
@property (nonatomic) BOOL registrationOnly;
@property (nonatomic) NSOperatingSystemVersion minimumOS;
@property (nonatomic, copy, nullable) BOOL (^compatible)(void);

- (instancetype)initWithIdentifier:(NSString *)identifier
                        initialize:(BOOL (^)(void))initialize NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
@end

@interface YTNextModuleRegistry : NSObject
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults safeMode:(BOOL)safeMode
    NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (BOOL)registerModule:(YTNextModule *)module;
- (YTNextModuleStatus)initializeModule:(NSString *)identifier;
- (BOOL)setEnabledForNextLaunch:(BOOL)enabled module:(NSString *)identifier;
- (NSDictionary<NSString *, NSDictionary<NSString *, id> *> *)snapshot;
@end

FOUNDATION_EXPORT BOOL YTNextMethodMatches(NSString *className, NSString *selector,
    BOOL classMethod, const char *expectedTypes);
FOUNDATION_EXPORT NSString *YTNextModuleStatusLabel(YTNextModuleStatus status);
FOUNDATION_EXPORT YTNextModuleRegistry *YTNextStartModuleRegistry(BOOL safeMode);
FOUNDATION_EXPORT NSDictionary<NSString *, NSDictionary<NSString *, id> *> *YTNextModuleSnapshot(void);
FOUNDATION_EXPORT BOOL YTNextSetModuleEnabledForNextLaunch(NSString *identifier, BOOL enabled);

NS_ASSUME_NONNULL_END
