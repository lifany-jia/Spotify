#import "HomeViewController.h"
#import "HomeFilterBar.h"
#import "../Library/LibraryDrawerController.h"
#import "../Auth/NCMAccountService.h"
#import "../Theme/SpotifyTheme.h"
#import "../Player/PlaybackService.h"
#import "../Player/MediaRepository.h"
#import <SDWebImage/UIImageView+WebCache.h>

static const NSTimeInterval MockLoadDuration = 1.2;

typedef NS_ENUM(NSInteger, HomeFilter) {
    HomeFilterAll,
    HomeFilterMusic,
    HomeFilterPodcasts,
};

@interface HomeViewController ()

@property (nonatomic, strong) UIScrollView *feedScroll;
@property (nonatomic, strong) UIStackView *feed;
@property (nonatomic) HomeFilter filter;
@property (nonatomic, strong) NSMutableDictionary<NSNumber *, NSArray<SearchItem *> *> *shelves;
@property (nonatomic) NSTimeInterval lastLoad;
@property (nonatomic) int64_t feedUserID;
@property (nonatomic) NSUInteger playRequest;
@property (nonatomic, strong) MediaRepository *media;
@property (nonatomic, getter=isLoading) BOOL loading;

@end

@implementation HomeViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    HomeFilterBar *filters = [[HomeFilterBar alloc] initWithFrame:CGRectZero];
    __weak typeof(self) weakSelf = self;
    filters.openAccount = ^{
        [LibraryDrawerController showFrom:weakSelf service:weakSelf.authService status:nil onReturn:weakSelf.onReturnToWelcome];
    };
    filters.selectionChanged = ^(NSInteger index) {
        HomeViewController *controller = weakSelf;
        controller.filter = (HomeFilter)index;
        [controller renderFeed];
        UIScrollView *scroll = controller.feedScroll;
        UIEdgeInsets inset = scroll.adjustedContentInset;
        [scroll setContentOffset:CGPointMake(-inset.left, -inset.top) animated:NO];
    };
    UIBarButtonItem *filterItem = [[UIBarButtonItem alloc] initWithCustomView:filters];
    filterItem.hidesSharedBackground = YES;
    self.navigationItem.leftBarButtonItem = filterItem;

    UIScrollView *scroll = [UIScrollView new];
    scroll.topEdgeEffect.style = UIScrollEdgeEffectStyle.softStyle;
    UIScrollEdgeElementContainerInteraction *edge = [UIScrollEdgeElementContainerInteraction new];
    edge.scrollView = scroll;
    edge.edge = UIRectEdgeTop;
    [filterItem.customView addInteraction:edge];
    self.feedScroll = scroll;
    scroll.accessibilityIdentifier = @"home.feed";
    scroll.backgroundColor = SpotifyTheme.backgroundColor;
    scroll.alwaysBounceVertical = YES;
    UIRefreshControl *refresh = [UIRefreshControl new];
    [refresh addTarget:self action:@selector(loadHome) forControlEvents:UIControlEventValueChanged];
    scroll.refreshControl = refresh;
    scroll.directionalLockEnabled = YES;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [self setContentScrollView:scroll forEdge:NSDirectionalRectEdgeAll];

    self.feed = [self stackWithAxis:UILayoutConstraintAxisVertical spacing:SpotifySpaceXLarge];
    self.feed.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:self.feed];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.feed.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:SpotifySpaceMedium],
        [self.feed.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-SpotifySpaceXLarge],
        [self.feed.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor],
        [self.feed.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor],
        [self.feed.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
    ]];

    if (![NSProcessInfo.processInfo.arguments containsObject:@"-FakeSearch"]) {
        self.media = [MediaRepository new];
        self.shelves = [NSMutableDictionary dictionary];
        [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(accountChanged:)
            name:NCMAccountDidChangeNotification object:nil];
    }
    if (!self.media) [self loadHome];
}

