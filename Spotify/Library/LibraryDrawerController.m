#import "LibraryDrawerController.h"
#import "../Auth/Forms/AuthAvatarView.h"
#import "../Theme/SpotifyTheme.h"
#import "../Auth/NCMAccountService.h"
#import "../Auth/Forms/ProfileViewController.h"
#import "../Player/PlaybackService.h"
#import "LibraryStore.h"
#import "../ViewController.h"
@interface LibraryDrawerController () <UITableViewDelegate, UITableViewDataSource>
@property(nonatomic,strong) UITableView *panel;
@property(nonatomic,strong) id<AuthService> authService;
@property(nonatomic,copy) void (^onReturnToWelcome)(void);
@property(nonatomic,weak) UIViewController *host;
@property(nonatomic,copy) NSString *status;
@end
@implementation LibraryDrawerController
+ (void)showFrom:(UIViewController *)host service:(id<AuthService>)service status:(NSString *)status onReturn:(void (^)(void))onReturn {
    LibraryDrawerController *drawer = [self new];
    drawer.host = host;
    drawer.authService = service;
    drawer.status = status;
    drawer.onReturnToWelcome = onReturn;
    drawer.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [host presentViewController:drawer animated:NO completion:nil];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    UIButton *shade = [UIButton buttonWithType:UIButtonTypeCustom];
    shade.backgroundColor = [SpotifyTheme.backgroundColor colorWithAlphaComponent:0.6];
    shade.frame = self.view.bounds;
    shade.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    shade.accessibilityLabel = @"关闭";
    [shade addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:shade];
    self.panel = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStyleInsetGrouped];
    self.panel.backgroundColor = SpotifyTheme.homeTileColor;
    self.panel.layoutMargins = UIEdgeInsetsMake(0, SpotifySpaceMedium, 0, SpotifySpaceMedium);
    self.panel.separatorColor = SpotifyTheme.homeSkeletonColor;
    self.panel.dataSource = self;
    self.panel.delegate = self;
    self.panel.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.panel];
    [NSLayoutConstraint activateConstraints:@[
        [self.panel.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.panel.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.panel.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.panel.widthAnchor constraintEqualToAnchor:self.view.widthAnchor multiplier:0.9]
    ]];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.view layoutIfNeeded];
    self.panel.transform = CGAffineTransformMakeTranslation(-self.panel.bounds.size.width,0);
    [UIView animateWithDuration:UIAccessibilityIsReduceMotionEnabled()?0:SpotifySearchFadeDuration animations:^{ self.panel.transform = CGAffineTransformIdentity; }];
}
- (void)close { [self dismissViewControllerAnimated:NO completion:nil]; }
- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 3; }
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 2 : section == 1 ? 4 : 1;
}
- (AuthAvatarView *)avatar {
    AuthAvatarView *avatar = [[AuthAvatarView alloc] initWithSize:SpotifyTouchSize];
    [avatar showProfile:self.authService.currentProfile];
    return avatar;
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    content.textProperties.color = SpotifyTheme.textColor;
    content.secondaryTextProperties.color = SpotifyTheme.secondaryTextColor;
    content.imageProperties.tintColor = SpotifyTheme.textColor;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(SpotifySpaceMedium, SpotifySpaceMedium, SpotifySpaceMedium, SpotifySpaceMedium);
    cell.backgroundColor = path.section == 0 ? SpotifyTheme.drawerCardColor : SpotifyTheme.homeTileColor;
    if (path.section == 0) {
        content.text = path.row ? @"添加帐号" : self.authService.currentProfile.name ?: @"个人资料";
        content.textProperties.font = path.row ? [SpotifyTheme fontForTextStyle:UIFontTextStyleBody] : [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle3];
        content.secondaryText = path.row ? @"添加儿童或其他成员" : @"查看个人资料";
        content.secondaryTextProperties.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleFootnote];
        if (path.row) content.image = [SpotifyTheme symbol:@"plus.circle.fill" pointSize:SpotifyHomeGlassControlSize];
        else {
            AuthAvatarView *avatar = [self avatar];
            avatar.translatesAutoresizingMaskIntoConstraints = NO;
            [cell.contentView addSubview:avatar];
            [NSLayoutConstraint activateConstraints:@[[avatar.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:SpotifySpaceMedium],
                [avatar.centerYAnchor constraintEqualToAnchor:cell.contentView.centerYAnchor]]];
            content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(SpotifySpaceMedium, SpotifyTouchSize + SpotifySpaceXLarge, SpotifySpaceMedium, SpotifySpaceMedium);
        }
    } else if (path.section == 1) {
        content.text = @[@"收听统计信息",@"最近播放",@"你的更新",@"设置和隐私"][path.row];
        content.image = [SpotifyTheme symbol:@[@"chart.xyaxis.line",@"clock.arrow.circlepath",@"megaphone",@"gearshape"][path.row] pointSize:SpotifySpaceXLarge];
        cell.separatorInset = UIEdgeInsetsMake(0, table.bounds.size.width, 0, 0);
    } else {
        UIStackView *social = [UIStackView new];
        social.axis = UILayoutConstraintAxisVertical;
        social.spacing = SpotifySpaceLarge;
        social.translatesAutoresizingMaskIntoConstraints = NO;
        UIStackView *people = [UIStackView new];
        people.spacing = SpotifySpaceXLarge;
        people.alignment = UIStackViewAlignmentTop;
        for (NSString *title in @[@"活动",@"邀请好友"]) {
            BOOL activity = [title isEqualToString:@"活动"];
            UIView *icon = activity ? [self avatar] : [[UIImageView alloc] initWithImage:[SpotifyTheme symbol:@"plus.circle.fill" pointSize:SpotifyTouchSize]];
            icon.tintColor = SpotifyTheme.secondaryTextColor;
            UIStackView *person = [[UIStackView alloc] initWithArrangedSubviews:@[icon,[self label:title style:UIFontTextStyleFootnote]]];
            person.axis = UILayoutConstraintAxisVertical;
            person.alignment = UIStackViewAlignmentCenter;
            person.spacing = SpotifySpaceMedium;
            if (activity) [person addArrangedSubview:[self label:@"开启" style:UIFontTextStyleCaption1]];
            [people addArrangedSubview:person];
        }
        [people addArrangedSubview:[UIView new]];
        [social addArrangedSubview:people];
        [social addArrangedSubview:[self label:@"消息  〉" style:UIFontTextStyleTitle3]];
        UILabel *detail = [self label:@"直接在 Spotify 上与好友分享你的心头好。" style:UIFontTextStyleFootnote];
        detail.textColor = SpotifyTheme.secondaryTextColor;
        [social addArrangedSubview:detail];
        UIStackView *message = [[UIStackView alloc] initWithArrangedSubviews:@[[[UIImageView alloc] initWithImage:[SpotifyTheme symbol:@"square.and.pencil" pointSize:SpotifySpaceXLarge]], [self label:@"新消息" style:UIFontTextStyleBody]]];
        message.tintColor = SpotifyTheme.textColor;
        message.spacing = SpotifySpaceLarge;
        [social addArrangedSubview:message];
        [cell.contentView addSubview:social];
        [NSLayoutConstraint activateConstraints:@[[social.leadingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.leadingAnchor],
            [social.trailingAnchor constraintEqualToAnchor:cell.contentView.layoutMarginsGuide.trailingAnchor],
            [social.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
            [social.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-SpotifySpaceLarge]]];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    cell.contentConfiguration = content;
    return cell;
}
- (UILabel *)label:(NSString *)title style:(UIFontTextStyle)style {
    UILabel *label = [SpotifyTheme labelForTextStyle:style color:SpotifyTheme.textColor];
    label.text = title;
    label.numberOfLines = 0;
    return label;
}
- (CGFloat)tableView:(UITableView *)table heightForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 2) return UITableViewAutomaticDimension;
    return path.section == 0 ? SpotifyPlaySize : SpotifyTouchSize + SpotifySpaceSmall;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 2) return;
    [self dismissViewControllerAnimated:NO completion:^{
        if (!path.section && !path.row) [self.host.navigationController pushViewController:[[ProfileViewController alloc] initWithService:self.authService] animated:YES];
        else if (!path.section) [self confirmSwitch];
        else if (path.row == 1) [self.host.navigationController pushViewController:[[ViewController alloc] initWithPageTitle:@"最近播放"] animated:YES];
        else if (path.row == 3) [self showSettings];
        else {
            BOOL stats = path.row == 0;
            NSString *detail = stats ? [NSString stringWithFormat:@"最近播放 %lu 首 · 本机喜欢 %lu 首", (unsigned long)PlaybackService.sharedService.recentTracks.count, (unsigned long)[LibraryStore itemsIn:@"likes"].count] : self.status ?: @"音乐库已保存到本机";
            UIAlertController *alert = [UIAlertController alertControllerWithTitle:stats ? @"收听统计信息" : @"你的更新" message:detail preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
            [self.host presentViewController:alert animated:YES completion:nil];
        }
    }];
}
- (void)showSettings {
    UIAlertController *settings = [UIAlertController alertControllerWithTitle:@"设置与隐私" message:@"自建歌单、红心和关注保存在这台设备。网易云登录凭据保存在系统钥匙串。" preferredStyle:UIAlertControllerStyleActionSheet];
    [settings addAction:[UIAlertAction actionWithTitle:@"编辑个人资料" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
        [self.host.navigationController pushViewController:[[ProfileViewController alloc] initWithService:self.authService] animated:YES];
    }]];
    [settings addAction:[UIAlertAction actionWithTitle:@"退出登录" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *action){ [self signOut]; }]];
    [settings addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
    settings.popoverPresentationController.sourceView = self.host.view;
    [self.host presentViewController:settings animated:YES completion:nil];
}
- (void)confirmSwitch {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"添加其他账户" message:@"退出当前会话后，登录或注册其他账户。此账户的本机歌单会保留。" preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"继续" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){[self signOut];}]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self.host presentViewController:alert animated:YES completion:nil];
}
- (void)signOut {
    NSError *error = nil;
    BOOL signedOut = self.authService.currentProfile.provider != AuthProviderNetEase ||
        [NCMAccountService.sharedService signOutWithError:&error];
    if (signedOut && [self.authService signOutWithError:&error]) {
        if (self.onReturnToWelcome) self.onReturnToWelcome();
        return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"退出登录失败"
        message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self.host presentViewController:alert animated:YES completion:nil];
}

@end
