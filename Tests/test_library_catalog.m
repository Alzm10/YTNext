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

        NSDictionary *future = @{@"schema": @2, @"items": @{}};
        [defaults setObject:future forKey:YTNextLibraryMetadataKey];
        assert(!YTNextSetLibraryMetadata(defaults, ID, NO, @"", @[]));
        assert(!YTNextSetLibraryCollection(defaults, selection, @"Field Notes"));
        assert([[defaults objectForKey:YTNextLibraryMetadataKey] isEqual:future]);
        [defaults removePersistentDomainForName:suite];
        assert([files removeItemAtURL:root error:nil]);
    }
}
