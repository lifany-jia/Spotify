#import "LibraryViewController.h"
#import "LibraryStore.h"
#import "LibrarySearch.h"
#import "LibraryEntryCell.h"
#import "PlaylistHeaderView.h"
#import "../Theme/SpotifyFilterButton.h"
#import "LibraryDrawerController.h"
#import "LibraryDiscoveryController.h"
#import "NCMPlaylistRepository.h"
#import "../Player/MediaRepository.h"
#import "NCMLibraryService.h"
#import "../Auth/NCMAccountService.h"
#import "../Auth/Forms/AuthAvatarView.h"
#import "../Auth/Forms/ProfileViewController.h"
#import "../Auth/NCMQRLoginViewController.h"
#import "../Player/PlaybackService.h"
#import "../Search/SearchItemCell.h"
#import "../Theme/SpotifyTheme.h"

@interface LikedSongsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) id<AuthService> authService;
@property (nonatomic, strong) UILabel *status;
@property (nonatomic, strong) UIButton *loginButton;
@property (nonatomic, strong) UIButton *retryButton;
@property (nonatomic, strong) UIStackView *message;
@property (nonatomic, strong) NCMLibraryService *library;
@property (nonatomic, strong) NCMProfile *profile;
@property (nonatomic, copy) NSArray<SearchItem *> *songs;
@property (nonatomic) BOOL loading;
@property (nonatomic) BOOL ownedPlaylist;
@property (nonatomic, strong) NSURL *explicitCover;
@property (nonatomic, strong) UIImage *placeholder;
@property (nonatomic, strong) PlaylistHeaderView *hero;
@end

@implementation LikedSongsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    BOOL liked = !self.title;
    if (liked) self.title = @"我喜欢的音乐";
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.library = [NCMLibraryService new];
    if (liked) self.songs = [LibraryStore itemsIn:@"likes"];
    [self setUpTable];
    self.navigationItem.titleView = [UIView new];
    self.hero = [[PlaylistHeaderView alloc] initWithTitle:self.title owner:self.ownedPlaylist ? self.authService.currentProfile : nil];
    [self.hero.playButton addTarget:self action:@selector(playAll) forControlEvents:UIControlEventTouchUpInside];
    self.table.tableHeaderView = self.hero;
    [self refreshHeader];
    [self setUpMessage];
    if (!liked) { self.status.text = @"歌单里还没有歌曲"; self.message.hidden = self.songs.count > 0; self.loginButton.hidden = self.retryButton.hidden = YES; return; }
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(accountDidChange)
        name:NCMAccountDidChangeNotification object:NCMAccountService.sharedService];
    [self accountDidChange];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.profile && !self.loading) [self reloadLikedSongs];
}

