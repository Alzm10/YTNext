#import "../Tweak/Product/YTNextLibraryBackup.h"
#import "../Tweak/Product/YTNextLibraryCatalog.h"
#include <assert.h>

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
        [defaults removePersistentDomainForName:suite];
        assert([files removeItemAtURL:folder error:nil]);
    }
    return 0;
}
