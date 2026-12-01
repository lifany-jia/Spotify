#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSErrorDomain const AuthErrorDomain;

typedef NS_ERROR_ENUM(AuthErrorDomain, AuthErrorCode) {
    AuthErrorInvalidEmail = 1,
    AuthErrorDuplicateEmail,
    AuthErrorInvalidPassword,
    AuthErrorInvalidProfile,
    AuthErrorInvalidCredentials,
    AuthErrorLocked,
    AuthErrorInvalidPhone,
    AuthErrorInvalidCode,
    AuthErrorStorage,
};

typedef NS_ENUM(NSInteger, AuthProvider) {
    AuthProviderEmail,
    AuthProviderPhone,
    AuthProviderNetEase,
};

@interface AuthProfile : NSObject
@property (nonatomic, copy, readonly) NSString *name;
@property (nonatomic, copy, readonly, nullable) NSString *email;
@property (nonatomic, copy, readonly, nullable) NSString *phone;
@property (nonatomic, copy, readonly, nullable) NSDate *birthday;
@property (nonatomic, copy, readonly, nullable) NSData *avatarData;
@property (nonatomic, copy, readonly, nullable) NSURL *avatarURL;
@property (nonatomic, readonly) AuthProvider provider;
@property (nonatomic, readonly) int64_t netEaseUserID;
@end

@interface AuthPhoneChallenge : NSObject
@property (nonatomic, copy, readonly) NSString *identifier;
@property (nonatomic, copy, readonly, nullable) NSString *localCode;
@end

// Run credential operations off the main thread. UI consumes profile values on the main thread.
@protocol AuthService <NSObject>
@property (nonatomic, strong, readonly, nullable) AuthProfile *currentProfile;
- (BOOL)validateEmailForRegistration:(NSString *)email error:(NSError **)error;
- (BOOL)validatePassword:(NSString *)password error:(NSError **)error;
- (nullable NSString *)registerWithEmail:(NSString *)email password:(NSString *)password
                                   name:(NSString *)name birthday:(NSDate *)birthday error:(NSError **)error;
- (BOOL)signInWithEmail:(NSString *)email password:(NSString *)password error:(NSError **)error;
- (nullable NSString *)resetPasswordForEmail:(NSString *)email recoveryCode:(NSString *)recoveryCode
                                 newPassword:(NSString *)newPassword error:(NSError **)error;
- (nullable AuthPhoneChallenge *)beginPhoneSignIn:(NSString *)phone error:(NSError **)error;
- (BOOL)signInWithPhoneChallenge:(NSString *)identifier code:(NSString *)code error:(NSError **)error;
- (BOOL)signInWithNetEaseID:(int64_t)userID name:(NSString *)name avatarURL:(nullable NSURL *)avatarURL
                      error:(NSError **)error;
- (BOOL)updateName:(NSString *)name avatarData:(nullable NSData *)avatarData error:(NSError **)error;
- (BOOL)signOutWithError:(NSError **)error;
@end

NS_ASSUME_NONNULL_END