- (void)playAll {
    if (self.songs.count) [PlaybackService.sharedService setQueue:self.songs selected:self.songs.firstObject autoplay:YES playlistTitle:self.title];
}
- (void)setSongs:(NSArray<SearchItem *> *)songs {
    _songs = [songs copy];
    self.table.tableFooterView = _songs.count ? nil : self.message;
    [self refreshHeader];
}
- (void)refreshHeader {
    [self.hero showArtworkURL:self.explicitCover ?: self.songs.firstObject.artworkURL
                  placeholder:self.placeholder songCount:self.songs.count];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat bottom = self.view.safeAreaInsets.bottom + SpotifyTabFadeExtension + SpotifySpaceMedium;
    if (self.table.contentInset.bottom != bottom) {
        self.table.contentInset = UIEdgeInsetsMake(0, 0, bottom, 0);
    }
    CGFloat width = CGRectGetWidth(self.table.bounds);
    CGFloat height = MIN(width * 1.18, CGRectGetHeight(self.view.bounds) * 0.72);
    if (self.hero && height > 0 && !CGSizeEqualToSize(self.hero.bounds.size, CGSizeMake(width,height))) {
        self.hero.frame = CGRectMake(0,0,width,height);
        self.table.tableHeaderView = self.hero;
    }
}
- (void)setUpTable {
    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.translatesAutoresizingMaskIntoConstraints = NO;
    self.table.backgroundColor = UIColor.clearColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.table registerClass:SearchItemCell.class forCellReuseIdentifier:@"likedSong"];
    [self.view addSubview:self.table];
    [NSLayoutConstraint activateConstraints:@[
        [self.table.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];
}

- (void)setUpMessage {
    self.status = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    self.status.textAlignment = NSTextAlignmentCenter;
    self.status.numberOfLines = 0;

    __weak typeof(self) weakSelf = self;
    UIButtonConfiguration *login = UIButtonConfiguration.prominentGlassButtonConfiguration;
    login.title = @"网易云扫码登录";
    self.loginButton = [UIButton buttonWithConfiguration:login primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
        NCMQRLoginViewController *qr = [NCMQRLoginViewController new];
        qr.expectedUserID = weakSelf.authService.currentProfile.netEaseUserID;
        [weakSelf.navigationController pushViewController:qr animated:YES];
    }]];
    UIButtonConfiguration *retry = UIButtonConfiguration.glassButtonConfiguration;
    retry.title = @"重试";
    self.retryButton = [UIButton buttonWithConfiguration:retry primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
        if (weakSelf.profile) [weakSelf reloadLikedSongs];
        else [NCMAccountService.sharedService restoreSessionForUserID:weakSelf.authService.currentProfile.netEaseUserID];
    }]];

    self.message = [[UIStackView alloc] initWithArrangedSubviews:@[self.status, self.loginButton, self.retryButton]];
    self.message.axis = UILayoutConstraintAxisVertical;
    self.message.alignment = UIStackViewAlignmentCenter;
    self.message.spacing = SpotifySpaceLarge;
    self.message.layoutMargins = UIEdgeInsetsMake(SpotifySpaceLarge,SpotifySpaceLarge,SpotifySpaceLarge,SpotifySpaceLarge);
    self.message.layoutMarginsRelativeArrangement = YES;
    self.message.frame = CGRectMake(0,0,self.view.bounds.size.width,SpotifyHomeArtworkSize);
    self.table.tableFooterView = self.songs.count ? nil : self.message;
}

- (void)accountDidChange {
    NCMAccountService *account = NCMAccountService.sharedService;
    AuthProfile *local = self.authService.currentProfile;
    BOOL netEase = local.provider == AuthProviderNetEase;
    NCMProfile *profile = netEase && account.profile.userID == local.netEaseUserID ? account.profile : nil;
    if (profile != self.profile) {
        [self.library cancel];
        self.loading = NO;
        self.profile = profile;
        self.songs = [LibraryStore itemsIn:@"likes"];
        [self.table reloadData];
    }

    self.loginButton.hidden = !netEase || profile != nil || account.isCheckingSession;
    self.retryButton.hidden = YES;
    if (profile) {
        if (!self.loading && self.songs.count == 0) [self reloadLikedSongs];
        return;
    }
    self.message.hidden = self.songs.count > 0;
    self.status.text = netEase ? account.statusMessage ?: @"重新扫码以同步你喜欢的歌曲"
                              : @"使用网易云账号登录后可同步喜欢的歌曲";
    self.retryButton.hidden = !netEase || !account.canRetrySession;
}

