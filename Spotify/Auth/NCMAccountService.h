#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const NCMAccountDidChangeNotification;

@interface NCMProfile : NSObject
@property (nonatomic, readonly) int64_t userID;
@property (nonatomic, copy, readonly) NSString *nickname;
@property (nonatomic, copy, readonly, nullable) NSURL *avatarURL;
@end

@interface NCMAccountService : NSObject
@property (class, nonatomic, readonly) NCMAccountService *sharedService;
@property (nonatomic, strong, readonly, nullable) NCMProfile *profile;
@property (nonatomic, copy, readonly, nullable) NSString *statusMessage;
@property (nonatomic, readonly, getter=isCheckingSession) BOOL checkingSession;
@property (nonatomic, readonly) BOOL canRetrySession;

- (void)restoreSessionForUserID:(int64_t)userID;
- (void)finishLoginWithCookie:(NSString *)cookie expectedUserID:(int64_t)userID
                  completion:(void (^)(NSError * _Nullable error))completion;
- (BOOL)signOutWithError:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
