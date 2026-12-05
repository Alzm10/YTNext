#import "YTNextLibraryCatalog.h"
#import <CoreFoundation/CoreFoundation.h>
#include <errno.h>
#include <sys/stat.h>
#include <math.h>

NSString *const YTNextLibraryMetadataKey = @"YTKACE.Preference.Library.Metadata";
static const NSUInteger MaximumCatalogMedia = 10000;
static const NSUInteger MaximumMetadataEntries = 3000;

@interface YTNextLibraryEntry ()
- (instancetype)initWithIdentifier:(NSString *)identifier title:(NSString *)title
    bookmark:(nullable YTNextBookmark *)bookmark fileURL:(nullable NSURL *)URL size:(unsigned long long)size
    fileDate:(nullable NSDate *)date progress:(double)progress;
@end

@implementation YTNextLibraryEntry

- (instancetype)initWithIdentifier:(NSString *)identifier title:(NSString *)title
    bookmark:(YTNextBookmark *)bookmark fileURL:(NSURL *)URL size:(unsigned long long)size
    fileDate:(NSDate *)date progress:(double)progress {
    self = [super init];
    if (self) {
        _identifier = [identifier copy];
        _title = [title copy];
        _bookmark = bookmark;
        _fileURL = [URL copy];
        _fileSize = size;
        _fileDate = [date isKindOfClass:NSDate.class] ? [date copy] : nil;
        _progress = progress;
    }
    return self;
}

@end

static double CatalogMediaProgress(NSDictionary *records, NSString *relativePath) {
    NSString *key = [@"v2|Downloads/" stringByAppendingString:relativePath];
    id value = records[key] ?: records[key.precomposedStringWithCanonicalMapping]
        ?: records[key.decomposedStringWithCanonicalMapping];
    if (![value isKindOfClass:NSDictionary.class] || ![value[@"t"] isKindOfClass:NSNumber.class] ||
        ![value[@"d"] isKindOfClass:NSNumber.class] || ![value[@"c"] isKindOfClass:NSNumber.class] ||
        [value[@"c"] boolValue]) return 0;
    double duration = [value[@"d"] doubleValue];
    double position = [value[@"t"] doubleValue];
    if (!isfinite(duration) || !isfinite(position) || duration <= 0 || position <= 0 || position >= duration) return 0;
    return position / duration;
}

NSArray<YTNextLibraryEntry *> *YTNextBuildLibraryCatalog(NSURL *downloads,
    NSArray<YTNextBookmark *> *bookmarks, NSDictionary *resumeRecords) {
    NSMutableArray *entries = [NSMutableArray array];
    for (YTNextBookmark *bookmark in bookmarks) {
        NSString *identifier = [@"bookmark:" stringByAppendingString:bookmark.identifier.UUIDString];
        [entries addObject:[[YTNextLibraryEntry alloc] initWithIdentifier:identifier title:bookmark.title
            bookmark:bookmark fileURL:nil size:0 fileDate:nil progress:0]];
    }
    if (!downloads.isFileURL) return [entries copy];
    NSFileManager *files = NSFileManager.defaultManager;
    NSURL *parent = downloads.URLByDeletingLastPathComponent.URLByResolvingSymlinksInPath;
    NSURL *root = [parent URLByAppendingPathComponent:downloads.lastPathComponent isDirectory:YES].URLByStandardizingPath;
    if (![root.path isEqualToString:root.URLByResolvingSymlinksInPath.path]) return [entries copy];
    NSArray *properties = @[NSURLIsRegularFileKey, NSURLIsSymbolicLinkKey, NSURLFileSizeKey, NSURLContentModificationDateKey];
    NSSet *extensions = [NSSet setWithArray:@[@"mp4", @"m4v", @"mov", @"m4a", @"mp3", @"aac", @"webm"]];
    NSUInteger count = 0;
    for (NSString *category in @[@"Video", @"Audio", @"Shorts"]) {
        NSURL *folder = [root URLByAppendingPathComponent:category isDirectory:YES];
        if (![folder.path isEqualToString:folder.URLByResolvingSymlinksInPath.path]) continue;
        for (NSURL *URL in [files contentsOfDirectoryAtURL:folder includingPropertiesForKeys:properties
            options:NSDirectoryEnumerationSkipsHiddenFiles error:nil]) {
            if (count == MaximumCatalogMedia) return [entries copy];
            if (![extensions containsObject:URL.pathExtension.lowercaseString]) continue;
            NSDictionary *values = [URL resourceValuesForKeys:properties error:nil];
            if (![values[NSURLIsRegularFileKey] boolValue] || [values[NSURLIsSymbolicLinkKey] boolValue]) continue;
            NSString *relative = [category stringByAppendingPathComponent:URL.lastPathComponent];
            NSString *title = URL.lastPathComponent.stringByDeletingPathExtension;
            [entries addObject:[[YTNextLibraryEntry alloc] initWithIdentifier:[@"media:" stringByAppendingString:relative]
                title:title bookmark:nil fileURL:URL size:[values[NSURLFileSizeKey] unsignedLongLongValue]
                fileDate:values[NSURLContentModificationDateKey] progress:CatalogMediaProgress(resumeRecords, relative)]];
            count++;
        }
    }
    return [entries copy];
}