- (void)accountChanged:(NSNotification *)notification {
    if (self.view.window && self.feedUserID != self.media.homeUserID) [self loadHome];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.media && (!self.lastLoad || self.media.homeUserID != self.feedUserID ||
                       NSProcessInfo.processInfo.systemUptime - self.lastLoad >= 45)) [self loadHome];
}

- (void)loadHome {
    if (self.isLoading) return;
    self.loading = YES;
    if (!self.media) {
        [self renderFeed];
        __weak typeof(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(MockLoadDuration * NSEC_PER_SEC)),
                       dispatch_get_main_queue(), ^{
            weakSelf.loading = NO;
            [weakSelf.feedScroll.refreshControl endRefreshing];
            [weakSelf renderFeed];
        });
        return;
    }
    self.lastLoad = NSProcessInfo.processInfo.systemUptime;
    int64_t userID = self.media.homeUserID;
    if (userID != self.feedUserID) {
        [self.shelves removeObjectForKey:@(HomeShelfDailySongs)];
        [self.shelves removeObjectForKey:@(HomeShelfDailyPlaylists)];
    }
    BOOL accountChanged = self.feedUserID != userID;
    self.feedUserID = userID;
    if (!self.shelves.count || accountChanged) [self renderFeed];
    dispatch_group_t loads = dispatch_group_create();
    for (HomeShelf shelf = userID ? HomeShelfDailySongs : HomeShelfRecommended; shelf <= HomeShelfPodcasts; shelf++) {
        dispatch_group_enter(loads);
        [self.media loadShelf:shelf completion:^(NSArray<SearchItem *> *items, NSError *error) {
            if (!error && items.count && userID == self.media.homeUserID) self.shelves[@(shelf)] = items;
            dispatch_group_leave(loads);
        }];
    }
    dispatch_group_notify(loads, dispatch_get_main_queue(), ^{
        self.loading = NO;
        if (userID != self.media.homeUserID) { [self loadHome]; return; }
        [self.feedScroll.refreshControl endRefreshing];
        [self renderFeed];
        NSArray *songs = self.shelves[@(HomeShelfNewSongs)];
        PlaybackService *player = PlaybackService.sharedService;
        if (!player.currentTrack && songs.count) [player setQueue:songs selected:songs.firstObject autoplay:NO];
    });
}

- (void)retryShelf:(UIButton *)button {
    if (self.isLoading) return;
    button.enabled = NO;
    HomeShelf shelf = (HomeShelf)button.tag;
    NSTimeInterval generation = self.lastLoad;
    int64_t userID = self.feedUserID;
    [self.media loadShelf:shelf completion:^(NSArray<SearchItem *> *items, NSError *error) {
        if (generation != self.lastLoad || userID != self.media.homeUserID) return;
        if (!error && items.count) self.shelves[@(shelf)] = items;
        [self renderFeed];
    }];
}

