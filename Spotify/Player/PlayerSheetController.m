#import "PlayerSheetController.h"
#import <SDWebImage/SDWebImage.h>
#import <AudioToolbox/AudioToolbox.h>
#import <SafariServices/SafariServices.h>
#import "PlaybackService.h"
#import "PlayerTimerController.h"
#import "NowPlayingViewController.h"
#import "../Theme/SpotifyTheme.h"
#import "../Library/PlaylistPickerViewController.h"
#import "../Auth/NCMAccountService.h"
#import "../Search/SearchItem.h"

@interface PlayerSheetController () <UISheetPresentationControllerDelegate>
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UILabel *sourceLabel;
@property (nonatomic, strong) UIView *indicator;
@property (nonatomic) BOOL showsQueue;
@property (nonatomic, weak) NowPlayingViewController *player;
@property (nonatomic) BOOL movingRow;
@property (nonatomic, strong) UIView *liftedRow;
@property (nonatomic, strong) UITableViewCell *sourceCell;
@property (nonatomic, strong) NSIndexPath *sourcePath;
@property (nonatomic) CGFloat fingerOffset;
@property (nonatomic, strong) UISelectionFeedbackGenerator *feedback;
@property (nonatomic, strong) PlaybackService *service;
@property (nonatomic, copy) NSArray<SearchItem *> *tracks;
@property (nonatomic, strong) SearchItem *song;
@property (nonatomic, copy) NSArray<NSString *> *options;
@end

@implementation PlayerSheetController
+ (void)presentFrom:(UIViewController *)presenter queue:(BOOL)queue {
    PlayerSheetController *controller = [[self alloc] initWithStyle:UITableViewStylePlain];
    controller.showsQueue = queue;
    controller.title = queue ? @"" : @"歌曲选项";
    controller.player = (NowPlayingViewController *)presenter;
    [self presentPanel:controller from:presenter queueHeight:queue];
}

+ (void)presentPanel:(UIViewController *)controller from:(UIViewController *)presenter queueHeight:(BOOL)queue {
    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    navigation.navigationBarHidden = YES;
    navigation.modalPresentationStyle = UIModalPresentationPageSheet;
    navigation.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UISheetPresentationController *sheet = navigation.sheetPresentationController;
    UISheetPresentationControllerDetent *initial = [UISheetPresentationControllerDetent customDetentWithIdentifier:@"player" resolver:^CGFloat(id<UISheetPresentationControllerDetentResolutionContext> context) {
        return context.maximumDetentValue * (queue ? 0.64 : 0.59);
    }];
    sheet.detents = @[initial, UISheetPresentationControllerDetent.largeDetent];
    sheet.prefersGrabberVisible = YES;
    if ([controller conformsToProtocol:@protocol(UISheetPresentationControllerDelegate)]) sheet.delegate = (id<UISheetPresentationControllerDelegate>)controller;
    [presenter presentViewController:navigation animated:YES completion:nil];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.service = PlaybackService.sharedService;
    self.options = @[@"分享", @"歌词 · 开启", @"添加至已点赞的歌曲", @"加入歌单", @"在此歌单中隐藏", @"从偏好概览中移除曲目", @"已添加至播放队列", @"转至播放队列", @"转至电台", @"转至专辑", @"转至艺人", @"前往艺人演唱会", @"查看歌曲制作人", @"播放模式", @"定时关闭", @"播放速度", @"音质", @"赞赏"];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.rowHeight = self.showsQueue ? SpotifyPlaySize : SpotifyMiniPlayerHeight;
    self.tableView.sectionHeaderTopPadding = 0;
    if (self.showsQueue) [self installQueueControls];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh) name:PlaybackServiceDidChangeNotification object:self.service];
    [self refresh];
}

- (void)sheetPresentationControllerDidChangeSelectedDetentIdentifier:(UISheetPresentationController *)sheet {
    BOOL large = [sheet.selectedDetentIdentifier isEqual:UISheetPresentationControllerDetentIdentifierLarge];
    self.navigationController.view.backgroundColor = large ? SpotifyTheme.playerColor : UIColor.clearColor;
}

