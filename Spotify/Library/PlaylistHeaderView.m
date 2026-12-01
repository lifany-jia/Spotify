#import "PlaylistHeaderView.h"
#import "../Theme/SpotifyTheme.h"
#import "../Auth/Forms/AuthAvatarView.h"
#import <SDWebImage/UIImageView+WebCache.h>

@implementation PlaylistHeaderView {
    UIImageView *_art;
    UIVisualEffectView *_blur;
    CAGradientLayer *_blurMask;
    CAGradientLayer *_fade;
    UILabel *_count;
}
- (instancetype)initWithTitle:(NSString *)title owner:(AuthProfile *)owner {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.clipsToBounds = YES;
    self.backgroundColor = SpotifyTheme.homeTileColor;
    _art = [UIImageView new];
    _art.clipsToBounds = YES;
    _art.contentMode = UIViewContentModeScaleAspectFill;
    [self addSubview:_art];
    _blur = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark]];
    _blur.userInteractionEnabled = NO;
    [self addSubview:_blur];
    _blurMask = [CAGradientLayer layer];
    _blurMask.colors = @[(id)UIColor.clearColor.CGColor,(id)SpotifyTheme.backgroundColor.CGColor];
    _blurMask.locations = @[@0.45,@0.92];
    _blur.layer.mask = _blurMask;
    _fade = [CAGradientLayer layer];
    UIColor *base = SpotifyTheme.backgroundColor;
    _fade.colors = @[(id)[base colorWithAlphaComponent:0].CGColor,(id)[base colorWithAlphaComponent:0.62].CGColor,(id)base.CGColor];
    _fade.locations = @[@0.48,@0.78,@1];
    [self.layer addSublayer:_fade];

    UILabel *name = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle1 color:SpotifyTheme.textColor];
    name.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle1];
    name.text = title;
    name.textAlignment = NSTextAlignmentCenter;
    name.numberOfLines = 2;
    _count = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
    UIButtonConfiguration *style = UIButtonConfiguration.filledButtonConfiguration;
    style.title = @"全部播放";
    style.image = [UIImage systemImageNamed:@"play.fill"];
    style.imagePadding = SpotifySpaceMedium;
    style.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    style.baseBackgroundColor = SpotifyTheme.accentColor;
    style.baseForegroundColor = SpotifyTheme.onAccentColor;
    _playButton = [UIButton buttonWithConfiguration:style primaryAction:nil];
    UIStackView *stack = [UIStackView new];
    if (owner) {
        AuthAvatarView *avatar = [[AuthAvatarView alloc] initWithSize:SpotifyTouchSize];
        [avatar showProfile:owner];
        [stack addArrangedSubview:avatar];
        UILabel *creator = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.textColor];
        creator.text = owner.name;
        [stack addArrangedSubview:creator];
    }
    for (UIView *view in @[name,_count,_playButton]) [stack addArrangedSubview:view];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = SpotifySpaceMedium;
    stack.alignment = UIStackViewAlignmentCenter;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:SpotifySpaceLarge],
        [stack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-SpotifySpaceLarge],
        [stack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-SpotifySpaceLarge]
    ]];
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    _art.frame = _blur.frame = _fade.frame = self.bounds;
    _blurMask.frame = _blur.bounds;
}
- (void)showArtworkURL:(NSURL *)url placeholder:(UIImage *)placeholder songCount:(NSUInteger)count {
    [_art sd_setImageWithURL:url placeholderImage:placeholder];
    _count.text = [NSString stringWithFormat:@"%lu 首歌曲",(unsigned long)count];
    _playButton.enabled = count > 0;
}
@end
