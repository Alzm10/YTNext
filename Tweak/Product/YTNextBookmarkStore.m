#import "YTNextBookmarkStore.h"
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <unistd.h>
#include <math.h>
#include <sys/stat.h>

static NSString *const BookmarkErrorDomain = @"YTNextBookmarks";
static const uint64_t MaximumTimestamp = 9007199254740991ULL;
static const NSUInteger MaximumStoreBytes = 16 * 1024 * 1024;
static const NSUInteger MaximumBookmarks = 10000;

static void BookmarkError(NSError **error, NSString *description) {
    if (error) *error = [NSError errorWithDomain:BookmarkErrorDomain code:1
        userInfo:@{NSLocalizedDescriptionKey: description}];
}

static BOOL BookmarkText(id text, NSUInteger maxLength, BOOL multiline, BOOL empty) {
    if (![text isKindOfClass:NSString.class] || [text length] > maxLength ||
        (!empty && [text length] == 0) || [text UTF8String] == NULL) return NO;
    NSMutableCharacterSet *disallowed = [NSCharacterSet.controlCharacterSet mutableCopy];
    if (multiline) [disallowed removeCharactersInString:@"\n\r\t"];
    return [text rangeOfCharacterFromSet:disallowed].location == NSNotFound;
}

static BOOL BookmarkInteger(id number, uint64_t maximum) {
    if (![number isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)number) == CFBooleanGetTypeID()) return NO;
    double value = [number doubleValue];
    return value >= 0.0 && value <= (double)maximum && floor(value) == value;
}

@interface YTNextBookmark ()
- (nullable instancetype)initWithIdentifier:(NSUUID *)identifier mediaKey:(NSString *)mediaKey
     title:(NSString *)title note:(NSString *)note milliseconds:(uint64_t)milliseconds;
+ (nullable instancetype)bookmarkFromRecord:(NSDictionary *)record;
- (NSDictionary *)record;
@end

@implementation YTNextBookmark

- (instancetype)initWithIdentifier:(NSUUID *)identifier mediaKey:(NSString *)mediaKey
     title:(NSString *)title note:(NSString *)note milliseconds:(uint64_t)milliseconds {
    if (identifier == nil || !BookmarkText(mediaKey, 256, NO, NO) ||
        !BookmarkText(title, 240, NO, YES) || !BookmarkText(note, 4000, YES, YES) ||
        milliseconds > MaximumTimestamp) return nil;
    self = [super init];
    if (self) {
        _identifier = identifier;
        _mediaKey = [mediaKey copy];
        _title = [title copy];
        _note = [note copy];
        _milliseconds = milliseconds;
    }
    return self;
}

+ (instancetype)bookmarkForMediaKey:(NSString *)mediaKey title:(NSString *)title
    note:(NSString *)note milliseconds:(uint64_t)milliseconds {
    return [[self alloc] initWithIdentifier:NSUUID.UUID mediaKey:mediaKey title:title
        note:note milliseconds:milliseconds];
}

- (instancetype)bookmarkByUpdatingTitle:(NSString *)title note:(NSString *)note {
    return [[YTNextBookmark alloc] initWithIdentifier:self.identifier mediaKey:self.mediaKey
        title:title note:note milliseconds:self.milliseconds];
}

+ (instancetype)bookmarkFromRecord:(NSDictionary *)record {
    if (![record isKindOfClass:NSDictionary.class] || record.count != 5 ||
        !BookmarkText(record[@"id"], 36, NO, NO) ||
        !BookmarkInteger(record[@"milliseconds"], MaximumTimestamp)) return nil;
    return [[self alloc] initWithIdentifier:[[NSUUID alloc] initWithUUIDString:record[@"id"]]
        mediaKey:record[@"mediaKey"] title:record[@"title"] note:record[@"note"]
        milliseconds:[record[@"milliseconds"] unsignedLongLongValue]];
}

- (NSDictionary *)record {
    return @{@"id": self.identifier.UUIDString, @"mediaKey": self.mediaKey,
        @"title": self.title, @"note": self.note, @"milliseconds": @(self.milliseconds)};
}

@end