- (void)installQueueControls {
    UIStackView *bar = [UIStackView new];
    bar.spacing = SpotifySpaceMedium;
    bar.distribution = UIStackViewDistributionFillEqually;
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *host = self.navigationController.view;
    [host addSubview:bar];
    for (NSString *title in @[@"随机播放", @"定时器"]) {
        BOOL shuffle = !bar.arrangedSubviews.count;
        UIButtonConfiguration *config = UIButtonConfiguration.glassButtonConfiguration;
        config.title = title;
        config.image = [UIImage systemImageNamed:shuffle ? @"shuffle" : @"timer"];
        config.imagePlacement = NSDirectionalRectEdgeTop;
        config.imagePadding = SpotifySpaceSmall;
        config.baseForegroundColor = SpotifyTheme.textColor;
        config.cornerStyle = UIButtonConfigurationCornerStyleMedium;
        UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
        [button addTarget:self action:shuffle ? @selector(shuffle:) : @selector(timer:) forControlEvents:UIControlEventTouchUpInside];
        [bar addArrangedSubview:button];
        if (shuffle) self.shuffleButton = button;
    }
    [NSLayoutConstraint activateConstraints:@[
        [bar.centerXAnchor constraintEqualToAnchor:host.centerXAnchor],
        [bar.bottomAnchor constraintEqualToAnchor:host.safeAreaLayoutGuide.bottomAnchor constant:-SpotifySpaceMedium],
        [bar.widthAnchor constraintEqualToAnchor:host.widthAnchor multiplier:0.58],
        [bar.heightAnchor constraintEqualToConstant:SpotifyMiniPlayerHeight]
    ]];
    self.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, SpotifyMiniPlayerHeight + SpotifySpaceLarge, 0);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.shuffleButton) [self.navigationController.view bringSubviewToFront:self.shuffleButton.superview];
}

- (void)shuffle:(UIButton *)sender { [self.service cyclePlaybackMode]; }
- (void)timer:(UIButton *)sender { [self performOption:4 source:sender]; }
- (void)toggleCurrent { [self.service togglePlayback]; }

