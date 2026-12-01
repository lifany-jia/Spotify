#import "AuthFormViewController.h"
#import "AuthFormView.h"
#import "../../Theme/SpotifyTheme.h"

typedef NS_ENUM(NSInteger, AuthStep) {
    AuthStepEmail = 10,
    AuthStepPassword,
    AuthStepProfile,
    AuthStepCode,
    AuthStepReset,
};

@interface AuthFormViewController () <UITextFieldDelegate>
@property (nonatomic) NSInteger step;
@property (nonatomic, strong) id<AuthService> service;
@property (nonatomic, copy) void (^onSignedIn)(void);
@property (nonatomic, strong) AuthFormView *form;
@property (nonatomic, strong) UILabel *descriptionLabel;
@property (nonatomic, strong) UILabel *errorLabel;
@property (nonatomic, strong) NSMutableArray<UITextField *> *fields;
@property (nonatomic, strong) UIButton *submitButton;
@property (nonatomic, strong) UIButton *secondaryButton;
@property (nonatomic, strong) UIDatePicker *birthday;
@property (nonatomic, copy) NSString *email;
@property (nonatomic, copy) NSString *draftPassword;
@property (nonatomic, copy) NSString *phone;
@property (nonatomic, copy) NSString *challengeID;
@property (nonatomic) BOOL busy;
@end

@implementation AuthFormViewController

- (instancetype)initWithKind:(AuthFormKind)kind service:(id<AuthService>)service onSignedIn:(void (^)(void))onSignedIn {
    NSInteger step = kind;
    if (kind == AuthFormKindRegister) step = AuthStepEmail;
    return [self initWithStep:step service:service onSignedIn:onSignedIn];
}

- (instancetype)initWithStep:(NSInteger)step service:(id<AuthService>)service onSignedIn:(void (^)(void))onSignedIn {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _step = step;
        _service = service;
        _onSignedIn = [onSignedIn copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.fields = [NSMutableArray new];
    self.form = [AuthFormView new];
    self.form.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.form];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.form.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.form.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.form.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [self.form.bottomAnchor constraintEqualToAnchor:self.view.keyboardLayoutGuide.topAnchor],
    ]];
    self.errorLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.authErrorColor];
    self.errorLabel.numberOfLines = 0;
    self.errorLabel.hidden = YES;
    [self buildStep];
    [self.form.stack addArrangedSubview:self.errorLabel];
    [self.form.stack addArrangedSubview:self.submitButton];
    if (self.secondaryButton) [self.form.stack addArrangedSubview:self.secondaryButton];
    self.fields.lastObject.returnKeyType = UIReturnKeyGo;
}