- (void)renderFeed {
    if (self.media) {
        for (UIView *view in self.feed.arrangedSubviews) [view removeFromSuperview];
        NSArray *titles = @[@"每日推荐歌曲", @"每日推荐歌单", @"为你推荐的歌单", @"新歌推荐", @"精品歌单", @"音乐排行榜", @"播客推荐"];
        HomeShelf first = self.filter == HomeFilterPodcasts ? HomeShelfPodcasts :
            (self.feedUserID ? HomeShelfDailySongs : HomeShelfRecommended);
        HomeShelf last = self.filter == HomeFilterMusic ? HomeShelfCharts : HomeShelfPodcasts;
        NSMutableArray *shortcuts = [NSMutableArray array];
        NSMutableSet *seen = [NSMutableSet set];
        for (NSUInteger i = 0; i < 24 && shortcuts.count < 6; i++) {
            for (HomeShelf shelf = first; shelf <= last && shortcuts.count < 6; shelf++) {
                NSArray *items = self.shelves[@(shelf)];
                if (i >= items.count) continue;
                SearchItem *item = items[i];
                NSString *key = [NSString stringWithFormat:@"%ld-%lld", (long)item.kind,
                    item.kind == SearchKindPlaylist ? ((HomePlaylist *)item).playlistID : item.songID];
                if ([seen containsObject:key]) continue;
                [seen addObject:key];
                [shortcuts addObject:item];
            }
        }
        UIStackView *grid = [self shortcutGrid:nil tracks:shortcuts.count ? shortcuts : nil];
        [self addSideMarginsToStack:grid];
        [self.feed addArrangedSubview:grid];
        for (HomeShelf shelf = first; shelf <= last; shelf++) {
            NSArray *items = self.shelves[@(shelf)];
            UIStackView *section = [self sectionWithTitle:titles[shelf] items:nil index:shelf tracks:items];
            [self.feed addArrangedSubview:section];
            if (!items.count && !self.loading) {
                UIButton *retry = [UIButton buttonWithType:UIButtonTypeSystem];
                [retry setTitle:@"重新加载" forState:UIControlStateNormal];
                retry.tag = shelf;
                [retry addTarget:self action:@selector(retryShelf:) forControlEvents:UIControlEventTouchUpInside];
                [section addArrangedSubview:retry];
            }
        }
        return;
    }
    NSArray<NSArray<NSString *> *> *musicShortcuts = @[
        @[@"收藏的歌曲", @"heart.fill"], @[@"最近播放", @"clock.arrow.circlepath"],
        @[@"晨间电台", @"sun.horizon.fill"], @[@"夜跑节拍", @"figure.run"],
        @[@"独立新声", @"guitars.fill"], @[@"专注时刻", @"headphones"],
    ];
    NSArray<NSArray<NSString *> *> *podcastShortcuts = @[
        @[@"收藏的播客", @"bookmark.fill"], @[@"最近收听", @"clock.arrow.circlepath"],
        @[@"通勤路上", @"tram.fill"], @[@"睡前故事", @"moon.stars.fill"],
    ];
    NSArray<NSString *> *headings = @[@"今天听这些", @"慢下来", @"换个节奏", @"播客推荐"];
    NSArray<NSArray<NSArray<NSString *> *> *> *playlists = @[
        @[@[@"日落公路", @"sun.max.fill", @"适合开车的独立流行"],
          @[@"城南的风", @"wind", @"轻盈的华语新声"],
          @[@"午夜月台", @"tram.fill", @"深夜电子与氛围音乐"],
          @[@"周末漫游", @"map.fill", @"一路听到周末"]],
        @[@[@"窗边爵士", @"music.quarternote.3", @"钢琴、贝斯与刷鼓"],
          @[@"雨落之前", @"cloud.rain.fill", @"雨天的原声吉他"],
          @[@"海岸来信", @"water.waves", @"海边的安静旋律"],
          @[@"低声耳语", @"moon.stars.fill", @"适合睡前的轻音乐"]],
        @[@[@"合成器之夜", @"waveform", @"复古合成器流行"],
          @[@"低音穿行", @"speaker.wave.3.fill", @"让低音带动节奏"],
          @[@"车库现场", @"guitars.fill", @"来自练团室的摇滚"],
          @[@"逆风快跑", @"bolt.fill", @"适合跑步的快节奏"]],
        @[@[@"城市散步", @"building.2.fill", @"街巷里的城市故事"],
          @[@"翻开一页", @"book.fill", @"每周聊一本书"],
          @[@"今晚聊点啥", @"mic.fill", @"关于日常的闲谈"],
          @[@"漫游星空", @"sparkles", @"从地球聊到宇宙"]],
    ];

    for (UIView *view in self.feed.arrangedSubviews) {
        [view removeFromSuperview];
    }
    self.feed.accessibilityElementsHidden = self.isLoading;

    BOOL podcasts = self.filter == HomeFilterPodcasts;
    UIStackView *grid = [self shortcutGrid:podcasts ? podcastShortcuts : musicShortcuts tracks:nil];
    [self addSideMarginsToStack:grid];
    [self.feed addArrangedSubview:grid];

    NSUInteger podcastIndex = headings.count - 1;
    NSUInteger start = podcasts ? podcastIndex : 0;
    NSUInteger end = self.filter == HomeFilterMusic ? podcastIndex : headings.count;
    for (NSUInteger index = start; index < end; index++) {
        [self.feed addArrangedSubview:[self sectionWithTitle:headings[index] items:playlists[index] index:index tracks:nil]];
    }
}

