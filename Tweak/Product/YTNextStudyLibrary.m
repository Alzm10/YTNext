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
        NSMutableDictionary *row = [@{@"text": [text copy], @"start": @(time)} mutableCopy];
        id document = cue[@"documentID"];
        id documentTitle = cue[@"documentTitle"];
        if (document != nil || documentTitle != nil) {
            if (![kind isEqual:@"insight"] || snapshot.count == 0 || !StudyString(document, 36, NO) ||
                [document length] != 36 || !StudyString(documentTitle, 240, YES)) return nil;
            NSUUID *sourceID = [[NSUUID alloc] initWithUUIDString:document];
            if (sourceID == nil) return nil;
            row[@"documentID"] = sourceID.UUIDString;
            row[@"documentTitle"] = [documentTitle copy];
        }
        [snapshot addObject:[row copy]];
    }
    return @{@"id": [identifier copy], @"kind": [kind copy], @"title": [title copy],
        @"mediaID": [mediaID copy], @"rows": [snapshot copy]};
}

static BOOL HasDocumentEvidence(NSArray<NSDictionary *> *records) {
    for (NSDictionary *record in records) {
        if (![record[@"kind"] isEqual:@"insight"]) continue;
        for (NSDictionary *cue in record[@"rows"]) {
            if (cue[@"documentID"] != nil) return YES;
        }
    }
    return NO;
}

NSArray<NSDictionary *> *YTNextDecodeStudyBackup(NSData *data, NSError **error) {
    if (data.length == 0 || data.length > MaximumStudyBytes) { StudyFailure(error, 1); return nil; }
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    NSNumber *schema = [root isKindOfClass:NSDictionary.class] ? root[@"schema"] : nil;
    if (![root isKindOfClass:NSDictionary.class] || [root count] != 2 ||
        (![schema isEqual:@1] && ![schema isEqual:@2]) ||
        CFGetTypeID((__bridge CFTypeRef)schema) == CFBooleanGetTypeID() ||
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
    if ([schema isEqual:@1] && HasDocumentEvidence(records)) { StudyFailure(error, 1); return nil; }
    return [records copy];
}

static NSData *EncodeStudyBackup(NSArray<NSDictionary *> *records, NSError **error) {
    if (records.count > MaximumStudyRecords) { StudyFailure(error, 2); return nil; }
    NSData *data = [NSJSONSerialization dataWithJSONObject:@{@"schema": HasDocumentEvidence(records) ? @2 : @1, @"records": records}
        options:NSJSONWritingSortedKeys error:error];
    if (data.length > MaximumStudyBytes) { StudyFailure(error, 2); return nil; }
    return data;
}

static NSArray *StudyIdentity(NSDictionary *record) {
    return @[record[@"mediaID"], record[@"kind"], record[@"rows"]];
}

NSData *YTNextMergeStudyBackup(NSArray<NSDictionary *> *original, NSArray<NSDictionary *> *incoming,
    NSUInteger *imported, NSError **error) {
    NSMutableArray *merged = [original mutableCopy];
    NSMutableSet *identifiers = [NSMutableSet setWithCapacity:original.count];
    NSMutableSet *contents = [NSMutableSet setWithCapacity:original.count];
    for (NSDictionary *record in original) {
        [identifiers addObject:[record[@"id"] uppercaseString]];
        [contents addObject:StudyIdentity(record)];
    }
    for (NSDictionary *record in incoming) {
        NSString *identifier = [record[@"id"] uppercaseString];
        NSArray *content = StudyIdentity(record);
        if ([identifiers containsObject:identifier] || [contents containsObject:content]) continue;
        [identifiers addObject:identifier];
        [contents addObject:content];
        [merged addObject:record];
    }
    *imported = merged.count - original.count;
    return EncodeStudyBackup(merged, error);
}

@implementation YTNextStudyLibrary {
    NSURL *_fileURL;
    NSURL *_restoreJournalURL;
}

- (instancetype)initWithFileURL:(NSURL *)url {
    return [self initWithFileURL:url restoreJournalURL:nil];
}

- (instancetype)initWithFileURL:(NSURL *)url restoreJournalURL:(NSURL *)journalURL {
    self = [super init];
    if (self != nil) {
        _fileURL = [url copy];
        _restoreJournalURL = [journalURL copy];
    }
    return self;
}

- (NSArray<NSDictionary *> *)recordsWithError:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        if (_restoreJournalURL != nil) {
            struct stat journal;
            if (lstat(_restoreJournalURL.fileSystemRepresentation, &journal) == 0 || errno != ENOENT) {
                StudyFailure(error, 3);
                return nil;
            }
        }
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
        return YTNextDecodeStudyBackup(data, error);
    }
}

- (BOOL)writeData:(NSData *)data error:(NSError **)error {
    if (data == nil) return NO;
    if (![NSFileManager.defaultManager createDirectoryAtURL:_fileURL.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:error]) return NO;
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= NSDataWritingFileProtectionComplete;
#endif
    return [data writeToURL:_fileURL options:options error:error];
}

- (BOOL)writeRecords:(NSArray<NSDictionary *> *)records error:(NSError **)error {
    return [self writeData:EncodeStudyBackup(records, error) error:error];
}

- (NSData *)backupDataWithError:(NSError **)error {
    NSArray *records = [self recordsWithError:error];
    return records == nil ? nil : EncodeStudyBackup(records, error);
}

- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        return YTNextDecodeStudyBackup(data, error) != nil && [self writeData:data error:error];
    }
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

static NSUInteger StudyIndex(NSArray<NSDictionary *> *records, NSString *identifier) {
    return [records indexOfObjectPassingTest:^BOOL(NSDictionary *row, __unused NSUInteger item, __unused BOOL *stop) {
        return [row[@"id"] caseInsensitiveCompare:identifier] == NSOrderedSame;
    }];
}

- (BOOL)renameRecord:(NSString *)identifier title:(NSString *)title error:(NSError **)error {
    NSString *clean = [[title stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet]
        precomposedStringWithCanonicalMapping];
    if (!StudyString(clean, 240, NO) ||
        [clean rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return StudyFailure(error, 2);
    @synchronized (YTNextStudyLibrary.class) {
        NSArray *existing = [self recordsWithError:error];
        if (existing == nil) return NO;
        NSUInteger index = StudyIndex(existing, identifier);
        if (index == NSNotFound) return StudyFailure(error, 4);
        if ([existing[index][@"title"] isEqual:clean]) return YES;
        NSMutableDictionary *renamed = [existing[index] mutableCopy];
        renamed[@"title"] = clean;
        NSMutableArray *updated = [existing mutableCopy];
        updated[index] = renamed;
        return [self writeRecords:updated error:error];
    }
}

- (BOOL)removeRecord:(NSString *)identifier error:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        NSArray *existing = [self recordsWithError:error];
        if (existing == nil) return NO;
        NSUInteger index = StudyIndex(existing, identifier);
        if (index == NSNotFound) return YES;
        NSMutableArray *updated = [existing mutableCopy];
        [updated removeObjectAtIndex:index];
        return [self writeRecords:updated error:error];
    }
}

- (BOOL)removeAllRecordsWithError:(NSError **)error {
    @synchronized (YTNextStudyLibrary.class) {
        NSArray *existing = [self recordsWithError:error];
        if (existing == nil) return NO;
        return existing.count == 0 || [self writeRecords:@[] error:error];
    }
}

@end

YTNextStudyLibrary *YTNextLocalStudyLibrary(void) {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory inDomains:NSUserDomainMask].firstObject;
    if (support == nil) return nil;
    NSURL *folder = [support URLByAppendingPathComponent:@"YTNext" isDirectory:YES];
    return [[YTNextStudyLibrary alloc] initWithFileURL:[folder URLByAppendingPathComponent:@"SavedStudy.json"]
        restoreJournalURL:[folder URLByAppendingPathComponent:@"Bookmarks.json.restore"]];
}

NSArray<NSDictionary *> *YTNextFindStudyRecords(NSArray<NSDictionary *> *records, NSString *query,
    YTNextStudyKindFilter filter, NSProgress *progress) {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length > 256) return @[];
    NSString *kind = filter == YTNextStudyTranscripts ? @"transcript" : filter == YTNextStudyInsights ? @"insight" : nil;
    NSMutableArray *matches = [NSMutableArray array];
    NSMutableArray *contents = [NSMutableArray array];
    for (NSDictionary *record in records) {
        if (progress.isCancelled) return nil;
        if (kind != nil && ![record[@"kind"] isEqual:kind]) continue;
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

NSArray<NSDictionary *> *YTNextFindStudyCues(NSArray<NSDictionary *> *cues, NSString *query, NSProgress *progress) {
    if (progress.isCancelled) return nil;
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) return cues;
    if (term.length > 256) return @[];
    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *cue in cues) {
        if (progress.isCancelled) return nil;
        if ([cue[@"text"] localizedStandardContainsString:term]) [matches addObject:cue];
    }
    return [matches copy];
}

NSArray<NSArray<NSDictionary *> *> *YTNextCompareStudyCues(NSArray<NSDictionary *> *first,
    NSArray<NSDictionary *> *second, NSString *query, NSProgress *progress) {
    if (progress.isCancelled) return nil;
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0 || term.length > 256) return @[@[], @[]];
    NSArray *firstMatches = YTNextFindStudyCues(first, term, progress);
    if (firstMatches == nil) return nil;
    NSArray *secondMatches = YTNextFindStudyCues(second, term, progress);
    return secondMatches == nil ? nil : @[firstMatches, secondMatches];
}

NSArray<NSDictionary *> *YTNextSearchSavedCaptionEvidence(NSArray<NSDictionary *> *records, NSString *query,
    NSProgress *progress) {
    if (progress.isCancelled) return nil;
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0 || term.length > 256) return @[];
    const NSUInteger displayLimit = 50;
    NSMutableArray *sources = [NSMutableArray array];
    for (NSDictionary *record in records) {
        if (progress.isCancelled) return nil;
        NSArray *rows = record[@"rows"];
        NSUInteger firstCue = [record[@"kind"] isEqual:@"insight"] ? 1 : 0;
        NSMutableArray *cues = [NSMutableArray array];
        BOOL hasMore = NO;
        for (NSUInteger index = firstCue; index < rows.count; index++) {
            if (progress.isCancelled) return nil;
            NSDictionary *cue = rows[index];
            if (![cue[@"text"] localizedStandardContainsString:term]) continue;
            if (cues.count == displayLimit) {
                hasMore = YES;
                break;
            }
            [cues addObject:cue];
        }
        if (cues.count > 0) {
            [sources addObject:@{@"source": record, @"cues": [cues copy], @"truncated": @(hasMore)}];
        }
    }
    return [sources copy];
}