@interface YTNextBookmarkMergePlan ()
- (instancetype)initWithSnapshot:(NSData *)snapshot destinations:(NSDictionary *)destinations counts:(NSDictionary *)counts;
@end

@implementation YTNextBookmarkMergePlan
- (instancetype)initWithSnapshot:(NSData *)snapshot destinations:(NSDictionary *)destinations counts:(NSDictionary *)counts {
    self = [super init];
    if (self != nil) {
        _snapshot = [snapshot copy];
        _destinationIdentifiers = [destinations copy];
        _counts = [counts copy];
    }
    return self;
}
@end

@implementation YTNextBookmarkStore {
    NSURL *_fileURL;
}

- (instancetype)initWithFileURL:(NSURL *)fileURL {
    self = [super init];
    if (self) _fileURL = [fileURL copy];
    return self;
}

- (NSURL *)restoreJournalURL {
    return [_fileURL URLByAppendingPathExtension:@"restore"];
}

static NSData *ReadBookmarkFile(NSURL *url, BOOL allowMissing, NSError **error) {
    if (!url.isFileURL || url.fileSystemRepresentation == NULL) {
        BookmarkError(error, @"Bookmarks require local storage.");
        return nil;
    }
    int descriptor = open(url.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor == -1) {
        if (allowMissing && errno == ENOENT) return [NSData data];
        BookmarkError(error, @"The bookmark file could not be opened.");
        return nil;
    }
    struct stat info;
    if (fstat(descriptor, &info) != 0 || !S_ISREG(info.st_mode) ||
        info.st_size <= 0 || (uint64_t)info.st_size > MaximumStoreBytes) {
        close(descriptor);
        BookmarkError(error, @"The bookmark file has an invalid type or size.");
        return nil;
    }
    NSFileHandle *handle = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    NSData *data = [handle readDataUpToLength:MaximumStoreBytes + 1 error:error];
    if (data == nil) return nil;
    if (data.length != (NSUInteger)info.st_size) {
        BookmarkError(error, @"The bookmark file changed while it was read.");
        return nil;
    }
    if (![handle closeAndReturnError:error]) return nil;
    return data;
}

static NSMutableDictionary<NSString *, YTNextBookmark *> *DecodeBookmarks(NSData *data, NSError **error) {
    id raw = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (raw == nil) return nil;
    if (![raw isKindOfClass:NSDictionary.class] || [raw count] != 2 ||
        !BookmarkInteger(raw[@"schema"], 1) || ![raw[@"schema"] isEqual:@1] ||
        ![raw[@"bookmarks"] isKindOfClass:NSArray.class] ||
        [raw[@"bookmarks"] count] > MaximumBookmarks) {
        BookmarkError(error, @"The bookmark store format is invalid or newer than this build.");
        return nil;
    }
    NSMutableDictionary *bookmarks = [NSMutableDictionary dictionary];
    for (id record in raw[@"bookmarks"]) {
        YTNextBookmark *bookmark = [YTNextBookmark bookmarkFromRecord:record];
        if (bookmark == nil || bookmarks[bookmark.identifier.UUIDString] != nil) {
            BookmarkError(error, @"The bookmark store contains an invalid or duplicate bookmark.");
            return nil;
        }
        bookmarks[bookmark.identifier.UUIDString] = bookmark;
    }
    return bookmarks;
}

static NSData *EncodeBookmarks(NSDictionary<NSString *, YTNextBookmark *> *bookmarks, NSError **error) {
    if (bookmarks.count > MaximumBookmarks) {
        BookmarkError(error, @"The bookmark limit has been reached.");
        return nil;
    }
    NSMutableArray *entries = [NSMutableArray arrayWithCapacity:bookmarks.count];
    for (NSString *identifier in [bookmarks.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        [entries addObject:bookmarks[identifier].record];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"schema": @1, @"bookmarks": entries}
        options:NSJSONWritingSortedKeys error:error];
    if (data == nil) return nil;
    if (data.length > MaximumStoreBytes) {
        BookmarkError(error, @"The bookmark store exceeds its size limit.");
        return nil;
    }
    return data;
}

static NSArray *BookmarkPositionKey(YTNextBookmark *bookmark) {
    return @[bookmark.mediaKey, @(bookmark.milliseconds)];
}

