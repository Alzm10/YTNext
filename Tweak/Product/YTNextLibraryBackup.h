#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT const NSUInteger YTNextMaximumLibraryBackupBytes;

@interface YTNextLibraryBackup : NSObject
@property(nonatomic, readonly, copy) NSData *bookmarkData;
@property(nonatomic, readonly) NSUInteger bookmarkCount;
@property(nonatomic, readonly, copy) NSDictionary *organization;
+ (nullable NSData *)archiveBookmarks:(NSData *)bookmarks organization:(NSDictionary *)organization
    error:(NSError **)error;
+ (nullable instancetype)inspectData:(NSData *)data error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end
NS_ASSUME_NONNULL_END