- (void)buildStep {
    NSString *submit = @"下一步";
    switch (self.step) {
        case AuthStepEmail:
            [self addHeading:@"你的电子邮件是什么？" section:@"创建账号 · 第 1 步，共 3 步"
                 description:@"以后可以用这个地址登录。"];
            [self addField:@"电子邮件" identifier:@"auth.email" contentType:UITextContentTypeEmailAddress
                  keyboard:UIKeyboardTypeEmailAddress secure:NO];
            break;
        case AuthStepPassword:
            [self addHeading:@"创建密码" section:@"创建账号 · 第 2 步，共 3 步"
                 description:@"至少 10 个字符，包含字母和数字或符号。"];
            [self addField:@"新密码" identifier:@"auth.newPassword" contentType:UITextContentTypeNewPassword
                  keyboard:UIKeyboardTypeDefault secure:YES];
            break;
        case AuthStepProfile: {
            [self addHeading:@"设置你的资料" section:@"创建账号 · 第 3 步，共 3 步"
                 description:@"显示名称会出现在音乐库和个人资料中。"];
            [self addField:@"显示名称" identifier:@"auth.name" contentType:UITextContentTypeNickname
                  keyboard:UIKeyboardTypeDefault secure:NO];
            UILabel *birthdayLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
            birthdayLabel.text = @"出生日期";
            [self.form.stack addArrangedSubview:birthdayLabel];
            self.birthday = [UIDatePicker new];
            self.birthday.datePickerMode = UIDatePickerModeDate;
            self.birthday.preferredDatePickerStyle = UIDatePickerStyleCompact;
            self.birthday.maximumDate = NSDate.date;
            self.birthday.accessibilityLabel = birthdayLabel.text;
            self.birthday.date = [NSCalendar.currentCalendar dateByAddingUnit:NSCalendarUnitYear
                                                                         value:-18 toDate:NSDate.date options:0];
            [self.form.stack addArrangedSubview:self.birthday];
            submit = @"创建账号";
            break;
        }
        case AuthFormKindLogin:
            [self addHeading:@"登录" section:nil description:@"输入你的电子邮件和密码。"];
            [self addField:@"电子邮件" identifier:@"auth.email" contentType:UITextContentTypeUsername
                  keyboard:UIKeyboardTypeEmailAddress secure:NO];
            [self addField:@"密码" identifier:@"auth.password" contentType:UITextContentTypePassword
                  keyboard:UIKeyboardTypeDefault secure:YES];
            self.secondaryButton = AuthFormButton(@"忘记密码？", NO);
            [self.secondaryButton addTarget:self action:@selector(openReset) forControlEvents:UIControlEventTouchUpInside];
            submit = @"登录";
            break;
        case AuthFormKindPhone:
            [self addHeading:@"输入你的手机号" section:nil description:@"请包含国家或地区代码，例如 +86。本机演练不会发送短信。"];
            [self addField:@"手机号" identifier:@"auth.phone" contentType:UITextContentTypeTelephoneNumber
                  keyboard:UIKeyboardTypePhonePad secure:NO];
            submit = @"获取验证码";
            break;
        case AuthStepCode:
            [self addHeading:@"输入验证码" section:nil description:nil];
            [self addField:@"验证码" identifier:@"auth.code" contentType:UITextContentTypeOneTimeCode
                  keyboard:UIKeyboardTypeNumberPad secure:NO];
            self.secondaryButton = AuthFormButton(@"重新获取验证码", NO);
            [self.secondaryButton addTarget:self action:@selector(resendCode) forControlEvents:UIControlEventTouchUpInside];
            submit = @"验证并继续";
            break;
        case AuthStepReset:
            [self addHeading:@"重置密码" section:nil description:@"使用创建账号时保存的恢复码。"];
            [self addField:@"电子邮件" identifier:@"auth.email" contentType:UITextContentTypeUsername
                  keyboard:UIKeyboardTypeEmailAddress secure:NO].text = self.email;
            [self addField:@"恢复码" identifier:@"auth.recovery" contentType:nil
                  keyboard:UIKeyboardTypeASCIICapable secure:NO];
            [self addField:@"新密码" identifier:@"auth.newPassword" contentType:UITextContentTypeNewPassword
                  keyboard:UIKeyboardTypeDefault secure:YES];
            submit = @"重置密码";
            break;
    }
    self.submitButton = AuthFormButton(submit, YES);
    self.submitButton.accessibilityIdentifier = @"auth.submit";
    [self.submitButton addTarget:self action:@selector(submit) forControlEvents:UIControlEventTouchUpInside];
}

- (void)addHeading:(NSString *)title section:(NSString *)section description:(NSString *)description {
    if (section) {
        UILabel *eyebrow = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.accentColor];
        eyebrow.text = section;
        eyebrow.numberOfLines = 0;
        [self.form.stack addArrangedSubview:eyebrow];
    }
    UILabel *heading = [SpotifyTheme labelForTextStyle:UIFontTextStyleLargeTitle color:SpotifyTheme.textColor];
    heading.text = title;
    heading.numberOfLines = 0;
    heading.accessibilityTraits = UIAccessibilityTraitHeader;
    [self.form.stack addArrangedSubview:heading];
    if (description || self.step == AuthStepCode) {
        self.descriptionLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
        self.descriptionLabel.text = description;
        self.descriptionLabel.numberOfLines = 0;
        [self.form.stack addArrangedSubview:self.descriptionLabel];
    }
}

