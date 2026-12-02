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
};

@interface YTNextModule : NSObject
@property (nonatomic, readonly, copy) NSString *identifier;
@property (nonatomic, copy) NSArray<NSString *> *dependencies;
@property (nonatomic, copy) NSArray<NSString *> *conflicts;
@property (nonatomic, copy, nullable) NSString *preferenceKey;
@property (nonatomic) BOOL safeModeAllowed;
@property (nonatomic) BOOL experimental;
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
- (NSDictionary<NSString *, NSDictionary<NSString *, id> *> *)snapshot;
@end

FOUNDATION_EXPORT BOOL YTNextMethodMatches(NSString *className, NSString *selector,
    BOOL classMethod, const char *expectedTypes);
FOUNDATION_EXPORT NSString *YTNextModuleStatusLabel(YTNextModuleStatus status);
FOUNDATION_EXPORT YTNextModuleRegistry *YTNextStartModuleRegistry(BOOL safeMode);
FOUNDATION_EXPORT NSDictionary<NSString *, NSDictionary<NSString *, id> *> *YTNextModuleSnapshot(void);

NS_ASSUME_NONNULL_END
