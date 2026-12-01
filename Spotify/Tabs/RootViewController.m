#import "RootViewController.h"
#import "../Library/LibraryStore.h"
#import "../Library/PlaylistPickerViewController.h"
#import "../Auth/AuthService.h"
#import "../Home/HomeViewController.h"
#import "../Player/MiniPlayerView.h"
#import "../Player/PlayerTransitionController.h"
#import "../Search/SearchViewController.h"
#import "../Theme/SpotifyTheme.h"
#import "../Library/LibraryViewController.h"

@interface SpotifyTabFadeView : UIView
@end

@implementation SpotifyTabFadeView

+ (Class)layerClass {
    return CAGradientLayer.class;
}

@end

@interface RootViewController ()

@property (nonatomic, strong) UITabBarController *tabController;
@property (nonatomic, strong) UIStackView *tabButtons;
@property (nonatomic, strong) PlayerTransitionController *playerTransition;
@property (nonatomic, strong, nullable) SearchViewController *searchToPreload;

@end

@implementation RootViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [LibraryStore useProfile:self.authService.currentProfile];
    UITabBarController *tabController = [UITabBarController new];
    self.tabController = tabController;
    tabController.tabBarHidden = YES;
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    SearchViewController *search = [SearchViewController new];
    self.searchToPreload = search;
    UINavigationController *searchNavigation = [[UINavigationController alloc] initWithRootViewController:search];
    searchNavigation.navigationBar.prefersLargeTitles = YES;
    searchNavigation.navigationBar.accessibilityIdentifier = @"search.navigation";
    void (^returnToWelcome)(void) = self.onReturnToWelcome;
    id<AuthService> authService = self.authService;
    tabController.tabs = @[
        [[UITab alloc] initWithTitle:@"首页" image:[UIImage systemImageNamed:@"house"] identifier:@"home"
                   viewControllerProvider:^UIViewController *(UITab *tab) {
            HomeViewController *home = [HomeViewController new];
            home.authService = authService;
            home.onReturnToWelcome = returnToWelcome;
            UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:home];
            navigation.navigationBar.accessibilityIdentifier = @"home.navigation";
            return navigation;
        }],
        [[UITab alloc] initWithTitle:@"搜索" image:[UIImage systemImageNamed:@"magnifyingglass"] identifier:@"search"
                   viewControllerProvider:^UIViewController *(UITab *tab) {
            return searchNavigation;
        }],
        [[UITab alloc] initWithTitle:@"音乐库" image:[UIImage systemImageNamed:@"books.vertical"] identifier:@"library"
                   viewControllerProvider:^UIViewController *(UITab *tab) {
            LibraryViewController *library = [LibraryViewController new];
            library.authService = authService;
            library.onReturnToWelcome = returnToWelcome;
            UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:library];
            navigation.navigationBar.prefersLargeTitles = YES;
            return navigation;
        }],
    ];

    MiniPlayerView *miniPlayer = [MiniPlayerView new];
    __weak typeof(self) weakSelf = self;
    miniPlayer.addToPlaylist = ^(SearchItem *song) {
        PlaylistPickerViewController *picker = [[PlaylistPickerViewController alloc] initWithSong:song
            owner:weakSelf.authService.currentProfile.netEaseUserID];
        UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:picker];
        [weakSelf presentViewController:navigation animated:YES completion:nil];
    };
    self.playerTransition = [[PlayerTransitionController alloc] initWithContainer:self miniPlayer:miniPlayer];
    [self embedController:tabController withMiniPlayer:miniPlayer];
    self.tabButtons = [UIStackView new];
    self.tabButtons.distribution = UIStackViewDistributionFillEqually;
    self.tabButtons.accessibilityTraits = UIAccessibilityTraitTabBar;
    for (UITab *tab in tabController.tabs) {
        UIButtonConfiguration *style = [UIButtonConfiguration plainButtonConfiguration];
        style.title = tab.title;
        style.imagePlacement = NSDirectionalRectEdgeTop;
        style.imagePadding = SpotifySpaceMedium;
        style.contentInsets = NSDirectionalEdgeInsetsZero;
        style.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
            NSMutableDictionary *result = attributes.mutableCopy;
            result[NSFontAttributeName] = [SpotifyTheme fontForTextStyle:UIFontTextStyleCaption2];
            return result;
        };
        UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.configuration = style;
        button.accessibilityIdentifier = tab.identifier;
        [button addTarget:self action:@selector(selectTab:) forControlEvents:UIControlEventTouchUpInside];
        [self.tabButtons addArrangedSubview:button];
    }
    self.tabButtons.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.tabButtons];
    UIView *backdrop = [UIView new];
    backdrop.backgroundColor = SpotifyTheme.bottomTabBackgroundColor;
    backdrop.translatesAutoresizingMaskIntoConstraints = NO;
    backdrop.userInteractionEnabled = NO;
    [self.view insertSubview:backdrop belowSubview:self.tabButtons];
    SpotifyTabFadeView *fade = [SpotifyTabFadeView new];
    UIColor *tabColor = SpotifyTheme.bottomTabBackgroundColor;
    CAGradientLayer *gradient = (CAGradientLayer *)fade.layer;
    gradient.colors = @[(id)[tabColor colorWithAlphaComponent:0].CGColor, (id)tabColor.CGColor];
    fade.translatesAutoresizingMaskIntoConstraints = NO;
    fade.userInteractionEnabled = NO;
    [self.view insertSubview:fade belowSubview:miniPlayer];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [fade.topAnchor constraintEqualToAnchor:miniPlayer.topAnchor constant:-SpotifyTabFadeExtension],
        [fade.bottomAnchor constraintEqualToAnchor:backdrop.topAnchor],
        [fade.leadingAnchor constraintEqualToAnchor:backdrop.leadingAnchor],
        [fade.trailingAnchor constraintEqualToAnchor:backdrop.trailingAnchor],
        [backdrop.topAnchor constraintEqualToAnchor:miniPlayer.bottomAnchor],
        [backdrop.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [backdrop.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [backdrop.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.tabButtons.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.tabButtons.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.tabButtons.centerYAnchor constraintEqualToAnchor:backdrop.centerYAnchor constant:-SpotifySpaceSmall],
        [self.tabButtons.heightAnchor constraintEqualToConstant:SpotifyBottomTabHeight],
        [miniPlayer.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-SpotifyBottomTabHeight],
    ]];
    [self refreshTabButtons];
}

