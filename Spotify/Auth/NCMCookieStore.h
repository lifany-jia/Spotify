#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface NCMCookieStore : NSObject
- (instancetype)initWithService:(NSString *)service;
- (nullable NSString *)loadCookieWithError:(NSError **)error;
- (BOOL)saveCookie:(NSString *)cookie error:(NSError **)error;
- (BOOL)deleteCookieWithError:(NSError **)error;
+ (nullable NSString *)requestCookieFromLoginResponse:(id)value;
@end

NS_ASSUME_NONNULL_END
