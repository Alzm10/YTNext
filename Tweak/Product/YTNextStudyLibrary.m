#import "YTNextStudyLibrary.h"
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <sys/stat.h>
#include <unistd.h>

static const NSUInteger MaximumStudyBytes = 12 * 1024 * 1024;
static const NSUInteger MaximumStudyRecords = 100;

static BOOL StudyFailure(NSError **error, NSInteger code) {
    if (error != NULL) *error = [NSError errorWithDomain:@"YTNextStudyLibrary" code:code userInfo:nil];
    return NO;
}

static BOOL StudyString(id value, NSUInteger cap, BOOL empty) {
    return [value isKindOfClass:NSString.class] && (empty || [value length] > 0) &&
        [value length] <= cap && [value UTF8String] != NULL;
}

static NSDictionary *StudyRecord(id record) {
    if (![record isKindOfClass:NSDictionary.class] || [record count] != 5) return nil;
    id identifier = record[@"id"];
    id kind = record[@"kind"];
    id mediaID = record[@"mediaID"];
    id title = record[@"title"];
    id rows = record[@"rows"];
    if (!StudyString(identifier, 36, NO) || [[NSUUID alloc] initWithUUIDString:identifier] == nil ||
        (![kind isEqual:@"transcript"] && ![kind isEqual:@"insight"]) ||
        !StudyString(title, 240, YES) || !StudyString(mediaID, 11, NO) || [mediaID length] != 11 ||
        ![rows isKindOfClass:NSArray.class] || [rows count] == 0 ||
        [rows count] > ([kind isEqual:@"insight"] ? 32 : 20000)) return nil;
    NSCharacterSet *idCharacters = [NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_" ];
    if ([mediaID rangeOfCharacterFromSet:idCharacters.invertedSet].location != NSNotFound) return nil;
    NSMutableArray *snapshot = [NSMutableArray arrayWithCapacity:[rows count]];
    NSUInteger bytes = 0;
    for (id cue in rows) {
        if (![cue isKindOfClass:NSDictionary.class]) return nil;
        id text = cue[@"text"];
        id position = cue[@"start"];
        if (!StudyString(text, 4096, NO) || ![position isKindOfClass:NSNumber.class] ||
            CFGetTypeID((__bridge CFTypeRef)position) == CFBooleanGetTypeID()) return nil;
        double time = [position doubleValue];
        if (!isfinite(time) || time < 0 || time > 8640000.0) return nil;
        bytes += [text lengthOfBytesUsingEncoding:NSUTF8StringEncoding];
        if (bytes > 1024 * 1024) return nil;
        [snapshot addObject:@{@"text": [text copy], @"start": @(time)}];
    }
    return @{@"id": [identifier copy], @"kind": [kind copy], @"title": [title copy],
        @"mediaID": [mediaID copy], @"rows": [snapshot copy]};
}

@implementation YTNextStudyLibrary {
    NSURL *_fileURL;
}

- (instancetype)initWithFileURL:(NSURL *)url {
    self = [super init];
    if (self != nil) _fileURL = [url copy];
    return self;
}

- (NSArray<NSDictionary *> *)recordsWithError:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        if (!_fileURL.isFileURL) { StudyFailure(error, 1); return nil; }
        int descriptor = open(_fileURL.fileSystemRepresentation, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
        if (descriptor == -1) {
            if (errno == ENOENT) return @[];
            StudyFailure(error, 1);
            return nil;
        }
        struct stat stat;
        if (fstat(descriptor, &stat) != 0 || !S_ISREG(stat.st_mode) || stat.st_size <= 0 ||
            (uint64_t)stat.st_size > MaximumStudyBytes) {
            close(descriptor);
            StudyFailure(error, 1);
            return nil;
        }
        NSFileHandle *file = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
        NSData *data = [file readDataUpToLength:MaximumStudyBytes + 1 error:error];
        if (![file closeAndReturnError:nil] || data.length != (NSUInteger)stat.st_size) {
            StudyFailure(error, 1);
            return nil;
        }
        id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
        if (![root isKindOfClass:NSDictionary.class] || [root count] != 2 ||
            ![root[@"schema"] isKindOfClass:NSNumber.class] || ![root[@"schema"] isEqual:@1] ||
            CFGetTypeID((__bridge CFTypeRef)root[@"schema"]) == CFBooleanGetTypeID() ||
            ![root[@"records"] isKindOfClass:NSArray.class] || [root[@"records"] count] > MaximumStudyRecords) {
            StudyFailure(error, 1);
            return nil;
        }
        NSMutableArray *records = [NSMutableArray array];
        NSMutableSet *identifiers = [NSMutableSet set];
        for (id raw in root[@"records"]) {
            NSDictionary *record = StudyRecord(raw);
            NSString *identifier = [record[@"id"] uppercaseString];
            if (record == nil || [identifiers containsObject:identifier]) { StudyFailure(error, 1); return nil; }
            [identifiers addObject:identifier];
            [records addObject:record];
        }
        return [records copy];
    }
}

