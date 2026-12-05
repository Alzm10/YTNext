#import "../Tweak/Product/YTNextLibraryCatalog.h"
#include <assert.h>
#include <math.h>

int main(void) {
    @autoreleasepool {
        NSFileManager *files = NSFileManager.defaultManager;
        NSURL *root = [files.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
        NSURL *video = [root URLByAppendingPathComponent:@"Video" isDirectory:YES];
        assert([files createDirectoryAtURL:video withIntermediateDirectories:YES attributes:nil error:nil]);
        NSURL *owned = [video URLByAppendingPathComponent:@"Café demo.mp4"];
        assert([[@"fixture" dataUsingEncoding:NSUTF8StringEncoding] writeToURL:owned atomically:YES]);
        NSURL *link = [video URLByAppendingPathComponent:@"Duplicate.mp4"];
        assert([files createSymbolicLinkAtURL:link withDestinationURL:owned error:nil]);
        YTNextBookmark *bookmark = [YTNextBookmark bookmarkForMediaKey:@"youtube:a1b2c3" title:@"Lesson"
            note:@"Electrolyte concentration" milliseconds:2000];
        NSDictionary *resume = @{@"v2|Downloads/Video/Café demo.mp4": @{@"t": @20, @"d": @100, @"c": @NO}};
        NSArray *catalog = YTNextBuildLibraryCatalog(root, @[bookmark], resume);
        assert(catalog.count == 2);
        assert(YTNextSearchLibraryCatalog(catalog, @{}, @"cafe", YTNextLibraryAll, nil, nil).count == 1);
        assert(YTNextSearchLibraryCatalog(catalog, @{}, @"electrolyte", YTNextLibraryBookmarks, nil, nil).count == 1);
        NSArray<YTNextLibraryEntry *> *inProgress = YTNextSearchLibraryCatalog(catalog, @{}, @"", YTNextLibraryInProgress, nil, nil);
        assert(inProgress.count == 1 && fabs(inProgress.firstObject.progress - 0.2) < 0.0001);

        NSDate *now = [NSDate dateWithTimeIntervalSince1970:1750000000];
        NSDate *yesterday = [now dateByAddingTimeInterval:-86400];
        NSURL *older = [video URLByAppendingPathComponent:@"Alpha.mp4"];
        NSURL *futureFile = [video URLByAppendingPathComponent:@"Future.m4v"];
        assert([[NSMutableData dataWithLength:100] writeToURL:older atomically:YES]);
        assert([[NSMutableData dataWithLength:1] writeToURL:futureFile atomically:YES]);
        assert([files setAttributes:@{NSFileModificationDate: yesterday} ofItemAtPath:owned.path error:nil]);
        assert([files setAttributes:@{NSFileModificationDate: [now dateByAddingTimeInterval:-31 * 86400]}
            ofItemAtPath:older.path error:nil]);
        assert([files setAttributes:@{NSFileModificationDate: [now dateByAddingTimeInterval:1]}
            ofItemAtPath:futureFile.path error:nil]);
        NSArray *dated = YTNextBuildLibraryCatalog(root, @[bookmark], resume);
        NSArray<YTNextLibraryEntry *> *recent = YTNextQueryLibraryCatalog(dated, @{}, @"", YTNextLibraryRecentMedia, nil,
            YTNextLibrarySortByNewestFile, now, nil);
        assert(recent.count == 1);
        assert([recent.firstObject.fileDate isEqualToDate:yesterday]);
        assert([recent.firstObject.title.precomposedStringWithCanonicalMapping isEqual:@"Café demo"]);
        NSArray<YTNextLibraryEntry *> *largest = YTNextQueryLibraryCatalog(dated, @{}, @"", YTNextLibraryMedia, nil,
            YTNextLibrarySortByLargestFile, now, nil);
        assert(largest.count == 3 && [largest.firstObject.title isEqual:@"Alpha"]);
        NSArray<YTNextLibraryEntry *> *byProgress = YTNextQueryLibraryCatalog(dated, @{}, @"", YTNextLibraryAll, nil,
            YTNextLibrarySortByWatchProgress, now, nil);
        assert(byProgress.count == 4);
        assert([byProgress.firstObject.title.precomposedStringWithCanonicalMapping isEqual:@"Café demo"]);

        NSString *suite = [@"org.ytnext.library.fixture." stringByAppendingString:NSUUID.UUID.UUIDString];
        NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
        NSString *ID = [@"bookmark:" stringByAppendingString:bookmark.identifier.UUIDString];
        assert((YTNextSetLibraryMetadata(defaults, ID, YES, @"Lab", @[@" Café ", @"café"])));
        NSDictionary *metadata = YTNextLibraryMetadataEntries(defaults);
        assert([metadata[ID][@"tags"] count] == 1);
        assert(YTNextSearchLibraryCatalog(catalog, metadata, @"cafe", YTNextLibraryFavorites, @"Lab", nil).count == 1);
        assert(YTNextSearchLibraryCatalog(catalog, metadata, @"", YTNextLibraryFavorites, @"Other", nil).count == 0);
        NSProgress *cancelled = [NSProgress progressWithTotalUnitCount:1];
        [cancelled cancel];
        assert(YTNextSearchLibraryCatalog(catalog, metadata, @"", YTNextLibraryAll, nil, cancelled) == nil);

        NSString *mediaID = inProgress.firstObject.identifier;
        NSArray<YTNextLibraryEntry *> *unfiled = YTNextSearchLibraryCatalog(catalog, metadata, @"cafe",
            YTNextLibraryUnfiled, nil, nil);
        assert(unfiled.count == 1 && [unfiled.firstObject.identifier isEqual:mediaID]);
        NSSet<NSString *> *selection = [NSSet setWithArray:@[ID, mediaID]];
        assert(YTNextSetLibraryCollection(defaults, selection, @"  Field Notes  "));
        NSDictionary *moved = YTNextLibraryMetadataEntries(defaults);
        assert([moved[ID][@"favorite"] boolValue] && [moved[ID][@"tags"] isEqual:metadata[ID][@"tags"]]);
        assert(YTNextSearchLibraryCatalog(catalog, moved, @"", YTNextLibraryAll, @"Field Notes", nil).count == 2);
        assert(YTNextSearchLibraryCatalog(catalog, moved, @"", YTNextLibraryUnfiled, nil, nil).count == 0);
        assert(!YTNextSetLibraryCollection(defaults, [selection setByAddingObject:@"media:Video/.."], @"Invalid"));
        assert(!YTNextSetLibraryCollection(defaults, selection, @"Invalid\nname"));
        assert([YTNextLibraryMetadataEntries(defaults) isEqual:moved]);
        assert(YTNextSetLibraryCollection(defaults, selection, @""));
        NSDictionary *cleared = YTNextLibraryMetadataEntries(defaults);
        assert(cleared[mediaID] == nil && [cleared[ID][@"collection"] isEqual:@""]);
        assert(YTNextSearchLibraryCatalog(catalog, cleared, @"", YTNextLibraryUnfiled, nil, nil).count == 2);
        assert([cleared[ID][@"favorite"] boolValue] && [cleared[ID][@"tags"] isEqual:metadata[ID][@"tags"]]);

        NSString *studyID = YTNextStudyCatalogIdentifier(NSUUID.UUID.UUIDString.lowercaseString);
        assert(studyID != nil && [studyID hasPrefix:@"study:"]);
        assert(YTNextStudyCatalogIdentifier(@"invalid") == nil);
        assert(YTNextSetLibraryMetadata(defaults, studyID, YES, @"Field Notes", @[@"Study"]));
        assert(YTNextSetLibraryCollection(defaults, [selection setByAddingObject:studyID], @"Grouped"));
        NSDictionary *studyMetadata = YTNextLibraryMetadataEntries(defaults);
        assert([studyMetadata[studyID][@"collection"] isEqual:@"Grouped"] && [studyMetadata[studyID][@"favorite"] boolValue]);
        assert(YTNextClearStudyOrganization(defaults));
        assert(YTNextLibraryMetadataEntries(defaults)[studyID] == nil && YTNextLibraryMetadataEntries(defaults)[ID] != nil);
        assert(YTNextSaveLibrarySmartCollection(defaults, @" Café favorites ", @" Café ", YTNextLibraryFavorites, @"Grouped"));
        assert(!YTNextSaveLibrarySmartCollection(defaults, @"CAFE\u0301 FAVORITES", @"", YTNextLibraryAll, @""));
        assert(!YTNextSaveLibrarySmartCollection(defaults, @"Invalid Scope", @"", (YTNextLibraryScope)999, @""));
        NSDictionary *smart = YTNextLibrarySmartCollections(defaults).firstObject;
        assert([smart[@"name"] isEqual:@"Café favorites"] && [smart[@"query"] isEqual:@"Café"]);
        assert([smart[@"scope"] integerValue] == YTNextLibraryFavorites);
        assert(YTNextRemoveLibrarySmartCollection(defaults, @"Café Favorites"));
        assert(YTNextLibrarySmartCollections(defaults).count == 0);

        NSDictionary *future = @{@"schema": @2, @"items": @{}};
        [defaults setObject:future forKey:YTNextLibraryMetadataKey];
        assert(!YTNextSetLibraryMetadata(defaults, ID, NO, @"", @[]));
        assert(!YTNextSetLibraryCollection(defaults, selection, @"Field Notes"));
        assert([[defaults objectForKey:YTNextLibraryMetadataKey] isEqual:future]);
        [defaults removePersistentDomainForName:suite];
        assert([files removeItemAtURL:root error:nil]);
    }
}
