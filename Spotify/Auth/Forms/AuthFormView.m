#import "AuthFormView.h"
#import "../../Theme/SpotifyTheme.h"

@implementation AuthFormView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
        self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
        _stack = [UIStackView new];
        _stack.translatesAutoresizingMaskIntoConstraints = NO;
        _stack.axis = UILayoutConstraintAxisVertical;
        _stack.spacing = SpotifySpaceLarge;
        [self addSubview:_stack];
        NSLayoutConstraint *width = [_stack.widthAnchor constraintEqualToAnchor:self.frameLayoutGuide.widthAnchor
                                                                         constant:-2 * SpotifySpaceXLarge];
        width.priority = UILayoutPriorityDefaultHigh;
        [NSLayoutConstraint activateConstraints:@[
            [_stack.topAnchor constraintEqualToAnchor:self.contentLayoutGuide.topAnchor constant:SpotifySpaceXLarge],
            [_stack.bottomAnchor constraintEqualToAnchor:self.contentLayoutGuide.bottomAnchor constant:-SpotifySpaceXLarge],
            [self.contentLayoutGuide.widthAnchor constraintEqualToAnchor:self.frameLayoutGuide.widthAnchor],
            [_stack.centerXAnchor constraintEqualToAnchor:self.contentLayoutGuide.centerXAnchor],
            [_stack.widthAnchor constraintLessThanOrEqualToConstant:SpotifyWelcomeActionWidth],
            width,
        ]];
    }
    return self;
}

@end

UIButton *AuthFormButton(NSString *title, BOOL primary) {
    UIButtonConfiguration *configuration = primary ? UIButtonConfiguration.filledButtonConfiguration
                                                   : UIButtonConfiguration.glassButtonConfiguration;
    configuration.title = title;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    configuration.baseForegroundColor = primary ? SpotifyTheme.onAccentColor : SpotifyTheme.textColor;
    if (primary) configuration.baseBackgroundColor = SpotifyTheme.accentColor;
    configuration.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *result = [attributes mutableCopy];
        result[NSFontAttributeName] = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleBody];
        return result;
    };
    UIButton *button = [UIButton buttonWithConfiguration:configuration primaryAction:nil];
    button.titleLabel.adjustsFontForContentSizeCategory = YES;
    [button.heightAnchor constraintGreaterThanOrEqualToConstant:SpotifyWelcomeButtonHeight].active = YES;
    return button;
}

UITextField *AuthFormField(NSString *placeholder, UITextContentType contentType, UIKeyboardType keyboardType, BOOL secure) {
    UITextField *field = [UITextField new];
    field.backgroundColor = SpotifyTheme.homeTileColor;
    field.textColor = SpotifyTheme.textColor;
    field.tintColor = SpotifyTheme.accentColor;
    field.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleBody];
    field.adjustsFontForContentSizeCategory = YES;
    field.layer.cornerRadius = SpotifyCoverRadius;
    field.layer.cornerCurve = kCACornerCurveContinuous;
    field.attributedPlaceholder = [[NSAttributedString alloc] initWithString:placeholder
        attributes:@{NSForegroundColorAttributeName: SpotifyTheme.secondaryTextColor}];
    field.accessibilityLabel = placeholder;
    field.textContentType = contentType;
    field.keyboardType = keyboardType;
    field.secureTextEntry = secure;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.spellCheckingType = UITextSpellCheckingTypeNo;
    field.returnKeyType = UIReturnKeyNext;
    field.leftView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, SpotifySpaceLarge, 0)];
    field.rightView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, SpotifySpaceLarge, 0)];
    field.leftViewMode = UITextFieldViewModeAlways;
    field.rightViewMode = UITextFieldViewModeAlways;
    [field.heightAnchor constraintGreaterThanOrEqualToConstant:SpotifyWelcomeButtonHeight].active = YES;
    return field;
}
