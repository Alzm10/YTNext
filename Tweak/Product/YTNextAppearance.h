#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
FOUNDATION_EXPORT NSString *const YTNextAppearancePreferenceKey;
FOUNDATION_EXPORT const NSUInteger YTNextMaximumThemeBytes;
FOUNDATION_EXPORT NSDictionary<NSString *, NSString *> *YTNextDefaultAppearance(void);
FOUNDATION_EXPORT NSDictionary<NSString *, NSString *> *_Nullable YTNextValidateAppearance(id _Nullable value);
FOUNDATION_EXPORT NSData *_Nullable YTNextExportAppearance(NSDictionary<NSString *, NSString *> *appearance);
FOUNDATION_EXPORT NSDictionary<NSString *, NSString *> *_Nullable YTNextImportAppearance(NSData *_Nullable data);
NS_ASSUME_NONNULL_END