static NSDictionary *DecodeBookmarkBackup(NSData *data, NSError **error) {
    if (data.length == 0 || data.length > MaximumStoreBytes) {
        BookmarkError(error, @"The bookmark backup has an invalid size.");
        return nil;
    }
    return DecodeBookmarks(data, error);
}

YTNextBookmarkMergePlan *YTNextPlanBookmarkMerge(NSData *current, NSData *incoming, BOOL addNew, NSError **error) {
    NSDictionary<NSString *, YTNextBookmark *> *source = DecodeBookmarkBackup(incoming, error);
    if (source == nil) return nil;
    NSMutableDictionary<NSString *, YTNextBookmark *> *target = [DecodeBookmarkBackup(current, error) mutableCopy];
    if (target == nil) return nil;
    NSMutableDictionary<NSArray *, NSString *> *positions = [NSMutableDictionary dictionary];
    for (NSString *key in [target.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        NSArray *position = BookmarkPositionKey(target[key]);
        if (positions[position] == nil) positions[position] = key;
    }
    NSMutableDictionary<NSString *, NSString *> *destinations = [NSMutableDictionary dictionary];
    NSUInteger imported = 0;
    for (NSString *key in [source.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        YTNextBookmark *bookmark = source[key];
        NSArray *position = BookmarkPositionKey(bookmark);
        YTNextBookmark *existing = target[key];
        if (existing != nil && ![BookmarkPositionKey(existing) isEqual:position]) {
            BookmarkError(error, @"The backup reuses a bookmark ID for another position.");
            return nil;
        }
        NSString *destination = existing != nil ? key : positions[position];
        if (destination == nil && addNew) {
            target[key] = bookmark;
            positions[position] = key;
            destination = key;
            imported++;
        }
        if (destination != nil) destinations[key] = destination;
    }
    NSData *snapshot = imported == 0 ? current : EncodeBookmarks(target, error);
    if (snapshot == nil) return nil;
    return [[YTNextBookmarkMergePlan alloc] initWithSnapshot:snapshot destinations:destinations
        counts:@{@"imported": @(imported), @"skipped": @(source.count - imported)}];
}

- (NSMutableDictionary<NSString *, YTNextBookmark *> *)readBookmarks:(NSError **)error {
    struct stat restore;
    if (lstat(self.restoreJournalURL.fileSystemRepresentation, &restore) == 0 || errno != ENOENT) {
        BookmarkError(error, @"The library is waiting for restore recovery.");
        return nil;
    }
    NSData *data = ReadBookmarkFile(_fileURL, YES, error);
    if (data == nil) return nil;
    return data.length == 0 ? [NSMutableDictionary dictionary] : DecodeBookmarks(data, error);
}

- (BOOL)writeBookmarks:(NSDictionary<NSString *, YTNextBookmark *> *)bookmarks error:(NSError **)error {
    NSData *data = EncodeBookmarks(bookmarks, error);
    if (data == nil) return NO;
    if (![NSFileManager.defaultManager createDirectoryAtURL:_fileURL.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:error]) return NO;
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    return [data writeToURL:_fileURL options:options error:error];
}

- (BOOL)storeBookmark:(YTNextBookmark *)bookmark mustExist:(BOOL)mustExist error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSMutableDictionary *bookmarks = [self readBookmarks:error];
        if (bookmarks == nil) return NO;
        NSString *key = bookmark.identifier.UUIDString;
        YTNextBookmark *existing = bookmarks[key];
        NSArray *position = BookmarkPositionKey(bookmark);
        if (existing != nil && ![BookmarkPositionKey(existing) isEqual:position]) {
            BookmarkError(error, @"This bookmark already belongs to a different position.");
            return NO;
        }
        if (existing == nil) {
            if (mustExist) {
                BookmarkError(error, @"This bookmark no longer exists.");
                return NO;
            }
            for (YTNextBookmark *item in bookmarks.objectEnumerator) {
                if ([item.mediaKey isEqual:bookmark.mediaKey] && item.milliseconds == bookmark.milliseconds) {
                    BookmarkError(error, @"A bookmark already exists at this timestamp.");
                    return NO;
                }
            }
        }
        bookmarks[key] = bookmark;
        return [self writeBookmarks:bookmarks error:error];
    }
}