- (void)reloadLikedSongs {
    self.loading = YES;
    self.message.hidden = self.songs.count > 0;
    self.retryButton.hidden = YES;
    self.status.text = @"正在同步喜欢的歌曲…";

    __weak typeof(self) weakSelf = self;
    [self.library loadLikedSongsForUser:self.profile.userID completion:^(NSArray<SearchItem *> *songs, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self.loading = NO;
        if (!error) {
            NSMutableArray *merged = [[LibraryStore itemsIn:@"likes"] mutableCopy];
            NSArray *ids = [merged valueForKey:@"songID"];
            for (SearchItem *song in songs) if (![ids containsObject:@(song.songID)]) [merged addObject:song];
            self.songs = merged;
            [self.table reloadData];
        }
        self.message.hidden = self.songs.count > 0;
        self.status.text = error ? @"同步失败，请重试" : @"还没有喜欢的歌曲";
        self.retryButton.hidden = !error;
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.songs.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SearchItemCell *cell = [tableView dequeueReusableCellWithIdentifier:@"likedSong" forIndexPath:indexPath];
    [cell configureWithItem:self.songs[indexPath.row] preview:YES];
    cell.accessibilityIdentifier = @"library.likedSong";
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    SearchItem *song = self.songs[indexPath.row];
    [PlaybackService.sharedService setQueue:self.songs selected:song autoplay:YES playlistTitle:self.title];
}

@end

@interface LibraryViewController () <UITableViewDelegate, UITableViewDataSource, UISearchBarDelegate, UISearchControllerDelegate>
@property(nonatomic,strong) UITableView *table;
@property(nonatomic,strong) UIStackView *filters;
@property(nonatomic,strong) AuthAvatarView *avatar;
@property(nonatomic) CGPoint libraryOffset;
@property(nonatomic) BOOL searching;
@property(nonatomic,strong) UIBarButtonItem *heading;
@property(nonatomic,copy) NSArray *actions;
@property(nonatomic,copy) NSArray<NSDictionary *> *rows;
@property(nonatomic,copy) NSArray<NSDictionary *> *searchableRows;
@property(nonatomic,copy) NSArray<SearchItem *> *cloud;
@property(nonatomic,copy) NSString *syncStatus;
@property(nonatomic) NSInteger filter;
@end

@implementation LibraryViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"音乐库";
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.avatar = [[AuthAvatarView alloc] initWithSize:SpotifyHomeGlassControlSize];
    self.avatar.userInteractionEnabled = YES;
    self.avatar.accessibilityLabel = @"账户菜单";
    self.avatar.accessibilityTraits = UIAccessibilityTraitButton;
    [self.avatar addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openDrawer)]];
    UILabel *title = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle1 color:SpotifyTheme.textColor];
    title.text = self.title;
    UIStackView *heading = [[UIStackView alloc] initWithArrangedSubviews:@[self.avatar,title]];
    heading.spacing = SpotifySpaceMedium;
    heading.alignment = UIStackViewAlignmentCenter;
    self.heading = [[UIBarButtonItem alloc] initWithCustomView:heading];
    self.heading.hidesSharedBackground = YES;
    UIBarButtonItem *add = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(showCreate)];
    add.hidesSharedBackground = YES;
    add.tintColor = SpotifyTheme.textColor;
    self.actions = @[add];
    [self restoreHeading];

    self.definesPresentationContext = YES;
    self.navigationItem.preferredSearchBarPlacement = UINavigationItemSearchBarPlacementIntegratedButton;
    self.navigationItem.searchBarPlacementAllowsToolbarIntegration = NO;
    self.navigationItem.searchBarPlacementAllowsExternalIntegration = NO;
    UISearchController *controller = [[UISearchController alloc] initWithSearchResultsController:nil];
    controller.delegate = self;
    controller.obscuresBackgroundDuringPresentation = NO;
    controller.hidesNavigationBarDuringPresentation = YES;
    UISearchBar *bar = controller.searchBar;
    bar.placeholder = @"搜索音乐库";
    bar.delegate = self;
    bar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    bar.autocorrectionType = UITextAutocorrectionTypeNo;
    bar.searchTextField.clearButtonMode = UITextFieldViewModeAlways;
    self.navigationItem.searchController = controller;
    self.navigationItem.searchBarPlacementBarButtonItem.hidesSharedBackground = YES;
    self.filters = [UIStackView new];
    self.filters.spacing = SpotifySpaceMedium;
    for (NSString *name in @[@"歌单",@"艺人"]) {
        SpotifyFilterButton *button = [[SpotifyFilterButton alloc] initWithTitle:name];
        button.tag = self.filters.arrangedSubviews.count + 1;
        [button addTarget:self action:@selector(filterTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self.filters addArrangedSubview:button];
    }
    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.delegate = self;
    self.table.dataSource = self;
    self.table.backgroundColor = UIColor.clearColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.contentInset = UIEdgeInsetsMake(SpotifyHomeGlassControlSize + 2*SpotifySpaceMedium,0,0,0);
    self.table.topEdgeEffect.style = UIScrollEdgeEffectStyle.softStyle;
    UIScrollEdgeElementContainerInteraction *edge = [UIScrollEdgeElementContainerInteraction new];
    edge.scrollView = self.table;
    edge.edge = UIRectEdgeTop;
    [self.filters addInteraction:edge];
    [self.table registerClass:LibraryEntryCell.class forCellReuseIdentifier:@"entry"];
    for (UIView *v in @[self.table,self.filters]) { v.translatesAutoresizingMaskIntoConstraints = NO; [self.view addSubview:v]; }
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.filters.topAnchor constraintEqualToAnchor:safe.topAnchor constant:SpotifySpaceMedium],
        [self.filters.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:SpotifySpaceLarge],
        [self.table.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.table.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor]
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:NCMAccountDidChangeNotification object:nil];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.avatar showProfile:self.authService.currentProfile];
    [self refresh];
}
- (void)refresh {
    [self rebuild];
    int64_t owner = self.authService.currentProfile.netEaseUserID;
    if (!owner || NCMAccountService.sharedService.profile.userID != owner) { self.cloud = nil; [self rebuild]; return; }
    self.syncStatus = @"正在同步网易云歌单…";
    [[NCMPlaylistRepository new] loadPlaylistsForOwner:owner completion:^(NSArray *items, NSError *error) {
        if (NCMAccountService.sharedService.profile.userID != owner) return;
        if (!error) self.cloud = items;
        self.syncStatus = error.localizedDescription ?: @"网易云歌单已同步";
        [self rebuild];
    }];
}
- (void)filterTapped:(UIButton *)sender {
    self.filter = self.filter == sender.tag ? 0 : sender.tag;
    for (UIButton *button in self.filters.arrangedSubviews) button.selected = self.filter == button.tag;
    [[UISelectionFeedbackGenerator feedbackGeneratorForView:self.filters] selectionChanged];
    [self rebuild];
}
- (void)rebuild {
    NSInteger filter = self.searching ? 0 : self.filter;
    NSMutableArray *lists = [NSMutableArray array], *artists = [NSMutableArray array], *add = [NSMutableArray array];
    if (filter != 2) {
        [lists addObject:@{@"title":@"我喜欢的音乐",@"detail":@"歌单",@"icon":@"heart.fill",@"liked":@YES}];
        NSArray<SearchItem *> *recent = PlaybackService.sharedService.recentTracks ?: @[];
        [lists addObject:@{@"title":@"最近播放", @"detail":@"歌单", @"icon":@"clock.arrow.circlepath",
                           @"songs":recent, @"artwork":recent.firstObject.artworkURL ?: NSNull.null}];
        for (NSString *name in LibraryStore.playlists) {
            NSArray<SearchItem *> *songs = [LibraryStore itemsIn:[LibraryStore playlistKey:name]];
            NSURL *artwork = songs.firstObject.artworkURL;
            [lists addObject:@{@"title":name,@"detail":@"我的歌单",@"icon":@"music.note.list",@"list":name,@"artwork":artwork ?: NSNull.null}];
        }
        for (SearchItem *p in self.cloud) [lists addObject:@{@"title":p.title,@"detail":@"网易云歌单",@"icon":@"music.note.list",@"cloud":p}];
    }
    if (filter != 1) for (SearchItem *item in [LibraryStore itemsIn:@"following"]) {
        if (filter == 2 && item.kind != SearchKindArtist) continue;
        [artists addObject:@{@"title":item.title,@"detail":item.kind == SearchKindArtist ? @"艺人" : @"已添加的播客",@"followed":item,@"icon":item.kind == SearchKindArtist ? @"person.fill" : @"mic.fill"}];
    }
    if (filter != 1) [lists addObjectsFromArray:artists];
    NSArray *actions = filter == 1 ? @[@"新建歌单"] : filter == 2 ? @[@"添加艺人"] : @[@"添加艺人",@"添加播客",@"新建歌单"];
    for (NSString *name in actions) [add addObject:@{@"title":name,@"icon":@"plus",@"action":name}];
    if (self.searching) {
        self.searchableRows = lists;
        [self updateSearchResults];
        return;
    }
    self.rows = [lists arrayByAddingObjectsFromArray:add];
    [self.table reloadData];
}
- (void)updateSearchResults {
    self.rows = LibrarySearchRows(self.searchableRows,self.navigationItem.searchController.searchBar.text);
    [self.table reloadData];
    UILabel *empty = nil;
    if (!self.rows.count) {
        empty = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
        empty.textAlignment = NSTextAlignmentCenter;
        empty.text = @"没有找到匹配的音乐库条目";
    }
    self.table.backgroundView = empty;
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s { return self.rows.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    NSDictionary *row = self.rows[path.row];
    LibraryEntryCell *cell = [table dequeueReusableCellWithIdentifier:@"entry" forIndexPath:path];
    SearchItem *followed = row[@"followed"];
    SearchItem *source = followed ?: row[@"cloud"];
    NSURL *url = source.artworkURL ?: ([row[@"artwork"] isKindOfClass:NSURL.class] ? row[@"artwork"] : nil);
    BOOL artist = (followed && followed.kind == SearchKindArtist) || [row[@"action"] isEqual:@"添加艺人"];
    UIImage *placeholder = row[@"liked"] ? SpotifyTheme.likedSongsCover : [UIImage systemImageNamed:row[@"icon"]];
    [cell showTitle:row[@"title"] detail:row[@"detail"] artwork:url placeholder:placeholder round:artist];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    NSDictionary *row = self.rows[path.row];
    if (row[@"action"]) { [self performCreate:row[@"action"]]; return; }
    LikedSongsViewController *detail = [LikedSongsViewController new];
    detail.authService = self.authService;
    SearchItem *source = row[@"cloud"] ?: row[@"followed"];
    detail.explicitCover = source.artworkURL;
    detail.ownedPlaylist = row[@"list"] || row[@"cloud"];
    detail.placeholder = row[@"liked"] ? SpotifyTheme.likedSongsCover : nil;
    if (!row[@"liked"]) {
        detail.title = row[@"title"];
        detail.songs = row[@"songs"] ?: (row[@"list"] ? [LibraryStore itemsIn:[LibraryStore playlistKey:row[@"list"]]] : @[]);
    }
    [self.navigationController pushViewController:detail animated:YES];
    if (row[@"cloud"] || row[@"followed"]) {
        SearchItem *item = row[@"cloud"];
        HomePlaylist *playlist = [[HomePlaylist alloc] initWithTitle:item.title subtitle:@"" kind:SearchKindPlaylist artworkURL:item.artworkURL];
        playlist.playlistID = item.songID;
        [detail loadViewIfNeeded];
        detail.status.text = @"正在加载歌曲…";
        HomeItemsCompletion loaded = ^(NSArray *songs, NSError *error) {
            detail.songs = songs;
            [detail.table reloadData];
            detail.status.text = error.localizedDescription ?: @"歌单里还没有歌曲";
            detail.message.hidden = songs.count > 0;
        };
        MediaRepository *media = [MediaRepository new];
        if (row[@"followed"]) [media loadFollowedItem:row[@"followed"] completion:loaded];
        else [media loadPlaylist:playlist completion:loaded];
    }
}
- (void)restoreHeading {
    self.navigationItem.leftBarButtonItem = self.heading;
    self.navigationItem.rightBarButtonItems = self.actions;
    self.navigationItem.titleView = [UIView new];
}
- (void)willPresentSearchController:(UISearchController *)controller {
    self.libraryOffset = self.table.contentOffset;
    self.searching = YES;
    self.filters.hidden = YES;
    self.table.contentInset = UIEdgeInsetsZero;
    [self rebuild];
    [self.table setContentOffset:CGPointMake(0,-self.table.adjustedContentInset.top) animated:NO];
}
- (void)willDismissSearchController:(UISearchController *)controller {
    self.searching = NO;
    self.filters.hidden = NO;
    self.table.backgroundView = nil;
    self.table.contentInset = UIEdgeInsetsMake(SpotifyHomeGlassControlSize + 2*SpotifySpaceMedium,0,0,0);
    [self rebuild];
    [self.table setContentOffset:self.libraryOffset animated:NO];
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text { if (self.searching) [self updateSearchResults]; }
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar { [bar resignFirstResponder]; }
- (void)showCreate {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"添加到音乐库" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *name in @[@"新建歌单",@"添加艺人",@"添加播客"]) [sheet addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){ [self performCreate:name]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.actions.firstObject;
    [self presentViewController:sheet animated:YES completion:nil];
}
- (void)performCreate:(NSString *)name {
    if (![name isEqual:@"新建歌单"]) {
        LibraryDiscoveryController *vc = [LibraryDiscoveryController new];
        vc.kind = [name isEqual:@"添加艺人"] ? SearchKindArtist : SearchKindRadio;
        [self.navigationController pushViewController:vc animated:YES]; return;
    }
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:name message:nil preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *f){ f.placeholder = @"歌单名称"; }];
    [alert addAction:[UIAlertAction actionWithTitle:@"创建" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a){
        if ([LibraryStore createPlaylist:alert.textFields.firstObject.text]) [self rebuild];
        else [self message:@"无法创建歌单" detail:@"请输入尚未使用的歌单名称。"];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)message:(NSString *)title detail:(NSString *)message {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}
- (void)openDrawer {
    [LibraryDrawerController showFrom:self service:self.authService status:self.syncStatus onReturn:self.onReturnToWelcome];
}
@end
