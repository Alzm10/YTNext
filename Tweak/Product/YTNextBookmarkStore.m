#import "YTNextBookmarkStore.h"
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>
#include <errno.h>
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

@implementation YTNextBookmarkStore {
    NSURL *_fileURL;
}

- (instancetype)initWithFileURL:(NSURL *)fileURL {
    self = [super init];
    if (self) _fileURL = [fileURL copy];
    return self;
}

- (NSMutableDictionary<NSString *, YTNextBookmark *> *)readBookmarks:(NSError **)error {
    struct stat info;
    if (!_fileURL.isFileURL) {
        BookmarkError(error, @"Bookmarks require local storage.");
        return nil;
    }
    if (lstat(_fileURL.fileSystemRepresentation, &info) != 0) {
        if (errno == ENOENT) return [NSMutableDictionary dictionary];
        BookmarkError(error, @"The bookmark store could not be opened.");
        return nil;
    }
    if (!S_ISREG(info.st_mode) || info.st_size <= 0 || (uint64_t)info.st_size > MaximumStoreBytes) {
        BookmarkError(error, @"The bookmark store has an invalid type or size.");
        return nil;
    }
    NSData *data = [NSData dataWithContentsOfURL:_fileURL options:0 error:error];
    if (data == nil) return nil;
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

- (BOOL)writeBookmarks:(NSDictionary<NSString *, YTNextBookmark *> *)bookmarks error:(NSError **)error {
    if (bookmarks.count > MaximumBookmarks) {
        BookmarkError(error, @"The bookmark limit has been reached.");
        return NO;
    }
    NSMutableArray *entries = [NSMutableArray arrayWithCapacity:bookmarks.count];
    for (NSString *identifier in [bookmarks.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
        [entries addObject:bookmarks[identifier].record];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"schema": @1, @"bookmarks": entries}
        options:NSJSONWritingSortedKeys error:error];
    if (data == nil) return NO;
    if (data.length > MaximumStoreBytes) {
        BookmarkError(error, @"The bookmark store exceeds its size limit.");
        return NO;
    }
    if (![NSFileManager.defaultManager createDirectoryAtURL:_fileURL.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:error]) return NO;
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    return [data writeToURL:_fileURL options:options error:error];
}

- (BOOL)saveBookmark:(YTNextBookmark *)bookmark error:(NSError **)error {
    @synchronized (YTNextBookmarkStore.class) {
        NSMutableDictionary *bookmarks = [self readBookmarks:error];
        if (bookmarks == nil) return NO;
        bookmarks[bookmark.identifier.UUIDString] = bookmark;
        return [self writeBookmarks:bookmarks error:error];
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
