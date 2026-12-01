#import "PlayerArtworkView.h"
#import "../Theme/SpotifyTheme.h"
#import "PlaybackService.h"
#import <SDWebImage/UIImageView+WebCache.h>

@interface PlayerArtworkView ()
@property (nonatomic, copy) void (^colorHandler)(UIColor *);
@property (nonatomic, strong) UIImageView *cover;
@property (nonatomic, copy) NSURL *displayedURL;
@property (nonatomic) NSUInteger coverRevision;
@end

@implementation PlayerArtworkView

- (instancetype)initWithSmallArtwork:(BOOL)small {
    return [self initWithSmallArtwork:small colorHandler:nil];
}

- (instancetype)initWithSmallArtwork:(BOOL)small colorHandler:(void (^)(UIColor *))handler {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;

    self.colorHandler = handler;
    self.backgroundColor = SpotifyTheme.coverColor;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.cornerRadius = small ? SpotifyMiniCoverRadius : SpotifyCoverRadius;
    self.accessibilityElementsHidden = YES;

    UIImageView *symbol = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform"]];
    symbol.contentMode = UIViewContentModeScaleAspectFit;
    symbol.tintColor = SpotifyTheme.accentColor;
    symbol.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:symbol];
    [NSLayoutConstraint activateConstraints:@[
        [symbol.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [symbol.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [symbol.widthAnchor constraintEqualToAnchor:self.widthAnchor multiplier:0.45],
        [symbol.heightAnchor constraintEqualToAnchor:symbol.widthAnchor],
    ]];
    self.clipsToBounds = YES;
    self.cover = [[UIImageView alloc] initWithFrame:self.bounds];
    self.cover.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.cover.contentMode = UIViewContentModeScaleAspectFill;
    [self addSubview:self.cover];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(updateCover:)
        name:PlaybackServiceDidChangeNotification object:PlaybackService.sharedService];
    [self updateCover:nil];
    return self;
}

- (void)updateCover:(NSNotification *)notification {
    NSURL *url = PlaybackService.sharedService.artworkURL;
    if (url == self.displayedURL || [url isEqual:self.displayedURL]) return;
    self.displayedURL = url;
    NSUInteger revision = ++self.coverRevision;
    if (!self.colorHandler) {
        [self.cover sd_setImageWithURL:url];
        return;
    }
    self.colorHandler(SpotifyTheme.playerColor);
    __weak typeof(self) weakSelf = self;
    [self.cover sd_setImageWithURL:url completed:^(UIImage *image, NSError *error, SDImageCacheType cacheType, NSURL *imageURL) {
        if (!image) return;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            UIColor *color = [SpotifyTheme playerColorForArtwork:image];
            dispatch_async(dispatch_get_main_queue(), ^{
                PlayerArtworkView *view = weakSelf;
                if (view && view.coverRevision == revision) view.colorHandler(color);
            });
        });
    }];
}
@end
