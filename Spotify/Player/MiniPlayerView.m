#import "MiniPlayerView.h"
#import "PlaybackService.h"
#import "../Search/SearchItem.h"
#import "PlayerArtworkView.h"
#import "../Theme/SpotifyTheme.h"

@interface MiniPlayerView ()

@property (nonatomic, strong, readwrite) UIView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *openButton;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) UIButton *addButton;
@property (nonatomic, strong) UIProgressView *progressView;

@end

@implementation MiniPlayerView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    self.backgroundColor = SpotifyTheme.playerColor;
    self.layer.cornerRadius = SpotifySpaceMedium;
    self.clipsToBounds = YES;
    __weak typeof(self) weakSelf = self;
    self.artworkView = [[PlayerArtworkView alloc] initWithSmallArtwork:YES colorHandler:^(UIColor *color) {
        weakSelf.backgroundColor = color;
    }];
    self.titleLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.textColor];
    self.artistLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[self.titleLabel, self.artistLabel]];
    labels.axis = UILayoutConstraintAxisVertical;
    labels.accessibilityElementsHidden = YES;

    self.openButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.openButton.accessibilityIdentifier = @"mini.open";
    self.openButton.accessibilityHint = @"打开全屏播放器";
    [self.openButton addTarget:self action:@selector(open) forControlEvents:UIControlEventTouchUpInside];

    self.playButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playButton.tintColor = SpotifyTheme.textColor;
    self.playButton.accessibilityIdentifier = @"mini.play";
    [self.playButton addTarget:self action:@selector(togglePlayback) forControlEvents:UIControlEventTouchUpInside];

    self.addButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.addButton.tintColor = SpotifyTheme.textColor;
    [self.addButton setImage:[SpotifyTheme symbol:@"plus.circle" pointSize:SpotifySpaceXLarge] forState:UIControlStateNormal];
    self.addButton.accessibilityLabel = @"加入歌单";
    self.addButton.accessibilityIdentifier = @"mini.addToPlaylist";
    [self.addButton addTarget:self action:@selector(choosePlaylist) forControlEvents:UIControlEventTouchUpInside];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.progressTintColor = SpotifyTheme.textColor;
    self.progressView.trackTintColor = SpotifyTheme.progressTrackColor;
    self.progressView.isAccessibilityElement = YES;
    self.progressView.accessibilityLabel = @"播放进度";
    self.progressView.accessibilityIdentifier = @"mini.progress";

    for (UIView *view in @[self.artworkView, labels, self.openButton, self.addButton, self.playButton, self.progressView]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:view];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.artworkView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:SpotifySpaceMedium],
        [self.artworkView.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.artworkView.widthAnchor constraintEqualToConstant:SpotifyMiniCoverSize],
        [self.artworkView.heightAnchor constraintEqualToAnchor:self.artworkView.widthAnchor],
        [labels.leadingAnchor constraintEqualToAnchor:self.artworkView.trailingAnchor constant:SpotifySpaceMedium],
        [labels.trailingAnchor constraintEqualToAnchor:self.addButton.leadingAnchor constant:-SpotifySpaceMedium],
        [labels.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [labels.topAnchor constraintGreaterThanOrEqualToAnchor:self.topAnchor],
        [labels.bottomAnchor constraintLessThanOrEqualToAnchor:self.progressView.topAnchor],
        [self.openButton.topAnchor constraintEqualToAnchor:self.topAnchor],
        [self.openButton.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.openButton.trailingAnchor constraintEqualToAnchor:self.addButton.leadingAnchor],
        [self.openButton.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.addButton.trailingAnchor constraintEqualToAnchor:self.playButton.leadingAnchor],
        [self.addButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.addButton.widthAnchor constraintEqualToConstant:SpotifyTouchSize],
        [self.addButton.heightAnchor constraintEqualToAnchor:self.addButton.widthAnchor],
        [self.playButton.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-SpotifySpaceMedium],
        [self.playButton.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.playButton.widthAnchor constraintEqualToConstant:SpotifyTouchSize],
        [self.playButton.heightAnchor constraintEqualToAnchor:self.playButton.widthAnchor],
        [self.progressView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:SpotifySpaceSmall],
        [self.progressView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-SpotifySpaceSmall],
        [self.progressView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [self.progressView.heightAnchor constraintEqualToConstant:SpotifyProgressHeight],
    ]];

    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(playbackDidChange:)
                                               name:PlaybackServiceDidChangeNotification
                                             object:PlaybackService.sharedService];
    [self render];
    return self;
}

- (void)playbackDidChange:(NSNotification *)notification {
    [self render];
}

- (void)render {
    PlaybackService *service = PlaybackService.sharedService;
    self.addButton.enabled = service.currentTrack.songID > 0;
    self.titleLabel.text = service.title;
    self.artistLabel.text = service.statusText ?: service.artist;
    self.openButton.accessibilityLabel = [NSString stringWithFormat:@"%@，%@", service.title, service.artist];
    self.playButton.accessibilityLabel = service.isPlaying ? @"暂停" : @"播放";
    [self.playButton setImage:[SpotifyTheme symbol:service.isPlaying ? @"pause.fill" : @"play.fill" pointSize:18]
                    forState:UIControlStateNormal];
    self.progressView.progress = service.duration > 0 ? service.elapsed / service.duration : 0;
    self.progressView.accessibilityValue = [PlaybackService displayTime:service.elapsed];
}

- (void)choosePlaylist {
    SearchItem *song = PlaybackService.sharedService.currentTrack;
    if (song.songID > 0 && self.addToPlaylist) self.addToPlaylist(song);
}

- (void)open {
    if (self.openPlayer) self.openPlayer();
}

- (void)togglePlayback {
    [PlaybackService.sharedService togglePlayback];
}

@end
