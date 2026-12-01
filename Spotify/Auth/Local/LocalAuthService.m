#import "LocalAuthService.h"
#import "AuthCredential.h"

NSErrorDomain const AuthErrorDomain = @"com.fanyli.spotify.auth";
static const NSInteger MaximumAttempts = 5;
static const NSTimeInterval LockDuration = 5 * 60;

static BOOL Fail(NSError **error, AuthErrorCode code, NSString *message) {
    if (error) *error = [NSError errorWithDomain:AuthErrorDomain code:code
                                        userInfo:@{NSLocalizedDescriptionKey: message}];
    return NO;
}

static NSString *Trim(NSString *value) {
    return [value stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
}

static BOOL Matches(NSString *value, NSString *pattern) {
    return value.length && [value rangeOfString:pattern options:NSRegularExpressionSearch].location != NSNotFound;
}

@interface AuthProfile ()
- (instancetype)initWithValues:(NSDictionary *)values;
@end

@implementation AuthProfile

- (instancetype)initWithValues:(NSDictionary *)values {
    self = [super init];
    if (self) {
        _name = [values[@"name"] copy];
        _email = [values[@"email"] copy];
        _phone = [values[@"phone"] copy];
        _birthday = [values[@"birthday"] copy];
        _avatarData = [values[@"avatarData"] copy];
        NSString *avatar = values[@"avatarURL"];
        _avatarURL = avatar.length ? [NSURL URLWithString:avatar] : nil;
        _provider = [values[@"provider"] integerValue];
        _netEaseUserID = [values[@"netEaseUserID"] longLongValue];
    }
    return self;
}

@end

@interface AuthPhoneChallenge ()
@property (nonatomic, copy, readwrite) NSString *identifier;
@property (nonatomic, copy, readwrite, nullable) NSString *localCode;
@end
@implementation AuthPhoneChallenge
@end

@interface LocalAuthService ()
@property (nonatomic, strong) NSURL *profilesURL;
@property (nonatomic, strong) id<AuthSecretStore> secretStore;
@property (nonatomic, copy) NSDate *(^clock)(void);
@property (nonatomic, strong, readwrite, nullable) AuthProfile *currentProfile;
@property (nonatomic, strong) AuthPhoneChallenge *challenge;
@property (nonatomic, copy) NSString *challengePhone;
@property (nonatomic, strong) NSDate *challengeExpiry;
@property (nonatomic) NSInteger challengeAttempts;
@end

@implementation LocalAuthService

@synthesize currentProfile = _currentProfile;

- (instancetype)initWithProfilesURL:(NSURL *)profilesURL secretStore:(id<AuthSecretStore>)store
                              clock:(NSDate *(^)(void))clock {
    self = [super init];
    if (self) {
        _profilesURL = profilesURL;
        _secretStore = store;
        _clock = [clock copy];
    }
    return self;
}

- (NSMutableDictionary *)loadVault:(NSError **)error {
    NSError *readError = nil;
    NSData *data = [self.secretStore readWithError:&readError];
    if (readError) {
        if (error) *error = readError;
        return nil;
    }
    if (!data) return [@{@"accounts": [NSMutableDictionary new]} mutableCopy];
    id vault = [NSPropertyListSerialization propertyListWithData:data options:NSPropertyListMutableContainers
                                                          format:nil error:error];
    if (![vault isKindOfClass:NSMutableDictionary.class] ||
        ![vault[@"accounts"] isKindOfClass:NSMutableDictionary.class]) {
        Fail(error, AuthErrorStorage, @"本机登录凭据无法读取");
        return nil;
    }
    return vault;
}

- (BOOL)saveVault:(NSDictionary *)vault error:(NSError **)error {
    NSData *data = [NSPropertyListSerialization dataWithPropertyList:vault format:NSPropertyListBinaryFormat_v1_0
                                                             options:0 error:error];
    return data && [self.secretStore writeData:data error:error];
}

- (NSURL *)profileURL:(NSString *)identifier {
    return [self.profilesURL URLByAppendingPathComponent:[identifier stringByAppendingPathExtension:@"plist"]];
}

- (NSDictionary *)loadProfile:(NSString *)identifier error:(NSError **)error {
    return [NSDictionary dictionaryWithContentsOfURL:[self profileURL:identifier] error:error];
}

- (BOOL)saveProfile:(NSDictionary *)values identifier:(NSString *)identifier error:(NSError **)error {
    NSFileManager *files = NSFileManager.defaultManager;
    return [files createDirectoryAtURL:self.profilesURL withIntermediateDirectories:YES attributes:nil error:error] &&
        [values writeToURL:[self profileURL:identifier] error:error];
}

- (AuthProfile *)restoreSessionWithError:(NSError **)error {
    NSDictionary *vault = [self loadVault:error];
    NSDictionary *session = vault[@"session"];
    NSString *identifier = session[@"account"];
    if (identifier.length && [session[@"token"] length]) {
        NSDictionary *values = [self loadProfile:identifier error:error];
        if (values) self.currentProfile = [[AuthProfile alloc] initWithValues:values];
    }
    return self.currentProfile;
}

- (BOOL)validateEmailForRegistration:(NSString *)email error:(NSError **)error {
    NSString *normalized = Trim(email).lowercaseString;
    if (normalized.length > 254 || !Matches(normalized, @"^[^\\s@]+@[^\\s@.]+(?:\\.[^\\s@.]+)+$")) {
        return Fail(error, AuthErrorInvalidEmail, @"请输入有效的电子邮件地址");
    }
    NSDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    if (vault[@"accounts"][[@"email:" stringByAppendingString:normalized]]) {
        return Fail(error, AuthErrorDuplicateEmail, @"该电子邮件已注册，可以直接登录");
    }
    return YES;
}

- (BOOL)validatePassword:(NSString *)password error:(NSError **)error {
    NSCharacterSet *characters = NSCharacterSet.letterCharacterSet;
    NSMutableCharacterSet *other = [NSCharacterSet.decimalDigitCharacterSet mutableCopy];
    [other formUnionWithCharacterSet:NSCharacterSet.punctuationCharacterSet];
    [other formUnionWithCharacterSet:NSCharacterSet.symbolCharacterSet];
    __block NSUInteger length = 0;
    [password enumerateSubstringsInRange:NSMakeRange(0, password.length)
                                 options:NSStringEnumerationByComposedCharacterSequences | NSStringEnumerationSubstringNotRequired
                              usingBlock:^(NSString *substring, NSRange substringRange, NSRange enclosingRange, BOOL *stop) {
        length++;
    }];
    if (length < 10 || [password lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 512 ||
        [password rangeOfCharacterFromSet:characters].location == NSNotFound ||
        [password rangeOfCharacterFromSet:other].location == NSNotFound) {
        return Fail(error, AuthErrorInvalidPassword, @"密码须至少 10 个字符，并包含字母和数字或符号（最多 512 字节）");
    }
    return YES;
}

- (BOOL)validateName:(NSString *)name error:(NSError **)error {
    return (name.length > 0 && name.length <= 80) ||
        Fail(error, AuthErrorInvalidProfile, @"请输入 1 到 80 个字符的显示名称");
}

- (NSString *)registerWithEmail:(NSString *)email password:(NSString *)password
                           name:(NSString *)name birthday:(NSDate *)birthday error:(NSError **)error {
    if (![self validateEmailForRegistration:email error:error] || ![self validatePassword:password error:error]) return nil;
    name = Trim(name);
    if (![self validateName:name error:error]) return nil;
    NSCalendar *calendar = [[NSCalendar alloc] initWithCalendarIdentifier:NSCalendarIdentifierGregorian];
    NSDate *cutoff = [calendar dateByAddingUnit:NSCalendarUnitYear value:-13 toDate:self.clock() options:0];
    if (!birthday || [birthday compare:cutoff] == NSOrderedDescending) {
        Fail(error, AuthErrorInvalidProfile, @"请填写生日，注册年龄须满 13 岁");
        return nil;
    }
    NSMutableDictionary *vault = [self loadVault:error];
    if (!vault) return nil;
    NSString *normalized = Trim(email).lowercaseString;
    NSString *key = [@"email:" stringByAppendingString:normalized];
    if (vault[@"accounts"][key]) {
        Fail(error, AuthErrorDuplicateEmail, @"该电子邮件已注册，可以直接登录");
        return nil;
    }
    NSString *recoveryCode = [AuthRandomData(18) base64EncodedStringWithOptions:0];
    NSDictionary *passwordCredential = AuthMakeCredential(password);
    NSDictionary *recoveryCredential = recoveryCode ? AuthMakeCredential(recoveryCode) : nil;
    if (!passwordCredential || !recoveryCredential) {
        Fail(error, AuthErrorStorage, @"无法创建登录凭据，请重试");
        return nil;
    }
    NSDictionary *profile = @{@"name": name, @"email": normalized, @"birthday": birthday, @"provider": @(AuthProviderEmail)};
    NSDictionary *credentials = @{@"password": passwordCredential, @"recovery": recoveryCredential};
    return [self createAccount:key profile:profile credentials:credentials vault:vault error:error] ? recoveryCode : nil;
}

- (BOOL)signInWithEmail:(NSString *)email password:(NSString *)password error:(NSError **)error {
    return [self authenticateEmail:email secret:password credentialKey:@"password" newPassword:nil
                      recoveryCode:nil error:error];
}

- (NSString *)resetPasswordForEmail:(NSString *)email recoveryCode:(NSString *)recoveryCode
                         newPassword:(NSString *)newPassword error:(NSError **)error {
    if (![self validatePassword:newPassword error:error]) return nil;
    NSString *nextRecoveryCode = nil;
    if (![self authenticateEmail:email secret:Trim(recoveryCode) credentialKey:@"recovery"
                      newPassword:newPassword recoveryCode:&nextRecoveryCode error:error]) return nil;
    return nextRecoveryCode;
}

- (BOOL)authenticateEmail:(NSString *)email secret:(NSString *)secret credentialKey:(NSString *)credentialKey
              newPassword:(NSString *)newPassword recoveryCode:(NSString **)recoveryCode error:(NSError **)error {
    NSMutableDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    NSMutableDictionary *accounts = vault[@"accounts"];
    NSString *key = [@"email:" stringByAppendingString:Trim(email).lowercaseString];
    NSMutableDictionary *record = [accounts[key] mutableCopy];
    NSString *invalidMessage = newPassword ? @"电子邮件或恢复码不正确" : @"电子邮件或密码不正确";
    if (!record) return Fail(error, AuthErrorInvalidCredentials, invalidMessage);

    NSString *attemptsKey = [credentialKey stringByAppendingString:@"Attempts"];
    NSString *untilKey = [credentialKey stringByAppendingString:@"LockedUntil"];
    NSDate *now = self.clock();
    NSDate *until = record[untilKey];
    if (until && [until compare:now] == NSOrderedDescending) {
        return Fail(error, AuthErrorLocked, @"尝试次数过多，请在 5 分钟后再试");
    }
    if (!AuthMatchesCredential(secret, record[credentialKey])) {
        NSInteger attempts = until ? 1 : [record[attemptsKey] integerValue] + 1;
        BOOL locked = attempts >= MaximumAttempts;
        record[attemptsKey] = @(attempts);
        record[untilKey] = locked ? [now dateByAddingTimeInterval:LockDuration] : nil;
        accounts[key] = record;
        if (![self saveVault:vault error:error]) return NO;
        return Fail(error, locked ? AuthErrorLocked : AuthErrorInvalidCredentials,
                    locked ? @"尝试次数过多，请在 5 分钟后再试" : invalidMessage);
    }

    [record removeObjectForKey:attemptsKey];
    [record removeObjectForKey:untilKey];
    accounts[key] = record;
    if (newPassword) {
        NSString *nextRecoveryCode = [AuthRandomData(18) base64EncodedStringWithOptions:0];
        NSDictionary *nextPassword = AuthMakeCredential(newPassword);
        NSDictionary *nextRecovery = nextRecoveryCode ? AuthMakeCredential(nextRecoveryCode) : nil;
        if (!nextPassword || !nextRecovery) return Fail(error, AuthErrorStorage, @"无法重置密码，请重试");
        record[@"password"] = nextPassword;
        record[@"recovery"] = nextRecovery;
        [record removeObjectForKey:@"passwordAttempts"];
        [record removeObjectForKey:@"passwordLockedUntil"];
        BOOL invalidatesSession = [vault[@"session"][@"account"] isEqual:record[@"identifier"]];
        if (invalidatesSession) [vault removeObjectForKey:@"session"];
        if (![self saveVault:vault error:error]) return NO;
        if (invalidatesSession) self.currentProfile = nil;
        if (recoveryCode) *recoveryCode = nextRecoveryCode;
        return YES;
    }
    return [self activateRecord:record profile:nil vault:vault error:error];
}

- (AuthPhoneChallenge *)beginPhoneSignIn:(NSString *)phone error:(NSError **)error {
    NSCharacterSet *separators = [NSCharacterSet characterSetWithCharactersInString:@" -()"];
    NSString *normalized = [[Trim(phone) componentsSeparatedByCharactersInSet:separators] componentsJoinedByString:@""];
    if (!Matches(normalized, @"^\\+[1-9][0-9]{7,14}$")) {
        Fail(error, AuthErrorInvalidPhone, @"请输入带国家或地区代码的手机号，例如 +8613800138000");
        return nil;
    }
    AuthPhoneChallenge *challenge = [AuthPhoneChallenge new];
    challenge.identifier = NSUUID.UUID.UUIDString;
    challenge.localCode = [NSString stringWithFormat:@"%06u", arc4random_uniform(1000000)];
    self.challenge = challenge;
    self.challengePhone = normalized;
    self.challengeExpiry = [self.clock() dateByAddingTimeInterval:5 * 60];
    self.challengeAttempts = 0;
    return challenge;
}

- (BOOL)signInWithPhoneChallenge:(NSString *)identifier code:(NSString *)code error:(NSError **)error {
    if (![self.challenge.identifier isEqual:identifier] || [self.challengeExpiry compare:self.clock()] != NSOrderedDescending ||
        self.challengeAttempts >= MaximumAttempts) {
        return Fail(error, AuthErrorInvalidCode, @"验证码已失效，请重新获取");
    }
    if (![self.challenge.localCode isEqual:Trim(code)]) {
        self.challengeAttempts++;
        return Fail(error, AuthErrorInvalidCode, self.challengeAttempts >= MaximumAttempts
                    ? @"验证码已失效，请重新获取" : @"验证码不正确");
    }
    NSMutableDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    NSString *key = [@"phone:" stringByAppendingString:self.challengePhone];
    NSDictionary *record = vault[@"accounts"][key];
    NSDictionary *profile = @{@"name": @"听众", @"phone": self.challengePhone, @"provider": @(AuthProviderPhone)};
    BOOL signedIn = record ? [self activateRecord:record profile:nil vault:vault error:error] :
        [self createAccount:key profile:profile credentials:@{} vault:vault error:error];
    if (signedIn) self.challenge = nil;
    return signedIn;
}

- (BOOL)signInWithNetEaseID:(int64_t)userID name:(NSString *)name avatarURL:(NSURL *)avatarURL error:(NSError **)error {
    if (userID <= 0 || !Trim(name).length) return Fail(error, AuthErrorInvalidProfile, @"网易云账号资料不完整");
    NSMutableDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    NSString *key = [NSString stringWithFormat:@"netease:%lld", (long long)userID];
    NSDictionary *record = vault[@"accounts"][key];
    if (record) return [self activateRecord:record profile:nil vault:vault error:error];
    NSMutableDictionary *profile = [@{@"name": Trim(name), @"provider": @(AuthProviderNetEase),
                                      @"netEaseUserID": @(userID)} mutableCopy];
    profile[@"avatarURL"] = avatarURL.absoluteString;
    return [self createAccount:key profile:profile credentials:@{} vault:vault error:error];
}

- (BOOL)createAccount:(NSString *)key profile:(NSDictionary *)profile credentials:(NSDictionary *)credentials
                 vault:(NSMutableDictionary *)vault error:(NSError **)error {
    NSString *identifier = NSUUID.UUID.UUIDString;
    NSMutableDictionary *record = [credentials mutableCopy];
    record[@"identifier"] = identifier;
    vault[@"accounts"][key] = record;
    if (![self saveProfile:profile identifier:identifier error:error]) return NO;
    if ([self activateRecord:record profile:profile vault:vault error:error]) return YES;
    [NSFileManager.defaultManager removeItemAtURL:[self profileURL:identifier] error:nil];
    return NO;
}

- (BOOL)activateRecord:(NSDictionary *)record profile:(NSDictionary *)profile
                 vault:(NSMutableDictionary *)vault error:(NSError **)error {
    NSString *identifier = record[@"identifier"];
    NSDictionary *values = profile ?: [self loadProfile:identifier error:error];
    if (!values) return NO;
    NSData *token = AuthRandomData(32);
    if (!token) return Fail(error, AuthErrorStorage, @"无法创建登录会话，请重试");
    vault[@"session"] = @{@"account": identifier, @"token": token};
    if (![self saveVault:vault error:error]) return NO;
    self.currentProfile = [[AuthProfile alloc] initWithValues:values];
    return YES;
}

- (BOOL)updateName:(NSString *)name avatarData:(NSData *)avatarData error:(NSError **)error {
    name = Trim(name);
    if (![self validateName:name error:error]) return NO;
    if (avatarData.length > 2 * 1024 * 1024) return Fail(error, AuthErrorInvalidProfile, @"头像文件过大");
    NSDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    NSString *identifier = vault[@"session"][@"account"];
    if (!identifier) return Fail(error, AuthErrorInvalidCredentials, @"请重新登录后修改资料");
    NSMutableDictionary *values = [[self loadProfile:identifier error:error] mutableCopy];
    if (!values) return NO;
    values[@"name"] = name;
    values[@"avatarData"] = avatarData;
    if (![self saveProfile:values identifier:identifier error:error]) return NO;
    self.currentProfile = [[AuthProfile alloc] initWithValues:values];
    return YES;
}

- (BOOL)signOutWithError:(NSError **)error {
    NSMutableDictionary *vault = [self loadVault:error];
    if (!vault) return NO;
    [vault removeObjectForKey:@"session"];
    if (![self saveVault:vault error:error]) return NO;
    self.currentProfile = nil;
    self.challenge = nil;
    return YES;
}

#if DEBUG
- (BOOL)clearLocalAccountsWithError:(NSError **)error {
    if (![self.secretStore deleteWithError:error]) return NO;
    self.currentProfile = nil;
    self.challenge = nil;
    NSFileManager *files = NSFileManager.defaultManager;
    if (![files fileExistsAtPath:self.profilesURL.path]) return YES;
    return [files removeItemAtURL:self.profilesURL error:error];
}
#endif

@end
