#import "AuthAvatarView.h"
#import "../../Theme/SpotifyTheme.h"
#import <SDWebImage/UIImageView+WebCache.h>

@implementation AuthAvatarView

- (instancetype)initWithSize:(CGFloat)size {
    self = [super initWithFrame:CGRectZero];
    if (self) {
        self.contentMode = UIViewContentModeScaleAspectFill;
        self.tintColor = SpotifyTheme.secondaryTextColor;
        self.backgroundColor = SpotifyTheme.homeTileColor;
        self.layer.cornerRadius = size / 2;
        self.clipsToBounds = YES;
        [self.widthAnchor constraintEqualToConstant:size].active = YES;
        [self.heightAnchor constraintEqualToAnchor:self.widthAnchor].active = YES;
    }
    return self;
}

- (void)showProfile:(AuthProfile *)profile {
    [self sd_cancelCurrentImageLoad];
    UIImage *photo = profile.avatarData ? [UIImage imageWithData:profile.avatarData] : nil;
    UIImage *placeholder = [UIImage systemImageNamed:@"person.crop.circle.fill"];
    if (!photo && profile.avatarURL) {
        [self sd_setImageWithURL:profile.avatarURL placeholderImage:placeholder options:0
            context:@{SDWebImageContextStoreCacheType: @(SDImageCacheTypeNone)} progress:nil completed:nil];
        return;
    }
    self.image = photo ?: placeholder;
}

- (void)showPhotoData:(NSData *)data {
    [self sd_cancelCurrentImageLoad];
    self.image = [UIImage imageWithData:data];
}

@end
