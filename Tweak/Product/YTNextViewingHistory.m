#import "YTNextViewingHistory.h"
#import "../Runtime/YTNextConfigurationFile.h"
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>
#include <errno.h>
#include <math.h>
#include <sys/stat.h>
#include <unistd.h>

// Consent is installation-local and outside the legacy settings export namespace.
NSString *const YTNextViewingHistoryEnabledKey = @"org.ytnext.history.enabled";
NSString *const YTNextViewingHistoryRetentionKey = @"org.ytnext.history.retentionDays";
static NSString *const HistoryConsentDateKey = @"org.ytnext.history.consentDate";
static NSString *const HistoryClearDateKey = @"org.ytnext.history.clearDate";
static const NSUInteger MaximumHistoryBytes = 4 * 1024 * 1024;
static const NSUInteger MaximumHistoryItems = 1000;
static const NSTimeInterval SecondsPerDay = 24 * 60 * 60;

NSUInteger YTNextViewingHistoryRetentionDays(NSUserDefaults *defaults) {
    NSInteger days = [defaults integerForKey:YTNextViewingHistoryRetentionKey];
    if (days == 7 || days == 90 || days == 365) return (NSUInteger)days;
    return 30;
}

static BOOL HistoryIdentifierIsValid(id identifier) {
    if (![identifier isKindOfClass:NSString.class] || [identifier length] > 512 ||
        ![identifier hasPrefix:@"media:"] ||
        [identifier rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return NO;
    NSArray<NSString *> *components = [[identifier substringFromIndex:6] componentsSeparatedByString:@"/"];
    return components.count == 2 && [@[@"Audio", @"Video", @"Shorts"] containsObject:components[0]] &&
        components[1].length > 0 && ![components[1] isEqual:@"."] && ![components[1] isEqual:@".."];
}

NSString *YTNextHistoryMediaIdentifier(NSURL *file, NSURL *downloads) {
    if (!file.isFileURL || !downloads.isFileURL) return nil;
    NSURL *root = downloads.URLByResolvingSymlinksInPath.URLByStandardizingPath;
    NSURL *resolvedFile = file.URLByResolvingSymlinksInPath.URLByStandardizingPath;
    NSURL *category = resolvedFile.URLByDeletingLastPathComponent;
    if (![category.URLByDeletingLastPathComponent.path isEqualToString:root.path]) return nil;
    NSNumber *regular = nil;
    [file getResourceValue:&regular forKey:NSURLIsRegularFileKey error:nil];
    NSNumber *symbolic = nil;
    [file getResourceValue:&symbolic forKey:NSURLIsSymbolicLinkKey error:nil];
    if (!regular.boolValue || symbolic.boolValue) return nil;
    NSString *key = [NSString stringWithFormat:@"media:%@/%@", category.lastPathComponent, resolvedFile.lastPathComponent];
    return HistoryIdentifierIsValid(key) ? key.precomposedStringWithCanonicalMapping : nil;
}

@implementation YTNextViewingHistory {
    NSUserDefaults *_defaults;
}

- (instancetype)initWithFileURL:(NSURL *)url defaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) {
        _fileURL = [url copy];
        _defaults = defaults;
    }
    return self;
}

- (NSDictionary *)readItems {
    struct stat status;
    if (lstat(self.fileURL.fileSystemRepresentation, &status) != 0) return errno == ENOENT ? @{} : nil;
    NSData *data = YTNextReadConfigurationFile(self.fileURL, MaximumHistoryBytes);
    id document = data == nil ? nil : [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![document isKindOfClass:NSDictionary.class] || [document count] != 2 ||
        ![document[@"format"] isEqual:@"org.ytnext.history.v1"]) return nil;
    id items = document[@"items"];
    if (![items isKindOfClass:NSDictionary.class] || [items count] > MaximumHistoryItems) return nil;
    for (id key in items) {
        id stamp = items[key];
        if (!HistoryIdentifierIsValid(key) || ![stamp isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)stamp) == CFBooleanGetTypeID() ||
            !isfinite([stamp doubleValue]) || [stamp doubleValue] <= 0) return nil;
    }
    return items;
}

