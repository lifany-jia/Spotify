#import "../AuthService.h"
#import "AuthSecretStore.h"

NS_ASSUME_NONNULL_BEGIN

@interface LocalAuthService : NSObject <AuthService>
- (instancetype)initWithProfilesURL:(NSURL *)profilesURL secretStore:(id<AuthSecretStore>)store
                              clock:(NSDate *(^)(void))clock;
- (nullable AuthProfile *)restoreSessionWithError:(NSError **)error;
#if DEBUG
- (BOOL)clearLocalAccountsWithError:(NSError **)error;
#endif
@end

NS_ASSUME_NONNULL_END
