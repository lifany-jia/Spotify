#import "SearchKeywordCell.h"
#import "../Theme/SpotifyTheme.h"

@implementation SearchKeywordCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;
    NSLayoutConstraint *height = [self.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:SpotifyTouchSize];
    height.priority = UILayoutPriorityRequired - 1;
    height.active = YES;
    return self;
}

- (void)configureWithKeyword:(NSString *)keyword
                      recent:(BOOL)recent
                   highlight:(NSString *)highlight
                      action:(UIAction *)action {
    UIListContentConfiguration *content = [UIListContentConfiguration cellConfiguration];
    content.image = [SpotifyTheme symbol:recent ? @"clock.arrow.circlepath" : @"magnifyingglass"
                                 pointSize:SpotifySpaceLarge];
    content.imageProperties.tintColor = SpotifyTheme.secondaryTextColor;
    content.imageToTextPadding = SpotifySpaceMedium;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(SpotifySpaceSmall, SpotifySpaceLarge, SpotifySpaceSmall, 0);
    content.textProperties.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleBody];
    content.textProperties.color = SpotifyTheme.textColor;
    content.text = keyword;
    if (highlight.length > 0) {
        NSRange match = [keyword rangeOfString:highlight options:NSCaseInsensitiveSearch |
                                                                               NSDiacriticInsensitiveSearch];
        if (match.location != NSNotFound) {
            NSMutableAttributedString *styled = [[NSMutableAttributedString alloc] initWithString:keyword
                attributes:@{NSForegroundColorAttributeName: SpotifyTheme.textColor,
                             NSFontAttributeName: content.textProperties.font}];
            [styled addAttributes:@{NSForegroundColorAttributeName: SpotifyTheme.accentColor,
                                    NSFontAttributeName: [SpotifyTheme boldFontForTextStyle:UIFontTextStyleBody]}
                            range:match];
            content.attributedText = styled;
        }
    }
    self.backgroundColor = UIColor.clearColor;
    self.contentConfiguration = content;

    UIButton *actionButton = [UIButton buttonWithType:UIButtonTypeSystem];
    actionButton.tintColor = SpotifyTheme.secondaryTextColor;
    actionButton.frame = CGRectMake(0, 0, SpotifyTouchSize, SpotifyTouchSize);
    [actionButton setImage:[SpotifyTheme symbol:recent ? @"xmark" : @"arrow.up.left" pointSize:SpotifySpaceLarge]
                  forState:UIControlStateNormal];
    actionButton.accessibilityLabel = [NSString stringWithFormat:@"%@%@", recent ? @"删除" : @"填入", keyword];
    [actionButton addAction:action forControlEvents:UIControlEventTouchUpInside];
    self.accessoryView = actionButton;
}

@end
