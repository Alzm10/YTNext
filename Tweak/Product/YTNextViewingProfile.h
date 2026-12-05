#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, YTNextContentDecision) {
    YTNextContentShow,
    YTNextContentAllowlistedChannel,
    YTNextContentBlockedChannel,
    YTNextContentOutsideAllowlist,
    YTNextContentBlockedTitle,
    YTNextContentBlockedKeyword,
    YTNextContentBlockedDuration,
    YTNextContentMutedTopic,
};

@interface YTNextViewingProfile : NSObject
@property (nonatomic, readonly) NSUUID *identifier;
@property (nonatomic, readonly) BOOL hasContentRules;
@property (nonatomic, readonly, copy) NSString *name;
@property (nonatomic, readonly, copy) NSDictionary<NSString *, NSNumber *> *playback;
@property (nonatomic, readonly, copy) NSDictionary<NSString *, id> *contentRules;
@property (nonatomic, readonly, copy) NSDictionary<NSString *, id> *overrides;

+ (nullable instancetype)profileWithJSON:(NSData *)data error:(NSError **)error;
- (nullable NSData *)JSONDataWithError:(NSError **)error;
- (nullable instancetype)profileWithIdentifier:(NSUUID *)identifier name:(NSString *)name
    playback:(NSDictionary<NSString *, NSNumber *> *)playback error:(NSError **)error;
- (nullable instancetype)profileWithOverrides:(NSDictionary<NSString *, id> *)overrides error:(NSError **)error;
- (nullable instancetype)profileWithContentRules:(NSDictionary<NSString *, id> *)rules error:(NSError **)error;
- (YTNextContentDecision)decisionForChannel:(nullable NSString *)channel title:(nullable NSString *)title;
- (NSArray<NSNumber *> *)previewItems:(NSArray<NSDictionary<NSString *, NSString *> *> *)items;

- (instancetype)init NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