- (BOOL)writeRecords:(NSArray *)records error:(NSError **)error {
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"schema": @1, @"records": records}
        options:NSJSONWritingSortedKeys error:error];
    if (data == nil || data.length > MaximumStudyBytes) return StudyFailure(error, 2);
    if (![NSFileManager.defaultManager createDirectoryAtURL:_fileURL.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:error]) return NO;
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= NSDataWritingFileProtectionComplete;
#endif
    return [data writeToURL:_fileURL options:options error:error];
}

- (BOOL)saveKind:(NSString *)kind mediaID:(NSString *)mediaID title:(NSString *)title rows:(NSArray *)rows error:(NSError **)error {
    NSDictionary *record = StudyRecord(@{@"id": NSUUID.UUID.UUIDString, @"kind": kind, @"mediaID": mediaID,
        @"title": title, @"rows": rows});
    if (record == nil) return StudyFailure(error, 2);
    @synchronized (YTNextStudyLibrary.class) {
        NSArray *existing = [self recordsWithError:error];
        if (existing == nil) return NO;
        for (NSDictionary *row in existing) {
            if ([row[@"mediaID"] isEqual:mediaID] && [row[@"kind"] isEqual:kind] && [row[@"rows"] isEqual:record[@"rows"]]) return YES;
        }
        if (existing.count >= MaximumStudyRecords) return StudyFailure(error, 2);
        return [self writeRecords:[@[record] arrayByAddingObjectsFromArray:existing] error:error];
    }
}

- (BOOL)removeRecord:(NSString *)identifier error:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        NSArray *existing = [self recordsWithError:error];
        if (existing == nil) return NO;
        NSUInteger index = [existing indexOfObjectPassingTest:^BOOL(NSDictionary *row, __unused NSUInteger item, __unused BOOL *stop) {
            return [row[@"id"] isEqual:identifier];
        }];
        if (index == NSNotFound) return YES;
        NSMutableArray *updated = [existing mutableCopy];
        [updated removeObjectAtIndex:index];
        return [self writeRecords:updated error:error];
    }
}
@end

YTNextStudyLibrary *YTNextLocalStudyLibrary(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    if (support == nil) return nil;
    return [[YTNextStudyLibrary alloc] initWithFileURL:[[support URLByAppendingPathComponent:@"YTNext" isDirectory:YES]
        URLByAppendingPathComponent:@"SavedStudy.json"]];
}

NSArray<NSDictionary *> *YTNextFindStudyRecords(NSArray<NSDictionary *> *records, NSString *query, NSProgress *progress) {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length > 256) return @[];
    NSMutableArray *matches = [NSMutableArray array];
    NSMutableArray *contents = [NSMutableArray array];
    for (NSDictionary *record in records) {
        if (progress.isCancelled) return nil;
        if (term.length == 0 || [record[@"title"] localizedStandardContainsString:term]) {
            [matches addObject:record];
            continue;
        }
        for (NSDictionary *cue in record[@"rows"]) {
            if (progress.isCancelled) return nil;
            if ([cue[@"text"] localizedStandardContainsString:term]) {
                [contents addObject:record];
                break;
            }
        }
    }
    [matches addObjectsFromArray:contents];
    return [matches copy];
}