- (void)buildHeader {
    UIStackView *header = [UIStackView new];
    header.axis = UILayoutConstraintAxisVertical;
    header.spacing = SpotifySpaceMedium;
    header.layoutMarginsRelativeArrangement = YES;
    header.layoutMargins = UIEdgeInsetsMake(SpotifySpaceXLarge, SpotifySpaceLarge, SpotifySpaceMedium, SpotifySpaceLarge);
    if (self.showsQueue) {
        UILabel *title = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
        title.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle2];
        title.text = @"队列";
        [header addArrangedSubview:title];
        UILabel *source = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
        source.text = [@"正在播放 " stringByAppendingString:self.service.playlistTitle ?: self.service.title];
        [header addArrangedSubview:source];
    }
    UIImageView *art = [UIImageView new];
    art.clipsToBounds = YES;
    art.layer.cornerRadius = SpotifySpaceSmall;
    art.contentMode = UIViewContentModeScaleAspectFill;
    [art sd_setImageWithURL:self.song.artworkURL placeholderImage:[UIImage systemImageNamed:@"music.note"]];
    [art.widthAnchor constraintEqualToConstant:SpotifyTouchSize + SpotifySpaceSmall].active = YES;
    [art.heightAnchor constraintEqualToAnchor:art.widthAnchor].active = YES;
    UILabel *name = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:self.showsQueue ? SpotifyTheme.accentColor : SpotifyTheme.textColor];
    name.text = self.song.title;
    UILabel *artist = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
    artist.text = self.song.subtitle;
    UIStackView *headline = [UIStackView new];
    headline.alignment = UIStackViewAlignmentCenter;
    headline.spacing = SpotifySpaceSmall;
    if (self.showsQueue) {
        self.indicator = [UIView new];
        CGFloat side = SpotifySpaceSmall - SpotifyHairline;
        CGFloat gap = SpotifyHairline;
        CGFloat height = ceil(name.font.capHeight);
        [self.indicator.widthAnchor constraintEqualToConstant:3 * side + 2 * gap].active = YES;
        [self.indicator.heightAnchor constraintEqualToConstant:height].active = YES;
        for (NSInteger i = 0; i < 3; i++) {
            CALayer *bar = [CALayer layer];
            bar.bounds = CGRectMake(0, 0, side, side);
            bar.anchorPoint = CGPointMake(0.5, 1);
            bar.position = CGPointMake(i * (side + gap) + side / 2, height);
            bar.backgroundColor = SpotifyTheme.accentColor.CGColor;
            [self.indicator.layer addSublayer:bar];
        }
        [headline addArrangedSubview:self.indicator];
    }
    [headline addArrangedSubview:name];
    [name setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[headline, artist]];
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = SpotifySpaceSmall;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[art, labels]];
    row.spacing = SpotifySpaceLarge;
    row.alignment = UIStackViewAlignmentCenter;
    [header addArrangedSubview:row];
    if (self.showsQueue) {
        self.playButton = [UIButton buttonWithType:UIButtonTypeSystem];
        self.playButton.tintColor = SpotifyTheme.backgroundColor;
        self.playButton.backgroundColor = SpotifyTheme.textColor;
        CGFloat diameter = SpotifyTouchSize - SpotifySpaceMedium;
        self.playButton.layer.cornerRadius = diameter / 2;
        [self.playButton.widthAnchor constraintEqualToConstant:diameter].active = YES;
        [self.playButton.heightAnchor constraintEqualToConstant:diameter].active = YES;
        [self.playButton addTarget:self action:@selector(toggleCurrent) forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:self.playButton];
        self.sourceLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
        [header addArrangedSubview:self.sourceLabel];
    } else {
        UIView *line = [UIView new];
        line.backgroundColor = SpotifyTheme.progressTrackColor;
        [line.heightAnchor constraintEqualToConstant:SpotifyHairline].active = YES;
        [header addArrangedSubview:line];
    }
    CGFloat height = [header systemLayoutSizeFittingSize:UILayoutFittingCompressedSize].height;
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    header.frame = CGRectMake(0, 0, self.tableView.bounds.size.width, height);
    self.tableView.tableHeaderView = header;
}

- (NSUInteger)queueIndexForRow:(NSUInteger)row {
    return self.service.upcomingRange.location + row;
}

