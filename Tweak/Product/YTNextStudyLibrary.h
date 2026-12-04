#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface YTNextStudyLibrary : NSObject
- (instancetype)initWithFileURL:(NSURL *)url NS_DESIGNATED_INITIALIZER;
- (nullable NSArray<NSDictionary *> *)recordsWithError:(NSError **)error;
- (BOOL)saveKind:(NSString *)kind mediaID:(NSString *)mediaID title:(NSString *)title rows:(NSArray *)rows error:(NSError **)error;
- (BOOL)removeRecord:(NSString *)identifier error:(NSError **)error;
- (instancetype)init NS_UNAVAILABLE;
@end

FOUNDATION_EXPORT YTNextStudyLibrary *_Nullable YTNextLocalStudyLibrary(void);
FOUNDATION_EXPORT NSArray<NSDictionary *> *_Nullable YTNextFindStudyRecords(
    NSArray<NSDictionary *> *records, NSString *query, NSProgress *_Nullable progress);

NS_ASSUME_NONNULL_END
