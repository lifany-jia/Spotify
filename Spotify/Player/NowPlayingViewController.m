#import "NowPlayingViewController.h"
#import "PlaybackService.h"
#import "../Search/SearchItem.h"
#import "PlayerArtworkView.h"
#import "PlayerLyricsController.h"
#import "PlayerArtistCard.h"
#import "../Theme/SpotifyTheme.h"

#import "PlayerProgressControl.h"
#import "PlayerSheetController.h"

@interface NowPlayingViewController () <UIScrollViewDelegate>

@property (nonatomic, strong, readwrite) UIView *artworkView;
@property (nonatomic, strong) CAGradientLayer *backgroundGradient;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *durationLabel;
@property (nonatomic, strong) UILabel *currentLyric;
@property (nonatomic) CGFloat dragOrigin;
@property (nonatomic, strong) UILabel *excerpt;
@property (nonatomic, strong) UIStackView *preview;
@property (nonatomic, strong) PlayerArtistCard *artistCard;
@property (nonatomic, strong) UIColor *coverColor;
@property (nonatomic, strong, readwrite) UIScrollView *scrollView;
@property (nonatomic, strong) UILabel *headingLabel;
@property (nonatomic, strong) UILabel *sourceLabel;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIButton *likeButton;
@property (nonatomic, strong) PlayerProgressControl *scrubber;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *shuffleButton;


@end

