#import "YTNextLibraryBackup.h"
#import "YTNextSealedBackup.h"
#import "YTNextLibraryCatalog.h"
#import "YTNextBookmarkStore.h"
#import <CommonCrypto/CommonDigest.h>
#import <CoreFoundation/CoreFoundation.h>
#import <TargetConditionals.h>
#include <errno.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

const NSUInteger YTNextMaximumLibraryBackupBytes = 32 * 1024 * 1024;
static NSString *const LibraryBackupFormat = @"org.ytnext.library-backup";

static void BackupError(NSError **error, NSString *message) {
    if (error != NULL) *error = [NSError errorWithDomain:@"org.ytnext.library-backup" code:1
        userInfo:@{NSLocalizedDescriptionKey: message}];
}

static NSString *BackupDigest(NSData *data) {
    uint8_t hash[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, hash);
    NSMutableString *digest = [NSMutableString stringWithCapacity:sizeof(hash) * 2];
    for (NSUInteger index = 0; index < sizeof(hash); index++) [digest appendFormat:@"%02x", (unsigned)hash[index]];
    return digest;
}

static NSDictionary *BackupSection(NSData *data) {
    return @{@"base64": [data base64EncodedStringWithOptions:0], @"sha256": BackupDigest(data)};
}

static NSData *VerifySection(id section) {
    if (![section isKindOfClass:NSDictionary.class] || [section count] != 2 ||
        ![section[@"base64"] isKindOfClass:NSString.class] ||
        ![section[@"sha256"] isKindOfClass:NSString.class] || [section[@"sha256"] length] != 64) return nil;
    NSData *data = [[NSData alloc] initWithBase64EncodedString:section[@"base64"] options:0];
    if (data.length == 0 || ![BackupDigest(data) isEqualToString:section[@"sha256"]]) return nil;
    return data;
}

