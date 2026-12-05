#import <Foundation/Foundation.h>
#import "YTNextBookmarkStore.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextLibraryMetadataKey;

typedef NS_ENUM(NSInteger, YTNextLibraryScope) {
    YTNextLibraryAll,
    YTNextLibraryFavorites,
    YTNextLibraryInProgress,
    YTNextLibraryBookmarks,
    YTNextLibraryMedia,
    YTNextLibraryUnfiled,
    YTNextLibraryRecentMedia,
    YTNextLibraryRecentlyViewed,
};

typedef NS_ENUM(NSInteger, YTNextLibrarySortOrder) {
    YTNextLibrarySortByTitle,
    YTNextLibrarySortByNewestFile,
    YTNextLibrarySortByLargestFile,
    YTNextLibrarySortByWatchProgress,
};

@interface YTNextLibraryEntry : NSObject
@property(nonatomic, readonly, copy) NSString *identifier;
@property(nonatomic, readonly, copy) NSString *title;
@property(nonatomic, readonly, nullable) YTNextBookmark *bookmark;
@property(nonatomic, readonly, copy, nullable) NSURL *fileURL;
@property(nonatomic, readonly) unsigned long long fileSize;
@property(nonatomic, readonly, copy, nullable) NSDate *fileDate;
@property(nonatomic, readonly) double progress;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT NSArray<YTNextLibraryEntry *> *YTNextBuildLibraryCatalog(
    NSURL *downloads, NSArray<YTNextBookmark *> *bookmarks, NSDictionary *resumeRecords);
FOUNDATION_EXPORT NSArray<YTNextLibraryEntry *> *_Nullable YTNextSearchLibraryCatalog(
    NSArray<YTNextLibraryEntry *> *entries, NSDictionary *metadata, NSString *query, YTNextLibraryScope scope,
    NSString *_Nullable collection, NSProgress *_Nullable progress);
FOUNDATION_EXPORT NSArray<YTNextLibraryEntry *> *_Nullable YTNextQueryLibraryCatalog(
    NSArray<YTNextLibraryEntry *> *entries, NSDictionary *metadata, NSString *query, YTNextLibraryScope scope,
    NSString *_Nullable collection, YTNextLibrarySortOrder order, NSDate *now, NSProgress *_Nullable progress);
FOUNDATION_EXPORT NSString *_Nullable YTNextStudyCatalogIdentifier(id _Nullable identifier);
FOUNDATION_EXPORT NSDictionary *_Nullable YTNextLibraryMetadataEntries(NSUserDefaults *defaults);
FOUNDATION_EXPORT BOOL YTNextSetLibraryMetadata(NSUserDefaults *defaults, NSString *identifier, BOOL favorite,
    NSString *collection, NSArray<NSString *> *tags);
FOUNDATION_EXPORT BOOL YTNextSetLibraryCollection(NSUserDefaults *defaults, NSSet<NSString *> *identifiers,
    NSString *collection);
FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextLibrarySmartCollections(NSUserDefaults *defaults);
FOUNDATION_EXPORT BOOL YTNextSaveLibrarySmartCollection(NSUserDefaults *defaults, NSString *name, NSString *query,
    YTNextLibraryScope scope, NSString *collection);
FOUNDATION_EXPORT BOOL YTNextRemoveLibrarySmartCollection(NSUserDefaults *defaults, NSString *name);
FOUNDATION_EXPORT BOOL YTNextClearStudyOrganization(NSUserDefaults *defaults);
FOUNDATION_EXPORT NSDictionary *_Nullable YTNextValidateLibraryOrganization(id records);
FOUNDATION_EXPORT NSNumber *_Nullable YTNextMergeLibraryOrganization(NSUserDefaults *defaults, NSDictionary *records);

NS_ASSUME_NONNULL_END
