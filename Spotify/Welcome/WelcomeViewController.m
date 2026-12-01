#import "WelcomeViewController.h"
#import "../Theme/SpotifyTheme.h"

@implementation WelcomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = SpotifyTheme.backgroundColor;

    UIScrollView *scrollView = [UIScrollView new];
    scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    [self.view addSubview:scrollView];

    UIImageView *mark = [[UIImageView alloc] initWithImage:[UIImage imageNamed:@"BrandMark"]];
    mark.contentMode = UIViewContentModeScaleAspectFit;
    [mark.widthAnchor constraintEqualToConstant:SpotifyWelcomeMarkSize].active = YES;
    [mark.heightAnchor constraintEqualToAnchor:mark.widthAnchor].active = YES;

    UILabel *title = [SpotifyTheme labelForTextStyle:UIFontTextStyleLargeTitle color:SpotifyTheme.textColor];
    title.text = @"数百万首歌曲，\n免费畅听";
    title.textAlignment = NSTextAlignmentCenter;
    title.numberOfLines = 0;
    title.accessibilityTraits = UIAccessibilityTraitHeader;

    UIStackView *hero = [[UIStackView alloc] initWithArrangedSubviews:@[mark, title]];
    hero.translatesAutoresizingMaskIntoConstraints = NO;
    hero.axis = UILayoutConstraintAxisVertical;
    hero.alignment = UIStackViewAlignmentCenter;
    hero.spacing = SpotifySpaceXLarge;
    [scrollView addSubview:hero];

    UIStackView *actions = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self buttonWithTitle:@"免费注册" symbol:nil action:WelcomeActionRegister],
        [self buttonWithTitle:@"使用手机号继续" symbol:@"iphone" action:WelcomeActionPhone],
        [self buttonWithTitle:@"使用 Apple 继续" symbol:@"apple.logo" action:WelcomeActionApple],
        [self buttonWithTitle:@"使用网易云继续" symbol:@"music.note" action:WelcomeActionNetEase],
        [self buttonWithTitle:@"登录" symbol:nil action:WelcomeActionLogin],
    ]];
#if DEBUG
    UIButton *quickLogin = [self buttonWithTitle:@"快速测试登录" symbol:nil action:WelcomeActionQuickTestLogin];
    quickLogin.accessibilityIdentifier = @"welcome.quickTestLogin";
    [actions addArrangedSubview:quickLogin];
#endif
    actions.translatesAutoresizingMaskIntoConstraints = NO;
    actions.axis = UILayoutConstraintAxisVertical;
    actions.spacing = SpotifySpaceMedium;
    [scrollView addSubview:actions];

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *content = scrollView.contentLayoutGuide;
    UILayoutGuide *frame = scrollView.frameLayoutGuide;
    UILayoutGuide *heroArea = [UILayoutGuide new];
    [scrollView addLayoutGuide:heroArea];
    NSLayoutConstraint *fillHeight = [content.heightAnchor constraintEqualToAnchor:frame.heightAnchor];
    fillHeight.priority = UILayoutPriorityDefaultLow;
    NSLayoutConstraint *fillWidth = [actions.widthAnchor constraintEqualToAnchor:content.widthAnchor
        constant:-2 * SpotifySpaceXLarge];
    fillWidth.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        [scrollView.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [scrollView.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
        [scrollView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [scrollView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [content.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [content.heightAnchor constraintGreaterThanOrEqualToAnchor:frame.heightAnchor],
        fillHeight,
        [heroArea.leadingAnchor constraintEqualToAnchor:actions.leadingAnchor],
        [heroArea.trailingAnchor constraintEqualToAnchor:actions.trailingAnchor],
        [heroArea.topAnchor constraintEqualToAnchor:content.topAnchor],
        [heroArea.bottomAnchor constraintEqualToAnchor:actions.topAnchor],
        [hero.centerYAnchor constraintEqualToAnchor:heroArea.centerYAnchor],
        [hero.leadingAnchor constraintEqualToAnchor:heroArea.leadingAnchor],
        [hero.trailingAnchor constraintEqualToAnchor:heroArea.trailingAnchor],
        [hero.topAnchor constraintGreaterThanOrEqualToAnchor:heroArea.topAnchor constant:SpotifySpaceXLarge],
        [title.widthAnchor constraintEqualToAnchor:hero.widthAnchor],
        [actions.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [actions.widthAnchor constraintLessThanOrEqualToConstant:SpotifyWelcomeActionWidth],
        fillWidth,
        [actions.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-SpotifySpaceXLarge],
    ]];
}

- (UIButton *)buttonWithTitle:(NSString *)title symbol:(NSString *)symbol action:(WelcomeAction)action {
    BOOL primary = action == WelcomeActionRegister;
    UIButtonConfiguration *configuration = primary ? UIButtonConfiguration.filledButtonConfiguration
                                                   : UIButtonConfiguration.plainButtonConfiguration;
    configuration.title = title;
    configuration.titleAlignment = UIButtonConfigurationTitleAlignmentCenter;
    configuration.titleLineBreakMode = NSLineBreakByWordWrapping;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    configuration.baseForegroundColor = primary ? SpotifyTheme.onAccentColor : SpotifyTheme.textColor;
    if (primary) configuration.baseBackgroundColor = SpotifyTheme.accentColor;
    if (symbol) {
        configuration.background.strokeColor = SpotifyTheme.secondaryTextColor;
        configuration.background.strokeWidth = SpotifyHairline;
    }
    CGFloat horizontalInset = symbol ? SpotifyTouchSize : SpotifySpaceLarge;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(
        SpotifySpaceMedium, horizontalInset, SpotifySpaceMedium, horizontalInset);
    configuration.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *updated = [attributes mutableCopy];
        updated[NSFontAttributeName] = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleBody];
        return updated;
    };

    UIButton *button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    button.tag = action;
    [button addTarget:self action:@selector(selectAction:) forControlEvents:UIControlEventTouchUpInside];
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:primary || symbol
        ? SpotifyWelcomeButtonHeight : SpotifyTouchSize].active = YES;
    if (symbol) {
        UIImageView *icon = [[UIImageView alloc] initWithImage:[SpotifyTheme symbol:symbol pointSize:SpotifySpaceLarge]];
        icon.translatesAutoresizingMaskIntoConstraints = NO;
        icon.tintColor = SpotifyTheme.textColor;
        [button addSubview:icon];
        [NSLayoutConstraint activateConstraints:@[
            [icon.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:SpotifySpaceLarge],
            [icon.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        ]];
    }
    return button;
}

- (void)selectAction:(UIButton *)sender {
    if (self.onSelectAction) self.onSelectAction(sender.tag);
}

@end