@implementation NowPlayingViewController

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.backgroundGradient.frame = self.view.bounds;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.view.accessibilityViewIsModal = YES;

    UIButton *closeButton = [self buttonWithSymbol:@"chevron.down" label:@"关闭全屏播放器" action:@selector(close)];
    closeButton.accessibilityIdentifier = @"player.close";
    self.headingLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
    self.sourceLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
    self.headingLabel.accessibilityTraits |= UIAccessibilityTraitHeader;
    UIStackView *heading = [[UIStackView alloc] initWithArrangedSubviews:@[self.sourceLabel, self.headingLabel]];
    heading.axis = UILayoutConstraintAxisVertical;
    heading.alignment = UIStackViewAlignmentCenter;

    self.backgroundGradient = [CAGradientLayer layer];
    self.backgroundGradient.colors = @[(id)SpotifyTheme.playerColor.CGColor, (id)SpotifyTheme.backgroundColor.CGColor];
    [self.view.layer insertSublayer:self.backgroundGradient atIndex:0];
    __weak typeof(self) weakPlayer = self;
    self.artworkView = [[PlayerArtworkView alloc] initWithSmallArtwork:NO colorHandler:^(UIColor *color) {
        weakPlayer.coverColor = color;
        if ([weakPlayer.presentedViewController isKindOfClass:PlayerLyricsController.class])
            ((PlayerLyricsController *)weakPlayer.presentedViewController).coverColor = color;
        weakPlayer.preview.backgroundColor = color;
        weakPlayer.backgroundGradient.colors = @[(id)color.CGColor, (id)SpotifyTheme.backgroundColor.CGColor];
    }];
    self.currentLyric = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    self.currentLyric.textAlignment = NSTextAlignmentNatural;
    UILabel *lyricsTitle = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
    lyricsTitle.text = @"歌词预览";
    self.excerpt = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
    self.excerpt.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle2];
    self.excerpt.numberOfLines = 8;
    [self.excerpt.heightAnchor constraintEqualToConstant:ceil(self.excerpt.font.lineHeight * 8)].active = YES;
    UIButton *expand = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *config = [UIButtonConfiguration filledButtonConfiguration];
    config.title = @"显示歌词";
    config.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    config.baseBackgroundColor = SpotifyTheme.textColor;
    config.baseForegroundColor = SpotifyTheme.backgroundColor;
    expand.configuration = config;
    [expand addTarget:self action:@selector(openLyrics) forControlEvents:UIControlEventTouchUpInside];
    UIStackView *preview = [[UIStackView alloc] initWithArrangedSubviews:@[lyricsTitle, self.excerpt, expand]];
    self.preview = preview;
    preview.axis = UILayoutConstraintAxisVertical;
    preview.alignment = UIStackViewAlignmentLeading;
    preview.spacing = SpotifySpaceLarge;
    preview.layoutMarginsRelativeArrangement = YES;
    preview.insetsLayoutMarginsFromSafeArea = NO;
    preview.layoutMargins = UIEdgeInsetsMake(SpotifySpaceLarge, SpotifySpaceLarge, SpotifySpaceLarge, SpotifySpaceLarge);
    preview.backgroundColor = self.coverColor ?: SpotifyTheme.playerColor;
    preview.layer.cornerRadius = SpotifyHomeTileRadius;
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(openLyrics)];
    tap.cancelsTouchesInView = NO;
    [preview addGestureRecognizer:tap];
    self.artistCard = [PlayerArtistCard new];
    self.titleLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle1 color:SpotifyTheme.textColor];
    self.titleLabel.accessibilityIdentifier = @"player.title";
    self.artistLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];

    self.titleLabel.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle1];
    self.statusLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleFootnote color:SpotifyTheme.secondaryTextColor];
    self.statusLabel.numberOfLines = 0;
    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[self.titleLabel, self.artistLabel, self.statusLabel]];
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = SpotifySpaceSmall;
    self.likeButton = [self buttonWithSymbol:@"heart" label:@"点赞" action:@selector(toggleLike)];
    [self.likeButton setImage:[SpotifyTheme symbol:@"heart.fill" pointSize:20] forState:UIControlStateSelected];
    UIStackView *metadata = [[UIStackView alloc] initWithArrangedSubviews:@[labels, self.likeButton]];
    metadata.alignment = UIStackViewAlignmentCenter;
    metadata.spacing = SpotifySpaceMedium;

    self.scrubber = [PlayerProgressControl new];
    self.scrubber.opaque = NO;
    self.scrubber.isAccessibilityElement = YES;
    self.scrubber.accessibilityTraits = UIAccessibilityTraitAdjustable;
    self.scrubber.accessibilityIdentifier = @"player.scrubber";
    self.scrubber.accessibilityLabel = @"播放进度";
    [self.scrubber addTarget:self action:@selector(progressChanged) forControlEvents:UIControlEventValueChanged];

    [self.scrubber addTarget:self action:@selector(seek) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventPrimaryActionTriggered];
    self.elapsedLabel = [self timeLabel];
    self.elapsedLabel.accessibilityIdentifier = @"player.elapsed";
    self.durationLabel = [self timeLabel];
    UIStackView *times = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.elapsedLabel, [UIView new], self.durationLabel
    ]];

    self.playButton = [self buttonWithSymbol:@"play.fill" label:@"播放" action:@selector(togglePlayback)];
    self.playButton.backgroundColor = SpotifyTheme.textColor;
    self.playButton.tintColor = SpotifyTheme.backgroundColor;
    self.playButton.layer.cornerRadius = SpotifyPlaySize / 2;
    self.playButton.accessibilityIdentifier = @"player.play";

    self.shuffleButton = [self buttonWithSymbol:@"shuffle" label:@"随机播放" action:@selector(toggleShuffle)];
    UIButton *queue = [self buttonWithSymbol:@"list.bullet" label:@"播放列表" action:@selector(openQueue)];
    UIButton *more = [self buttonWithSymbol:@"ellipsis" label:@"更多歌曲选项" action:@selector(openOptions)];
    UIButton *previousButton = [self buttonWithSymbol:@"backward.end" label:@"上一首" action:@selector(previousTrack)];
    UIButton *nextButton = [self buttonWithSymbol:@"forward.end" label:@"下一首" action:@selector(nextTrack)];
    UIStackView *controls = [[UIStackView alloc] initWithArrangedSubviews:@[
        self.shuffleButton, previousButton, self.playButton, nextButton, queue
    ]];
    controls.alignment = UIStackViewAlignmentCenter;
    controls.distribution = UIStackViewDistributionEqualSpacing;

    UIStackView *details = [[UIStackView alloc] initWithArrangedSubviews:@[
        metadata, self.currentLyric, self.scrubber, times, controls
    ]];
    details.axis = UILayoutConstraintAxisVertical;
    [details setCustomSpacing:SpotifySpaceLarge afterView:metadata];
    [details setCustomSpacing:SpotifySpaceLarge afterView:times];

    self.scrollView = [UIScrollView new];
    times.layoutMarginsRelativeArrangement = YES;
    times.layoutMargins = UIEdgeInsetsMake(0, SpotifySpaceSmall, 0, SpotifySpaceSmall);
    self.scrollView.delegate = self;
    [self.scrollView.panGestureRecognizer requireGestureRecognizerToFail:self.scrubber.scrubPan];
    UISwipeGestureRecognizer *swipeLeft = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(nextTrack)];
    swipeLeft.direction = UISwipeGestureRecognizerDirectionLeft;
    [self.view addGestureRecognizer:swipeLeft];
    [swipeLeft requireGestureRecognizerToFail:self.scrubber.scrubPan];
    UISwipeGestureRecognizer *swipeRight = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(previousTrack)];
    swipeRight.direction = UISwipeGestureRecognizerDirectionRight;
    [self.view addGestureRecognizer:swipeRight];
    [swipeRight requireGestureRecognizerToFail:self.scrubber.scrubPan];
    [self.scrollView.panGestureRecognizer requireGestureRecognizerToFail:swipeLeft];
    [self.scrollView.panGestureRecognizer requireGestureRecognizerToFail:swipeRight];
    self.scrollView.decelerationRate = UIScrollViewDecelerationRateFast;
    self.scrollView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.scrollView.showsVerticalScrollIndicator = NO;
    for (UIView *view in @[more, closeButton, heading, self.scrollView]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:view];
    }
    for (UIView *view in @[self.artworkView, preview, details, self.artistCard]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.scrollView addSubview:view];
    }

    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    UILayoutGuide *frame = self.scrollView.frameLayoutGuide;
    UILayoutGuide *content = self.scrollView.contentLayoutGuide;
    NSLayoutConstraint *width = [self.artworkView.widthAnchor constraintEqualToAnchor:frame.widthAnchor constant:-2 * SpotifySpaceXLarge];
    width.priority = UILayoutPriorityDefaultHigh - 1;
    // Anchor to the content origin so scrolling cannot change the cover size.
    UIView *firstScreen = [UIView new];
    firstScreen.translatesAutoresizingMaskIntoConstraints = NO;
    firstScreen.userInteractionEnabled = NO;
    [self.scrollView insertSubview:firstScreen atIndex:0];
    NSLayoutConstraint *fitControls = [details.bottomAnchor constraintEqualToAnchor:preview.topAnchor constant:-SpotifySpaceLarge];
    fitControls.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *coverTop = [self.artworkView.topAnchor constraintEqualToAnchor:content.topAnchor constant:SpotifySpaceXLarge];
    coverTop.priority = UILayoutPriorityDefaultHigh - 2;
    [NSLayoutConstraint activateConstraints:@[
        [closeButton.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [closeButton.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:SpotifySpaceLarge],
        [more.centerYAnchor constraintEqualToAnchor:closeButton.centerYAnchor],
        [more.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-SpotifySpaceLarge],
        [heading.trailingAnchor constraintLessThanOrEqualToAnchor:more.leadingAnchor constant:-SpotifySpaceSmall],
        [heading.centerXAnchor constraintEqualToAnchor:safe.centerXAnchor],
        [heading.leadingAnchor constraintGreaterThanOrEqualToAnchor:closeButton.trailingAnchor constant:SpotifySpaceSmall],
        [heading.centerYAnchor constraintEqualToAnchor:closeButton.centerYAnchor],
        [self.scrollView.topAnchor constraintEqualToAnchor:closeButton.bottomAnchor],
        [self.scrollView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor],
        [self.scrollView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor],
        [self.scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [content.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [firstScreen.topAnchor constraintEqualToAnchor:content.topAnchor],
        [firstScreen.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [firstScreen.widthAnchor constraintEqualToAnchor:frame.widthAnchor],
        [firstScreen.heightAnchor constraintEqualToAnchor:frame.heightAnchor],
        coverTop, width, fitControls,
        [self.artworkView.topAnchor constraintGreaterThanOrEqualToAnchor:content.topAnchor constant:SpotifySpaceMedium],
        [self.artworkView.centerXAnchor constraintEqualToAnchor:content.centerXAnchor],
        [self.artworkView.heightAnchor constraintEqualToAnchor:self.artworkView.widthAnchor],
        [preview.leadingAnchor constraintEqualToAnchor:details.leadingAnchor],
        [preview.trailingAnchor constraintEqualToAnchor:details.trailingAnchor],
        [preview.topAnchor constraintEqualToAnchor:firstScreen.bottomAnchor constant:-SpotifyTouchSize],
        [details.topAnchor constraintGreaterThanOrEqualToAnchor:self.artworkView.bottomAnchor constant:SpotifySpaceLarge],
        [details.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:SpotifySpaceXLarge],
        [details.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-SpotifySpaceXLarge],
        [self.artistCard.leadingAnchor constraintEqualToAnchor:preview.leadingAnchor],
        [self.artistCard.trailingAnchor constraintEqualToAnchor:preview.trailingAnchor],
        [self.artistCard.topAnchor constraintEqualToAnchor:preview.bottomAnchor constant:SpotifySpaceXLarge],
        [self.artistCard.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor constant:-SpotifyTouchSize],
    ]];

    UILayoutGuide *cardsPage = [UILayoutGuide new];
    [self.scrollView addLayoutGuide:cardsPage];
    [NSLayoutConstraint activateConstraints:@[
        [cardsPage.topAnchor constraintEqualToAnchor:preview.topAnchor constant:-SpotifySpaceLarge],
        [cardsPage.heightAnchor constraintEqualToAnchor:frame.heightAnchor],
        [cardsPage.bottomAnchor constraintLessThanOrEqualToAnchor:content.bottomAnchor],
    ]];
    NSLayoutConstraint *end = [self.artistCard.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-SpotifyTouchSize];
    end.priority = UILayoutPriorityDefaultLow;
    end.active = YES;
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(playbackDidChange:)
                                               name:PlaybackServiceDidChangeNotification
                                             object:PlaybackService.sharedService];
    [self render];
}

- (UIButton *)buttonWithSymbol:(NSString *)symbol label:(NSString *)label action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:action == @selector(toggleLike) ? UIButtonTypeCustom : UIButtonTypeSystem];
    button.tintColor = SpotifyTheme.textColor;
    button.accessibilityLabel = label;
    BOOL isPlay = action == @selector(togglePlayback);
    CGFloat size = isPlay ? SpotifyPlaySize : SpotifyTouchSize;
    [button setImage:[SpotifyTheme symbol:symbol pointSize:isPlay ? 26 : 20] forState:UIControlStateNormal];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    [NSLayoutConstraint activateConstraints:@[
        [button.widthAnchor constraintEqualToConstant:size],
        [button.heightAnchor constraintEqualToAnchor:button.widthAnchor],
    ]];
    if (action == @selector(previousTrack) || action == @selector(nextTrack)) {
        [button setPreferredSymbolConfiguration:[UIImageSymbolConfiguration configurationWithWeight:UIImageSymbolWeightLight]
                                      forImageInState:UIControlStateNormal];
    }
    return button;
}

