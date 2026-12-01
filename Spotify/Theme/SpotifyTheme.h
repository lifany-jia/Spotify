#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

extern const CGFloat SpotifySpaceSmall;
extern const CGFloat SpotifySpaceMedium;
extern const CGFloat SpotifySpaceLarge;
extern const CGFloat SpotifySpaceXLarge;
extern const CGFloat SpotifyHairline;
extern const CGFloat SpotifyTouchSize;
extern const CGFloat SpotifyLoginQRSize;
extern const CGFloat SpotifyLibraryCoverSize;
extern const CGFloat SpotifyMiniCoverSize;
extern const CGFloat SpotifyTabFadeExtension;
extern const CGFloat SpotifyBottomTabHeight;
extern const CGFloat SpotifyBottomTabIconSize;
extern const CGFloat SpotifyMiniPlayerHeight;
extern const CGFloat SpotifyMiniCoverRadius;
extern const CGFloat SpotifyCoverRadius;
extern const CGFloat SpotifyPlaySize;
extern const CGFloat SpotifyProgressHeight;
extern const CGFloat SpotifyHomeGlassControlSize;
extern const CGFloat SpotifyHomeAvatarSymbolSize;
extern const CGFloat SpotifyHomeShortcutSize;
extern const CGFloat SpotifyHomeTileRadius;
extern const CGFloat SpotifyHomeArtworkSize;
extern const CGFloat SpotifySearchFeaturedCardWidth;
extern const CGFloat SpotifySearchFeaturedCardHeight;
extern const CGFloat SpotifySearchCategoryCardHeight;
extern const CGFloat SpotifySearchFeaturedCoverSize;
extern const CGFloat SpotifySearchCategoryCoverSize;
extern const CGFloat SpotifySearchCoverRotation;
extern const NSTimeInterval SpotifySearchFadeDuration;
extern const CGFloat SpotifyWelcomeMarkSize;
extern const CGFloat SpotifyWelcomeButtonHeight;
extern const CGFloat SpotifyWelcomeActionWidth;
extern const NSTimeInterval SpotifyWelcomeFadeDuration;
extern const CGFloat SpotifyProfileAvatarSize;

@interface SpotifyTheme : NSObject

+ (UIImage *)likedSongsCover;
+ (UIColor *)bottomTabBackgroundColor;
+ (UIColor *)backgroundColor;
+ (UIColor *)playerColor;
+ (UIColor *)lyricAccentForPlayerColor:(nullable UIColor *)color;
+ (UIColor *)playerColorForArtwork:(nullable UIImage *)image;
+ (UIColor *)coverColor;
+ (UIColor *)textColor;
+ (UIColor *)secondaryTextColor;
+ (UIColor *)accentColor;
+ (UIColor *)likedColor;
+ (void)animateLikeButton:(UIButton *)button artwork:(UIView *)artwork;
+ (UIColor *)authErrorColor;
+ (UIColor *)onAccentColor;
+ (UIColor *)progressTrackColor;
+ (UIColor *)drawerCardColor;
+ (UIColor *)homeTileColor;
+ (UIColor *)homeSkeletonColor;
+ (NSArray<UIColor *> *)homeArtworkColors;
+ (NSArray<UIColor *> *)searchCategoryColors;
+ (UIColor *)searchCoverBandColor;

+ (UIFont *)fontForTextStyle:(UIFontTextStyle)style;
+ (UIFont *)boldFontForTextStyle:(UIFontTextStyle)style;
+ (UIFont *)timeFont;
+ (UIImage *)symbol:(NSString *)name pointSize:(CGFloat)pointSize;
+ (UILabel *)labelForTextStyle:(UIFontTextStyle)style color:(UIColor *)color;

+ (void)configureFilterButton:(UIButton *)button title:(NSString *)title selected:(BOOL)selected;
+ (UIButtonConfiguration *)filterButtonConfigurationSelected:(BOOL)selected;
@end

NS_ASSUME_NONNULL_END
