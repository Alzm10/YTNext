#import <Foundation/Foundation.h>
#import <assert.h>
#import <math.h>

#import "../Tweak/Features/Playback/PlayerTimeline.h"
#import "../Tweak/Product/YTNextChannelPlayback.h"

@interface OwnedPlayerMetadata : NSObject
@property(nonatomic, copy) NSString *videoId;
@property(nonatomic, copy) NSString *channelId;
@property(nonatomic, strong) OwnedPlayerMetadata *playerData;
@property(nonatomic, strong) OwnedPlayerMetadata *videoDetails;
@end

@implementation OwnedPlayerMetadata
@end

@interface OwnedTimeline : NSObject
@property(nonatomic, copy) NSString *currentVideoID;
@property(nonatomic, strong) OwnedPlayerMetadata *contentPlayerResponse;
@property(nonatomic) double currentVideoMediaTime;
@property(nonatomic) float currentVideoDuration;
@property(nonatomic) double seek;
@property(nonatomic) NSInteger detailedCalls;
@property(nonatomic) NSInteger simpleCalls;
- (void)seekToTime:(double)time;
- (void)seekToTime:(double)time seekSource:(NSInteger)source;
@end

@implementation OwnedTimeline
- (void)seekToTime:(double)time {
    self.seek = time;
    self.simpleCalls++;
}
- (void)seekToTime:(double)time seekSource:(NSInteger)source {
    assert(source == 0);
    self.seek = time;
    self.detailedCalls++;
}
@end

@interface OwnedOverlay : NSObject
@property(nonatomic, strong) id eventsDelegate;
@end

@implementation OwnedOverlay
@end

@interface IncompatibleTimeline : NSObject
- (void)seekToTime:(id)value;
- (NSInteger)currentVideoID;
- (NSNumber *)currentVideoMediaTime;
@end

@implementation IncompatibleTimeline
- (void)seekToTime:(id)value { (void)value; assert(NO); }
- (NSInteger)currentVideoID { assert(NO); return 0; }
- (NSNumber *)currentVideoMediaTime { assert(NO); return nil; }
@end

int main(void) {
    @autoreleasepool {
        OwnedTimeline *player = [OwnedTimeline new];
        player.currentVideoID = @"AbcD_123-xy";
        player.currentVideoDuration = 90.0f;
        player.currentVideoMediaTime = 7.125;
        uint64_t milliseconds = 0;
        double current = -1.0, duration = -1.0;
        assert(YTNextPlayerReadTimeline(player, &current, &duration));
        assert(current == 7.125 && duration == 90);
        assert(YTNextPlayerBookmarkPosition(player, &milliseconds) && milliseconds == 7125);
        assert([YTNextPlayerBookmarkID(player) isEqualToString:player.currentVideoID]);
        OwnedPlayerMetadata *details = [OwnedPlayerMetadata new];
        details.videoId = player.currentVideoID;
        details.channelId = @"UCabcdefghijklmnopqrstuv";
        player.contentPlayerResponse = [OwnedPlayerMetadata new];
        player.contentPlayerResponse.playerData = [OwnedPlayerMetadata new];
        player.contentPlayerResponse.playerData.videoDetails = details;
        assert([YTNextVerifiedPlayerChannelID(player, player.currentVideoID) isEqualToString:details.channelId]);
        assert(YTNextVerifiedPlayerChannelID(player, @"OtherId-001") == nil);
        assert(([YTNextValidatedChannelSpeeds(@{details.channelId: @1.25}) isEqual:@{details.channelId: @1.25}]));
        assert(YTNextValidatedChannelSpeed(@2.5) == nil);
        assert(YTNextValidatedChannelSpeed(@YES) == nil);
        assert(YTNextPlayerBookmarkSource(player) == player);
        OwnedOverlay *overlay = [OwnedOverlay new];
        overlay.eventsDelegate = player;
        assert(YTNextPlayerBookmarkSource(overlay) == player);
        assert(YTNextSeekToBookmark(player, @"AbcD_123-xy", milliseconds));
        assert(player.seek == 7.125 && player.simpleCalls == 1);
        assert(!YTNextSeekToBookmark(player, @"AbcD_123-xy", 91000));
        assert(YTNextSeekPlayer(player, 20.0, YES));
        assert(player.seek == 20.0 && player.detailedCalls == 1);
        assert(!YTNextSeekPlayer(player, NAN, YES));
        assert(!YTNextSeekPlayer(player, -1.0, NO));

        player.currentVideoID = @"OtherId-001";
        assert(YTNextVerifiedPlayerChannelID(player, player.currentVideoID) == nil);
        assert(!YTNextSeekToBookmark(player, @"AbcD_123-xy", milliseconds));
        assert(player.simpleCalls == 1 && player.detailedCalls == 1);
        player.currentVideoID = @"Bad Value99";
        assert([YTNextPlayerBookmarkID(player) isEqualToString:details.videoId]);
        assert(YTNextVerifiedPlayerChannelID(player, details.videoId) == nil);
        player.contentPlayerResponse = nil;
        assert(YTNextPlayerBookmarkID(player) == nil);
        player.currentVideoDuration = 0.0f;
        assert(!YTNextPlayerBookmarkPosition(player, &milliseconds));
        assert(!YTNextPlayerReadTimeline(player, &current, &duration));
        assert(current == 7.125 && duration == 90);

        IncompatibleTimeline *incompatible = [IncompatibleTimeline new];
        assert(YTNextPlayerBookmarkID(incompatible) == nil);
        assert(!YTNextPlayerBookmarkPosition(incompatible, &milliseconds));
        assert(!YTNextPlayerSupportsSeek(incompatible));
        overlay.eventsDelegate = incompatible;
        assert(YTNextPlayerBookmarkSource(overlay) == nil);
        assert(!YTNextSeekPlayer(incompatible, 10.0, YES));
    }
    return 0;
}
