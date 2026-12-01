#import "NCMQRLoginViewController.h"
#import "NCMAccountService.h"
#import "NCMQRLoginFlow.h"
#import "../Theme/SpotifyTheme.h"

@interface NCMQRLoginViewController ()
@property (nonatomic, strong) NCMQRLoginFlow *flow;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *refreshButton;
@property (nonatomic) BOOL finishingLogin;
@end

@implementation NCMQRLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"网易云扫码登录";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = SpotifyTheme.backgroundColor;

    self.imageView = [UIImageView new];
    self.imageView.accessibilityIdentifier = @"login.qr";
    self.imageView.contentMode = UIViewContentModeScaleAspectFit;
    self.imageView.layer.magnificationFilter = kCAFilterNearest;
    self.imageView.layer.cornerRadius = SpotifyMiniCoverRadius;
    self.imageView.clipsToBounds = YES;
    [self.imageView.widthAnchor constraintEqualToConstant:SpotifyLoginQRSize].active = YES;
    NSLayoutConstraint *square = [self.imageView.heightAnchor constraintEqualToAnchor:self.imageView.widthAnchor];
    square.priority = UILayoutPriorityDefaultHigh;
    square.active = YES;

    self.statusLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.textColor];
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.accessibilityIdentifier = @"login.status";

    __weak typeof(self) weakSelf = self;
    UIButtonConfiguration *configuration = UIButtonConfiguration.glassButtonConfiguration;
    configuration.title = @"刷新二维码";
    self.refreshButton = [UIButton buttonWithConfiguration:configuration primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
        [weakSelf.flow start];
    }]];
    self.refreshButton.hidden = YES;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[self.imageView, self.statusLabel, self.refreshButton]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.spacing = SpotifySpaceXLarge;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [stack.centerYAnchor constraintEqualToAnchor:safe.centerYAnchor],
        [stack.leadingAnchor constraintGreaterThanOrEqualToAnchor:safe.leadingAnchor constant:SpotifySpaceXLarge],
        [stack.trailingAnchor constraintLessThanOrEqualToAnchor:safe.trailingAnchor constant:-SpotifySpaceXLarge],
        [stack.topAnchor constraintGreaterThanOrEqualToAnchor:safe.topAnchor constant:SpotifySpaceLarge],
        [stack.bottomAnchor constraintLessThanOrEqualToAnchor:safe.bottomAnchor constant:-SpotifySpaceLarge],
    ]];

    self.flow = [NCMQRLoginFlow new];
    self.flow.onUpdate = ^(NCMQRLoginState state, NSData *image, NSString *cookie, NSError *error) {
        [weakSelf showState:state image:image cookie:cookie error:error];
    };
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (!self.finishingLogin) [self.flow start];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.flow stop];
    self.imageView.image = nil;
}

- (void)showState:(NCMQRLoginState)state image:(NSData *)data cookie:(NSString *)cookie error:(NSError *)error {
    self.refreshButton.hidden = state != NCMQRLoginStateExpired && state != NCMQRLoginStateFailed;
    if (!data) self.imageView.image = nil;
    else if (!self.imageView.image) self.imageView.image = [UIImage imageWithData:data];
    self.imageView.hidden = !self.imageView.image;

    switch (state) {
        case NCMQRLoginStateLoading: self.statusLabel.text = @"正在获取二维码…"; break;
        case NCMQRLoginStateWaiting: self.statusLabel.text = @"请打开网易云音乐 App 扫码"; break;
        case NCMQRLoginStateConfirming: self.statusLabel.text = @"已扫码，请在网易云音乐 App 确认"; break;
        case NCMQRLoginStateExpired: self.statusLabel.text = @"二维码已过期"; break;
        case NCMQRLoginStateFailed: self.statusLabel.text = error.localizedDescription; break;
        case NCMQRLoginStateAuthorized:
            self.statusLabel.text = @"已确认，正在登录…";
            [self finishLoginWithCookie:cookie];
            break;
    }
}

- (void)finishLoginWithCookie:(NSString *)cookie {
    self.finishingLogin = YES;
    self.navigationItem.hidesBackButton = YES;
    UIGestureRecognizer *pop = self.navigationController.interactivePopGestureRecognizer;
    BOOL popEnabled = pop.enabled;
    pop.enabled = NO;
    __weak typeof(self) weakSelf = self;
    NCMAccountService *account = NCMAccountService.sharedService;
    [account finishLoginWithCookie:cookie expectedUserID:self.expectedUserID completion:^(NSError *error) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self.finishingLogin = NO;
        self.navigationItem.hidesBackButton = NO;
        pop.enabled = popEnabled;
        if (!error && self.onAuthorized) error = self.onAuthorized(account.profile);
        if (error) {
            [self showState:NCMQRLoginStateFailed image:nil cookie:nil error:error];
            return;
        }
        [self.navigationController popViewControllerAnimated:YES];
    }];
}

@end