- (BOOL)saveBookmark:(YTNextBookmark *)bookmark error:(NSError **)error {
    return [self storeBookmark:bookmark mustExist:NO error:error];
}

- (BOOL)updateBookmark:(YTNextBookmark *)bookmark error:(NSError **)error {
    return [self storeBookmark:bookmark mustExist:YES error:error];
}

- (NSData *)backupDataWithError:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSDictionary *bookmarks = [self readBookmarks:error];
        return bookmarks == nil ? nil : EncodeBookmarks(bookmarks, error);
    }
}

- (NSDictionary<NSString *, NSNumber *> *)mergeBackupFromURL:(NSURL *)fileURL error:(NSError **)error {
    NSData *data = ReadBookmarkFile(fileURL, NO, error);
    return data == nil ? nil : [self mergeBackupData:data error:error];
}

- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSDictionary *bookmarks = DecodeBookmarkBackup(data, error);
        return bookmarks != nil && [self writeBookmarks:bookmarks error:error];
    }
}

- (NSDictionary<NSString *, NSNumber *> *)mergeBackupData:(NSData *)data error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSData *current = [self backupDataWithError:error];
        if (current == nil) return nil;
        YTNextBookmarkMergePlan *plan = YTNextPlanBookmarkMerge(current, data, YES, error);
        if (plan == nil || ([plan.counts[@"imported"] unsignedIntegerValue] != 0 &&
            ![self replaceWithTrustedBackupSnapshot:plan.snapshot error:error])) return nil;
        return plan.counts;
    }
}

- (BOOL)removeBookmark:(NSUUID *)identifier error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSMutableDictionary *bookmarks = [self readBookmarks:error];
        if (bookmarks == nil) return NO;
        if (bookmarks[identifier.UUIDString] == nil) return YES;
        [bookmarks removeObjectForKey:identifier.UUIDString];
        return [self writeBookmarks:bookmarks error:error];
    }
}

- (NSArray<YTNextBookmark *> *)search:(NSString *)query mediaKey:(NSString *)mediaKey error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSDictionary *bookmarks = [self readBookmarks:error];
        if (bookmarks == nil) return nil;
        NSString *search = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSMutableArray *matches = [NSMutableArray array];
        for (YTNextBookmark *bookmark in bookmarks.allValues) {
            if (mediaKey != nil && ![mediaKey isEqual:bookmark.mediaKey]) continue;
            if (search.length == 0 || [bookmark.title localizedStandardContainsString:search] ||
                [bookmark.note localizedStandardContainsString:search]) [matches addObject:bookmark];
        }
        [matches sortUsingComparator:^NSComparisonResult(YTNextBookmark *a, YTNextBookmark *b) {
            NSComparisonResult title = [a.title localizedStandardCompare:b.title];
            if (title != NSOrderedSame) return title;
            if (a.milliseconds < b.milliseconds) return NSOrderedAscending;
            if (a.milliseconds > b.milliseconds) return NSOrderedDescending;
            return [a.identifier.UUIDString compare:b.identifier.UUIDString];
        }];
        return [matches copy];
    }
}

- (NSDictionary<NSString *, NSNumber *> *)redactedSummaryWithError:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSDictionary *bookmarks = [self readBookmarks:error];
        return bookmarks != nil ? @{@"schema": @1, @"count": @(bookmarks.count)} : nil;
    }
}

@end

NSNumber *YTNextBookmarkBackupCount(NSData *data, NSError **error) {
    NSDictionary *bookmarks = DecodeBookmarkBackup(data, error);
    return bookmarks == nil ? nil : @(bookmarks.count);
}


YTNextBookmarkStore *YTNextLocalBookmarkStore(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                        inDomains:NSUserDomainMask].firstObject;
    if (support == nil) return nil;
    NSURL *file = [[support URLByAppendingPathComponent:@"YTNext" isDirectory:YES]
        URLByAppendingPathComponent:@"Bookmarks.json"];
    return [[YTNextBookmarkStore alloc] initWithFileURL:file];
}
