#import "YTNextViewingProfile.h"

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSString *const YTNextViewingProfileStateKey;
FOUNDATION_EXPORT NSNotificationName const YTNextViewingProfileDidChangeNotification;

@interface YTNextViewingProfileStore : NSObject
@property (nonatomic, readonly, copy) NSArray<YTNextViewingProfile *> *profiles;
@property (nonatomic, readonly) YTNextViewingProfile *activeProfile;
@property (nonatomic, readonly) BOOL canModify;
@property (nonatomic, readonly) BOOL hasTemporaryProfile;
@property (nonatomic, readonly, copy) NSSet<NSUUID *> *favoriteIdentifiers;
@property (nonatomic, readonly, copy, nullable) NSDictionary<NSString *, id> *dailySchedule;

+ (instancetype)sharedStore;
- (instancetype)initWithDefaults:(NSUserDefaults *)defaults NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
- (BOOL)activateProfile:(NSUUID *)identifier;
- (BOOL)activateTemporaryProfile:(NSUUID *)identifier duration:(NSTimeInterval)seconds;
- (void)endTemporaryProfile;
- (BOOL)saveProfile:(YTNextViewingProfile *)profile;
- (BOOL)removeProfile:(NSUUID *)identifier;
- (BOOL)setFavorite:(BOOL)favorite forProfile:(NSUUID *)identifier;
- (BOOL)setDailyScheduleForProfile:(NSUUID *)identifier startMinute:(NSUInteger)start endMinute:(NSUInteger)end;
- (BOOL)clearDailySchedule;
- (YTNextViewingProfile *)activeProfileAtDate:(NSDate *)date calendar:(NSCalendar *)calendar;
- (BOOL)isBuiltIn:(NSUUID *)identifier;
@end

NS_ASSUME_NONNULL_END
