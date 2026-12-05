#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT const NSUInteger YTNextSealedBackupOverhead;
FOUNDATION_EXPORT BOOL YTNextIsSealedBackup(NSData *document);
FOUNDATION_EXPORT BOOL YTNextBackupPasswordIsValid(NSString *password);
FOUNDATION_EXPORT NSData *_Nullable YTNextSealBackup(NSData *archive, NSString *password, NSUInteger maximumBytes);
FOUNDATION_EXPORT NSData *_Nullable YTNextUnsealBackup(NSData *document, NSString *password, NSUInteger maximumBytes);
NS_ASSUME_NONNULL_END