- (UIStackView *)shortcutGrid:(NSArray<NSArray<NSString *> *> *)shortcuts tracks:(NSArray<SearchItem *> *)tracks {
    UIStackView *grid = [self stackWithAxis:UILayoutConstraintAxisVertical spacing:SpotifySpaceMedium];
    NSArray<UIColor *> *palette = SpotifyTheme.homeArtworkColors;

    BOOL placeholder = self.media ? !tracks.count : self.isLoading;
    NSUInteger count = shortcuts ? shortcuts.count : (tracks.count ?: 6);
    grid.accessibilityElementsHidden = placeholder;
    for (NSUInteger index = 0; index < count; index += 2) {
        UIStackView *row = [self stackWithAxis:UILayoutConstraintAxisHorizontal spacing:SpotifySpaceMedium];
        row.distribution = UIStackViewDistributionFillEqually;
        for (NSUInteger column = 0; column < 2; column++) {
            NSUInteger itemIndex = index + column;
            if (itemIndex >= count) break;
            SearchItem *track = tracks[itemIndex];
            NSArray<NSString *> *item = track ? @[track.title, @"music.note"] : shortcuts[itemIndex];
            UIStackView *tile = [self stackWithAxis:UILayoutConstraintAxisHorizontal spacing:SpotifySpaceMedium];
            tile.alignment = UIStackViewAlignmentCenter;
            tile.layoutMarginsRelativeArrangement = YES;
            tile.insetsLayoutMarginsFromSafeArea = NO;
            tile.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, 0, 0, SpotifySpaceMedium);
            tile.backgroundColor = SpotifyTheme.homeTileColor;
            tile.layer.cornerRadius = SpotifyHomeTileRadius;
            tile.clipsToBounds = YES;

            UIView *artwork = [self artworkWithSymbol:item[1]
                                                color:palette[itemIndex % palette.count]
                                                 size:SpotifyHomeShortcutSize
                                           symbolSize:SpotifySpaceXLarge
                                              loading:placeholder];
            UIView *title;
            if (placeholder) {
                title = [self placeholderForStyle:UIFontTextStyleSubheadline width:SpotifyTouchSize];
            } else {
                UILabel *label = [self label:item[0] style:UIFontTextStyleSubheadline heading:NO];
                label.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleSubheadline];
                title = label;
            }
            [tile addArrangedSubview:artwork];
            [tile addArrangedSubview:title];
            [row addArrangedSubview:tile];
            if (track) [self configureCard:tile artwork:artwork track:track queue:tracks];
        }
        [grid addArrangedSubview:row];
    }
    return grid;
}

