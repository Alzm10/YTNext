#import "../Tweak/Product/YTNextHomeFilters.h"
#include <assert.h>
#include <stdio.h>

@interface FilterNode : NSObject
@property(nonatomic, strong) id videoRenderer;
@property(nonatomic, strong) id lockupViewModel;
@property(nonatomic, strong) id content;
@property(nonatomic, strong) id contentsArray;
@property(nonatomic, strong) id channelId;
@property(nonatomic, strong) id title;
@property(nonatomic, strong) id lengthText;
@property(nonatomic, strong) id videoId;
@property(nonatomic, strong) id contentId;
@property(nonatomic, strong) id rendererContext;
@property(nonatomic, strong) id commandContext;
@property(nonatomic, strong) id onTap;
@property(nonatomic, strong) id innertubeCommand;
@property(nonatomic, strong) id watchEndpoint;
@property(nonatomic, strong) id metadata;
@property(nonatomic, strong) id lockupMetadataViewModel;
@end
@implementation FilterNode
@end

@interface YTIVideoRenderer : FilterNode @end
@implementation YTIVideoRenderer @end
@interface YTIItemSectionRenderer : FilterNode @end
@implementation YTIItemSectionRenderer @end
@interface YTILockupViewModel : FilterNode @end
@implementation YTILockupViewModel @end

@interface YTICompactVideoRenderer : NSObject
- (NSInteger)videoId;
@end
@implementation YTICompactVideoRenderer
- (NSInteger)videoId { assert(NO); return 0; }
@end

static YTIVideoRenderer *Video(NSString *title, NSString *channel) {
    YTIVideoRenderer *card = [YTIVideoRenderer new];
    card.title = title;
    card.channelId = channel;
    card.videoId = @"AbcD_123-xy";
    return card;
}

static void CheckHomeRuleArchives(void) {
    NSDictionary *rules = @{@"channels": @[@"UCabcdefghijklmnopqrstuv"], @"phrases": @[@"café"],
        @"wholeWords": @YES, @"minimumDuration": @60, @"maximumDuration": @300, @"enabled": @YES, @"useProfileRules": @NO};
    NSData *file = YTNextExportHomeRules(rules);
    assert(file != nil);
    NSDictionary *previous = @{@"enabled": @NO, @"useProfileRules": @YES, @"phrases": @[@"old rule"],
        @"extra": @"locally retained"};
    NSDictionary *merged = YTNextImportHomeRules(file, previous);
    assert([merged[@"channels"] isEqual:rules[@"channels"]]);
    assert([merged[@"phrases"] isEqual:rules[@"phrases"]]);
    assert([merged[@"minimumDuration"] isEqual:@60] && [merged[@"maximumDuration"] isEqual:@300]);
    assert([merged[@"wholeWords"] boolValue]);
    assert(![merged[@"enabled"] boolValue] && [merged[@"useProfileRules"] boolValue]);
    assert([merged[@"extra"] isEqual:@"locally retained"]);
    assert([previous[@"phrases"] isEqual:(@[@"old rule"])]);
    assert(YTNextImportHomeRules([NSMutableData dataWithLength:YTNextMaximumHomeRuleArchiveBytes + 1], previous) == nil);
    assert(YTNextImportHomeRules(nil, previous) == nil);

    NSMutableDictionary *archive = [NSJSONSerialization JSONObjectWithData:file
        options:NSJSONReadingMutableContainers error:nil];
    archive[@"rules"][@"minimumDuration"] = @601;
    NSData *invalidRange = [NSJSONSerialization dataWithJSONObject:archive options:0 error:nil];
    assert(YTNextImportHomeRules(invalidRange, previous) == nil);
    archive[@"rules"][@"minimumDuration"] = @60;
    archive[@"rules"][@"enabled"] = @YES;
    NSData *unexpected = [NSJSONSerialization dataWithJSONObject:archive options:0 error:nil];
    assert(YTNextImportHomeRules(unexpected, previous) == nil);
    [archive[@"rules"] removeObjectForKey:@"enabled"];
    archive[@"format"] = @"org.ytnext.home-rules.v2";
    NSData *unsupported = [NSJSONSerialization dataWithJSONObject:archive options:0 error:nil];
    assert(YTNextImportHomeRules(unsupported, previous) == nil);
}