- (UITextField *)addField:(NSString *)label identifier:(NSString *)identifier contentType:(UITextContentType)contentType
                 keyboard:(UIKeyboardType)keyboard secure:(BOOL)secure {
    UITextField *field = AuthFormField(label, contentType, keyboard, secure);
    field.accessibilityIdentifier = identifier;
    field.delegate = self;
    if (keyboard == UIKeyboardTypeNumberPad || keyboard == UIKeyboardTypePhonePad) {
        UIToolbar *toolbar = [UIToolbar new];
        UIBarButtonItem *space = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace
                                                                             target:nil action:nil];
        UIBarButtonItem *next = [[UIBarButtonItem alloc] initWithTitle:@"继续" style:UIBarButtonItemStyleProminent
                                                              target:self action:@selector(submit)];
        toolbar.items = @[space, next];
        [toolbar sizeToFit];
        field.inputAccessoryView = toolbar;
    }
    [self.fields addObject:field];
    [self.form.stack addArrangedSubview:field];
    return field;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    for (UITextField *field in self.fields) {
        if (!field.isFirstResponder) continue;
        CGRect rect = [field convertRect:field.bounds toView:self.form];
        [self.form scrollRectToVisible:CGRectInset(rect, 0, -SpotifySpaceMedium) animated:NO];
        break;
    }
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField.markedTextRange) return YES;
    NSUInteger index = [self.fields indexOfObject:textField];
    if (index + 1 < self.fields.count) [self.fields[index + 1] becomeFirstResponder];
    else [self submit];
    return NO;
}

- (void)submit {
    if (self.busy) return;
    [self.view endEditing:YES];
    NSString *first = [self.fields.firstObject.text copy] ?: @"";
    NSString *second = self.fields.count > 1 ? [self.fields[1].text copy] ?: @"" : @"";
    NSString *third = self.fields.count > 2 ? [self.fields[2].text copy] ?: @"" : @"";
    id<AuthService> service = self.service;
    switch (self.step) {
        case AuthStepEmail: {
            [self run:^id(NSError **error) {
                return [service validateEmailForRegistration:first error:error] ? first : nil;
            } done:^(NSString *email) {
                AuthFormViewController *next = [self pushStep:AuthStepPassword];
                next.email = email;
            }];
            break;
        }
        case AuthStepPassword: {
            NSError *error = nil;
            if (![service validatePassword:first error:&error]) { [self showError:error]; return; }
            AuthFormViewController *next = [self pushStep:AuthStepProfile];
            next.email = self.email;
            next.draftPassword = first;
            self.fields.firstObject.text = nil;
            break;
        }
        case AuthStepProfile: {
            NSDate *birthday = self.birthday.date;
            NSString *email = self.email;
            NSString *password = self.draftPassword;
            [self run:^id(NSError **error) {
                return [service registerWithEmail:email password:password name:first birthday:birthday error:error];
            } done:^(NSString *code) {
                self.draftPassword = nil;
                [self presentRecoveryCode:code continueToMain:YES];
            }];
            break;
        }
        case AuthFormKindLogin: {
            [self run:^id(NSError **error) {
                return [service signInWithEmail:first password:second error:error] ? @YES : nil;
            } done:^(id result) { self.onSignedIn(); }];
            break;
        }
        case AuthFormKindPhone:
            [self requestCodeForPhone:first resend:NO];
            break;
        case AuthStepCode: {
            NSString *challengeID = self.challengeID;
            [self run:^id(NSError **error) {
                return [service signInWithPhoneChallenge:challengeID code:first error:error] ? @YES : nil;
            } done:^(id result) { self.onSignedIn(); }];
            break;
        }
        case AuthStepReset: {
            [self run:^id(NSError **error) {
                return [service resetPasswordForEmail:first recoveryCode:second newPassword:third error:error];
            } done:^(NSString *code) {
                for (UITextField *field in self.fields) field.text = nil;
                [self presentRecoveryCode:code continueToMain:NO];
            }];
            break;
        }
    }
}