static NSData *ReadLibraryFile(NSURL *url, NSUInteger maximumBytes, NSError **error) {
    const char *path = url.isFileURL ? url.fileSystemRepresentation : NULL;
    if (path == NULL) {
        BackupError(error, @"Select a local library file.");
        return nil;
    }
    int descriptor = open(path, O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    if (descriptor == -1) {
        BackupError(error, @"The library file could not be opened.");
        return nil;
    }
    struct stat status;
    if (fstat(descriptor, &status) != 0 || !S_ISREG(status.st_mode) || status.st_size <= 0 ||
        (uint64_t)status.st_size > maximumBytes) {
        close(descriptor);
        BackupError(error, @"The library file has an invalid type or size.");
        return nil;
    }
    NSUInteger length = (NSUInteger)status.st_size;
    NSFileHandle *file = [[NSFileHandle alloc] initWithFileDescriptor:descriptor closeOnDealloc:YES];
    NSData *data = [file readDataUpToLength:length + 1 error:nil];
    BOOL closed = [file closeAndReturnError:nil];
    if (!closed || data.length != length) {
        BackupError(error, @"The library file could not be read completely.");
        return nil;
    }
    return data;
}

NSData *YTNextReadLibraryBackupDocument(NSURL *url, NSError **error) {
    return ReadLibraryFile(url, YTNextMaximumLibraryBackupBytes + YTNextSealedBackupOverhead, error);
}

static NSDictionary<NSString *, NSDictionary *> *StudyRecordsByCatalogKey(NSArray<NSDictionary *> *records) {
    NSMutableDictionary *indexed = [NSMutableDictionary dictionaryWithCapacity:records.count];
    for (NSDictionary *record in records) {
        NSString *key = YTNextStudyCatalogIdentifier(record[@"id"]);
        if (key != nil) indexed[key] = record;
    }
    return [indexed copy];
}

static NSArray *StudyOrganizationIdentity(NSDictionary *record) {
    return @[record[@"mediaID"], record[@"kind"], record[@"rows"]];
}

@implementation YTNextLibraryBackup

- (instancetype)initWithBookmarks:(NSData *)bookmarks count:(NSUInteger)count organization:(NSDictionary *)organization
    studyRecords:(NSArray<NSDictionary *> *)studyRecords {
    self = [super init];
    if (self != nil) {
        _bookmarkData = [bookmarks copy];
        _bookmarkCount = count;
        _organization = [organization copy];
        _studyRecords = [studyRecords copy];
    }
    return self;
}

+ (NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization error:(NSError **)error {
    return [self archiveBookmarks:bookmarks organization:organization studyData:nil error:error];
}

+ (NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization studyData:(NSData *)studyData
    error:(NSError **)error {
    if (YTNextBookmarkBackupCount(bookmarks, error) == nil) return nil;
    NSArray *studyRecords = studyData == nil ? nil : YTNextDecodeStudyBackup(studyData, error);
    if (studyData != nil && studyRecords == nil) return nil;
    NSDictionary *valid = YTNextValidateLibraryOrganization(organization);
    if (valid == nil) {
        BackupError(error, @"Library organization data is invalid.");
        return nil;
    }
    NSDictionary *studyIndex = StudyRecordsByCatalogKey(studyRecords ?: @[]);
    NSMutableDictionary *included = [valid mutableCopy];
    BOOL hasStudyOrganization = NO;
    for (NSString *key in valid) {
        if (![key hasPrefix:@"study:"]) continue;
        if (studyIndex[key] == nil) [included removeObjectForKey:key];
        else hasStudyOrganization = YES;
    }
    NSData *labels = [NSJSONSerialization dataWithJSONObject:included options:NSJSONWritingSortedKeys error:error];
    if (labels == nil) return nil;
    NSNumber *version = hasStudyOrganization ? @3 : (studyData != nil ? @2 : @1);
    NSMutableDictionary *archive = [@{@"format": LibraryBackupFormat, @"version": version,
        @"bookmarks": BackupSection(bookmarks), @"organization": BackupSection(labels)} mutableCopy];
    if (studyData != nil) archive[@"study"] = BackupSection(studyData);
    NSData *encoded = [NSJSONSerialization dataWithJSONObject:archive options:NSJSONWritingSortedKeys error:error];
    if (encoded.length > YTNextMaximumLibraryBackupBytes) {
        BackupError(error, @"Library backup exceeds the size limit.");
        return nil;
    }
    return encoded;
}

+ (instancetype)inspectFileAtURL:(NSURL *)url error:(NSError **)error {
    NSData *data = ReadLibraryFile(url, YTNextMaximumLibraryBackupBytes, error);
    return data != nil ? [self inspectData:data error:error] : nil;
}

+ (instancetype)inspectData:(NSData *)data error:(NSError **)error {
    if (data.length == 0 || data.length > YTNextMaximumLibraryBackupBytes) {
        BackupError(error, @"Library backup has an invalid size.");
        return nil;
    }
    id root = [NSJSONSerialization JSONObjectWithData:data options:0 error:error];
    if (root == nil) return nil;
    id version = [root isKindOfClass:NSDictionary.class] ? root[@"version"] : nil;
    BOOL hasStudyOrganization = [version isEqual:@3];
    BOOL hasStudy = [version isEqual:@2] || hasStudyOrganization;
    if ((!hasStudy && ![version isEqual:@1]) || CFGetTypeID((__bridge CFTypeRef)version) == CFBooleanGetTypeID() ||
        [root count] != (hasStudy ? 5 : 4) || ![root[@"format"] isEqual:LibraryBackupFormat]) {
        BackupError(error, @"Library backup format or version is unsupported.");
        return nil;
    }
    NSData *bookmarks = VerifySection(root[@"bookmarks"]);
    NSData *organization = VerifySection(root[@"organization"]);
    NSData *studyData = hasStudy ? VerifySection(root[@"study"]) : nil;
    if (bookmarks == nil || organization == nil || (hasStudy && studyData == nil)) {
        BackupError(error, @"Library backup failed its integrity check.");
        return nil;
    }
    NSNumber *count = YTNextBookmarkBackupCount(bookmarks, error);
    if (count == nil) return nil;
    id decoded = [NSJSONSerialization JSONObjectWithData:organization options:0 error:error];
    NSDictionary *valid = YTNextValidateLibraryOrganization(decoded);
    if (valid == nil) {
        BackupError(error, @"Library organization data is invalid.");
        return nil;
    }
    NSArray<NSDictionary *> *records = hasStudy ? YTNextDecodeStudyBackup(studyData, error) : nil;
    if (hasStudy && records == nil) return nil;
    NSDictionary *studyIndex = StudyRecordsByCatalogKey(records ?: @[]);
    for (NSString *key in valid) {
        if ([key hasPrefix:@"study:"] && (!hasStudyOrganization || studyIndex[key] == nil)) {
            BackupError(error, @"Library backup includes organization for missing Saved Study records.");
            return nil;
        }
    }
    return [[self alloc] initWithBookmarks:bookmarks count:count.unsignedIntegerValue organization:valid studyRecords:records];
}

@end

BOOL YTNextLibraryRestorePending(YTNextBookmarkStore *store) {
    NSURL *file = store.restoreJournalURL;
    if (file == nil) return NO;
    struct stat status;
    return lstat(file.fileSystemRepresentation, &status) == 0 || errno != ENOENT;
}

static BOOL WriteRestoreJournal(NSURL *url, NSData *bookmarks, NSDictionary *organization, BOOL hadOrganization,
    NSData *studyData, NSError **error) {
    NSData *organizationJSON = [NSJSONSerialization dataWithJSONObject:organization options:NSJSONWritingSortedKeys error:error];
    if (organizationJSON == nil) return NO;
    NSMutableDictionary *snapshot = [@{@"schema": studyData != nil ? @2 : @1, @"bookmarks": bookmarks,
        @"bookmarkHash": BackupDigest(bookmarks), @"organization": organization, @"hadOrganization": @(hadOrganization),
        @"organizationHash": BackupDigest(organizationJSON)} mutableCopy];
    if (studyData != nil) {
        snapshot[@"study"] = studyData;
        snapshot[@"studyHash"] = BackupDigest(studyData);
    }
    NSData *serialized = [NSPropertyListSerialization dataWithPropertyList:snapshot
        format:NSPropertyListBinaryFormat_v1_0 options:0 error:error];
    if (serialized == nil || serialized.length > YTNextMaximumLibraryBackupBytes) {
        BackupError(error, @"The pre-restore snapshot exceeds the library limit.");
        return NO;
    }
    if (![NSFileManager.defaultManager createDirectoryAtURL:url.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:@{NSFilePosixPermissions: @0700} error:error]) return NO;
    NSDataWritingOptions options = NSDataWritingAtomic;
#if TARGET_OS_IPHONE
    options |= studyData != nil ? NSDataWritingFileProtectionComplete
        : NSDataWritingFileProtectionCompleteUntilFirstUserAuthentication;
#endif
    return [serialized writeToURL:url options:options error:error];
}

// Flush preferences before removing the recovery snapshot. Ordinary edits still use normal defaults writes.
static BOOL ApplyOrganization(NSUserDefaults *defaults, NSDictionary *items, BOOL exists) {
    NSDictionary *value = exists ? @{@"schema": @1, @"items": items} : nil;
    if (value != nil) [defaults setObject:value forKey:YTNextLibraryMetadataKey];
    else [defaults removeObjectForKey:YTNextLibraryMetadataKey];
    if (![defaults synchronize]) return NO;
    id current = [defaults objectForKey:YTNextLibraryMetadataKey];
    return value == nil ? current == nil : [current isEqual:value];
}

BOOL YTNextRecoverLibraryRestore(YTNextBookmarkStore *store, NSUserDefaults *defaults, NSError **error) {
    return YTNextRecoverLibraryRestoreWithStudy(store, defaults, YTNextLocalStudyLibrary(), error);
}

NSData *YTNextExportLibraryBackup(YTNextBookmarkStore *store, NSUserDefaults *defaults, YTNextStudyLibrary *study,
    NSError **error) {
    @synchronized (YTNextBookmarkStore.class) {
        @synchronized (YTNextLibraryEntry.class) {
            @synchronized (YTNextStudyLibrary.class) {
                NSData *bookmarks = [store backupDataWithError:error];
                NSDictionary *organization = YTNextLibraryMetadataEntries(defaults);
                if (bookmarks == nil || organization == nil) return nil;
                NSData *studyData = study != nil ? [study backupDataWithError:error] : nil;
                if (study != nil && studyData == nil) return nil;
                return [YTNextLibraryBackup archiveBookmarks:bookmarks organization:organization studyData:studyData error:error];
            }
        }
    }
}

static BOOL RecoverLibrarySnapshot(YTNextBookmarkStore *store, NSUserDefaults *defaults, YTNextStudyLibrary *study,
    NSError **error) {
    if (!YTNextLibraryRestorePending(store)) return YES;
    NSURL *journalURL = store.restoreJournalURL;
    NSData *raw = ReadLibraryFile(journalURL, YTNextMaximumLibraryBackupBytes, error);
    if (raw == nil) return NO;
    id snapshot = [NSPropertyListSerialization propertyListWithData:raw options:NSPropertyListImmutable
        format:NULL error:error];
    id schema = [snapshot isKindOfClass:NSDictionary.class] ? snapshot[@"schema"] : nil;
    BOOL hasStudy = [schema isEqual:@2];
    if ((!hasStudy && ![schema isEqual:@1]) || [snapshot count] != (hasStudy ? 8 : 6) ||
        CFGetTypeID((__bridge CFTypeRef)schema) == CFBooleanGetTypeID() ||
        ![snapshot[@"bookmarks"] isKindOfClass:NSData.class] ||
        ![snapshot[@"hadOrganization"] isKindOfClass:NSNumber.class] ||
        CFGetTypeID((__bridge CFTypeRef)snapshot[@"hadOrganization"]) != CFBooleanGetTypeID()) {
        BackupError(error, @"The library restore journal could not be verified.");
        return NO;
    }
    NSDictionary *items = YTNextValidateLibraryOrganization(snapshot[@"organization"]);
    NSData *bookmarks = snapshot[@"bookmarks"];
    NSData *organizationJSON = items != nil
        ? [NSJSONSerialization dataWithJSONObject:items options:NSJSONWritingSortedKeys error:error] : nil;
    BOOL hadOrganization = [snapshot[@"hadOrganization"] boolValue];
    NSData *studyData = hasStudy && [snapshot[@"study"] isKindOfClass:NSData.class] ? snapshot[@"study"] : nil;
    if (organizationJSON == nil || (!hadOrganization && items.count != 0) ||
        YTNextBookmarkBackupCount(bookmarks, nil) == nil ||
        (hasStudy && (study == nil || studyData == nil || YTNextDecodeStudyBackup(studyData, nil) == nil ||
            ![BackupDigest(studyData) isEqual:snapshot[@"studyHash"]])) ||
        ![BackupDigest(organizationJSON) isEqual:snapshot[@"organizationHash"]] ||
        ![BackupDigest(bookmarks) isEqual:snapshot[@"bookmarkHash"]]) {
        BackupError(error, @"The library restore snapshot could not be verified.");
        return NO;
    }
    if (hasStudy && ![study replaceWithTrustedBackupSnapshot:studyData error:error]) return NO;
    if (![store replaceWithTrustedBackupSnapshot:bookmarks error:error]) return NO;
    if (!ApplyOrganization(defaults, items, hadOrganization)) {
        BackupError(error, @"Library organization recovery could not be committed.");
        return NO;
    }
    return [NSFileManager.defaultManager removeItemAtURL:journalURL error:error];
}

BOOL YTNextRecoverLibraryRestoreWithStudy(YTNextBookmarkStore *store, NSUserDefaults *defaults,
    YTNextStudyLibrary *study, NSError **error) {
    @synchronized (YTNextBookmarkStore.class) {
        @synchronized (YTNextLibraryEntry.class) {
            @synchronized (YTNextStudyLibrary.class) {
                return RecoverLibrarySnapshot(store, defaults, study, error);
            }
        }
    }
}

static NSDictionary<NSString *, NSNumber *> *MergeLibrarySections(YTNextLibraryBackup *backup,
    YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization, YTNextStudyLibrary *study,
    NSString *expectedState, NSString **previewState, NSProgress *progress, NSError **error);

NSDictionary<NSString *, NSNumber *> *YTNextRestoreLibrarySections(YTNextLibraryBackup *backup,
    YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization, NSProgress *progress,
    NSError **error) {
    return YTNextRestoreLibrarySectionsWithStudy(backup, store, defaults, bookmarks, organization, nil, progress, error);
}

NSDictionary<NSString *, NSNumber *> *YTNextRestoreLibrarySectionsWithStudy(YTNextLibraryBackup *backup,
    YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization, YTNextStudyLibrary *study,
    NSProgress *progress, NSError **error) {
    return MergeLibrarySections(backup, store, defaults, bookmarks, organization, study, nil, NULL, progress, error);
}

static NSDictionary<NSString *, NSNumber *> *MergeLibrarySections(YTNextLibraryBackup *backup,
    YTNextBookmarkStore *store, NSUserDefaults *defaults, BOOL bookmarks, BOOL organization, YTNextStudyLibrary *study,
    NSString *expectedState, NSString **previewState, NSProgress *progress, NSError **error) {
    if (backup == nil || store == nil || (!bookmarks && !organization && study == nil) ||
        (study != nil && backup.studyRecords == nil)) {
        BackupError(error, @"Select library data to restore.");
        return nil;
    }
    @synchronized (YTNextBookmarkStore.class) {
        @synchronized (YTNextLibraryEntry.class) {
            @synchronized (YTNextStudyLibrary.class) {
                if (YTNextLibraryRestorePending(store)) {
                    BackupError(error, @"The library is waiting for restore recovery.");
                    return nil;
                }
                NSData *originalBookmarks = [store backupDataWithError:error];
                NSDictionary *originalOrganization = YTNextLibraryMetadataEntries(defaults);
                if (originalBookmarks == nil) return nil;
                if (originalOrganization == nil) {
                    BackupError(error, @"Existing organization data is damaged or unsupported. It was preserved.");
                    return nil;
                }
                YTNextBookmarkMergePlan *plan = YTNextPlanBookmarkMerge(originalBookmarks, backup.bookmarkData, bookmarks, error);
                if (plan == nil) return nil;
                NSMutableDictionary *merged = [originalOrganization mutableCopy];
                NSMutableSet *bookmarkIDs = [NSMutableSet set];
                if (organization) {
                    NSArray<YTNextBookmark *> *local = [store search:@"" mediaKey:nil error:error];
                    if (local == nil) return nil;
                    for (YTNextBookmark *bookmark in local) [bookmarkIDs addObject:bookmark.identifier.UUIDString];
                    [bookmarkIDs addObjectsFromArray:plan.destinationIdentifiers.allValues];
                }
                NSUInteger importedStudy = 0;
                NSData *originalStudy = nil;
                NSData *mergedStudy = nil;
                NSMutableDictionary<NSArray *, NSString *> *studyDestinations = [NSMutableDictionary dictionary];
                NSDictionary *incomingStudy = StudyRecordsByCatalogKey(backup.studyRecords ?: @[]);
                if (study != nil) {
                    originalStudy = [study backupDataWithError:error];
                    NSArray *localStudy = originalStudy != nil ? YTNextDecodeStudyBackup(originalStudy, error) : nil;
                    if (localStudy == nil) return nil;
                    mergedStudy = YTNextMergeStudyBackup(localStudy, backup.studyRecords, &importedStudy, error);
                    NSArray *mergedRecords = mergedStudy == nil ? nil : YTNextDecodeStudyBackup(mergedStudy, error);
                    if (mergedRecords == nil) return nil;
                    if (organization) {
                        for (NSDictionary *record in mergedRecords) {
                            if (progress.isCancelled) return nil;
                            NSString *key = YTNextStudyCatalogIdentifier(record[@"id"]);
                            if (key != nil && studyDestinations[StudyOrganizationIdentity(record)] == nil) {
                                studyDestinations[StudyOrganizationIdentity(record)] = key;
                            }
                        }
                    }
                }
                NSUInteger omitted = 0;
                if (organization) {
                    for (NSString *key in [backup.organization.allKeys sortedArrayUsingSelector:@selector(compare:)]) {
                        if (progress.isCancelled) return nil;
                        NSString *target = key;
                        if ([key hasPrefix:@"bookmark:"]) {
                            NSString *source = [key substringFromIndex:9];
                            NSString *destination = plan.destinationIdentifiers[source];
                            if (destination == nil || ![bookmarkIDs containsObject:destination]) {
                                omitted++;
                                continue;
                            }
                            target = [@"bookmark:" stringByAppendingString:destination];
                        } else if ([key hasPrefix:@"study:"]) {
                            NSDictionary *record = incomingStudy[key];
                            target = record == nil ? nil : studyDestinations[StudyOrganizationIdentity(record)];
                            if (target == nil) {
                                omitted++;
                                continue;
                            }
                        }
                        if (merged[target] == nil) merged[target] = backup.organization[key];
                        else omitted++;
                    }
                }
                NSDictionary *validOrganization = YTNextValidateLibraryOrganization(merged);
                if (validOrganization == nil) {
                    BackupError(error, @"The merged organization record exceeds the library limit.");
                    return nil;
                }
                NSUInteger additions = validOrganization.count - originalOrganization.count;
                NSUInteger imported = bookmarks ? plan.counts[@"imported"].unsignedIntegerValue : 0;
                if (progress.isCancelled) return nil;
                NSDictionary *counts = @{@"bookmarks": @(imported), @"organization": @(additions),
                    @"omitted": @(omitted), @"duplicateBookmarks": bookmarks ? plan.counts[@"skipped"] : @0,
                    @"study": @(importedStudy), @"duplicateStudy": @(study != nil ? backup.studyRecords.count - importedStudy : 0)};
                if (progress.isCancelled) return nil;
                BOOL hadOrganization = [defaults objectForKey:YTNextLibraryMetadataKey] != nil;
                if (previewState != NULL || expectedState != nil) {
                    NSData *organizationJSON = [NSJSONSerialization dataWithJSONObject:originalOrganization
                        options:NSJSONWritingSortedKeys error:error];
                    if (organizationJSON == nil) return nil;
                    NSString *state = [NSString stringWithFormat:@"%@:%d:%@:%@", BackupDigest(originalBookmarks),
                        (int)hadOrganization, BackupDigest(organizationJSON),
                        originalStudy != nil ? BackupDigest(originalStudy) : @""];
                    if (previewState != NULL) {
                        *previewState = state;
                        return counts;
                    }
                    if (![state isEqualToString:expectedState]) {
                        BackupError(error, @"The library changed after review. Open the restore preview again.");
                        return nil;
                    }
                }
                if (progress.isCancelled) return nil;
                if (imported == 0 && additions == 0 && importedStudy == 0) return counts;

                NSURL *journal = store.restoreJournalURL;
                if (!WriteRestoreJournal(journal, originalBookmarks, originalOrganization, hadOrganization,
                    importedStudy > 0 ? originalStudy : nil, error)) return nil;
                if ((imported == 0 || [store replaceWithTrustedBackupSnapshot:plan.snapshot error:error]) &&
                    (additions == 0 || ApplyOrganization(defaults, validOrganization, YES)) &&
                    (importedStudy == 0 || [study replaceWithTrustedBackupSnapshot:mergedStudy error:error]) &&
                    [NSFileManager.defaultManager removeItemAtURL:journal error:error]) return counts;
                BOOL restored = RecoverLibrarySnapshot(store, defaults, study, nil);
                BackupError(error, restored ? @"Restore failed. The original library was recovered."
                    : @"Restore failed. Keep the recovery snapshot and reopen the app.");
                return nil;
            }
        }
    }
}

@implementation YTNextLibraryRestorePreview {
    YTNextLibraryBackup *_backup;
    YTNextBookmarkStore *_bookmarkStore;
    NSUserDefaults *_defaults;
    BOOL _includeBookmarks;
    BOOL _includeOrganization;
    YTNextStudyLibrary *_study;
    NSString *_state;
}

- (instancetype)initWithBackup:(YTNextLibraryBackup *)backup store:(YTNextBookmarkStore *)store defaults:(NSUserDefaults *)defaults
    bookmarks:(BOOL)bookmarks organization:(BOOL)organization study:(YTNextStudyLibrary *)study
    counts:(NSDictionary<NSString *, NSNumber *> *)counts state:(NSString *)state {
    self = [super init];
    if (self != nil) {
        _backup = backup;
        _bookmarkStore = store;
        _defaults = defaults;
        _includeBookmarks = bookmarks;
        _includeOrganization = organization;
        _study = study;
        _counts = [counts copy];
        _state = [state copy];
    }
    return self;
}

- (NSDictionary<NSString *, NSNumber *> *)applyWithProgress:(NSProgress *)progress error:(NSError **)error {
    return MergeLibrarySections(_backup, _bookmarkStore, _defaults, _includeBookmarks, _includeOrganization,
        _study, _state, NULL, progress, error);
}

@end

YTNextLibraryRestorePreview *YTNextPreviewLibraryRestore(YTNextLibraryBackup *backup, YTNextBookmarkStore *store,
    NSUserDefaults *defaults, BOOL bookmarks, BOOL organization, YTNextStudyLibrary *study, NSProgress *progress,
    NSError **error) {
    NSString *state = nil;
    NSDictionary *counts = MergeLibrarySections(backup, store, defaults, bookmarks, organization, study, nil,
        &state, progress, error);
    if (counts == nil || state == nil) return nil;
    return [[YTNextLibraryRestorePreview alloc] initWithBackup:backup store:store defaults:defaults bookmarks:bookmarks
        organization:organization study:study counts:counts state:state];
}