- (UIStackView *)sectionWithTitle:(NSString *)title
                           items:(NSArray<NSArray<NSString *> *> *)items
                           index:(NSUInteger)index tracks:(NSArray<SearchItem *> *)tracks {
    UIStackView *section = [self stackWithAxis:UILayoutConstraintAxisVertical spacing:SpotifySpaceMedium];
    UIStackView *heading = [self stackWithAxis:UILayoutConstraintAxisVertical spacing:0];
    heading.alignment = UIStackViewAlignmentLeading;
    [self addSideMarginsToStack:heading];
    BOOL placeholder = self.media ? !tracks.count : self.isLoading;
    [heading addArrangedSubview:!self.media && self.isLoading
        ? [self placeholderForStyle:UIFontTextStyleTitle2 width:SpotifyHomeArtworkSize]
        : [self label:title style:UIFontTextStyleTitle2 heading:YES]];
    [section addArrangedSubview:heading];

    UIScrollView *scroll = [UIScrollView new];
    scroll.accessibilityIdentifier = [NSString stringWithFormat:@"home.playlists.%lu", (unsigned long)index];
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.directionalLockEnabled = YES;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    scroll.userInteractionEnabled = !placeholder;
    scroll.accessibilityElementsHidden = placeholder;
    [section addArrangedSubview:scroll];

    UIStackView *cards = [self stackWithAxis:UILayoutConstraintAxisHorizontal spacing:SpotifySpaceMedium];
    cards.alignment = UIStackViewAlignmentTop;
    cards.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:cards];
    [NSLayoutConstraint activateConstraints:@[
        [cards.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor],
        [cards.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor],
        [cards.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:SpotifySpaceLarge],
        [cards.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-SpotifySpaceLarge],
        [cards.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor],
    ]];

    NSArray<UIColor *> *palette = SpotifyTheme.homeArtworkColors;
    NSUInteger count = items ? items.count : (tracks.count ?: 4);
    for (NSUInteger itemIndex = 0; itemIndex < count; itemIndex++) {
        SearchItem *track = tracks.count ? tracks[itemIndex] : nil;
        NSArray<NSString *> *item = track ? @[track.title, @"music.note", track.subtitle] : items[itemIndex];
        UIColor *color = palette[(index + itemIndex) % palette.count];
        UIStackView *card = [self playlistCardWithTitle:item[0] symbol:item[1] subtitle:item[2] color:color placeholder:placeholder];
        [cards addArrangedSubview:card];
        if (track) [self configureCard:card artwork:card.arrangedSubviews.firstObject track:track queue:tracks];
    }
    return section;
}

- (UIStackView *)playlistCardWithTitle:(NSString *)title symbol:(NSString *)symbol
                             subtitle:(NSString *)subtitle color:(UIColor *)color placeholder:(BOOL)placeholder {
    UIStackView *card = [self stackWithAxis:UILayoutConstraintAxisVertical spacing:SpotifySpaceSmall];
    card.alignment = UIStackViewAlignmentLeading;
    UIView *artwork = [self artworkWithSymbol:symbol color:color size:SpotifyHomeArtworkSize
                                  symbolSize:SpotifyTouchSize loading:placeholder];
    artwork.layer.cornerRadius = SpotifyHomeTileRadius;
    [card addArrangedSubview:artwork];
    [card setCustomSpacing:SpotifySpaceMedium afterView:artwork];

    UIView *caption = placeholder
        ? [self placeholderForStyle:UIFontTextStyleSubheadline width:SpotifyPlaySize]
        : [self label:title style:UIFontTextStyleSubheadline heading:NO];
    UIView *detail;
    if (placeholder) {
        detail = [self placeholderForStyle:UIFontTextStyleCaption1 width:SpotifyHomeArtworkSize - SpotifySpaceXLarge];
    } else {
        UILabel *label = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
        label.text = subtitle;
        label.numberOfLines = 1;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        detail = label;
    }
    [card addArrangedSubview:caption];
    [card addArrangedSubview:detail];
    [NSLayoutConstraint activateConstraints:@[
        [caption.widthAnchor constraintLessThanOrEqualToAnchor:artwork.widthAnchor],
        [detail.widthAnchor constraintLessThanOrEqualToAnchor:artwork.widthAnchor],
    ]];
    return card;
}

