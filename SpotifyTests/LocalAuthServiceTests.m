#import <XCTest/XCTest.h>
#import "../Spotify/Auth/Local/LocalAuthService.h"

@interface TestAuthSecretStore : NSObject <AuthSecretStore>
@property (nonatomic, copy) NSData *data;
@end

@implementation TestAuthSecretStore
- (NSData *)readWithError:(NSError **)error { return self.data; }
- (BOOL)writeData:(NSData *)data error:(NSError **)error { self.data = data; return YES; }
- (BOOL)deleteWithError:(NSError **)error { self.data = nil; return YES; }
@end

@interface LocalAuthServiceTests : XCTestCase
@property (nonatomic, strong) LocalAuthService *service;
@property (nonatomic, strong) TestAuthSecretStore *store;
@property (nonatomic, strong) NSURL *directory;
@property (nonatomic, strong) NSDate *now;
@end

@implementation LocalAuthServiceTests

static NSString *const Email = @"listener@example.test";
static NSString *const Password = @"音乐Password7";

- (void)setUp {
    [super setUp];
    self.now = [NSDate dateWithTimeIntervalSince1970:1760000000];
    self.directory = [NSFileManager.defaultManager.temporaryDirectory URLByAppendingPathComponent:NSUUID.UUID.UUIDString
                                                                                     isDirectory:YES];
    self.store = [TestAuthSecretStore new];
    self.service = [self makeService];
}

- (void)tearDown {
    [NSFileManager.defaultManager removeItemAtURL:self.directory error:nil];
    [super tearDown];
}

- (LocalAuthService *)makeService {
    __weak typeof(self) weakSelf = self;
    return [[LocalAuthService alloc] initWithProfilesURL:self.directory secretStore:self.store clock:^NSDate *{
        return weakSelf.now;
    }];
}

- (NSString *)registerAccount {
    NSDate *birthday = [[NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian] dateByAddingUnit:NSCalendarUnitYear
                                                                                                   value:-20 toDate:self.now options:0];
    NSError *error = nil;
    NSString *code = [self.service registerWithEmail:Email password:Password name:@"音乐听众" birthday:birthday error:&error];
    XCTAssertNotNil(code);
    XCTAssertNil(error);
    return code;
}

- (void)testRegistrationPersistsSaltedCredentialsAndRestoresSession {
    NSString *recovery = [self registerAccount];
    XCTAssertEqualObjects(self.service.currentProfile.name, @"音乐听众");
    XCTAssertEqualObjects([[self makeService] restoreSessionWithError:nil].email, Email);
    NSDictionary *vault = [NSPropertyListSerialization propertyListWithData:self.store.data options:0 format:nil error:nil];
    NSDictionary *account = vault[@"accounts"][[@"email:" stringByAppendingString:Email]];
    XCTAssertEqual([account[@"password"][@"salt"] length], 16U);
    XCTAssertEqual([account[@"password"][@"hash"] length], 32U);
    XCTAssertNotEqualObjects(account[@"password"][@"salt"], account[@"recovery"][@"salt"]);
    XCTAssertEqual([vault[@"session"][@"token"] length], 32U);
    XCTAssertEqual([self.store.data rangeOfData:[Password dataUsingEncoding:NSUTF8StringEncoding]
                                      options:0 range:NSMakeRange(0, self.store.data.length)].location, NSNotFound);
    XCTAssertEqual([self.store.data rangeOfData:[recovery dataUsingEncoding:NSUTF8StringEncoding]
                                      options:0 range:NSMakeRange(0, self.store.data.length)].location, NSNotFound);
}

- (void)testDuplicateEmailIsCaseInsensitive {
    [self registerAccount];
    NSError *error = nil;
    XCTAssertNil([self.service registerWithEmail:@" LISTENER@EXAMPLE.TEST " password:Password
                                           name:@"另一个账号" birthday:self.now error:&error]);
    XCTAssertEqual(error.code, AuthErrorDuplicateEmail);
}

- (void)testPasswordRules {
    NSError *error = nil;
    for (NSString *password in @[@"short7", @"abcdefghijkl", @"012345678901"]) {
        XCTAssertFalse([self.service validatePassword:password error:&error]);
        XCTAssertEqual(error.code, AuthErrorInvalidPassword);
    }
    XCTAssertTrue([self.service validatePassword:Password error:nil]);
}

