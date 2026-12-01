#import "NCMAccountService.h"
#import "NCMCookieStore.h"
#import "../Networking/NCMAPIClient.h"
#import "../Search/SearchItem.h"

NSNotificationName const NCMAccountDidChangeNotification = @"NCMAccountDidChangeNotification";

@interface NCMProfile ()
@property (nonatomic, readwrite) int64_t userID;
@property (nonatomic, copy, readwrite) NSString *nickname;
@property (nonatomic, copy, readwrite, nullable) NSURL *avatarURL;
@end

@implementation NCMProfile
@end

static NSDictionary *AccountDictionary(id value) {
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}

static NCMProfile *ProfileFromResponse(NSDictionary *response) {
    NSDictionary *profile = AccountDictionary(response[@"profile"]);
    NSNumber *identifier = profile[@"userId"];
    NSString *nickname = profile[@"nickname"];
    if (![identifier isKindOfClass:NSNumber.class] || identifier.longLongValue <= 0 ||
        ![nickname isKindOfClass:NSString.class] || !nickname.length) return nil;

    NCMProfile *result = [NCMProfile new];
    result.userID = identifier.longLongValue;
    result.nickname = nickname;
    NSString *avatar = profile[@"avatarUrl"];
    if ([avatar isKindOfClass:NSString.class] && avatar.length) {
        result.avatarURL = SearchArtworkURL([NSURL URLWithString:avatar]);
    }
    return result;
}

static NSError *AccountError(NSString *message) {
    return [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
                           userInfo:@{NSLocalizedDescriptionKey: message}];
}

@interface NCMAccountService ()
@property (nonatomic, strong) NCMCookieStore *store;
@property (nonatomic, strong, readwrite, nullable) NCMProfile *profile;
@property (nonatomic, copy, readwrite, nullable) NSString *statusMessage;
@property (nonatomic, readwrite, getter=isCheckingSession) BOOL checkingSession;
@property (nonatomic, readwrite) BOOL canRetrySession;
@property (nonatomic) NSUInteger sessionRevision;
@end

@implementation NCMAccountService

+ (NCMAccountService *)sharedService {
    static NCMAccountService *service;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        service = [NCMAccountService new];
        service.store = [[NCMCookieStore alloc] initWithService:@"com.fanyli.spotify.ncm"];
    });
    return service;
}

- (void)publishChange {
    [NSNotificationCenter.defaultCenter postNotificationName:NCMAccountDidChangeNotification object:self];
}

- (void)restoreSessionForUserID:(int64_t)userID {
    if (self.checkingSession || self.profile) return;

    NSError *readError = nil;
    NSString *cookie = [self.store loadCookieWithError:&readError];
    if (!cookie.length) {
        if (readError) {
            self.statusMessage = readError.localizedDescription;
            self.canRetrySession = YES;
            [self publishChange];
        }
        return;
    }

    self.checkingSession = YES;
    self.statusMessage = @"正在校验登录状态…";
    self.canRetrySession = NO;
    NSUInteger revision = ++self.sessionRevision;
    [self publishChange];
    [self validateCookie:cookie completion:^(NCMProfile *profile, BOOL expired, NSError *error) {
        if (revision != self.sessionRevision) return;
        self.checkingSession = NO;
        if (expired || (profile && profile.userID != userID)) {
            NSError *deleteError = nil;
            [self.store deleteCookieWithError:&deleteError];
            self.statusMessage = deleteError.localizedDescription ?: @"登录已过期，请重新扫码登录";
            self.canRetrySession = deleteError != nil;
        } else {
            self.profile = profile;
            NCMAPIClient.sharedClient.sessionCookie = profile ? cookie : nil;
            self.statusMessage = error ? @"无法校验登录状态，请重试" : nil;
            self.canRetrySession = error != nil;
        }
        [self publishChange];
    }];
}

- (void)finishLoginWithCookie:(NSString *)cookie expectedUserID:(int64_t)userID completion:(void (^)(NSError *))completion {
    if (self.checkingSession) {
        completion(AccountError(@"正在校验登录状态，请稍后重试"));
        return;
    }
    self.checkingSession = YES;
    NSUInteger revision = ++self.sessionRevision;
    [self validateCookie:cookie completion:^(NCMProfile *profile, BOOL expired, NSError *error) {
        if (revision != self.sessionRevision) {
            completion(AccountError(@"登录已取消，请重新扫码"));
            return;
        }
        self.checkingSession = NO;
        NSError *loginError = error;
        if (expired) loginError = AccountError(@"登录授权已失效，请重新扫码");
        if (profile && userID && profile.userID != userID) loginError = AccountError(@"请使用当前账号对应的网易云账号扫码");
        if (profile && !loginError && [self.store saveCookie:cookie error:&loginError]) {
            NCMAPIClient.sharedClient.sessionCookie = cookie;
            self.profile = profile;
            self.statusMessage = nil;
            self.canRetrySession = NO;
        }
        [self publishChange];
        completion(loginError);
    }];
}

- (void)validateCookie:(NSString *)cookie completion:(void (^)(NCMProfile *, BOOL, NSError *))completion {
    NCMAPIClient *client = NCMAPIClient.sharedClient;
    [client requestLoginPath:@"login/status" parameters:nil cookie:cookie acceptedCodes:[NSSet setWithObject:@200]
        completion:^(NSDictionary *response, NSError *error) {
        NSInteger code = [error.userInfo[NCMAPIResponseCodeKey] integerValue];
        if (error) {
            completion(nil, code == 301 || code == 401, error);
            return;
        }
        NSDictionary *data = AccountDictionary(response[@"data"]);
        NCMProfile *profile = ProfileFromResponse(data);
        if (profile) {
            completion(profile, NO, nil);
            return;
        }
        if (data && data[@"account"] == NSNull.null && data[@"profile"] == NSNull.null) {
            completion(nil, YES, nil);
            return;
        }
        [client requestLoginPath:@"user/account" parameters:nil cookie:cookie acceptedCodes:[NSSet setWithObject:@200]
            completion:^(NSDictionary *account, NSError *accountError) {
            NCMProfile *fallback = ProfileFromResponse(account);
            NSInteger accountCode = [accountError.userInfo[NCMAPIResponseCodeKey] integerValue];
            BOOL expired = (account[@"account"] == NSNull.null && account[@"profile"] == NSNull.null) ||
                           accountCode == 301 || accountCode == 401;
            completion(fallback, expired, fallback || expired ? nil :
                (accountError ?: AccountError(@"网易云返回的账号资料无效")));
        }];
    }];
}

- (BOOL)signOutWithError:(NSError **)error {
    if (![self.store deleteCookieWithError:error]) return NO;
    self.sessionRevision++;
    self.checkingSession = NO;
    NCMAPIClient.sharedClient.sessionCookie = nil;
    self.profile = nil;
    self.statusMessage = nil;
    self.canRetrySession = NO;
    [self publishChange];
    return YES;
}

@end