- (void)configureCard:(UIView *)card artwork:(UIView *)artwork track:(SearchItem *)track queue:(NSArray *)queue {
    UIImageView *cover = [[UIImageView alloc] initWithFrame:artwork.bounds];
    cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    artwork.clipsToBounds = YES;
    cover.contentMode = UIViewContentModeScaleAspectFill;
    [artwork addSubview:cover];
    [cover sd_setImageWithURL:track.artworkURL];
    __weak typeof(self) weakSelf = self;
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom primaryAction:[UIAction actionWithHandler:^(UIAction *action) {
        typeof(self) owner = weakSelf;
        NSUInteger request = ++owner.playRequest;
        if (track.kind == SearchKindPlaylist) {
            [owner.media loadPlaylist:(HomePlaylist *)track completion:^(NSArray<SearchItem *> *songs, NSError *error) {
                if (request != owner.playRequest || !owner.view.window) return;
                if (!error && songs.count) {
                    [PlaybackService.sharedService setQueue:songs selected:songs.firstObject autoplay:YES playlistTitle:track.title];
                } else {
                    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"歌单暂时无法播放"
                        message:error.localizedDescription preferredStyle:UIAlertControllerStyleAlert];
                    [alert addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
                    [owner presentViewController:alert animated:YES completion:nil];
                }
            }];
        } else {
            NSPredicate *songs = [NSPredicate predicateWithFormat:@"kind == %d", SearchKindSong];
            [PlaybackService.sharedService setQueue:[queue filteredArrayUsingPredicate:songs] selected:track autoplay:YES];
        }
    }]];
    button.accessibilityLabel = track.title;
    button.frame = card.bounds;
    button.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [card addSubview:button];
}

- (UIView *)artworkWithSymbol:(NSString *)symbol color:(UIColor *)color size:(CGFloat)size
                   symbolSize:(CGFloat)symbolSize loading:(BOOL)loading {
    UIView *artwork = [UIView new];
    artwork.backgroundColor = loading ? SpotifyTheme.homeSkeletonColor : color;
    [NSLayoutConstraint activateConstraints:@[
        [artwork.widthAnchor constraintEqualToConstant:size],
        [artwork.heightAnchor constraintEqualToConstant:size],
    ]];
    if (!loading) {
        UIImageView *icon = [[UIImageView alloc] initWithImage:[SpotifyTheme symbol:symbol pointSize:symbolSize]];
        icon.tintColor = SpotifyTheme.textColor;
        icon.translatesAutoresizingMaskIntoConstraints = NO;
        [artwork addSubview:icon];
        [NSLayoutConstraint activateConstraints:@[
            [icon.centerXAnchor constraintEqualToAnchor:artwork.centerXAnchor],
            [icon.centerYAnchor constraintEqualToAnchor:artwork.centerYAnchor],
        ]];
    }
    return artwork;
}

- (UIView *)placeholderForStyle:(UIFontTextStyle)style width:(CGFloat)width {
    UIView *placeholder = [UIView new];
    placeholder.backgroundColor = SpotifyTheme.homeSkeletonColor;
    placeholder.layer.cornerRadius = SpotifySpaceSmall;
    NSLayoutConstraint *preferredWidth = [placeholder.widthAnchor constraintEqualToConstant:width];
    preferredWidth.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        preferredWidth,
        [placeholder.heightAnchor constraintEqualToConstant:[SpotifyTheme fontForTextStyle:style].lineHeight],
    ]];
    return placeholder;
}

- (UILabel *)label:(NSString *)text style:(UIFontTextStyle)style heading:(BOOL)heading {
    UILabel *label = [SpotifyTheme labelForTextStyle:style color:SpotifyTheme.textColor];
    label.text = text;
    label.numberOfLines = 0;
    if (heading) label.accessibilityTraits |= UIAccessibilityTraitHeader;
    return label;
}

- (UIStackView *)stackWithAxis:(UILayoutConstraintAxis)axis spacing:(CGFloat)spacing {
    UIStackView *stack = [UIStackView new];
    stack.axis = axis;
    stack.spacing = spacing;
    return stack;
}

- (void)addSideMarginsToStack:(UIStackView *)stack {
    stack.layoutMarginsRelativeArrangement = YES;
    stack.insetsLayoutMarginsFromSafeArea = NO;
    stack.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, SpotifySpaceLarge, 0, SpotifySpaceLarge);
}

@end
