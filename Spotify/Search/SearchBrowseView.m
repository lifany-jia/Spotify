#import "SearchBrowseView.h"
#import "../Theme/SpotifyTheme.h"

@implementation SearchBrowseView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;

    self.accessibilityIdentifier = @"search.browse";
    self.alwaysBounceVertical = YES;
    self.directionalLockEnabled = YES;
    self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    self.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    NSArray<NSString *> *featured = @[@"为你推荐", @"新歌速递", @"深夜电台"];
    NSArray<NSString *> *categories = @[
        @"华语", @"流行", @"独立", @"电子", @"爵士", @"夜晚", @"通勤", @"运动",
        @"专注", @"摇滚", @"民谣", @"原声", @"嘻哈", @"古典", @"轻音乐", @"节奏布鲁斯",
        @"舞曲", @"说唱", @"乡村", @"蓝调", @"电影原声", @"游戏音乐", @"旅行", @"周末",
    ];

    UIStackView *feed = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self sectionWithTitle:@"开始浏览" content:[self horizontalCards:featured]],
        [self sectionWithTitle:@"浏览全部" content:[self categoryGrid:categories]],
    ]];
    feed.axis = UILayoutConstraintAxisVertical;
    feed.spacing = SpotifySpaceXLarge;
    feed.translatesAutoresizingMaskIntoConstraints = NO;
    [self addSubview:feed];
    UILayoutGuide *content = self.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [feed.topAnchor constraintEqualToAnchor:content.topAnchor constant:SpotifySpaceMedium],
        [feed.bottomAnchor constraintEqualToAnchor:content.bottomAnchor constant:-SpotifySpaceXLarge],
        [feed.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [feed.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [feed.widthAnchor constraintEqualToAnchor:self.frameLayoutGuide.widthAnchor],
    ]];
    return self;
}

- (UIView *)sectionWithTitle:(NSString *)title content:(UIView *)content {
    UILabel *heading = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
    heading.text = title;
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;

    UIStackView *section = [[UIStackView alloc] initWithArrangedSubviews:@[heading, content]];
    section.axis = UILayoutConstraintAxisVertical;
    section.spacing = SpotifySpaceMedium;
    if ([content isKindOfClass:UIScrollView.class]) {
        // Only the heading is inset so the horizontal row can scroll to either screen edge.
        UIView *header = [UIView new];
        [section removeArrangedSubview:heading];
        [heading removeFromSuperview];
        [section insertArrangedSubview:header atIndex:0];
        heading.translatesAutoresizingMaskIntoConstraints = NO;
        [header addSubview:heading];
        [NSLayoutConstraint activateConstraints:@[
            [heading.topAnchor constraintEqualToAnchor:header.topAnchor],
            [heading.bottomAnchor constraintEqualToAnchor:header.bottomAnchor],
            [heading.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:SpotifySpaceLarge],
            [heading.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-SpotifySpaceLarge],
        ]];
    } else {
        section.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, SpotifySpaceLarge, 0, SpotifySpaceLarge);
        section.layoutMarginsRelativeArrangement = YES;
    }
    return section;
}

- (UIScrollView *)horizontalCards:(NSArray<NSString *> *)titles {
    UIScrollView *scroll = [UIScrollView new];
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.directionalLockEnabled = YES;
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;

    UIStackView *row = [UIStackView new];
    row.spacing = SpotifySpaceMedium;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    NSArray<UIColor *> *palette = SpotifyTheme.searchCategoryColors;
    for (NSUInteger index = 0; index < titles.count; index++) {
        UIColor *color = palette[(index + 2) % palette.count];
        UIButton *card = [self categoryCardWithTitle:titles[index] color:color
                                         coverColor:palette[(index + 5) % palette.count] featured:YES];
        [row addArrangedSubview:card];
        [card.widthAnchor constraintEqualToConstant:SpotifySearchFeaturedCardWidth].active = YES;
    }
    [scroll addSubview:row];
    UILayoutGuide *content = scroll.contentLayoutGuide;
    NSLayoutConstraint *preferredHeight = [scroll.heightAnchor constraintEqualToConstant:SpotifySearchFeaturedCardHeight];
    preferredHeight.priority = UILayoutPriorityDefaultLow;
    [NSLayoutConstraint activateConstraints:@[
        preferredHeight,
        [row.topAnchor constraintEqualToAnchor:content.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:SpotifySpaceLarge],
        [row.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-SpotifySpaceLarge],
        [row.heightAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.heightAnchor],
    ]];
    return scroll;
}

