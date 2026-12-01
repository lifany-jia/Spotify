#import "SpotifyFilterButton.h"
#import "SpotifyTheme.h"
@interface SpotifyFilterButton ()
@property (nonatomic, strong) UIView *face;
@property (nonatomic, strong) UIButton *glass;
@property (nonatomic, strong) UILabel *caption;
- (instancetype)initWithTitle:(NSString *)title;
@end

@implementation SpotifyFilterButton

- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;

    self.face = [UIView new];
    self.face.userInteractionEnabled = NO;
    self.glass = [UIButton buttonWithConfiguration:[SpotifyTheme filterButtonConfigurationSelected:NO] primaryAction:nil];
    self.caption = [SpotifyTheme labelForTextStyle:UIFontTextStyleFootnote color:SpotifyTheme.textColor];
    self.caption.text = title;
    self.accessibilityLabel = title;
    self.isAccessibilityElement = YES;
    self.face.accessibilityElementsHidden = YES;
    [self addSubview:self.face];
    [self.face addSubview:self.glass];
    [self.face addSubview:self.caption];
    self.face.translatesAutoresizingMaskIntoConstraints = NO;
    self.glass.translatesAutoresizingMaskIntoConstraints = NO;
    self.caption.translatesAutoresizingMaskIntoConstraints = NO;
    CGFloat padding = SpotifySpaceMedium + SpotifySpaceSmall;
    [NSLayoutConstraint activateConstraints:@[
        [self.heightAnchor constraintEqualToConstant:SpotifyHomeGlassControlSize],
        [self.widthAnchor constraintEqualToAnchor:self.caption.widthAnchor constant:2 * padding],
        [self.face.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [self.face.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.face.widthAnchor constraintEqualToAnchor:self.widthAnchor],
        [self.face.heightAnchor constraintEqualToAnchor:self.heightAnchor],
        [self.glass.leadingAnchor constraintEqualToAnchor:self.face.leadingAnchor],
        [self.glass.trailingAnchor constraintEqualToAnchor:self.face.trailingAnchor],
        [self.glass.topAnchor constraintEqualToAnchor:self.face.topAnchor],
        [self.glass.bottomAnchor constraintEqualToAnchor:self.face.bottomAnchor],
        [self.caption.centerXAnchor constraintEqualToAnchor:self.face.centerXAnchor],
        [self.caption.centerYAnchor constraintEqualToAnchor:self.face.centerYAnchor],
    ]];
    return self;
}

- (void)setHighlighted:(BOOL)highlighted {
    if (self.highlighted == highlighted) return;
    [super setHighlighted:highlighted];
    UIViewAnimationOptions options = UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction;
    if (highlighted) {
        [UIView animateWithDuration:0.12 delay:0 options:options animations:^{
            self.face.transform = CGAffineTransformMakeScale(1.12, 1.12);
        } completion:nil];
    } else if (UIAccessibilityIsReduceMotionEnabled()) {
        [UIView animateWithDuration:0.12 delay:0 options:options animations:^{
            self.face.transform = CGAffineTransformIdentity;
        } completion:nil];
    } else {
        UIViewKeyframeAnimationOptions bounce = UIViewKeyframeAnimationOptionBeginFromCurrentState |
            UIViewKeyframeAnimationOptionAllowUserInteraction | UIViewKeyframeAnimationOptionCalculationModeCubic;
        [UIView animateKeyframesWithDuration:0.46 delay:0 options:bounce animations:^{
            [UIView addKeyframeWithRelativeStartTime:0 relativeDuration:0.24 animations:^{
                self.face.transform = CGAffineTransformMakeScale(0.90, 0.90);
            }];
            [UIView addKeyframeWithRelativeStartTime:0.24 relativeDuration:0.31 animations:^{
                self.face.transform = CGAffineTransformMakeScale(1.07, 1.07);
            }];
            [UIView addKeyframeWithRelativeStartTime:0.55 relativeDuration:0.21 animations:^{
                self.face.transform = CGAffineTransformMakeScale(0.98, 0.98);
            }];
            [UIView addKeyframeWithRelativeStartTime:0.76 relativeDuration:0.24 animations:^{
                self.face.transform = CGAffineTransformIdentity;
            }];
        } completion:nil];
    }
}

- (void)setSelected:(BOOL)selected {
    if (self.selected == selected) return;
    [super setSelected:selected];
    self.glass.configuration = [SpotifyTheme filterButtonConfigurationSelected:selected];
    self.caption.textColor = selected ? SpotifyTheme.onAccentColor : SpotifyTheme.textColor;
}

@end

