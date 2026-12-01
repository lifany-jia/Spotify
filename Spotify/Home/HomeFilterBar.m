#import "HomeFilterBar.h"
#import "../Theme/SpotifyTheme.h"

#import "../Theme/SpotifyFilterButton.h"
@interface HomeFilterBar ()
@property (nonatomic, strong) UISelectionFeedbackGenerator *feedback;
@end

@implementation HomeFilterBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.spacing = SpotifySpaceMedium;
    self.feedback = [UISelectionFeedbackGenerator feedbackGeneratorForView:self];
    self.alignment = UIStackViewAlignmentCenter;

    UIButtonConfiguration *avatarStyle = [SpotifyTheme filterButtonConfigurationSelected:NO];
    avatarStyle.image = [SpotifyTheme symbol:@"person.fill" pointSize:SpotifyHomeAvatarSymbolSize];
    avatarStyle.contentInsets = NSDirectionalEdgeInsetsMake(0, 0, 0, 0);
    UIButton *avatar = [UIButton buttonWithConfiguration:avatarStyle primaryAction:nil];
    [avatar addTarget:self action:@selector(avatarTapped) forControlEvents:UIControlEventTouchUpInside];
    avatar.isAccessibilityElement = YES;
    avatar.accessibilityLabel = @"头像";
    avatar.accessibilityTraits = UIAccessibilityTraitButton;
    [self addArrangedSubview:avatar];
    [self setCustomSpacing:SpotifySpaceMedium + SpotifySpaceSmall afterView:avatar];
    [NSLayoutConstraint activateConstraints:@[
        [avatar.heightAnchor constraintEqualToConstant:SpotifyHomeGlassControlSize],
        [avatar.widthAnchor constraintEqualToAnchor:avatar.heightAnchor],
    ]];

    NSArray<NSString *> *titles = @[@"全部", @"音乐", @"播客"];
    for (NSUInteger index = 0; index < titles.count; index++) {
        SpotifyFilterButton *button = [[SpotifyFilterButton alloc] initWithTitle:titles[index]];
        button.selected = index == 0;
        button.tag = (NSInteger)index;
        [button addTarget:self action:@selector(filterTapped:) forControlEvents:UIControlEventTouchUpInside];
        [self addArrangedSubview:button];
    }
    return self;
}

- (void)avatarTapped { if (self.openAccount) self.openAccount(); }

- (void)filterTapped:(UIButton *)button {
    if (button.selected) return;
    [self.feedback selectionChanged];
    for (UIButton *option in self.arrangedSubviews) {
        if (option == button || option.selected) {
            option.selected = option == button;
        }
    }
    if (self.selectionChanged) self.selectionChanged(button.tag);
}

@end
