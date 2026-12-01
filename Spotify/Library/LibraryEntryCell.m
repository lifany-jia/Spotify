#import "LibraryEntryCell.h"
#import "../Theme/SpotifyTheme.h"
#import <SDWebImage/UIImageView+WebCache.h>

@implementation LibraryEntryCell {
    UIView *_tile;
    UIImageView *_cover;
    UILabel *_title;
    UILabel *_detail;
}
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)identifier {
    self = [super initWithStyle:style reuseIdentifier:identifier];
    if (!self) return nil;
    self.backgroundColor = UIColor.clearColor;
    _cover = [UIImageView new];
    _tile = [UIView new];
    _tile.clipsToBounds = YES;
    _cover.translatesAutoresizingMaskIntoConstraints = NO;
    [_tile addSubview:_cover];
    _tile.backgroundColor = SpotifyTheme.homeTileColor;
    _cover.tintColor = SpotifyTheme.secondaryTextColor;
    _title = [SpotifyTheme labelForTextStyle:UIFontTextStyleHeadline color:SpotifyTheme.textColor];
    _detail = [SpotifyTheme labelForTextStyle:UIFontTextStyleSubheadline color:SpotifyTheme.secondaryTextColor];
    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[_title,_detail]];
    labels.spacing = SpotifySpaceSmall;
    labels.axis = UILayoutConstraintAxisVertical;
    UIStackView *line = [[UIStackView alloc] initWithArrangedSubviews:@[_tile,labels]];
    line.alignment = UIStackViewAlignmentCenter;
    line.spacing = SpotifySpaceLarge;
    line.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:line];
    [NSLayoutConstraint activateConstraints:@[
        [_tile.widthAnchor constraintEqualToConstant:SpotifyLibraryCoverSize],
        [_tile.heightAnchor constraintEqualToAnchor:_tile.widthAnchor],
        [_cover.topAnchor constraintEqualToAnchor:_tile.topAnchor],
        [_cover.bottomAnchor constraintEqualToAnchor:_tile.bottomAnchor],
        [_cover.leadingAnchor constraintEqualToAnchor:_tile.leadingAnchor],
        [_cover.trailingAnchor constraintEqualToAnchor:_tile.trailingAnchor],
        [line.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:SpotifySpaceLarge],
        [line.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-SpotifySpaceLarge],
        [line.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:SpotifySpaceMedium],
        [line.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-SpotifySpaceMedium]
    ]];
    return self;
}
- (void)showTitle:(NSString *)title detail:(NSString *)detail artwork:(NSURL *)url
      placeholder:(UIImage *)placeholder round:(BOOL)round {
    _title.text = title;
    _detail.text = detail;
    _detail.hidden = !detail.length;
    _tile.layer.cornerRadius = round ? SpotifyLibraryCoverSize / 2 : SpotifyMiniCoverRadius;
    _cover.contentMode = placeholder.isSymbolImage ? UIViewContentModeCenter : UIViewContentModeScaleAspectFill;
    [_cover sd_setImageWithURL:url placeholderImage:placeholder options:0 completed:^(UIImage *image,NSError *error,SDImageCacheType cache,NSURL *imageURL) {
        if (image) self->_cover.contentMode = UIViewContentModeScaleAspectFill;
    }];
}
@end