- (UILabel *)timeLabel {
    UILabel *label = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
    label.font = SpotifyTheme.timeFont;
    [label setContentHuggingPriority:UILayoutPriorityDefaultHigh forAxis:UILayoutConstraintAxisHorizontal];
    return label;
}

- (void)playbackDidChange:(NSNotification *)notification {
    [self render];
}

- (void)render {
    PlaybackService *service = PlaybackService.sharedService;
    [self renderLyrics:service];
    self.titleLabel.text = service.title;
    self.artistLabel.text = service.artist;
    [self.artistCard showTrack:service.currentTrack];
    self.statusLabel.text = service.statusText;
    self.statusLabel.hidden = !service.statusText.length;
    self.sourceLabel.text = @"正在播放歌单";
    self.sourceLabel.hidden = !service.playlistTitle.length;
    self.headingLabel.text = service.playlistTitle.length ? service.playlistTitle : @"正在播放";
    self.likeButton.enabled = service.currentTrack != nil;
    self.likeButton.selected = service.currentTrack.isLocallyLiked;
    self.likeButton.tintColor = self.likeButton.selected ? SpotifyTheme.likedColor : SpotifyTheme.secondaryTextColor;
    self.likeButton.accessibilityLabel = self.likeButton.selected ? @"取消点赞" : @"点赞";
    self.scrubber.enabled = service.duration > 0;
    self.scrubber.maximumValue = MAX(0, service.duration);
    if (!self.scrubber.isScrubbing) self.scrubber.value = service.elapsed;
    [self updateTimeLabels];
    self.playButton.accessibilityLabel = service.isPlaying ? @"暂停" : @"播放";
    [self.playButton setImage:[SpotifyTheme symbol:service.isPlaying ? @"pause.fill" : @"play.fill" pointSize:26]
                    forState:UIControlStateNormal];
    NSString *symbol = service.isShuffling ? @"shuffle" : (service.isRepeating ? @"repeat.1" : @"repeat");
    self.shuffleButton.accessibilityLabel = service.isShuffling ? @"随机播放" : (service.isRepeating ? @"单曲循环" : @"循环播放");
    [self.shuffleButton setImage:[UIImage systemImageNamed:symbol withConfiguration:
        [UIImageSymbolConfiguration configurationWithPointSize:20 weight:UIImageSymbolWeightLight]] forState:UIControlStateNormal];
}