- (void)refresh {
    if (self.movingRow || self.tableView.hasActiveDrag || self.tableView.hasActiveDrop) return;
    if (self.tracks != self.service.queue || self.song != self.service.currentTrack || !self.tableView.tableHeaderView) {
        self.tracks = self.service.queue;
        self.song = self.service.currentTrack;
        [self buildHeader];
        [self.tableView reloadData];
    }
    [self.playButton setImage:[SpotifyTheme symbol:self.service.isPlaying ? @"pause.fill" : @"play.fill" pointSize:SpotifySpaceLarge] forState:UIControlStateNormal];
    self.playButton.accessibilityLabel = self.service.isPlaying ? @"暂停" : @"播放";
    NSInteger index = 0;
    for (CALayer *bar in self.indicator.layer.sublayers) {
        if (self.service.isPlaying && ![bar animationForKey:@"level"]) {
            CABasicAnimation *pulse = [CABasicAnimation animationWithKeyPath:@"transform.scale.y"];
            CGFloat heightScale = SpotifySpaceSmall / CGRectGetHeight(bar.bounds);
            pulse.fromValue = @(1.2 * heightScale);
            pulse.toValue = @(3.5 * heightScale);
            pulse.duration = 0.27 + index * 0.08;
            pulse.autoreverses = YES;
            pulse.repeatCount = HUGE_VALF;
            [bar addAnimation:pulse forKey:@"level"];
        } else if (!self.service.isPlaying) [bar removeAnimationForKey:@"level"];
        index++;
    }
    UIButtonConfiguration *config = self.shuffleButton.configuration;
    config.title = self.service.isShuffling ? @"随机播放" : (self.service.isRepeating ? @"单曲循环" : @"循环播放");
    config.image = [UIImage systemImageNamed:self.service.isShuffling ? @"shuffle" : (self.service.isRepeating ? @"repeat.1" : @"repeat")];
    config.baseForegroundColor = self.service.isShuffling ? SpotifyTheme.accentColor : SpotifyTheme.textColor;
    self.shuffleButton.configuration = config;
    self.sourceLabel.text = self.service.isShuffling ? @"⤨ 随机播放来源：" : @"接下来播放";

}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section {
    return self.showsQueue ? self.service.upcomingRange.length : self.options.count;
}

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = UIColor.clearColor;
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    content.textProperties.color = SpotifyTheme.textColor;
    if (self.showsQueue) {
        SearchItem *song = self.tracks[[self queueIndexForRow:path.row]];
        content.text = song.title;
        content.secondaryText = song.subtitle;
        CGSize artworkSize = CGSizeMake(SpotifyTouchSize, SpotifyTouchSize);
        content.imageProperties.reservedLayoutSize = artworkSize;
        content.imageProperties.maximumSize = artworkSize;
        content.imageProperties.cornerRadius = SpotifySpaceSmall;
        content.imageProperties.preferredSymbolConfiguration = [UIImageSymbolConfiguration configurationWithPointSize:SpotifySpaceXLarge];
        content.image = [UIImage systemImageNamed:@"music.note"];
        if (song.artworkURL) {
            __weak UITableViewCell *weakCell = cell;
            [SDWebImageManager.sharedManager loadImageWithURL:song.artworkURL options:0
                context:@{SDWebImageContextImageThumbnailPixelSize:[NSValue valueWithCGSize:CGSizeMake(artworkSize.width * table.traitCollection.displayScale, artworkSize.height * table.traitCollection.displayScale)]}
                progress:nil completed:^(UIImage *image, NSData *data, NSError *error, SDImageCacheType cacheType, BOOL finished, NSURL *url) {
                    if (image && finished) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            UIListContentConfiguration *updated = [(UIListContentConfiguration *)weakCell.contentConfiguration copy];
                            updated.image = image;
                            weakCell.contentConfiguration = updated;
                        });
                    }
                }];
        }
        if (song == self.song) content.textProperties.color = SpotifyTheme.accentColor;
        UIImageView *handle = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"line.3.horizontal"]];
        handle.contentMode = UIViewContentModeCenter;
        handle.frame = CGRectMake(0, 0, SpotifyTouchSize, SpotifyTouchSize);
        handle.tintColor = SpotifyTheme.secondaryTextColor;
        handle.userInteractionEnabled = YES;
        [handle addGestureRecognizer:[[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(reorder:)]];
        cell.accessoryView = handle;
    } else {
        content.text = self.options[path.row];
        NSArray *symbols = @[@"square.and.arrow.up", @"captions.bubble.fill", @"heart.fill", @"plus.circle", @"xmark", @"xmark.circle", @"text.badge.plus", @"list.bullet", @"dot.radiowaves.left.and.right", @"opticaldisc", @"music.mic", @"ticket", @"music.note.list", @"repeat", @"moon", @"speedometer", @"waveform", @"gift"];
        content.image = path.row == 2 ? SpotifyTheme.likedSongsCover : [UIImage systemImageNamed:symbols[path.row]];
        content.imageProperties.maximumSize = CGSizeMake(SpotifySpaceXLarge, SpotifySpaceXLarge);
        content.imageProperties.reservedLayoutSize = content.imageProperties.maximumSize;
        content.imageProperties.tintColor = path.row == 1 ? SpotifyTheme.accentColor : SpotifyTheme.secondaryTextColor;
        if (path.row == 2 && self.song.isLocallyLiked) content.text = @"已添加至已点赞的歌曲";

    }
    cell.contentConfiguration = content;
    return cell;
}

