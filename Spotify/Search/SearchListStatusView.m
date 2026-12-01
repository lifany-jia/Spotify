#import "SearchListStatusView.h"
#import "../Theme/SpotifyTheme.h"

@interface SearchListStatusView ()
@property (nonatomic, strong) UIButton *button;
@property (nonatomic, strong) UILabel *messageLabel;
@end

@implementation SearchListStatusView

- (instancetype)initWithRetryAction:(UIAction *)retryAction {
    self = [super initWithFrame:CGRectZero];
    if (!self) return nil;
    self.messageLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    self.messageLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.messageLabel.textAlignment = NSTextAlignmentCenter;
    self.messageLabel.numberOfLines = 0;
    [self addSubview:self.messageLabel];
    self.button = [UIButton buttonWithType:UIButtonTypeSystem];
    self.button.translatesAutoresizingMaskIntoConstraints = NO;
    self.button.titleLabel.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleBody];
    self.button.titleLabel.adjustsFontForContentSizeCategory = YES;
    [self.button setTitleColor:SpotifyTheme.textColor forState:UIControlStateNormal];
    [self.button addAction:retryAction forControlEvents:UIControlEventTouchUpInside];
    [self addSubview:self.button];
    [NSLayoutConstraint activateConstraints:@[
        [self.messageLabel.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
        [self.messageLabel.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
        [self.messageLabel.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.button.centerXAnchor constraintEqualToAnchor:self.centerXAnchor],
        [self.button.centerYAnchor constraintEqualToAnchor:self.centerYAnchor],
        [self.button.heightAnchor constraintGreaterThanOrEqualToConstant:SpotifyTouchSize],
    ]];
    return self;
}

- (void)showMessage:(NSString *)message canRetry:(BOOL)canRetry {
    self.messageLabel.text = canRetry ? nil : message;
    self.messageLabel.hidden = canRetry;
    [self.button setTitle:canRetry ? message : nil forState:UIControlStateNormal];
    self.button.hidden = !canRetry;
}

+ (UITableViewCell *)paginationCellWithRetry:(BOOL)retry {
    UITableViewCell *status = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *content = status.defaultContentConfiguration;
    content.text = retry ? @"加载失败，点此重试" : @"正在加载…";
    content.textProperties.color = SpotifyTheme.secondaryTextColor;
    status.contentConfiguration = content;
    status.backgroundColor = UIColor.clearColor;
    status.selectionStyle = retry ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
    if (retry) status.accessibilityTraits |= UIAccessibilityTraitButton;
    return status;
}

@end