static NSString *CatalogLabel(id value) {
    if (![value isKindOfClass:NSString.class] || [value length] > 64 ||
        [value rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
    return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static NSDictionary *CatalogMetadata(BOOL favorite, NSString *collection, NSArray *tags) {
    NSString *group = CatalogLabel(collection);
    if (group == nil || ![tags isKindOfClass:NSArray.class] || tags.count > 12) return nil;
    NSMutableArray *validTags = [NSMutableArray array];
    NSMutableSet *seen = [NSMutableSet set];
    for (id tag in tags) {
        NSString *clean = CatalogLabel(tag);
        if (clean.length == 0) return nil;
        NSString *key = clean.precomposedStringWithCanonicalMapping.lowercaseString;
        if ([seen containsObject:key]) continue;
        [seen addObject:key];
        [validTags addObject:clean];
    }
    return @{@"favorite": @(favorite), @"collection": group, @"tags": [validTags copy]};
}

NSString *YTNextStudyCatalogIdentifier(id identifier) {
    if (![identifier isKindOfClass:NSString.class] || [identifier length] != 36) return nil;
    NSUUID *uuid = [[NSUUID alloc] initWithUUIDString:identifier];
    return uuid == nil ? nil : [@"study:" stringByAppendingString:uuid.UUIDString];
}

static BOOL CatalogIdentifierIsValid(id identifier) {
    if (![identifier isKindOfClass:NSString.class] || [identifier length] > 512 ||
        [identifier rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return NO;
    if ([identifier hasPrefix:@"bookmark:"]) {
        return [[NSUUID alloc] initWithUUIDString:[identifier substringFromIndex:9]] != nil;
    }
    if ([identifier hasPrefix:@"study:"]) {
        return [identifier isEqual:YTNextStudyCatalogIdentifier([identifier substringFromIndex:6])];
    }
    if (![identifier hasPrefix:@"media:"]) return NO;
    NSArray *parts = [[identifier substringFromIndex:6] componentsSeparatedByString:@"/"];
    return parts.count == 2 && [@[@"Video", @"Audio", @"Shorts"] containsObject:parts[0]] &&
        [parts[1] length] != 0 && ![parts[1] isEqual:@"."] && ![parts[1] isEqual:@".."];
}

NSDictionary *YTNextValidateLibraryOrganization(id records) {
    if (![records isKindOfClass:NSDictionary.class] || [records count] > MaximumMetadataEntries) return nil;
    NSMutableDictionary *validated = [NSMutableDictionary dictionary];
    for (id key in records) {
        if (!CatalogIdentifierIsValid(key)) return nil;
        id item = records[key];
        if (![item isKindOfClass:NSDictionary.class] || [item count] != 3) return nil;
        id favorite = item[@"favorite"];
        if (favorite == nil || CFGetTypeID((__bridge CFTypeRef)favorite) != CFBooleanGetTypeID()) return nil;
        NSDictionary *info = CatalogMetadata([favorite boolValue], item[@"collection"], item[@"tags"]);
        if (info == nil) return nil;
        validated[key] = info;
    }
    return [validated copy];
}

NSDictionary *YTNextLibraryMetadataEntries(NSUserDefaults *defaults) {
    if (defaults == NSUserDefaults.standardUserDefaults) {
        NSURL *journal = YTNextLocalBookmarkStore().restoreJournalURL;
        struct stat status;
        if (journal != nil && (lstat(journal.fileSystemRepresentation, &status) == 0 || errno != ENOENT)) return nil;
    }
    id saved = [defaults objectForKey:YTNextLibraryMetadataKey];
    if (saved == nil) return @{};
    if (![saved isKindOfClass:NSDictionary.class] || [saved count] != 2) return nil;
    id schema = saved[@"schema"];
    if (![schema isKindOfClass:NSNumber.class] || CFGetTypeID((__bridge CFTypeRef)schema) == CFBooleanGetTypeID() ||
        ![schema isEqual:@1]) return nil;
    return YTNextValidateLibraryOrganization(saved[@"items"]);
}

static void SetMetadataRecord(NSMutableDictionary *items, NSString *identifier, NSDictionary *record) {
    if (![record[@"favorite"] boolValue] && [record[@"collection"] length] == 0 && [record[@"tags"] count] == 0) {
        [items removeObjectForKey:identifier];
    } else {
        items[identifier] = record;
    }
}

static BOOL WriteMetadataEntries(NSUserDefaults *defaults, NSDictionary *old, NSDictionary *updated) {
    if (updated.count > MaximumMetadataEntries) return NO;
    if (![updated isEqual:old]) [defaults setObject:@{@"schema": @1, @"items": updated} forKey:YTNextLibraryMetadataKey];
    return YES;
}

BOOL YTNextSetLibraryMetadata(NSUserDefaults *defaults, NSString *identifier, BOOL favorite,
    NSString *collection, NSArray<NSString *> *tags) {
    if (!CatalogIdentifierIsValid(identifier)) return NO;
    NSDictionary *record = CatalogMetadata(favorite, collection, tags);
    if (record == nil) return NO;
    @synchronized (YTNextLibraryEntry.class) {
        NSDictionary *old = YTNextLibraryMetadataEntries(defaults);
        if (old == nil) return NO;
        NSMutableDictionary *updated = [old mutableCopy];
        SetMetadataRecord(updated, identifier, record);
        return WriteMetadataEntries(defaults, old, updated);
    }
}

BOOL YTNextSetLibraryCollection(NSUserDefaults *defaults, NSSet<NSString *> *identifiers, NSString *collection) {
    NSString *group = CatalogLabel(collection);
    if (group == nil || identifiers.count == 0 || identifiers.count > MaximumMetadataEntries) return NO;
    for (NSString *identifier in identifiers) {
        if (!CatalogIdentifierIsValid(identifier)) return NO;
    }
    @synchronized (YTNextLibraryEntry.class) {
        NSDictionary *old = YTNextLibraryMetadataEntries(defaults);
        if (old == nil) return NO;
        NSMutableDictionary *updated = [old mutableCopy];
        for (NSString *identifier in identifiers) {
            NSDictionary *current = old[identifier];
            NSDictionary *record = @{@"favorite": current[@"favorite"] ?: @NO,
                @"tags": current[@"tags"] ?: @[], @"collection": group};
            SetMetadataRecord(updated, identifier, record);
        }
        return WriteMetadataEntries(defaults, old, updated);
    }
}

NSNumber *YTNextMergeLibraryOrganization(NSUserDefaults *defaults, NSDictionary *records) {
    NSDictionary *incoming = YTNextValidateLibraryOrganization(records);
    if (incoming == nil) return nil;
    @synchronized (YTNextLibraryEntry.class) {
        NSDictionary *old = YTNextLibraryMetadataEntries(defaults);
        if (old == nil) return nil;
        NSMutableDictionary *updated = [old mutableCopy];
        for (NSString *key in incoming) if (updated[key] == nil) updated[key] = incoming[key];
        if (updated.count > MaximumMetadataEntries) return nil;
        NSUInteger added = updated.count - old.count;
        if (added != 0) [defaults setObject:@{@"schema": @1, @"items": updated} forKey:YTNextLibraryMetadataKey];
        return @(added);
    }
}

static NSString *const SmartCollectionsKey = @"YTKACE.Preference.Library.SmartCollections";

static NSDictionary *ValidateSmartCollection(id record) {
    if (![record isKindOfClass:NSDictionary.class] || [record count] != 4) return nil;
    NSString *name = CatalogLabel(record[@"name"]);
    NSString *collection = CatalogLabel(record[@"collection"]);
    id rawQuery = record[@"query"];
    id rawScope = record[@"scope"];
    if (name.length == 0 || collection == nil || ![rawQuery isKindOfClass:NSString.class] ||
        [rawQuery length] > 256 || ![rawScope isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)rawScope) == CFBooleanGetTypeID()) return nil;
    double scope = [rawScope doubleValue];
    if (!isfinite(scope) || floor(scope) != scope || scope < YTNextLibraryAll ||
        scope > YTNextLibraryRecentlyViewed) return nil;
    NSString *query = [rawQuery stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([query rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;
    return @{@"name": name, @"scope": @((NSInteger)scope), @"collection": collection, @"query": query};
}

NSArray<NSDictionary *> *YTNextLibrarySmartCollections(NSUserDefaults *defaults) {
    id raw = [defaults objectForKey:SmartCollectionsKey];
    if (raw == nil) return @[];
    if (![raw isKindOfClass:NSDictionary.class] || [raw count] != 2 ||
        ![raw[@"format"] isEqual:@"org.ytnext.smart-collections.v1"]) return nil;
    NSArray *items = raw[@"collections"];
    if (![items isKindOfClass:NSArray.class] || items.count > 20) return nil;
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:items.count];
    NSMutableSet *names = [NSMutableSet setWithCapacity:items.count];
    for (id item in items) {
        NSDictionary *record = ValidateSmartCollection(item);
        if (record == nil) return nil;
        NSString *name = [record[@"name"] precomposedStringWithCanonicalMapping].lowercaseString;
        if ([names containsObject:name]) return nil;
        [names addObject:name];
        [result addObject:record];
    }
    return [result copy];
}

static NSUInteger IndexOfSmartCollection(NSArray<NSDictionary *> *collections, NSString *name) {
    NSString *normalized = name.precomposedStringWithCanonicalMapping.lowercaseString;
    return [collections indexOfObjectPassingTest:^BOOL(NSDictionary *item, __unused NSUInteger index, __unused BOOL *stop) {
        return [[item[@"name"] precomposedStringWithCanonicalMapping].lowercaseString isEqual:normalized];
    }];
}

static void SaveSmartCollections(NSUserDefaults *defaults, NSArray *collections) {
    [defaults setObject:@{@"format": @"org.ytnext.smart-collections.v1", @"collections": collections}
                 forKey:SmartCollectionsKey];
}

BOOL YTNextSaveLibrarySmartCollection(NSUserDefaults *defaults, NSString *name, NSString *query,
    YTNextLibraryScope scope, NSString *collection) {
    NSDictionary *record = ValidateSmartCollection(@{@"name": name, @"query": query, @"scope": @(scope),
        @"collection": collection});
    if (record == nil) return NO;
    @synchronized (YTNextLibraryEntry.class) {
        NSArray *old = YTNextLibrarySmartCollections(defaults);
        if (old == nil || old.count >= 20 || IndexOfSmartCollection(old, record[@"name"]) != NSNotFound) return NO;
        SaveSmartCollections(defaults, [old arrayByAddingObject:record]);
        return YES;
    }
}

BOOL YTNextRemoveLibrarySmartCollection(NSUserDefaults *defaults, NSString *name) {
    @synchronized (YTNextLibraryEntry.class) {
        NSArray *old = YTNextLibrarySmartCollections(defaults);
        if (old == nil) return NO;
        NSUInteger index = IndexOfSmartCollection(old, name);
        if (index == NSNotFound) return NO;
        NSMutableArray *updated = [old mutableCopy];
        [updated removeObjectAtIndex:index];
        SaveSmartCollections(defaults, updated);
        return YES;
    }
}

BOOL YTNextClearStudyOrganization(NSUserDefaults *defaults) {
    @synchronized (YTNextLibraryEntry.class) {
        NSDictionary *old = YTNextLibraryMetadataEntries(defaults);
        if (old == nil) return NO;
        NSMutableDictionary *updated = [old mutableCopy];
        for (NSString *identifier in old) {
            if ([identifier hasPrefix:@"study:"]) [updated removeObjectForKey:identifier];
        }
        return WriteMetadataEntries(defaults, old, updated);
    }
}

NSArray<YTNextLibraryEntry *> *YTNextSearchLibraryCatalog(NSArray<YTNextLibraryEntry *> *entries,
    NSDictionary *metadata, NSString *query, YTNextLibraryScope scope, NSString *collection, NSProgress *progress) {
    return YTNextQueryLibraryCatalog(entries, metadata, query, scope, collection, YTNextLibrarySortByTitle, NSDate.date, progress);
}

NSArray<YTNextLibraryEntry *> *YTNextQueryLibraryCatalog(NSArray<YTNextLibraryEntry *> *entries,
    NSDictionary *metadata, NSString *query, YTNextLibraryScope scope, NSString *collection, YTNextLibrarySortOrder order,
    NSDate *now, NSProgress *progress) {
    NSDate *recentCutoff = scope == YTNextLibraryRecentMedia ? [now dateByAddingTimeInterval:-30 * 86400] : nil;
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length > 256) return @[];
    NSMutableArray *matches = [NSMutableArray array];
    for (YTNextLibraryEntry *entry in entries) {
        if (progress.isCancelled) return nil;
        id info = metadata[entry.identifier];
        if (![info isKindOfClass:NSDictionary.class]) info = @{};
        NSString *group = CatalogLabel(info[@"collection"]);
        if (collection != nil && ![collection isEqualToString:group]) continue;
        if (scope == YTNextLibraryUnfiled && group.length != 0) continue;
        if (scope == YTNextLibraryFavorites &&
            (![info[@"favorite"] isKindOfClass:NSNumber.class] || ![info[@"favorite"] boolValue])) continue;
        if (scope == YTNextLibraryInProgress && entry.progress <= 0) continue;
        if (scope == YTNextLibraryBookmarks && entry.bookmark == nil) continue;
        if (scope == YTNextLibraryMedia && entry.fileURL == nil) continue;
        if (recentCutoff != nil && (entry.fileDate == nil || [entry.fileDate compare:recentCutoff] == NSOrderedAscending ||
            [entry.fileDate compare:now] == NSOrderedDescending)) continue;
        BOOL found = term.length == 0 || [entry.title localizedStandardContainsString:term] ||
            [entry.bookmark.note localizedStandardContainsString:term] || [group localizedStandardContainsString:term];
        if (!found && [info[@"tags"] isKindOfClass:NSArray.class]) {
            NSArray *tags = info[@"tags"];
            if (tags.count > 12) continue;
            for (id tag in tags) {
                if ([CatalogLabel(tag) localizedStandardContainsString:term]) {
                    found = YES;
                    break;
                }
            }
        }
        if (found) [matches addObject:entry];
    }
    return [matches sortedArrayUsingComparator:^NSComparisonResult(YTNextLibraryEntry *left, YTNextLibraryEntry *right) {
        if (order == YTNextLibrarySortByNewestFile) {
            if (left.fileDate != nil && right.fileDate == nil) return NSOrderedAscending;
            if (right.fileDate != nil && left.fileDate == nil) return NSOrderedDescending;
            if (left.fileDate != nil) {
                NSComparisonResult timestamp = [right.fileDate compare:left.fileDate];
                if (timestamp != NSOrderedSame) return timestamp;
            }
        }
        if (order == YTNextLibrarySortByLargestFile && left.fileSize != right.fileSize) {
            return left.fileSize > right.fileSize ? NSOrderedAscending : NSOrderedDescending;
        }
        if (order == YTNextLibrarySortByWatchProgress && left.progress != right.progress) {
            return left.progress > right.progress ? NSOrderedAscending : NSOrderedDescending;
        }
        NSComparisonResult title = [left.title localizedStandardCompare:right.title];
        return title == NSOrderedSame ? [left.identifier compare:right.identifier] : title;
    }];
}