- (NSInteger)optionAtRow:(NSInteger)row {
    return [@[@5,@(-1),@9,@0,@3,@(-1),@(-1),@2,@(-1),@(-1),@(-1),@(-1),@(-1),@1,@4,@6,@7,@8][row] integerValue];
}

- (void)reorder:(UILongPressGestureRecognizer *)press {
    CGPoint point = [press locationInView:self.tableView];
    NSIndexPath *target = [self.tableView indexPathForRowAtPoint:point];
    if (press.state == UIGestureRecognizerStateBegan && target) {
        self.sourcePath = target;
        self.sourceCell = [self.tableView cellForRowAtIndexPath:target];
        UIView *card = [UIView new];
        card.frame = self.sourceCell.frame;
        card.backgroundColor = SpotifyTheme.homeTileColor;
        card.layer.cornerRadius = SpotifySpaceSmall;
        card.layer.zPosition = 1;
        card.layer.shadowOpacity = 0.42;
        card.layer.shadowRadius = SpotifySpaceMedium;
        card.layer.shadowOffset = CGSizeMake(0, SpotifySpaceSmall);
        UIView *snapshot = [self.sourceCell snapshotViewAfterScreenUpdates:NO];
        snapshot.frame = card.bounds;
        [card addSubview:snapshot];
        [self.tableView addSubview:card];
        self.liftedRow = card;
        self.fingerOffset = point.y - card.center.y;
        self.sourceCell.contentView.alpha = 0;
        self.sourceCell.accessoryView.alpha = 0.02;
        self.feedback = [UISelectionFeedbackGenerator new];
        [self.feedback selectionChanged];
        [UIView animateWithDuration:SpotifySearchFadeDuration animations:^{
            card.transform = CGAffineTransformMakeScale(1, 1.045);
        }];
    } else if (press.state == UIGestureRecognizerStateChanged && self.sourcePath) {
        self.liftedRow.center = CGPointMake(self.liftedRow.center.x, point.y - self.fingerOffset);
        if (!target || [self.sourcePath isEqual:target]) return;
        self.movingRow = YES;
        [self.service moveTrackFrom:[self queueIndexForRow:self.sourcePath.row] to:[self queueIndexForRow:target.row]];
        self.tracks = self.service.queue;
        [self.tableView moveRowAtIndexPath:self.sourcePath toIndexPath:target];
        self.sourcePath = target;
        self.movingRow = NO;
        [self.tableView bringSubviewToFront:self.liftedRow];
        [self.feedback selectionChanged];
        AudioServicesPlaySystemSound(1104);
    } else if (press.state >= UIGestureRecognizerStateEnded) {
        UIView *lifted = self.liftedRow;
        UITableViewCell *source = self.sourceCell;
        CGRect destination = source.frame;
        [UIView animateWithDuration:SpotifySearchFadeDuration animations:^{
            lifted.transform = CGAffineTransformIdentity;
            lifted.frame = destination;
            lifted.layer.shadowOpacity = 0;
        } completion:^(BOOL finished) {
            source.contentView.alpha = 1;
            source.accessoryView.alpha = 1;
            [lifted removeFromSuperview];
        }];
        self.liftedRow = nil;
        self.sourceCell = nil;
        self.sourcePath = nil;
    }
}

- (BOOL)tableView:(UITableView *)table canEditRowAtIndexPath:(NSIndexPath *)path { return self.showsQueue; }
- (void)tableView:(UITableView *)table commitEditingStyle:(UITableViewCellEditingStyle)style forRowAtIndexPath:(NSIndexPath *)path {
    if (style == UITableViewCellEditingStyleDelete) [self.service removeTrackAtIndex:[self queueIndexForRow:path.row]];
}