- (BOOL)writeItems:(NSDictionary *)items {
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"format": @"org.ytnext.history.v1", @"items": items}
        options:NSJSONWritingSortedKeys error:nil];
    if (data == nil || data.length > MaximumHistoryBytes) return NO;
    NSURL *folder = self.fileURL.URLByDeletingLastPathComponent;
    if (![NSFileManager.defaultManager createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil]) {
        return NO;
    }
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    if (![folder setResourceValue:@YES forKey:NSURLIsExcludedFromBackupKey error:nil]) return NO;
    options |= NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    return [data writeToURL:self.fileURL options:options error:nil];
}

- (NSDictionary *)retainedItems:(NSDictionary *)items now:(NSTimeInterval)now {
    const NSTimeInterval cutoff = now - YTNextViewingHistoryRetentionDays(_defaults) * SecondsPerDay;
    NSMutableDictionary *retained = [items mutableCopy];
    for (NSString *key in items) {
        double stamp = [items[key] doubleValue];
        if (stamp < cutoff || stamp > now + SecondsPerDay) [retained removeObjectForKey:key];
    }
    return retained;
}

- (NSDictionary<NSString *, NSNumber *> *)recentItemsAtDate:(NSDate *)date {
    if (!isfinite(date.timeIntervalSince1970) || date.timeIntervalSince1970 <= 0) return nil;
    @synchronized (YTNextViewingHistory.class) {
        NSDictionary *items = [self readItems];
        if (items == nil) return nil;
        NSDictionary *retained = [self retainedItems:items now:date.timeIntervalSince1970];
        if (retained.count != items.count && ![self writeItems:retained]) return nil;
        return [retained copy];
    }
}

- (void)setRecordingEnabled:(BOOL)enabled {
    @synchronized (YTNextViewingHistory.class) {
        if (enabled != [_defaults boolForKey:YTNextViewingHistoryEnabledKey]) {
            [_defaults setDouble:NSDate.date.timeIntervalSince1970 forKey:HistoryConsentDateKey];
            [_defaults setBool:enabled forKey:YTNextViewingHistoryEnabledKey];
        }
    }
}

- (BOOL)recordLocalItem:(NSString *)identifier atDate:(NSDate *)date {
    if (!HistoryIdentifierIsValid(identifier)) return NO;
    NSTimeInterval now = date.timeIntervalSince1970;
    if (!isfinite(now) || now <= 0) return NO;
    @synchronized (YTNextViewingHistory.class) {
        if (![_defaults boolForKey:YTNextViewingHistoryEnabledKey] ||
            now <= [_defaults doubleForKey:HistoryConsentDateKey] ||
            now <= [_defaults doubleForKey:HistoryClearDateKey]) return NO;
        NSDictionary *items = [self readItems];
        if (items == nil) return NO;
        NSMutableDictionary *updated = [[self retainedItems:items now:now] mutableCopy];
        NSString *key = identifier.precomposedStringWithCanonicalMapping;
        if ([updated[key] doubleValue] > now) return YES;
        updated[key] = @(now);
        if (updated.count > MaximumHistoryItems) {
            NSString *oldest = nil;
            for (NSString *candidate in updated) {
                if (oldest == nil || [updated[candidate] compare:updated[oldest]] == NSOrderedAscending ||
                    ([updated[candidate] isEqual:updated[oldest]] && [candidate compare:oldest] == NSOrderedAscending)) {
                    oldest = candidate;
                }
            }
            [updated removeObjectForKey:oldest];
        }
        return [updated isEqual:items] || [self writeItems:updated];
    }
}

- (BOOL)clearHistory {
    @synchronized (YTNextViewingHistory.class) {
        if (unlink(self.fileURL.fileSystemRepresentation) != 0 && errno != ENOENT) return NO;
        [_defaults setDouble:NSDate.date.timeIntervalSince1970 forKey:HistoryClearDateKey];
        return YES;
    }
}

@end

YTNextViewingHistory *YTNextLocalViewingHistory(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    NSURL *product = [support URLByAppendingPathComponent:@"YTNext" isDirectory:YES];
    NSURL *folder = [product URLByAppendingPathComponent:@"ViewingHistory" isDirectory:YES];
    NSURL *url = [folder URLByAppendingPathComponent:@"History.json"];
    return url == nil ? nil : [[YTNextViewingHistory alloc] initWithFileURL:url defaults:NSUserDefaults.standardUserDefaults];
}