- (void)renderLyrics:(PlaybackService *)service {
    NSArray *lines = service.lyricLines;
    NSInteger index = [service lyricIndexAtTime:service.elapsed];
    self.currentLyric.text = index >= 0 ? lines[index] : (lines.count == 1 ? lines.firstObject : @"♪");
    NSUInteger start = MAX(0, index);
    NSArray *excerpt = [lines subarrayWithRange:NSMakeRange(start, MIN(8, lines.count - start))];
    NSString *text = excerpt.count ? [excerpt componentsJoinedByString:@"\n"] : @"暂无歌词";
    if (![self.excerpt.text isEqual:text]) self.excerpt.text = text;
}

- (void)openQueue { [PlayerSheetController presentFrom:self queue:YES]; }
- (void)openOptions { [PlayerSheetController presentFrom:self queue:NO]; }

- (void)openLyrics {
    if (self.presentedViewController) return;
    PlayerLyricsController *lyrics = [PlayerLyricsController new];
    lyrics.coverColor = self.coverColor;
    lyrics.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:lyrics animated:YES completion:nil];
}

- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    self.dragOrigin = scrollView.contentOffset.y;
}

- (void)scrollViewWillEndDragging:(UIScrollView *)scrollView withVelocity:(CGPoint)velocity targetContentOffset:(inout CGPoint *)target {
    CGFloat cardsTop = CGRectGetMinY(self.preview.frame) - SpotifySpaceLarge;
    if (self.dragOrigin >= cardsTop - 1 && target->y >= cardsTop) return;
    CGFloat distance = -[scrollView.panGestureRecognizer translationInView:scrollView].y;
    BOOL advance = fabs(distance) > SpotifyTouchSize ? distance > 0 : target->y > cardsTop / 2;
    target->y = advance ? cardsTop : 0;
}