- (void)choose:(NSString *)title values:(NSArray<NSString *> *)values cell:(UIView *)cell action:(void (^)(NSUInteger))action {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [values enumerateObjectsUsingBlock:^(NSString *value, NSUInteger index, BOOL *stop) {
        [menu addAction:[UIAlertAction actionWithTitle:value style:UIAlertActionStyleDefault handler:^(UIAlertAction *item) { action(index); }]];
    }];
    [menu addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    menu.popoverPresentationController.sourceView = cell;
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    PlaybackService *service = self.service;
    if (self.showsQueue) {
        [service setQueue:self.tracks selected:self.tracks[[self queueIndexForRow:path.row]] autoplay:YES playlistTitle:service.playlistTitle];
        return;
    }
    NSInteger option = [self optionAtRow:path.row];
    if (option >= 0) [self performOption:option source:[table cellForRowAtIndexPath:path]];
}

- (void)performOption:(NSInteger)option source:(UIView *)cell {
    PlaybackService *service = self.service;
    switch (option) {
        case 0: {
            if (!self.song) return;
            UIViewController *picker = [[PlaylistPickerViewController alloc] initWithSong:self.song owner:NCMAccountService.sharedService.profile.userID];
            [self presentViewController:[[UINavigationController alloc] initWithRootViewController:picker] animated:YES completion:nil];
            break;
        }
        case 1: {
            [self choose:@"播放模式" values:@[@"列表循环", @"单曲循环", @"随机播放"] cell:cell action:^(NSUInteger i) {
                if (service.isShuffling != (i == 2)) [service toggleShuffle];
                if (service.isRepeating != (i == 1)) [service toggleRepeat];
            }];
            break;
        }
        case 2: {
            NowPlayingViewController *player = self.player;
            [self dismissViewControllerAnimated:YES completion:^{
                [PlayerSheetController presentFrom:player queue:YES];
            }];
            break;
        }
        case 3:
            [service removeTrackAtIndex:[service.queue indexOfObject:self.song]];
            break;
        case 4: {
            [PlayerSheetController presentPanel:[[PlayerTimerController alloc] initWithStyle:UITableViewStylePlain] from:self queueHeight:YES];
            break;
        }
        case 5: {
            if (!self.song.songID) return;
            NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://music.163.com/song?id=%lld", self.song.songID]];
            UIActivityViewController *share = [[UIActivityViewController alloc] initWithActivityItems:@[self.song.title, url] applicationActivities:nil];
            share.popoverPresentationController.sourceView = cell;
            [self presentViewController:share animated:YES completion:nil];
            break;
        }
        case 6: {
            [self choose:@"播放速度" values:@[@"0.75×", @"1×", @"1.25×", @"1.5×", @"2×"] cell:cell action:^(NSUInteger i) {
                service.playbackRate = [@[@0.75,@1,@1.25,@1.5,@2][i] floatValue];
            }];
            break;
        }
        case 9:
            self.song.locallyLiked = !self.song.isLocallyLiked;
            [self.tableView reloadData];
            break;
        case 8: {
            UIAlertController *panel = [UIAlertController alertControllerWithTitle:@"赞赏音乐人" message:@"前往网易云音乐查看这首歌支持的赞赏方式。" preferredStyle:UIAlertControllerStyleActionSheet];
            if (self.song.songID) {
                NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://music.163.com/song?id=%lld", self.song.songID]];
                [panel addAction:[UIAlertAction actionWithTitle:@"打开网易云歌曲页" style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
                    [self presentViewController:[[SFSafariViewController alloc] initWithURL:url] animated:YES completion:nil];
                }]];
            }
            [panel addAction:[UIAlertAction actionWithTitle:@"关闭" style:UIAlertActionStyleCancel handler:nil]];
            panel.popoverPresentationController.sourceView = cell;
            [self presentViewController:panel animated:YES completion:nil];
            break;
        }
        case 7: {
            [self choose:@"音质（下次加载生效）" values:@[@"标准", @"极高", @"无损"] cell:cell action:^(NSUInteger i) {
                service.quality = @[@"standard", @"exhigh", @"lossless"][i];
            }];
            break;
        }
    }
}
@end