- (void)selectTab:(UIButton *)sender {
    NSUInteger index = [self.tabButtons.arrangedSubviews indexOfObject:sender];
    if (self.tabController.selectedIndex == index) {
        UINavigationController *navigation = (UINavigationController *)self.tabController.selectedViewController;
        [navigation popToRootViewControllerAnimated:YES];
    } else {
        self.tabController.selectedTab = self.tabController.tabs[index];
    }
    [self refreshTabButtons];
}

- (void)refreshTabButtons {
    NSArray *selectedSymbols = @[@"house", @"magnifyingglass", @"books.vertical.fill"];
    for (NSUInteger index = 0; index < self.tabController.tabs.count; index++) {
        UITab *tab = self.tabController.tabs[index];
        UIButton *button = (UIButton *)self.tabButtons.arrangedSubviews[index];
        BOOL selected = self.tabController.selectedTab == tab;
        UIButtonConfiguration *style = button.configuration;
        style.image = selected ? [UIImage systemImageNamed:selectedSymbols[index]] : tab.image;
        style.preferredSymbolConfigurationForImage =
            [UIImageSymbolConfiguration configurationWithPointSize:SpotifyBottomTabIconSize
                                                            weight:selected && index != 0 ? UIImageSymbolWeightBold : UIImageSymbolWeightRegular];
        style.baseForegroundColor = selected ? SpotifyTheme.textColor : SpotifyTheme.secondaryTextColor;
        button.configuration = style;
        button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
    }
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    SearchViewController *search = self.searchToPreload;
    if (!search) return;
    self.searchToPreload = nil;
    dispatch_async(dispatch_get_main_queue(), ^{
        [search loadViewIfNeeded];
    });
}

- (void)embedController:(UIViewController *)controller withMiniPlayer:(MiniPlayerView *)miniPlayer {
    controller.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, SpotifyMiniPlayerHeight + SpotifyBottomTabHeight, 0);
    [self addChildViewController:controller];
    UIView *content = controller.view;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:content];
    miniPlayer.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:miniPlayer];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [miniPlayer.heightAnchor constraintEqualToConstant:SpotifyMiniPlayerHeight],
        [miniPlayer.leadingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.leadingAnchor constant:SpotifySpaceMedium],
        [miniPlayer.trailingAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.trailingAnchor constant:-SpotifySpaceMedium],
        [content.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
    [controller didMoveToParentViewController:self];
}

@end
