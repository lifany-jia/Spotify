#import "SceneDelegate.h"
#import "Auth/Forms/AuthFormViewController.h"
#import "Auth/Local/LocalAuthService.h"
#import "Auth/NCMAccountService.h"
#import "Auth/NCMQRLoginViewController.h"
#import "Tabs/RootViewController.h"
#import "Theme/SpotifyTheme.h"
#import "Welcome/WelcomeViewController.h"

@interface SceneDelegate ()
@property (nonatomic, strong) id<AuthService> authService;
@end

@implementation SceneDelegate

- (void)scene:(UIScene *)scene willConnectToSession:(UISceneSession *)session options:(UISceneConnectionOptions *)connectionOptions {
    if (![scene isKindOfClass:UIWindowScene.class]) return;
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                          inDomains:NSUserDomainMask].firstObject;
    NSURL *profiles = [support URLByAppendingPathComponent:@"LocalProfiles" isDirectory:YES];
    NSString *keychainService = @"com.fanyli.spotify.local-auth";
#if DEBUG
    NSArray<NSString *> *arguments = NSProcessInfo.processInfo.arguments;
    BOOL fixtureSession = [arguments containsObject:@"--ui-test-session"];
    BOOL authUITest = [arguments containsObject:@"--auth-ui-test"];
    if (fixtureSession || authUITest) {
        NSString *suffix = fixtureSession ? @"fixture" : @"auth-ui";
        profiles = [profiles URLByAppendingPathExtension:suffix];
        keychainService = [keychainService stringByAppendingFormat:@".%@", suffix];
    }
#endif
    AuthKeychainStore *store = [[AuthKeychainStore alloc] initWithService:keychainService];
    LocalAuthService *service = [[LocalAuthService alloc] initWithProfilesURL:profiles secretStore:store
                                                                      clock:^NSDate *{ return NSDate.date; }];
    self.authService = service;
    [NSUserDefaults.standardUserDefaults removeObjectForKey:@"hasSeenWelcome"];
    NSError *error = nil;
#if DEBUG
    if ([arguments containsObject:@"--reset-local-auth"] || fixtureSession) {
        if (authUITest || fixtureSession || [NCMAccountService.sharedService signOutWithError:&error]) {
            [service clearLocalAccountsWithError:&error];
        }
    }
    if (fixtureSession && !error) {
        [self signInWithTestPhoneUsingService:service error:&error];
    }
#endif
    AuthProfile *profile = error ? nil : [service restoreSessionWithError:&error];
    self.window = [[UIWindow alloc] initWithWindowScene:(UIWindowScene *)scene];
    self.window.backgroundColor = SpotifyTheme.backgroundColor;
    self.window.rootViewController = profile ? [self makeMainControllerWithAuthService:self.authService] : [self makeWelcomeController];
    [self.window makeKeyAndVisible];
    if (error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self showMessage:error.localizedDescription title:@"无法恢复登录"];
        });
    }
}

- (UIViewController *)makeWelcomeController {
    WelcomeViewController *welcome = [WelcomeViewController new];
    __weak typeof(self) weakSelf = self;
    welcome.onSelectAction = ^(WelcomeAction action) {
        [weakSelf openWelcomeAction:action];
    };
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:welcome];
    navigation.navigationBar.tintColor = SpotifyTheme.textColor;
    return navigation;
}

- (void)openWelcomeAction:(WelcomeAction)action {
    UINavigationController *navigation = (UINavigationController *)self.window.rootViewController;
    if (navigation.viewControllers.count != 1) return;
#if DEBUG
    if (action == WelcomeActionQuickTestLogin) {
        [self quickTestLogin];
        return;
    }
#endif
    if (action == WelcomeActionApple) {
        [self showMessage:@"暂未开放" title:@"使用 Apple 继续"];
        return;
    }
    __weak typeof(self) weakSelf = self;
    if (action == WelcomeActionNetEase) {
        NCMQRLoginViewController *qr = [NCMQRLoginViewController new];
        qr.onAuthorized = ^NSError *(NCMProfile *profile) {
            typeof(self) self = weakSelf;
            NSError *error = nil;
            if (![self.authService signInWithNetEaseID:profile.userID name:profile.nickname avatarURL:profile.avatarURL
                                               error:&error]) {
                [NCMAccountService.sharedService signOutWithError:nil];
                return error;
            }
            [self transitionToController:[self makeMainControllerWithAuthService:self.authService]];
            return nil;
        };
        [navigation pushViewController:qr animated:YES];
        return;
    }
    AuthFormKind kind = action == WelcomeActionRegister ? AuthFormKindRegister :
        (action == WelcomeActionPhone ? AuthFormKindPhone : AuthFormKindLogin);
    AuthFormViewController *form = [[AuthFormViewController alloc] initWithKind:kind service:self.authService onSignedIn:^{
        typeof(self) self = weakSelf;
        [self transitionToController:[self makeMainControllerWithAuthService:self.authService]];
    }];
    [navigation pushViewController:form animated:YES];
}

#if DEBUG
- (void)quickTestLogin {
    NSURL *support = [NSFileManager.defaultManager URLsForDirectory:NSApplicationSupportDirectory
                                                          inDomains:NSUserDomainMask].firstObject;
    NSURL *profiles = [support URLByAppendingPathComponent:@"LocalProfiles.quick-test" isDirectory:YES];
    AuthKeychainStore *store = [[AuthKeychainStore alloc] initWithService:@"com.fanyli.spotify.local-auth.quick-test"];
    LocalAuthService *service = [[LocalAuthService alloc] initWithProfilesURL:profiles secretStore:store
                                                                      clock:^NSDate *{ return NSDate.date; }];
    NSError *error = nil;
    if (![self signInWithTestPhoneUsingService:service error:&error]) {
        [self showMessage:error.localizedDescription title:@"快速测试登录失败"];
        return;
    }
    [self transitionToController:[self makeMainControllerWithAuthService:service]];
}

- (BOOL)signInWithTestPhoneUsingService:(id<AuthService>)service error:(NSError **)error {
    AuthPhoneChallenge *challenge = [service beginPhoneSignIn:@"+8613800138000" error:error];
    return challenge && [service signInWithPhoneChallenge:challenge.identifier code:challenge.localCode error:error];
}
#endif

- (UIViewController *)makeMainControllerWithAuthService:(id<AuthService>)service {
    if (service.currentProfile.provider == AuthProviderNetEase) {
        [NCMAccountService.sharedService restoreSessionForUserID:service.currentProfile.netEaseUserID];
    }
    RootViewController *root = [RootViewController new];
    root.authService = service;
    __weak typeof(self) weakSelf = self;
    root.onReturnToWelcome = ^{
        [weakSelf transitionToController:[weakSelf makeWelcomeController]];
    };
    return root;
}

- (void)showMessage:(NSString *)message title:(NSString *)title {
    UIViewController *presenter = self.window.rootViewController;
    if ([presenter isKindOfClass:UINavigationController.class]) {
        presenter = ((UINavigationController *)presenter).topViewController;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [presenter presentViewController:alert animated:YES completion:nil];
}

- (void)transitionToController:(UIViewController *)controller {
    [UIView transitionWithView:self.window duration:SpotifyWelcomeFadeDuration
                       options:UIViewAnimationOptionTransitionCrossDissolve
                    animations:^{ self.window.rootViewController = controller; }
                    completion:^(BOOL finished) {
        if (finished) UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, nil);
    }];
}

@end
