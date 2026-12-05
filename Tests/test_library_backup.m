#import "../Tweak/Product/YTNextLibraryBackup.h"
#import "../Tweak/Product/YTNextLibraryCatalog.h"
#import "../Tweak/Product/YTNextSealedBackup.h"
#import <CommonCrypto/CommonDigest.h>
#include <assert.h>
#include <unistd.h>

static NSString *SHA256(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString string];
    for (NSUInteger index = 0; index < sizeof(digest); index++) [hex appendFormat:@"%02x", (unsigned)digest[index]];
    return hex;
}

@interface FixtureBookmarkStore : YTNextBookmarkStore
@property(nonatomic) BOOL failAfterWrite;
@end
@implementation FixtureBookmarkStore
- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error {
    BOOL result = [super replaceWithTrustedBackupSnapshot:data error:error];
    if (self.failAfterWrite) {
        self.failAfterWrite = NO;
        return NO;
    }
    return result;
}
@end

@interface FixtureStudyStore : YTNextStudyLibrary
@property(nonatomic) BOOL failAfterWrite;
@end

@implementation FixtureStudyStore
- (BOOL)replaceWithTrustedBackupSnapshot:(NSData *)data error:(NSError **)error {
    BOOL written = [super replaceWithTrustedBackupSnapshot:data error:error];
    if (!self.failAfterWrite) return written;
    self.failAfterWrite = NO;
    return NO;
}
@end

static void CheckSealedBackup(NSData *archive, NSURL *folder) {
    NSString *password = @"fixture-password";
    NSUInteger limit = YTNextMaximumLibraryBackupBytes;
    NSData *sealed = YTNextSealBackup(archive, password, limit);
    assert(YTNextIsSealedBackup(sealed));
    assert(![sealed isEqualToData:YTNextSealBackup(archive, password, limit)]);
    assert([YTNextUnsealBackup(sealed, password, limit) isEqualToData:archive]);
    assert(YTNextUnsealBackup(sealed, @"wrong-password", limit) == nil);
    assert(YTNextSealBackup(archive, @"short", limit) == nil);
    assert(YTNextSealBackup(archive, password, archive.length - 1) == nil);
    assert(YTNextUnsealBackup(sealed, password, archive.length - 1) == nil);
    assert(YTNextUnsealBackup(sealed, password, 0) == nil);
    assert(YTNextUnsealBackup(archive, password, limit) == nil);
    assert(YTNextSealBackup([NSData data], password, limit) == nil);
    assert(YTNextSealBackup(archive, [@"" stringByPaddingToLength:1025 withString:@"x" startingAtIndex:0], limit) == nil);

    // Vector generated independently using Python hashlib/hmac and OpenSSL AES-256-CBC.
    NSData *vector = [[NSData alloc] initWithBase64EncodedString:
        @"WVROTEJLUAEAAQIDBAUGBwgJCgsMDQ4PEBESExQVFhcYGRobHB0eH7OpzSA1j+2cbuOEGZyvvFXI7sF8RiXqPYPQ/xb+SFj+UXQZFywZUL1x/3LMa3Ryb6wGZkWVgl1JGhb6P1Ieet4="
        options:0];
    NSData *expected = [@"0123456789abcdef" dataUsingEncoding:NSUTF8StringEncoding];
    assert([YTNextUnsealBackup(vector, password, expected.length) isEqualToData:expected]);
    size_t changedOffsets[] = {0, 7, 8, 24, 40, vector.length - 1};
    for (size_t index = 0; index < sizeof(changedOffsets) / sizeof(*changedOffsets); index++) {
        NSMutableData *changed = [vector mutableCopy];
        ((uint8_t *)changed.mutableBytes)[changedOffsets[index]] ^= 1;
        assert(YTNextUnsealBackup(changed, password, expected.length) == nil);
    }
    assert(YTNextUnsealBackup([vector subdataWithRange:NSMakeRange(0, vector.length - 1)],
        password, expected.length) == nil);

    NSURL *file = [folder URLByAppendingPathComponent:@"library.ytnbackup"];
    assert([sealed writeToURL:file atomically:YES]);
    assert([YTNextReadLibraryBackupDocument(file, nil) isEqualToData:sealed]);
    assert([YTNextLibraryBackup inspectFileAtURL:file error:nil] == nil);
    assert(truncate(file.fileSystemRepresentation, (off_t)(limit + YTNextSealedBackupOverhead) + 1) == 0);
    assert(YTNextReadLibraryBackupDocument(file, nil) == nil);
}

