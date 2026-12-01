#import <XCTest/XCTest.h>

@interface AuthUITests : XCTestCase
@end

@implementation AuthUITests

- (void)attachScreenshot:(NSString *)name app:(XCUIApplication *)app {
    XCTAttachment *attachment = [XCTAttachment attachmentWithScreenshot:app.screenshot];
    attachment.name = name;
    attachment.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:attachment];
}

- (void)fill:(XCUIElement *)field value:(NSString *)value {
    XCTAssertTrue([field waitForExistenceWithTimeout:8]);
    [field tap];
    [field typeText:value];
}

- (void)continueWithApp:(XCUIApplication *)app {
    XCUIElement *submit = app.buttons[@"auth.submit"];
    XCTAssertTrue([submit waitForExistenceWithTimeout:8]);
    [submit tap];
}

- (void)openLibraryWithApp:(XCUIApplication *)app {
    XCUIElement *library = app.tabBars.buttons[@"音乐库"];
    XCTAssertTrue([library waitForExistenceWithTimeout:12]);
    [library tap];
}

- (void)selectAccountAction:(NSString *)action app:(XCUIApplication *)app {
    XCUIElement *account = app.navigationBars.buttons[@"账号菜单"];
    XCTAssertTrue([account waitForExistenceWithTimeout:8]);
    [account tap];
    XCUIElement *item = app.buttons[action];
    XCTAssertTrue([item waitForExistenceWithTimeout:8]);
    [item tap];
}

- (void)testRegisterRestoreSignOutAndLogIn {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"--auth-ui-test", @"--reset-local-auth", @"-FakeSearch"];
    [app launch];
    XCUIElement *registerButton = app.buttons[@"免费注册"];
    XCTAssertTrue([registerButton waitForExistenceWithTimeout:10]);
    [registerButton tap];
    XCTAssertTrue([app.staticTexts[@"你的电子邮件是什么？"] waitForExistenceWithTimeout:8]);
    [self attachScreenshot:@"auth-registration" app:app];
    [self fill:app.textFields[@"auth.email"] value:@"listener@example.test"];
    [self continueWithApp:app];
    [self fill:app.secureTextFields[@"auth.newPassword"] value:@"SamplePass42!"];
    [self continueWithApp:app];
    [self fill:app.textFields[@"auth.name"] value:@"Listener"];
    [self continueWithApp:app];
    XCUIElement *recovery = app.alerts[@"保存恢复码"];
    XCTAssertTrue([recovery waitForExistenceWithTimeout:12]);
    [recovery.buttons[@"继续"] tap];
    [self openLibraryWithApp:app];
    [self selectAccountAction:@"个人资料" app:app];
    XCUIElement *name = app.textFields[@"profile.name"];
    XCTAssertTrue([name waitForExistenceWithTimeout:8]);
    XCTAssertEqualObjects(name.value, @"Listener");
    [self attachScreenshot:@"auth-profile" app:app];

    [app terminate];
    app.launchArguments = @[@"--auth-ui-test", @"-FakeSearch"];
    [app launch];
    [self openLibraryWithApp:app];
    [self selectAccountAction:@"退出登录" app:app];
    XCUIElement *login = app.buttons[@"登录"];
    XCTAssertTrue([login waitForExistenceWithTimeout:8]);
    [login tap];
    XCTAssertTrue([app.textFields[@"auth.email"] waitForExistenceWithTimeout:8]);
    [self attachScreenshot:@"auth-login" app:app];
    [self fill:app.textFields[@"auth.email"] value:@"listener@example.test"];
    [self fill:app.secureTextFields[@"auth.password"] value:@"SamplePass42!"];
    [self continueWithApp:app];
    [self openLibraryWithApp:app];
}

- (void)testQuickTestLoginOpensLibraryAndCanSignOut {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"--auth-ui-test", @"--reset-local-auth", @"-FakeSearch"];
    [app launch];

    XCUIElement *quickLogin = app.buttons[@"welcome.quickTestLogin"];
    XCTAssertTrue([quickLogin waitForExistenceWithTimeout:10]);
    [quickLogin tap];
    [self openLibraryWithApp:app];
    XCTAssertTrue([app.staticTexts[@"听众"] waitForExistenceWithTimeout:8]);
    [self selectAccountAction:@"退出登录" app:app];
    XCTAssertTrue([quickLogin waitForExistenceWithTimeout:8]);
}

@end