int main(void) {
    @autoreleasepool {
        CheckHomeRuleArchives();
        NSString *blocked = @"UCabcdefghijklmnopqrstuv";
        assert([YTNextChannelIdentifier(@"https://www.youtube.com/channel/UCabcdefghijklmnopqrstuv?x=1") isEqual:blocked]);
        assert(YTNextChannelIdentifier(@"https://www.youtube.com.evil.example/channel/UCabcdefghijklmnopqrstuv") == nil);
        assert(YTNextChannelIdentifier(@"@displayname") == nil);

        NSDictionary *rules = @{@"channels": @[blocked], @"phrases": @[@"cat", @"CAFÉ"], @"wholeWords": @YES};
        assert(YTNextValidateHomeFilters(rules, nil));
        assert(!YTNextValidateHomeFilters(@{@"phrases": @[@"CAFÉ", @"café"]}, nil));
        assert(!YTNextValidateHomeFilters(@{@"channels": @[@"A display name"]}, nil));
        assert(!YTNextValidateHomeFilters(@{@"wholeWords": @1}, nil));
        YTNextHomeFilterPolicy *policy = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:rules error:nil];
        assert([policy decisionForTitle:@"A CAT video" channel:nil] == YTNextContentBlockedKeyword);
        assert([policy decisionForTitle:@"A catalog" channel:nil] == YTNextContentShow);
        assert([policy decisionForTitle:@"A catalog" channel:blocked] == YTNextContentBlockedChannel);
        NSDictionary *durationRules = @{@"minimumDuration": @60, @"maximumDuration": @600, @"allowedChannels": @[blocked]};
        YTNextHomeFilterPolicy *durationPolicy = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:durationRules error:nil];
        YTIVideoRenderer *shortVideo = Video(@"Short fixture", nil);
        shortVideo.lengthText = @"0:59";
        YTIVideoRenderer *unknownDuration = Video(@"Unknown fixture", nil);
        unknownDuration.lengthText = @"LIVE";
        YTIVideoRenderer *durationException = Video(@"Allowed by channel", blocked);
        durationException.lengthText = @"13:02";
        NSArray *durationCards = @[shortVideo, unknownDuration, durationException];
        NSUInteger durationRemoved = 0;
        assert(([[durationPolicy filterSections:durationCards browseID:@"FEwhat_to_watch" removed:&durationRemoved]
            isEqual:@[unknownDuration, durationException]] && durationRemoved == 1));
        assert([durationPolicy decisionForTitle:nil channel:nil durationSeconds:601] == YTNextContentBlockedDuration);
        assert([durationPolicy decisionForTitle:nil channel:nil durationSeconds:60] == YTNextContentShow);
        assert((!YTNextValidateHomeFilters(@{@"minimumDuration": @300, @"maximumDuration": @60}, nil)));
        NSString *profileAllowed = @"UCABCDEFGHIJKLMNOPQRSTUV";
        NSString *globalException = @"UC0000000000000000000000";
        NSDictionary *profileRecord = @{@"schema": @1, @"id": @"05BCA33C-F2AD-4A8F-9F02-DFF56B17037D",
            @"name": @"Owned fixture", @"rules": @{@"allowlistOnly": @YES, @"allowedChannels": @[profileAllowed],
                @"blockedChannels": @[blocked], @"blockedTitles": @[@"Exact Title"], @"keywords": @[@"keyword"]}};
        NSData *profileData = [NSJSONSerialization dataWithJSONObject:profileRecord options:0 error:nil];
        YTNextViewingProfile *profile = [YTNextViewingProfile profileWithJSON:profileData error:nil];
        assert(profile.hasContentRules);
        YTNextHomeFilterPolicy *profilePolicy = [[YTNextHomeFilterPolicy alloc]
            initWithConfiguration:@{@"useProfileRules": @YES, @"phrases": @[@"global phrase"],
                @"allowedChannels": @[globalException]} viewingProfile:profile error:nil];
        assert([profilePolicy decisionForTitle:@"global phrase" channel:profileAllowed] == YTNextContentBlockedKeyword);
        assert([profilePolicy decisionForTitle:@"global phrase" channel:globalException] == YTNextContentAllowlistedChannel);
        assert([profilePolicy decisionForTitle:@"Regular title" channel:blocked] == YTNextContentBlockedChannel);
        assert([profilePolicy decisionForTitle:@"Regular title" channel:profileAllowed] == YTNextContentAllowlistedChannel);
        assert([profilePolicy decisionForTitle:@"Regular title" channel:@"UC1111111111111111111111"] == YTNextContentOutsideAllowlist);
        assert([profilePolicy decisionForTitle:@"Regular title" channel:nil] == YTNextContentShow);
        NSArray *profileCards = @[Video(@"Outside", @"UC1111111111111111111111"), Video(@"Unknown", nil)];
        NSUInteger profileRemoved = 0;
        assert([profilePolicy filterSections:profileCards browseID:@"FEwhat_to_watch" removed:&profileRemoved].count == 1);
        assert(profileRemoved == 1);
        YTNextHomeFilterPolicy *optedOut = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:@{}
            viewingProfile:profile error:nil];
        assert([optedOut decisionForTitle:@"Regular title" channel:blocked] == YTNextContentShow);
        NSMutableDictionary *legacyRules = [profile.contentRules mutableCopy];
        legacyRules[@"allowedChannels"] = @[@"@LegacyHandle"];
        YTNextViewingProfile *legacyProfile = [profile profileWithContentRules:legacyRules error:nil];
        assert([legacyProfile.identifier isEqual:profile.identifier]);
        assert([legacyProfile.playback isEqual:profile.playback]);
        YTNextHomeFilterPolicy *legacyPolicy = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:@{@"useProfileRules": @YES}
            viewingProfile:legacyProfile error:nil];
        assert([legacyPolicy decisionForTitle:@"Regular title" channel:profileAllowed] == YTNextContentShow);
        assert([legacyPolicy decisionForTitle:@"Regular title" channel:blocked] == YTNextContentBlockedChannel);
        legacyRules[@"allowedChannels"] = @[];
        assert([profile profileWithContentRules:legacyRules error:nil] == nil);
        assert(!YTNextValidateHomeFilters(@{@"useProfileRules": @1}, nil));
        assert(YTNextHomeMutedTopic() == nil);
        assert(!YTNextSetHomeMutedTopic(@"café\nnotes", 60));
        assert(!YTNextSetHomeMutedTopic(@"     ", 60));
        assert(YTNextSetHomeMutedTopic(@"  café notes  ", 600));
        NSTimeInterval remaining = 0;
        assert([YTNextHomeMutedTopicWithRemaining(&remaining) isEqual:@"café notes"]);
        assert(remaining > 590 && remaining <= 600);
        assert(!YTNextSetHomeMutedTopic(@"new topic", 59));
        assert(!YTNextSetHomeMutedTopic(@"new topic", 14401));
        assert([YTNextHomeMutedTopic() isEqual:@"café notes"]);
        assert(YTNextSetHomeMutedTopic(@"café notes", 14400));
        assert([YTNextHomeMutedTopicWithRemaining(&remaining) isEqual:@"café notes"] && remaining > 14390);
        YTNextHomeFilterPolicy *mute = [[YTNextHomeFilterPolicy alloc] initWithConfiguration:durationRules
            viewingProfile:nil temporaryTopic:YTNextHomeMutedTopic() error:nil];
        assert([mute decisionForTitle:@"CAFE NOTES and updates" channel:nil] == YTNextContentMutedTopic);
        assert([mute decisionForTitle:@"CAFE NOTES and updates" channel:blocked] == YTNextContentAllowlistedChannel);
        assert([mute decisionForTitle:nil channel:nil] == YTNextContentShow);
        NSArray *topicCards = @[Video(@"Café notes", nil), Video(@"Visible", nil)];
        NSUInteger mutedCount = 0;
        assert([mute filterSections:topicCards browseID:@"FEwhat_to_watch" removed:&mutedCount].count == 1);
        assert(mutedCount == 1);
        assert([mute filterSections:topicCards browseID:@"FEsubscriptions" removed:&mutedCount] == topicCards);
        assert(YTNextSetHomeMutedTopic(nil, 0));
        assert(YTNextHomeMutedTopicWithRemaining(&remaining) == nil && remaining == 0);
        assert(!YTNextHomeFiltersTemporarilyRevealed());
        YTNextSetHomeFiltersTemporarilyRevealed(YES);
        assert(YTNextHomeFiltersTemporarilyRevealed());
        assert(YTNextLastHomeFilterCount() == 0);
        YTNextSetHomeFiltersTemporarilyRevealed(NO);
        assert(!YTNextHomeFiltersTemporarilyRevealed());
        YTIVideoRenderer *phrase = Video(@"A CAT video", nil);
        YTIVideoRenderer *accent = Video(@"The café", nil);
        YTIVideoRenderer *wordPart = Video(@"A catalog", nil);
        YTIVideoRenderer *otherChannel = Video(@"Different title", @"UCABCDEFGHIJKLMNOPQRSTUV");
        YTIVideoRenderer *channel = Video(@"Different title", blocked);
        YTIItemSectionRenderer *mixed = [YTIItemSectionRenderer new];
        mixed.contentsArray = @[phrase, [NSObject new]];
        YTIItemSectionRenderer *single = [YTIItemSectionRenderer new];
        single.contentsArray = @[channel];
        FilterNode *unsupported = [FilterNode new];
        unsupported.title = @"CAT";
        YTICompactVideoRenderer *wrongABI = [YTICompactVideoRenderer new];

        YTILockupViewModel *lockup = [YTILockupViewModel new];
        lockup.contentId = @"AbcD_123-xy";
        FilterNode *video = [FilterNode new];
        video.videoId = lockup.contentId;
        FilterNode *command = [FilterNode new];
        command.watchEndpoint = video;
        FilterNode *onTap = [FilterNode new];
        onTap.innertubeCommand = command;
        FilterNode *context = [FilterNode new];
        context.onTap = onTap;
        FilterNode *rendererContext = [FilterNode new];
        rendererContext.commandContext = context;
        lockup.rendererContext = rendererContext;
        FilterNode *metadata = [FilterNode new];
        metadata.title = @"Lockup cat";
        FilterNode *metadataContainer = [FilterNode new];
        metadataContainer.lockupMetadataViewModel = metadata;
        lockup.metadata = metadataContainer;

        NSArray *source = @[phrase, accent, wordPart, otherChannel, mixed, single, unsupported, wrongABI, lockup];
        NSUInteger removed = 99;
        assert([policy filterSections:source browseID:@"FEsubscriptions" removed:&removed] == source && removed == 0);
        assert([policy filterSections:source browseID:nil removed:&removed] == source && removed == 0);
        NSArray *filtered = [policy filterSections:source browseID:@"FEwhat_to_watch" removed:&removed];
        assert(([filtered isEqualToArray:@[wordPart, otherChannel, mixed, unsupported, wrongABI]] && removed == 4));
        assert(source.count == 9 && [mixed.contentsArray count] == 2);
        video.videoId = @"WrongId-000";
        assert([policy filterSections:@[lockup] browseID:@"FEwhat_to_watch" removed:&removed].count == 1 && removed == 0);

        YTNextHomeFilterPolicy *substring = [[YTNextHomeFilterPolicy alloc]
            initWithConfiguration:@{@"phrases": @[@"cat"]} error:nil];
        assert([substring filterSections:@[wordPart] browseID:@"FEwhat_to_watch" removed:&removed].count == 0 && removed == 1);
        NSString *allowed = @"UCABCDEFGHIJKLMNOPQRSTUV";
        assert(!YTNextValidateHomeFilters(@{@"channels": @[blocked], @"allowedChannels": @[blocked]}, nil));
        assert(!YTNextValidateHomeFilters(@{@"allowedChannels": @[@"@displayname"]}, nil));
        assert(!YTNextValidateHomeFilters(@{@"allowedChannels": @[allowed, allowed]}, nil));
        YTIVideoRenderer *exception = Video(@"CAT video", allowed);
        for (NSNumber *whole in @[@NO, @YES]) {
            YTNextHomeFilterPolicy *withExceptions = [[YTNextHomeFilterPolicy alloc]
                initWithConfiguration:@{@"allowedChannels": @[allowed], @"channels": @[blocked],
                    @"phrases": @[@"cat"], @"wholeWords": whole} error:nil];
            assert([withExceptions decisionForTitle:@"CAT video" channel:allowed] == YTNextContentAllowlistedChannel);
            NSArray *result = [withExceptions filterSections:@[exception, phrase, channel]
                browseID:@"FEwhat_to_watch" removed:&removed];
            assert(([result isEqualToArray:@[exception]] && removed == 2));
        }
        puts("Home filter fixture: four verified cards removed, five unchanged, no input mutation");
    }
}