- (AuthFormViewController *)pushStep:(NSInteger)step {
    [self showError:nil];
    AuthFormViewController *next = [[AuthFormViewController alloc] initWithStep:step service:self.service
                                                                      onSignedIn:self.onSignedIn];
    [self.navigationController pushViewController:next animated:YES];
    return next;
}

- (void)openReset {
    NSString *email = self.fields.firstObject.text;
    [self.view endEditing:YES];
    AuthFormViewController *next = [self pushStep:AuthStepReset];
    next.email = email;
    next.fields.firstObject.text = email;
}

- (void)resendCode {
    [self.view endEditing:YES];
    [self requestCodeForPhone:self.phone resend:YES];
}

- (void)requestCodeForPhone:(NSString *)phone resend:(BOOL)resend {
    id<AuthService> service = self.service;
    [self run:^id(NSError **error) {
        return [service beginPhoneSignIn:phone error:error];
    } done:^(AuthPhoneChallenge *challenge) {
        AuthFormViewController *target = resend ? self : [self pushStep:AuthStepCode];
        target.phone = phone;
        target.challengeID = challenge.identifier;
        [target loadViewIfNeeded];
        target.fields.firstObject.text = nil;
        target.descriptionLabel.text = challenge.localCode
            ? [NSString stringWithFormat:@"本机验证码 %@，5 分钟内有效。", challenge.localCode]
            : [NSString stringWithFormat:@"验证码已发送至 %@。", phone];
    }];
}

- (void)presentRecoveryCode:(NSString *)code continueToMain:(BOOL)continueToMain {
    self.navigationItem.hidesBackButton = YES;
    self.navigationController.interactivePopGestureRecognizer.enabled = NO;
    NSString *message = [NSString stringWithFormat:@"请保存恢复码，忘记密码时需要它。\n\n%@", code];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:continueToMain ? @"保存恢复码" : @"密码已重置"
                                                                   message:message preferredStyle:UIAlertControllerStyleAlert];
    void (^finish)(void) = ^{
        self.navigationController.interactivePopGestureRecognizer.enabled = YES;
        if (continueToMain) self.onSignedIn();
        else [self.navigationController popViewControllerAnimated:YES];
    };
    [alert addAction:[UIAlertAction actionWithTitle:@"复制并继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
        [UIPasteboard.generalPasteboard setItems:@[@{@"public.utf8-plain-text": code}]
            options:@{UIPasteboardOptionLocalOnly: @YES, UIPasteboardOptionExpirationDate: [NSDate dateWithTimeIntervalSinceNow:300]}];
        finish();
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) { finish(); }]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)run:(id (^)(NSError **))operation done:(void (^)(id))done {
    if (self.busy) return;
    [self showError:nil];
    self.busy = YES;
    self.form.userInteractionEnabled = NO;
    self.submitButton.enabled = NO;
    self.navigationItem.hidesBackButton = YES;
    UIGestureRecognizer *pop = self.navigationController.interactivePopGestureRecognizer;
    BOOL wasEnabled = pop.enabled;
    pop.enabled = NO;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSError *error = nil;
        id result = operation(&error);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.busy = NO;
            self.form.userInteractionEnabled = YES;
            self.submitButton.enabled = YES;
            self.navigationItem.hidesBackButton = NO;
            pop.enabled = wasEnabled;
            if (result) done(result);
            else [self showError:error];
        });
    });
}

- (void)showError:(NSError *)error {
    self.errorLabel.text = error.localizedDescription;
    self.errorLabel.hidden = !error;
    if (error) UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, self.errorLabel.text);
}

@end