- (UIView *)categoryGrid:(NSArray<NSString *> *)titles {
    UIStackView *grid = [UIStackView new];
    grid.axis = UILayoutConstraintAxisVertical;
    grid.spacing = SpotifySpaceMedium;
    NSArray<UIColor *> *palette = SpotifyTheme.searchCategoryColors;
    for (NSUInteger index = 0; index < titles.count; index += 2) {
        UIStackView *row = [UIStackView new];
        row.distribution = UIStackViewDistributionFillEqually;
        row.spacing = SpotifySpaceMedium;
        [grid addArrangedSubview:row];
        for (NSUInteger column = index; column < MIN(index + 2, titles.count); column++) {
            UIButton *card = [self categoryCardWithTitle:titles[column] color:palette[column % palette.count]
                                             coverColor:palette[(column + 4) % palette.count] featured:NO];
            [row addArrangedSubview:card];
        }
        if (row.arrangedSubviews.count == 1) [row addArrangedSubview:[UIView new]];
    }
    return grid;
}

- (UIButton *)categoryCardWithTitle:(NSString *)title color:(UIColor *)color
                         coverColor:(UIColor *)coverColor featured:(BOOL)featured {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button addAction:[self actionWithQuery:title] forControlEvents:UIControlEventTouchUpInside];
    button.isAccessibilityElement = YES;
    button.accessibilityLabel = title;
    button.backgroundColor = color;
    button.layer.cornerRadius = SpotifyMiniCoverRadius;
    button.clipsToBounds = YES;

    UILayoutGuide *coverArea = [UILayoutGuide new];
    [button addLayoutGuide:coverArea];
    UIView *cover = [UIView new];
    cover.translatesAutoresizingMaskIntoConstraints = NO;
    cover.userInteractionEnabled = NO;
    cover.backgroundColor = coverColor;
    cover.layer.cornerRadius = SpotifySpaceSmall;
    cover.clipsToBounds = YES;
    cover.transform = CGAffineTransformMakeRotation(SpotifySearchCoverRotation);
    [button addSubview:cover];

    UIView *band = [UIView new];
    band.translatesAutoresizingMaskIntoConstraints = NO;
    band.backgroundColor = SpotifyTheme.searchCoverBandColor;
    [cover addSubview:band];

    UIFontTextStyle textStyle = featured ? UIFontTextStyleTitle2 : UIFontTextStyleHeadline;
    UILabel *label = [SpotifyTheme labelForTextStyle:textStyle color:SpotifyTheme.textColor];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.font = [SpotifyTheme boldFontForTextStyle:textStyle];
    label.numberOfLines = 0;
    label.text = title;
    [button addSubview:label];

    CGFloat coverSize = featured ? SpotifySearchFeaturedCoverSize : SpotifySearchCategoryCoverSize;
    CGFloat cardHeight = featured ? SpotifySearchFeaturedCardHeight : SpotifySearchCategoryCardHeight;
    [NSLayoutConstraint activateConstraints:@[
        [button.heightAnchor constraintGreaterThanOrEqualToConstant:cardHeight],
        [label.topAnchor constraintEqualToAnchor:button.topAnchor constant:SpotifySpaceMedium],
        [label.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:SpotifySpaceMedium],
        [label.trailingAnchor constraintLessThanOrEqualToAnchor:button.trailingAnchor constant:-SpotifySpaceMedium],
        [label.bottomAnchor constraintLessThanOrEqualToAnchor:button.bottomAnchor constant:-SpotifySpaceMedium],
        [coverArea.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:SpotifySpaceSmall],
        [coverArea.bottomAnchor constraintEqualToAnchor:button.bottomAnchor constant:SpotifySpaceMedium],
        [coverArea.widthAnchor constraintEqualToConstant:coverSize],
        [coverArea.heightAnchor constraintEqualToAnchor:coverArea.widthAnchor],
        [cover.centerXAnchor constraintEqualToAnchor:coverArea.centerXAnchor],
        [cover.centerYAnchor constraintEqualToAnchor:coverArea.centerYAnchor],
        [cover.widthAnchor constraintEqualToAnchor:coverArea.widthAnchor],
        [cover.heightAnchor constraintEqualToAnchor:coverArea.heightAnchor],
        [band.topAnchor constraintEqualToAnchor:cover.topAnchor],
        [band.bottomAnchor constraintEqualToAnchor:cover.bottomAnchor],
        [band.trailingAnchor constraintEqualToAnchor:cover.trailingAnchor],
        [band.widthAnchor constraintEqualToAnchor:cover.widthAnchor multiplier:1.0 / 3.0],
    ]];
    return button;
}

- (UIAction *)actionWithQuery:(NSString *)query {
    __weak typeof(self) weakSelf = self;
    return [UIAction actionWithHandler:^(UIAction *action) {
        void (^selectQuery)(NSString *) = weakSelf.selectQuery;
        if (selectQuery) selectQuery(query);
    }];
}

@end
