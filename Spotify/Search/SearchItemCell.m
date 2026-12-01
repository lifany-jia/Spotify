#import "SearchItemCell.h"
#import "SearchItem.h"
#import <SDWebImage/UIImageView+WebCache.h>
#import "../Theme/SpotifyTheme.h"

@interface SearchItemCell ()
@property (nonatomic, strong) UIButton *likeButton;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, strong) SearchItem *item;
@property (nonatomic, strong) UIView *cover;
@property (nonatomic, strong) UIImageView *artwork;
@property (nonatomic, strong) UILabel *itemTitle;
@property (nonatomic, strong) UILabel *itemType;
@end

@implementation SearchItemCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (!self) return nil;

    self.backgroundColor = UIColor.clearColor;
    self.cover = [UIView new];
    self.cover.layer.cornerRadius = SpotifyMiniCoverRadius;
    self.cover.clipsToBounds = YES;
    [self.cover.widthAnchor constraintEqualToConstant:SpotifyTouchSize].active = YES;
    [self.cover.heightAnchor constraintEqualToAnchor:self.cover.widthAnchor].active = YES;

    UIView *band = [UIView new];
    band.backgroundColor = SpotifyTheme.searchCoverBandColor;
    band.translatesAutoresizingMaskIntoConstraints = NO;
    [self.cover addSubview:band];
    [NSLayoutConstraint activateConstraints:@[
        [band.topAnchor constraintEqualToAnchor:self.cover.topAnchor],
        [band.bottomAnchor constraintEqualToAnchor:self.cover.bottomAnchor],
        [band.trailingAnchor constraintEqualToAnchor:self.cover.trailingAnchor],
        [band.widthAnchor constraintEqualToAnchor:self.cover.widthAnchor multiplier:1.0 / 3.0],
    ]];

    self.artwork = [UIImageView new];
    self.artwork.contentMode = UIViewContentModeScaleAspectFill;
    self.artwork.translatesAutoresizingMaskIntoConstraints = NO;
    [self.cover addSubview:self.artwork];
    [NSLayoutConstraint activateConstraints:@[
        [self.artwork.topAnchor constraintEqualToAnchor:self.cover.topAnchor],
        [self.artwork.bottomAnchor constraintEqualToAnchor:self.cover.bottomAnchor],
        [self.artwork.leadingAnchor constraintEqualToAnchor:self.cover.leadingAnchor],
        [self.artwork.trailingAnchor constraintEqualToAnchor:self.cover.trailingAnchor],
    ]];

    self.itemTitle = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.textColor];
    self.itemType = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
    self.itemTitle.lineBreakMode = NSLineBreakByTruncatingTail;
    self.itemType.lineBreakMode = NSLineBreakByTruncatingTail;

    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[self.itemTitle, self.itemType]];
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = SpotifySpaceSmall;
    self.likeButton = [self actionButtonWithSymbol:@"heart" label:@"点赞"];
    [self.likeButton setImage:[[UIImage systemImageNamed:@"heart.fill"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] forState:UIControlStateSelected];
    [self.likeButton addTarget:self action:@selector(toggleLike) forControlEvents:UIControlEventTouchUpInside];
    self.moreButton = [self actionButtonWithSymbol:@"ellipsis" label:@"更多"];
    self.moreButton.imageView.transform = CGAffineTransformMakeRotation(M_PI_2);
    self.moreButton.showsMenuAsPrimaryAction = YES;
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[self.cover, labels, self.likeButton, self.moreButton]];
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = SpotifySpaceMedium;

    row.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:SpotifySpaceMedium],
        [row.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-SpotifySpaceMedium],
        [row.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:SpotifySpaceLarge],
        [row.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-SpotifySpaceLarge],
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(defaultsChanged:)
        name:NSUserDefaultsDidChangeNotification object:NSUserDefaults.standardUserDefaults];
    return self;
}

