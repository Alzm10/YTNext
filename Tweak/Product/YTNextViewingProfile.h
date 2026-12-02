#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, YTNextContentDecision) {
    YTNextContentShow,
    YTNextContentAllowlistedChannel,
    YTNextContentBlockedChannel,
    YTNextContentOutsideAllowlist,
    YTNextContentBlockedTitle,
    YTNextContentBlockedKeyword,
};

@interface YTNextViewingProfile : NSObject
@property (nonatomic, readonly) NSUUID *identifier;
@property (nonatomic, readonly, copy) NSString *name;

+ (nullable instancetype)profileWithJSON:(NSData *)data error:(NSError **)error;
- (nullable NSData *)JSONDataWithError:(NSError **)error;
- (YTNextContentDecision)decisionForChannel:(nullable NSString *)channel title:(nullable NSString *)title;
- (NSArray<NSNumber *> *)previewItems:(NSArray<NSDictionary<NSString *, NSString *> *> *)items;

- (instancetype)init NS_UNAVAILABLE;
@end

NS_ASSUME_NONNULL_END