- (void)testLoginRejectsWrongPasswordAndAcceptsCorrectPassword {
    [self registerAccount];
    XCTAssertTrue([self.service signOutWithError:nil]);
    NSError *error = nil;
    XCTAssertFalse([self.service signInWithEmail:Email password:@"wrong" error:&error]);
    XCTAssertEqual(error.code, AuthErrorInvalidCredentials);
    XCTAssertNil(self.service.currentProfile);
    XCTAssertTrue([self.service signInWithEmail:@"LISTENER@example.test" password:Password error:nil]);
    XCTAssertEqualObjects(self.service.currentProfile.email, Email);
}

- (void)testLockSurvivesRelaunchAndExpires {
    [self registerAccount];
    XCTAssertTrue([self.service signOutWithError:nil]);
    NSError *error = nil;
    for (NSInteger attempt = 0; attempt < 5; attempt++) {
        XCTAssertFalse([self.service signInWithEmail:Email password:@"wrong" error:&error]);
        XCTAssertEqual(error.code, attempt < 4 ? AuthErrorInvalidCredentials : AuthErrorLocked);
    }
    LocalAuthService *reopened = [self makeService];
    XCTAssertFalse([reopened signInWithEmail:Email password:Password error:&error]);
    XCTAssertEqual(error.code, AuthErrorLocked);
    self.now = [self.now dateByAddingTimeInterval:301];
    XCTAssertTrue([reopened signInWithEmail:Email password:Password error:nil]);
}

- (void)testRecoveryCodeRotatesAndResetRevokesSession {
    NSString *code = [self registerAccount];
    NSString *newPassword = @"different8pass";
    NSError *error = nil;
    XCTAssertNil([self.service resetPasswordForEmail:Email recoveryCode:@"wrong" newPassword:newPassword error:&error]);
    XCTAssertEqual(error.code, AuthErrorInvalidCredentials);
    NSString *next = [self.service resetPasswordForEmail:Email recoveryCode:code newPassword:newPassword error:nil];
    XCTAssertNotNil(next);
    XCTAssertNotEqualObjects(code, next);
    XCTAssertNil(self.service.currentProfile);
    XCTAssertNil([[self makeService] restoreSessionWithError:nil]);
    XCTAssertNil([self.service resetPasswordForEmail:Email recoveryCode:code newPassword:newPassword error:nil]);
    XCTAssertFalse([self.service signInWithEmail:Email password:Password error:nil]);
    XCTAssertTrue([self.service signInWithEmail:Email password:newPassword error:nil]);
}

- (void)testSignOutClearsSessionAndKeepsAccount {
    [self registerAccount];
    XCTAssertTrue([self.service signOutWithError:nil]);
    XCTAssertNil(self.service.currentProfile);
    XCTAssertNil([[self makeService] restoreSessionWithError:nil]);
    XCTAssertTrue([self.service signInWithEmail:Email password:Password error:nil]);
}

- (void)testPhoneCodeExpiresAndCannotBeReused {
    AuthPhoneChallenge *expired = [self.service beginPhoneSignIn:@"+86 138 0013 8000" error:nil];
    XCTAssertNotNil(expired);
    self.now = [self.now dateByAddingTimeInterval:301];
    XCTAssertFalse([self.service signInWithPhoneChallenge:expired.identifier code:expired.localCode error:nil]);
    AuthPhoneChallenge *challenge = [self.service beginPhoneSignIn:@"+8613800138000" error:nil];
    XCTAssertFalse([self.service signInWithPhoneChallenge:challenge.identifier code:@"wrong" error:nil]);
    XCTAssertTrue([self.service signInWithPhoneChallenge:challenge.identifier code:challenge.localCode error:nil]);
    XCTAssertEqualObjects(self.service.currentProfile.phone, @"+8613800138000");
    XCTAssertFalse([self.service signInWithPhoneChallenge:challenge.identifier code:challenge.localCode error:nil]);
}

- (void)testNetEaseAccountKeepsEditedProfile {
    NSURL *avatar = [NSURL URLWithString:@"https://example.test/avatar"];
    XCTAssertTrue([self.service signInWithNetEaseID:42 name:@"初次扫码" avatarURL:avatar error:nil]);
    XCTAssertEqualObjects(self.service.currentProfile.avatarURL, avatar);
    NSData *savedAvatar = [@"avatar fixture" dataUsingEncoding:NSUTF8StringEncoding];
    XCTAssertTrue([self.service updateName:@"改过的名字" avatarData:savedAvatar error:nil]);
    XCTAssertTrue([self.service signOutWithError:nil]);
    XCTAssertTrue([self.service signInWithNetEaseID:42 name:@"远端名字" avatarURL:avatar error:nil]);
    XCTAssertEqualObjects(self.service.currentProfile.name, @"改过的名字");
    XCTAssertEqualObjects(self.service.currentProfile.avatarData, savedAvatar);
}

@end
