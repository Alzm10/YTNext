#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT BOOL YTNextSeekPlayer(id _Nullable player, double seconds, BOOL preferDetailed);
FOUNDATION_EXPORT BOOL YTNextPlayerSupportsSeek(id _Nullable player);
FOUNDATION_EXPORT id _Nullable YTNextPlayerBookmarkSource(id _Nullable source);
FOUNDATION_EXPORT NSString *_Nullable YTNextPlayerBookmarkID(id _Nullable player);
FOUNDATION_EXPORT NSString *_Nullable YTNextVerifiedPlayerChannelID(id _Nullable player, NSString *videoID);
FOUNDATION_EXPORT NSString *_Nullable YTNextPlayerBookmarkTitle(id _Nullable player);
FOUNDATION_EXPORT BOOL YTNextPlayerReadTimeline(id _Nullable player, double *_Nullable position, double *_Nullable duration);
FOUNDATION_EXPORT BOOL YTNextPlayerBookmarkPosition(id _Nullable player, uint64_t *_Nullable milliseconds);
FOUNDATION_EXPORT BOOL YTNextSeekToBookmark(id _Nullable player, NSString *videoID, uint64_t milliseconds);

NS_ASSUME_NONNULL_END