int main(void) {
    @autoreleasepool {
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *folder = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *source = [folder URLByAppendingPathComponent:@"source.json"];
        NSURL *destination = [folder URLByAppendingPathComponent:@"destination.json"];
        YTNextBookmarkStore *store = [[YTNextBookmarkStore alloc] initWithFileURL:source];
        YTNextBookmark *bookmark = [YTNextBookmark bookmarkForMediaKey:@"youtube:a1b2c3" title:@"Fixture lesson"
            note:@"Fixture note" milliseconds:12345];
        assert([store saveBookmark:bookmark error:nil]);
        NSData *original = [store backupDataWithError:nil];
        NSString *key = [@"bookmark:" stringByAppendingString:bookmark.identifier.UUIDString];
        NSDictionary *organization = @{key: @{@"favorite": @YES, @"collection": @"Study", @"tags": @[@"Chapter"]}};
        NSData *archive = [YTNextLibraryBackup archiveBookmarks:original organization:organization error:nil];
        YTNextLibraryBackup *backup = [YTNextLibraryBackup inspectData:archive error:nil];
        assert(backup.bookmarkCount == 1);
        assert([backup.bookmarkData isEqualToData:original]);
        assert([backup.organization isEqualToDictionary:organization]);
        CheckSealedBackup(archive, folder);

        NSURL *archiveFile = [folder URLByAppendingPathComponent:@"library.json"];
        assert([archive writeToURL:archiveFile options:NSDataWritingAtomic error:nil]);
        assert([YTNextLibraryBackup inspectFileAtURL:archiveFile error:nil].bookmarkCount == 1);
        assert([YTNextLibraryBackup inspectFileAtURL:folder error:nil] == nil);
        NSURL *alias = [folder URLByAppendingPathComponent:@"alias.json"];
        assert([files createSymbolicLinkAtURL:alias withDestinationURL:archiveFile error:nil]);
        assert([YTNextLibraryBackup inspectFileAtURL:alias error:nil] == nil);
        assert([YTNextLibraryBackup inspectFileAtURL:[NSURL URLWithString:@"https://example.invalid/library.json"] error:nil] == nil);
        NSURL *large = [folder URLByAppendingPathComponent:@"large.json"];
        assert([[NSData data] writeToURL:large atomically:YES]);
        assert([YTNextLibraryBackup inspectFileAtURL:large error:nil] == nil);
        assert(truncate(large.fileSystemRepresentation, (off_t)YTNextMaximumLibraryBackupBytes + 1) == 0);
        assert([YTNextLibraryBackup inspectFileAtURL:large error:nil] == nil);

        NSMutableDictionary *edited = [NSJSONSerialization JSONObjectWithData:archive options:NSJSONReadingMutableContainers error:nil];
        edited[@"bookmarks"][@"sha256"] = [@"0" stringByPaddingToLength:64 withString:@"0" startingAtIndex:0];
        NSData *corrupt = [NSJSONSerialization dataWithJSONObject:edited options:0 error:nil];
        assert([YTNextLibraryBackup inspectData:corrupt error:nil] == nil);

        YTNextBookmarkStore *receiver = [[YTNextBookmarkStore alloc] initWithFileURL:destination];
        assert([[receiver mergeBackupData:backup.bookmarkData error:nil][@"imported"] isEqual:@1]);
        assert([[receiver mergeBackupData:backup.bookmarkData error:nil][@"imported"] isEqual:@0]);
        assert([receiver search:@"Fixture note" mediaKey:nil error:nil].count == 1);
        assert([[store backupDataWithError:nil] isEqualToData:original]);

        NSString *suite = [@"org.ytnext.backup.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        assert([YTNextMergeLibraryOrganization(defaults, backup.organization) isEqual:@1]);
        assert((YTNextSetLibraryMetadata(defaults, key, NO, @"Personal", @[])));
        assert([YTNextMergeLibraryOrganization(defaults, backup.organization) isEqual:@0]);
        assert([YTNextLibraryMetadataEntries(defaults)[key][@"collection"] isEqual:@"Personal"]);
        assert(YTNextValidateLibraryOrganization(@{@"media:Audio/..": organization[key]}) == nil);
        NSDictionary *damaged = @{@"schema": @1, @"items": @{key: @{@"favorite": @1, @"collection": @"Bad", @"tags": @[]}}};
        [defaults setObject:damaged forKey:YTNextLibraryMetadataKey];
        assert(YTNextLibraryMetadataEntries(defaults) == nil);
        assert(!YTNextSetLibraryMetadata(defaults, key, YES, @"Study", @[]));
        assert(YTNextMergeLibraryOrganization(defaults, backup.organization) == nil);
        assert([[defaults objectForKey:YTNextLibraryMetadataKey] isEqual:damaged]);
        NSDictionary *future = @{@"schema": @2, @"items": @{}};
        [defaults setObject:future forKey:YTNextLibraryMetadataKey];
        assert(!YTNextSetLibraryMetadata(defaults, key, YES, @"Study", @[]));
        assert([[defaults objectForKey:YTNextLibraryMetadataKey] isEqual:future]);
        [defaults removePersistentDomainForName:suite];
        NSURL *combinedURL = [folder URLByAppendingPathComponent:@"combined.json"];
        FixtureBookmarkStore *combined = [[FixtureBookmarkStore alloc] initWithFileURL:combinedURL];
        YTNextBookmark *samePosition = [YTNextBookmark bookmarkForMediaKey:bookmark.mediaKey title:@"Existing"
            note:@"Must not overwrite" milliseconds:bookmark.milliseconds];
        assert([combined saveBookmark:samePosition error:nil]);
        NSString *localKey = [@"bookmark:" stringByAppendingString:samePosition.identifier.UUIDString];
        NSDictionary *counts = YTNextRestoreLibrarySections(backup, combined, defaults, YES, YES, nil, nil);
        assert([counts[@"bookmarks"] isEqual:@0] && [counts[@"duplicateBookmarks"] isEqual:@1]);
        assert([counts[@"organization"] isEqual:@1] && [counts[@"omitted"] isEqual:@0]);
        assert([YTNextLibraryMetadataEntries(defaults)[localKey] isEqual:organization[key]]);
        assert(YTNextLibraryMetadataEntries(defaults)[key] == nil);
        assert([[combined search:@"Must not overwrite" mediaKey:nil error:nil] count] == 1);
        counts = YTNextRestoreLibrarySections(backup, combined, defaults, YES, YES, nil, nil);
        assert([counts[@"organization"] isEqual:@0]);
        assert(!YTNextLibraryRestorePending(combined));

        NSData *snapshotData = [combined backupDataWithError:nil];
        NSDictionary *snapshotOrg = YTNextLibraryMetadataEntries(defaults);
        NSURL *secondURL = [folder URLByAppendingPathComponent:@"second.json"];
        YTNextBookmarkStore *second = [[YTNextBookmarkStore alloc] initWithFileURL:secondURL];
        YTNextBookmark *secondBookmark = [YTNextBookmark bookmarkForMediaKey:@"youtube:a1b2c3" title:@"New"
            note:@"New note" milliseconds:9000];
        assert([second saveBookmark:secondBookmark error:nil]);
        NSString *secondKey = [@"bookmark:" stringByAppendingString:secondBookmark.identifier.UUIDString];
        NSData *secondArchive = [YTNextLibraryBackup archiveBookmarks:[second backupDataWithError:nil]
            organization:@{secondKey: organization[key]} error:nil];
        YTNextLibraryBackup *secondBackup = [YTNextLibraryBackup inspectData:secondArchive error:nil];
        counts = YTNextRestoreLibrarySections(secondBackup, combined, defaults, NO, YES, nil, nil);
        assert([counts[@"omitted"] isEqual:@1] && YTNextLibraryMetadataEntries(defaults)[secondKey] == nil);
        NSProgress *cancelled = [NSProgress progressWithTotalUnitCount:1];
        [cancelled cancel];
        assert(YTNextRestoreLibrarySections(secondBackup, combined, defaults, YES, YES, cancelled, nil) == nil);

        combined.failAfterWrite = YES;
        assert(YTNextRestoreLibrarySections(secondBackup, combined, defaults, YES, YES, nil, nil) == nil);
        assert(!YTNextLibraryRestorePending(combined));
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:snapshotOrg]);

        NSData *organizationJSON = [NSJSONSerialization dataWithJSONObject:snapshotOrg options:NSJSONWritingSortedKeys error:nil];
        NSDictionary *journal = @{@"schema": @1, @"bookmarks": snapshotData, @"bookmarkHash": SHA256(snapshotData),
            @"organization": snapshotOrg, @"organizationHash": SHA256(organizationJSON), @"hadOrganization": @YES};
        NSData *journalBytes = [NSPropertyListSerialization dataWithPropertyList:journal
            format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        assert([journalBytes writeToURL:combined.restoreJournalURL options:NSDataWritingAtomic error:nil]);
        assert(YTNextLibraryRestorePending(combined));
        assert([combined search:@"" mediaKey:nil error:nil] == nil);
        assert([combined replaceWithTrustedBackupSnapshot:[second backupDataWithError:nil] error:nil]);
        [defaults setObject:@{@"schema": @1, @"items": @{secondKey: organization[key]}} forKey:YTNextLibraryMetadataKey];
        assert(YTNextRecoverLibraryRestore(combined, defaults, nil));
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:snapshotOrg]);
        assert(!YTNextLibraryRestorePending(combined));

        NSURL *studyURL = [folder URLByAppendingPathComponent:@"study.json"];
        FixtureStudyStore *study = [[FixtureStudyStore alloc] initWithFileURL:studyURL
            restoreJournalURL:combined.restoreJournalURL];
        YTNextStudyLibrary *donor = [[YTNextStudyLibrary alloc]
            initWithFileURL:[folder URLByAppendingPathComponent:@"donor-study.json"]];
        NSArray *shared = @[@{@"text": @"Shared cue", @"start": @0}];
        NSArray *unique = @[@{@"text": @"Grounded insight", @"start": @4.5}];
        assert([study saveKind:@"transcript" mediaID:@"ABCDEFGHIJK" title:@"Local title" rows:shared error:nil]);
        assert([donor saveKind:@"transcript" mediaID:@"ABCDEFGHIJK" title:@"Different title" rows:shared error:nil]);
        assert([donor saveKind:@"insight" mediaID:@"ABCDEFGHIJK" title:@"Summary" rows:unique error:nil]);
        NSData *originalStudy = [study backupDataWithError:nil];
        [defaults setObject:@{@"schema": @1, @"items": @{secondKey: organization[key]}} forKey:YTNextLibraryMetadataKey];
        NSData *studyArchive = YTNextExportLibraryBackup(second, defaults, donor, nil);
        YTNextLibraryBackup *studyBackup = [YTNextLibraryBackup inspectData:studyArchive error:nil];
        assert(backup.studyRecords == nil && studyBackup.studyRecords.count == 2);
        [defaults setObject:@{@"schema": @1, @"items": snapshotOrg} forKey:YTNextLibraryMetadataKey];

        NSMutableDictionary *invalidStudyArchive = [NSJSONSerialization JSONObjectWithData:studyArchive
            options:NSJSONReadingMutableContainers error:nil];
        invalidStudyArchive[@"study"][@"sha256"] = SHA256([NSData data]);
        NSData *invalid = [NSJSONSerialization dataWithJSONObject:invalidStudyArchive options:0 error:nil];
        assert([YTNextLibraryBackup inspectData:invalid error:nil] == nil);
        NSData *malformedStudy = [NSJSONSerialization dataWithJSONObject:@{@"schema": @1, @"records": @[@{}]}
            options:0 error:nil];
        invalidStudyArchive[@"study"] = @{@"base64": [malformedStudy base64EncodedStringWithOptions:0],
            @"sha256": SHA256(malformedStudy)};
        invalid = [NSJSONSerialization dataWithJSONObject:invalidStudyArchive options:0 error:nil];
        assert([YTNextLibraryBackup inspectData:invalid error:nil] == nil);
        invalidStudyArchive[@"version"] = @3;
        invalid = [NSJSONSerialization dataWithJSONObject:invalidStudyArchive options:0 error:nil];
        assert([YTNextLibraryBackup inspectData:invalid error:nil] == nil);
        assert(YTNextRestoreLibrarySectionsWithStudy(studyBackup, combined, defaults, YES, YES, study, cancelled, nil) == nil);

        YTNextLibraryRestorePreview *review = YTNextPreviewLibraryRestore(studyBackup, combined, defaults,
            YES, YES, study, nil, nil);
        assert([review.counts[@"bookmarks"] isEqual:@1] && [review.counts[@"study"] isEqual:@1]);
        assert([[study backupDataWithError:nil] isEqual:originalStudy]);
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert(!YTNextLibraryRestorePending(combined));
        NSString *localStudyID = [study recordsWithError:nil].firstObject[@"id"];
        assert([study renameRecord:localStudyID title:@"Edited after review" error:nil]);
        assert([review applyWithProgress:nil error:nil] == nil);
        assert([review applyWithProgress:cancelled error:nil] == nil);
        assert([[study recordsWithError:nil].firstObject[@"title"] isEqual:@"Edited after review"]);
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([study replaceWithTrustedBackupSnapshot:originalStudy error:nil]);
        assert([review applyWithProgress:nil error:nil] != nil);
        assert([review applyWithProgress:nil error:nil] == nil);
        assert([combined replaceWithTrustedBackupSnapshot:snapshotData error:nil]);
        assert([study replaceWithTrustedBackupSnapshot:originalStudy error:nil]);
        [defaults setObject:@{@"schema": @1, @"items": snapshotOrg} forKey:YTNextLibraryMetadataKey];

        // Fail after publishing all three stores. The pre-restore snapshot must roll back every store.
        study.failAfterWrite = YES;
        assert(YTNextRestoreLibrarySectionsWithStudy(studyBackup, combined, defaults, YES, YES, study, nil, nil) == nil);
        assert(!YTNextLibraryRestorePending(combined));
        assert([[study backupDataWithError:nil] isEqual:originalStudy]);
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:snapshotOrg]);

        counts = YTNextRestoreLibrarySectionsWithStudy(studyBackup, combined, defaults, NO, NO, study, nil, nil);
        assert([counts[@"study"] isEqual:@1] && [counts[@"duplicateStudy"] isEqual:@1]);
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:snapshotOrg]);
        assert([study recordsWithError:nil].count == 2);
        counts = YTNextRestoreLibrarySectionsWithStudy(studyBackup, combined, defaults, YES, YES, study, nil, nil);
        assert([counts[@"study"] isEqual:@0] && [counts[@"duplicateStudy"] isEqual:@2]);
        assert([counts[@"bookmarks"] isEqual:@1] && [counts[@"organization"] isEqual:@1]);

        NSString *donorTranscriptKey = YTNextStudyCatalogIdentifier([donor recordsWithError:nil].lastObject[@"id"]);
        NSString *localTranscriptKey = YTNextStudyCatalogIdentifier(localStudyID);
        NSDictionary *labels = @{@"favorite": @YES, @"collection": @"Saved Research", @"tags": @[@"Owned"]};
        assert(![donorTranscriptKey isEqual:localTranscriptKey]);
        NSData *archiveWithLabels = [YTNextLibraryBackup archiveBookmarks:studyBackup.bookmarkData
            organization:@{donorTranscriptKey: labels} studyData:[donor backupDataWithError:nil] error:nil];
        YTNextLibraryBackup *withLabels = [YTNextLibraryBackup inspectData:archiveWithLabels error:nil];
        assert([withLabels.organization[donorTranscriptKey] isEqual:labels]);
        NSData *archiveWithoutStudy = [YTNextLibraryBackup archiveBookmarks:studyBackup.bookmarkData
            organization:@{donorTranscriptKey: labels} error:nil];
        assert([YTNextLibraryBackup inspectData:archiveWithoutStudy error:nil].organization.count == 0);
        counts = YTNextRestoreLibrarySectionsWithStudy(withLabels, combined, defaults, NO, YES, nil, nil, nil);
        assert([counts[@"organization"] isEqual:@0] && [counts[@"omitted"] isEqual:@1]);
        counts = YTNextRestoreLibrarySectionsWithStudy(withLabels, combined, defaults, NO, YES, study, nil, nil);
        assert([counts[@"organization"] isEqual:@1]);
        assert([YTNextLibraryMetadataEntries(defaults)[localTranscriptKey] isEqual:labels]);
        assert(YTNextLibraryMetadataEntries(defaults)[donorTranscriptKey] == nil);

        NSMutableDictionary *interruptedStudyJournal = [journal mutableCopy];
        interruptedStudyJournal[@"schema"] = @2;
        interruptedStudyJournal[@"study"] = originalStudy;
        interruptedStudyJournal[@"studyHash"] = SHA256(originalStudy);
        NSData *interrupted = [NSPropertyListSerialization dataWithPropertyList:interruptedStudyJournal
            format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        interruptedStudyJournal[@"study"] = @"Invalid fixture type";
        NSData *invalidStudy = [NSPropertyListSerialization dataWithPropertyList:interruptedStudyJournal
            format:NSPropertyListBinaryFormat_v1_0 options:0 error:nil];
        assert([invalidStudy writeToURL:combined.restoreJournalURL options:NSDataWritingAtomic error:nil]);
        assert(!YTNextRecoverLibraryRestoreWithStudy(combined, defaults, study, nil));
        assert([[NSData dataWithContentsOfURL:combined.restoreJournalURL] isEqual:invalidStudy]);
        assert([interrupted writeToURL:combined.restoreJournalURL options:NSDataWritingAtomic error:nil]);
        assert([study recordsWithError:nil] == nil);
        assert(![study saveKind:@"insight" mediaID:@"ABCDEFGHIJK" title:@"Uncommitted" rows:unique error:nil]);
        combined.failAfterWrite = YES;
        assert(!YTNextRecoverLibraryRestoreWithStudy(combined, defaults, study, nil));
        assert(YTNextLibraryRestorePending(combined));
        assert([[NSData dataWithContentsOfURL:combined.restoreJournalURL] isEqual:interrupted]);
        assert([study recordsWithError:nil] == nil);
        assert(YTNextRecoverLibraryRestoreWithStudy(combined, defaults, study, nil));
        assert(!YTNextLibraryRestorePending(combined));
        assert(YTNextRecoverLibraryRestoreWithStudy(combined, defaults, study, nil));
        assert([[study backupDataWithError:nil] isEqual:originalStudy]);
        assert([[combined backupDataWithError:nil] isEqual:snapshotData]);
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:snapshotOrg]);

        assert([@"invalid" writeToURL:combined.restoreJournalURL atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        assert(!YTNextRecoverLibraryRestore(combined, defaults, nil));
        assert(YTNextLibraryRestorePending(combined));
        [defaults removePersistentDomainForName:suite];
        assert([files removeItemAtURL:folder error:nil]);
    }
    return 0;
}