- (UIButton *)actionButtonWithSymbol:(NSString *)symbol label:(NSString *)label {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    UIImageSymbolConfiguration *size = [UIImageSymbolConfiguration configurationWithPointSize:
        [SpotifyTheme fontForTextStyle:UIFontTextStyleFootnote].pointSize weight:UIImageSymbolWeightLight];
    [button setPreferredSymbolConfiguration:size forImageInState:UIControlStateNormal];
    [button setImage:[[UIImage systemImageNamed:symbol] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate] forState:UIControlStateNormal];
    button.accessibilityLabel = label;
    button.tintColor = SpotifyTheme.secondaryTextColor;
    NSLayoutConstraint *width = [button.widthAnchor constraintEqualToConstant:SpotifyTouchSize];
    width.priority = UILayoutPriorityRequired - 1;
    width.active = YES;
    [button.heightAnchor constraintEqualToConstant:SpotifyTouchSize].active = YES;
    return button;
}

- (void)defaultsChanged:(NSNotification *)note { [self updateLikeButton]; }

- (void)toggleLike {
    self.item.locallyLiked = !self.item.isLocallyLiked;
    [self updateLikeButton];
    if (self.item.isLocallyLiked) [SpotifyTheme animateLikeButton:self.likeButton artwork:self.cover];
    else [self clearLikeAnimation];
}

- (void)updateLikeButton {
    self.likeButton.selected = self.item.isLocallyLiked;
    self.likeButton.tintColor = self.likeButton.selected ? SpotifyTheme.likedColor : SpotifyTheme.secondaryTextColor;
    self.likeButton.accessibilityLabel = self.likeButton.selected ? @"取消点赞" : @"点赞";
}

- (void)clearLikeAnimation {
    [self.likeButton.imageView.layer removeAnimationForKey:@"likeBeat"];
    [self.cover.layer removeAnimationForKey:@"likeBeat"];
}

- (void)prepareForReuse {
    [self clearLikeAnimation];
    [super prepareForReuse];
    [self.artwork sd_cancelCurrentImageLoad];
    self.artwork.image = nil;
}

- (NSURL *)thumbnailURLForArtwork:(NSURL *)artworkURL {
    if (!artworkURL) return nil;
    NSURLComponents *components = [NSURLComponents componentsWithURL:artworkURL resolvingAgainstBaseURL:NO];
    NSMutableArray<NSURLQueryItem *> *query = [NSMutableArray array];
    for (NSURLQueryItem *item in components.queryItems) {
        if (![item.name isEqualToString:@"param"]) [query addObject:item];
    }
    NSInteger pixels = (NSInteger)ceil(SpotifyTouchSize * self.traitCollection.displayScale);
    NSString *size = [NSString stringWithFormat:@"%ldy%ld", (long)pixels, (long)pixels];
    [query addObject:[NSURLQueryItem queryItemWithName:@"param" value:size]];
    components.queryItems = query;
    return components.URL;
}

- (void)configureWithItem:(SearchItem *)item preview:(BOOL)preview {
    self.accessibilityIdentifier = preview ? @"search.preview" : @"search.result";
    NSArray<UIColor *> *palette = SpotifyTheme.searchCategoryColors;
    self.cover.backgroundColor = palette[(item.title.hash + item.kind) % palette.count];
    [self.artwork sd_setImageWithURL:[self thumbnailURLForArtwork:item.artworkURL] placeholderImage:nil];
    self.itemTitle.text = item.title;
    NSString *type = SearchKindTitle(item.kind);
    self.itemType.text = preview ? item.subtitle : (item.kind == SearchKindArtist || !item.subtitle.length ? type
        : [NSString stringWithFormat:@"%@ · %@", type, item.subtitle]);
    BOOL showsActions = !preview && item.kind == SearchKindSong;
    self.likeButton.hidden = self.moreButton.hidden = !showsActions;
    if (showsActions) {
        self.item = item;
        [self updateLikeButton];
        UIAction *copy = [UIAction actionWithTitle:@"复制歌曲信息" image:[UIImage systemImageNamed:@"doc.on.doc"]
            identifier:nil handler:^(UIAction *action) {
                UIPasteboard.generalPasteboard.string = [NSString stringWithFormat:@"%@ · %@", item.title, item.subtitle];
            }];
        self.moreButton.menu = [UIMenu menuWithChildren:@[copy]];
    }
    self.selectionStyle = item.kind == SearchKindSong || preview
        ? UITableViewCellSelectionStyleDefault : UITableViewCellSelectionStyleNone;
}

@end