- (void)renderToggle:(UIButton *)button selected:(BOOL)selected {
    button.selected = selected;
    button.tintColor = selected ? SpotifyTheme.accentColor : SpotifyTheme.secondaryTextColor;
    button.accessibilityTraits = UIAccessibilityTraitButton | (selected ? UIAccessibilityTraitSelected : 0);
}

- (void)toggleLike {
    SearchItem *song = PlaybackService.sharedService.currentTrack;
    song.locallyLiked = !song.isLocallyLiked;
    [self render];
    if (song.isLocallyLiked) [SpotifyTheme animateLikeButton:self.likeButton artwork:self.artworkView];
    else {
        [self.likeButton.imageView.layer removeAnimationForKey:@"likeBeat"];
        [self.artworkView.layer removeAnimationForKey:@"likeBeat"];
    }
}

- (void)updateTimeLabels {
    self.elapsedLabel.text = [PlaybackService displayTime:self.scrubber.value];
    self.durationLabel.text = self.scrubber.enabled
        ? [@"−" stringByAppendingString:[PlaybackService displayTime:self.scrubber.maximumValue - self.scrubber.value]]
        : @"--:--";
}

- (void)progressChanged {
    [self updateTimeLabels];

}
- (void)close { if (self.closePlayer) self.closePlayer(); }
- (void)togglePlayback { [PlaybackService.sharedService togglePlayback]; }
- (void)seek { [PlaybackService.sharedService seekToTime:self.scrubber.value]; }
- (void)previousTrack { [PlaybackService.sharedService playPreviousTrack]; }
- (void)nextTrack { [PlaybackService.sharedService playNextTrack]; }
- (void)toggleShuffle { [PlaybackService.sharedService cyclePlaybackMode]; }


- (BOOL)accessibilityPerformEscape {
    [self close];
    return YES;
}

@end
