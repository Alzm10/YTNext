#import "../Tweak/Product/YTNextLibraryBackup.h"
#import "../Tweak/Product/YTNextLibraryCatalog.h"
#import <CommonCrypto/CommonDigest.h>
#include <assert.h>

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

        assert([@"invalid" writeToURL:combined.restoreJournalURL atomically:YES encoding:NSUTF8StringEncoding error:nil]);
        assert(!YTNextRecoverLibraryRestore(combined, defaults, nil));
        assert(YTNextLibraryRestorePending(combined));
        [defaults removePersistentDomainForName:suite];
        assert([files removeItemAtURL:folder error:nil]);
    }
    return 0;
}
