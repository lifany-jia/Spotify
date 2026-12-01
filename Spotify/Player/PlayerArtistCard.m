#import "PlayerArtistCard.h"
#import "MediaRepository.h"
#import "../Theme/SpotifyTheme.h"
#import <SDWebImage/UIImageView+WebCache.h>

@implementation PlayerArtistCard {
    UIImageView *_portrait;
    NSLayoutConstraint *_aspect;
    UILabel *_name;
    UILabel *_bio;
    MediaRepository *_repository;
    NSURLSessionDataTask *_request;
    SearchItem *_track;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    _repository = [MediaRepository new];
    self.backgroundColor = SpotifyTheme.homeTileColor;
    self.layer.cornerRadius = SpotifyHomeTileRadius;
    self.clipsToBounds = YES;
    _portrait = [UIImageView new];
    _portrait.contentMode = UIViewContentModeScaleAspectFill;
    _portrait.clipsToBounds = YES;
    UILabel *heading = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
    heading.text = @"关于艺人";
    heading.backgroundColor = [SpotifyTheme.backgroundColor colorWithAlphaComponent:0.55];
    _name = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
    _name.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle2];
    _bio = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    _bio.numberOfLines = 4;
    UIStackView *body = [[UIStackView alloc] initWithArrangedSubviews:@[_name, _bio]];
    body.axis = UILayoutConstraintAxisVertical;
    body.spacing = SpotifySpaceMedium;
    for (UIView *view in @[_portrait, heading, body]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:view];
    }
    [NSLayoutConstraint activateConstraints:@[
        [_portrait.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_portrait.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [_portrait.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [heading.topAnchor constraintEqualToAnchor:self.topAnchor constant:SpotifySpaceLarge],
        [heading.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:SpotifySpaceLarge],
        [body.topAnchor constraintEqualToAnchor:_portrait.bottomAnchor constant:SpotifySpaceLarge],
        [body.topAnchor constraintGreaterThanOrEqualToAnchor:heading.bottomAnchor constant:SpotifySpaceLarge],
        [body.leadingAnchor constraintEqualToAnchor:heading.leadingAnchor],
        [body.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-SpotifySpaceLarge],
        [body.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-SpotifySpaceLarge],
    ]];
    _aspect = [_portrait.heightAnchor constraintEqualToAnchor:_portrait.widthAnchor multiplier:0.62];
    NSLayoutConstraint *compact = [_portrait.heightAnchor constraintEqualToConstant:SpotifyTouchSize];
    compact.priority = UILayoutPriorityDefaultHigh;
    compact.active = YES;
    _name.text = @"艺人资料暂缺";
    return self;
}

- (void)showTrack:(SearchItem *)track {
    if (track == _track) return;
    _track = track;
    [_request cancel];
    [_portrait sd_cancelCurrentImageLoad];
    _portrait.image = nil;
    _aspect.active = NO;
    _name.text = track.subtitle;
    _bio.text = track.artistID > 0 ? @"正在加载简介…" : @"暂无艺人简介";
    if (track.artistID <= 0) return;
    __weak typeof(self) weakSelf = self;
    _request = [_repository artistWithID:track.artistID completion:^(NSString *name, NSURL *url, NSString *bio) {
        PlayerArtistCard *card = weakSelf;
        if (!card || card->_track != track) return;
        card->_name.text = name.length ? name : track.subtitle;
        card->_bio.text = bio.length ? bio : @"暂无艺人简介";
        if (url) {
            [card->_portrait sd_setImageWithURL:url completed:^(UIImage *image, NSError *error, SDImageCacheType cache, NSURL *loadedURL) {
                if (image && card->_track == track) card->_aspect.active = YES;
            }];
        }
    }];
}

@end
