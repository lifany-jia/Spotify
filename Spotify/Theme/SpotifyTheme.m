#import "SpotifyTheme.h"
#import <math.h>

const CGFloat SpotifySpaceSmall = 4;
const CGFloat SpotifySpaceMedium = 8;
const CGFloat SpotifySpaceLarge = 16;
const CGFloat SpotifySpaceXLarge = 24;
const CGFloat SpotifyHairline = 1;
const CGFloat SpotifyTouchSize = 44;
const CGFloat SpotifyLoginQRSize = 224;
const CGFloat SpotifyLibraryCoverSize = 60;
const CGFloat SpotifyMiniCoverSize = 44;
const CGFloat SpotifyTabFadeExtension = 64;
const CGFloat SpotifyBottomTabHeight = 54;
const CGFloat SpotifyBottomTabIconSize = 18;
const CGFloat SpotifyMiniPlayerHeight = 56;
const CGFloat SpotifyMiniCoverRadius = 9;
const CGFloat SpotifyCoverRadius = 24;
const CGFloat SpotifyPlaySize = 64;
const CGFloat SpotifyProgressHeight = 2;
const CGFloat SpotifyHomeGlassControlSize = 34;
const CGFloat SpotifyHomeAvatarSymbolSize = 12;
const CGFloat SpotifyHomeShortcutSize = 52;
const CGFloat SpotifyHomeTileRadius = 12;
const CGFloat SpotifyHomeArtworkSize = 132;
const CGFloat SpotifySearchFeaturedCardWidth = 172;
const CGFloat SpotifySearchFeaturedCardHeight = 112;
const CGFloat SpotifySearchCategoryCardHeight = 72;
const CGFloat SpotifySearchFeaturedCoverSize = 84;
const CGFloat SpotifySearchCategoryCoverSize = 52;
const CGFloat SpotifySearchCoverRotation = 25.0 * M_PI / 180.0;
const NSTimeInterval SpotifySearchFadeDuration = 0.2;
const CGFloat SpotifyWelcomeMarkSize = 64;
const CGFloat SpotifyWelcomeButtonHeight = 52;
const CGFloat SpotifyWelcomeActionWidth = 400;
const NSTimeInterval SpotifyWelcomeFadeDuration = 0.3;
const CGFloat SpotifyProfileAvatarSize = 104;

@implementation SpotifyTheme

+ (UIImage *)likedSongsCover {
    CGSize size = CGSizeMake(SpotifyPlaySize, SpotifyPlaySize);
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:size];
    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        UIColor *violet = [UIColor colorWithRed:0.23 green:0.04 blue:0.80 alpha:1];
        UIColor *mint = [UIColor colorWithRed:0.71 green:0.91 blue:0.85 alpha:1];
        NSArray *colors = @[(id)violet.CGColor, (id)mint.CGColor];
        CGGradientRef gradient = CGGradientCreateWithColors(NULL, (__bridge CFArrayRef)colors, NULL);
        CGContextDrawLinearGradient(context.CGContext, gradient, CGPointZero, CGPointMake(size.width, size.height), 0);
        CGGradientRelease(gradient);
        UIImage *heart = [[self symbol:@"heart.fill" pointSize:SpotifySpaceXLarge] imageWithTintColor:self.textColor];
        [heart drawAtPoint:CGPointMake((size.width - heart.size.width) / 2, (size.height - heart.size.height) / 2)];
    }];
}

+ (UIColor *)bottomTabBackgroundColor {
    return [self.backgroundColor colorWithAlphaComponent:0.99];
}

+ (UIColor *)backgroundColor {
    return [UIColor colorNamed:@"BrandBackground"] ?: UIColor.blackColor;
}

+ (UIColor *)playerColor {
    return [UIColor colorWithRed:25.0 / 255.0 green:30.0 / 255.0 blue:28.0 / 255.0 alpha:1];
}

+ (UIColor *)playerColorForArtwork:(UIImage *)image {
    CGImageRef artwork = image.CGImage;
    if (!artwork) return self.playerColor;

    enum { side = 32, bucketCount = 512 };
    uint8_t pixels[side * side][4] = {0};
    CGColorSpaceRef space = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
    CGContextRef context = CGBitmapContextCreate(pixels, side, side, 8, side * 4, space,
        kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(space);
    if (!context) return self.playerColor;
    CGContextDrawImage(context, CGRectMake(0, 0, side, side), artwork);
    CGContextRelease(context);

    // Compare small regions of similar color without mixing unrelated cover hues.
    struct { unsigned count, red, green, blue; } buckets[bucketCount] = {0};
    unsigned mostFrequent = 0;
    for (NSUInteger i = 0; i < side * side; i++) {
        uint8_t *pixel = pixels[i];
        if (pixel[3] < 128) continue;
        unsigned red = pixel[0] * 255 / pixel[3];
        unsigned green = pixel[1] * 255 / pixel[3];
        unsigned blue = pixel[2] * 255 / pixel[3];
        unsigned index = ((red >> 5) << 6) | ((green >> 5) << 3) | (blue >> 5);
        buckets[index].red += red;
        buckets[index].green += green;
        buckets[index].blue += blue;
        buckets[index].count++;
        if (buckets[index].count > buckets[mostFrequent].count) mostFrequent = index;
    }
    if (!buckets[mostFrequent].count) return self.playerColor;
    unsigned winner = mostFrequent;
    CGFloat bestScore = 0;
    for (NSUInteger index = 0; index < bucketCount; index++) {
        unsigned count = buckets[index].count;
        if (count < 3) continue; // Ignore isolated speckles in the thumbnail.
        unsigned maximum = MAX(buckets[index].red, MAX(buckets[index].green, buckets[index].blue));
        unsigned minimum = MIN(buckets[index].red, MIN(buckets[index].green, buckets[index].blue));
        CGFloat chroma = (maximum - minimum) / (255.0 * count);
        // Chroma favors vivid colors; area breaks ties between similarly vivid regions.
        CGFloat score = chroma * (1 + log1p(count) / log1p(side * side));
        if (score > bestScore) {
            bestScore = score;
            winner = (unsigned)index;
        }
    }
    CGFloat divisor = 255.0 * buckets[winner].count;
    CGFloat red = buckets[winner].red / divisor;
    CGFloat green = buckets[winner].green / divisor;
    CGFloat blue = buckets[winner].blue / divisor;
    CGFloat scale = 0.42 / MAX(0.65, MAX(red, MAX(green, blue)));
    return [UIColor colorWithRed:red * scale green:green * scale blue:blue * scale alpha:1];
}

+ (UIColor *)lyricAccentForPlayerColor:(UIColor *)color {
    if (!color || [color isEqual:self.playerColor]) return self.textColor;
    CGFloat hue, saturation;
    if (![color getHue:&hue saturation:&saturation brightness:NULL alpha:NULL] || saturation < 0.01)
        return self.accentColor;
    return [UIColor colorWithHue:hue saturation:MAX(0.78, saturation) brightness:1 alpha:1];
}

+ (UIColor *)coverColor {
    return [UIColor colorWithRed:34.0 / 255.0 green:58.0 / 255.0 blue:49.0 / 255.0 alpha:1];
}

+ (UIColor *)textColor {
    return UIColor.whiteColor;
}

+ (UIColor *)secondaryTextColor {
    return [UIColor colorWithWhite:0.73 alpha:1];
}

+ (UIColor *)likedColor {
    return UIColor.systemRedColor;
}

+ (void)animateLikeButton:(UIButton *)button artwork:(UIView *)artwork {
    UIImpactFeedbackGenerator *impact = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [impact impactOccurred];
    if (UIAccessibilityIsReduceMotionEnabled()) return;

    CAKeyframeAnimation *beat = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    beat.duration = 0.48;
    beat.keyTimes = @[@0, @0.12, @0.33, @0.55, @0.73, @1];
    beat.values = @[@1, @0.86, @1.24, @0.98, @1.09, @1];
    beat.calculationMode = kCAAnimationCubic;
    [button.imageView.layer addAnimation:beat forKey:@"likeBeat"];

    CAKeyframeAnimation *echo = [CAKeyframeAnimation animationWithKeyPath:@"transform.scale"];
    echo.duration = beat.duration;
    echo.keyTimes = @[@0, @0.12, @0.34, @0.68, @1];
    echo.values = @[@1, @1, @0.986, @1.006, @1];
    echo.calculationMode = kCAAnimationCubic;
    [artwork.layer addAnimation:echo forKey:@"likeBeat"];
}

+ (UIColor *)accentColor {
    return [UIColor colorWithRed:29.0 / 255.0 green:185.0 / 255.0 blue:84.0 / 255.0 alpha:1];
}

+ (UIColor *)onAccentColor {
    return UIColor.blackColor;
}

+ (UIColor *)authErrorColor {
    return [UIColor colorWithRed:1 green:0.58 blue:0.58 alpha:1];
}

+ (UIColor *)progressTrackColor {
    return [UIColor colorWithWhite:0.33 alpha:1];
}

+ (UIColor *)drawerCardColor { return [UIColor colorWithWhite:0.16 alpha:1]; }

+ (UIColor *)homeTileColor {
    return [UIColor colorWithWhite:0.14 alpha:1];
}

+ (UIColor *)homeSkeletonColor {
    return [UIColor colorWithWhite:0.23 alpha:1];
}

+ (NSArray<UIColor *> *)homeArtworkColors {
    return @[
        [UIColor colorWithRed:0.17 green:0.34 blue:0.27 alpha:1],
        [UIColor colorWithRed:0.28 green:0.24 blue:0.43 alpha:1],
        [UIColor colorWithRed:0.46 green:0.26 blue:0.18 alpha:1],
        [UIColor colorWithRed:0.18 green:0.30 blue:0.44 alpha:1],
    ];
}

+ (NSArray<UIColor *> *)searchCategoryColors {
    return @[
        [UIColor colorWithRed:0.16 green:0.41 blue:0.33 alpha:1],
        [UIColor colorWithRed:0.58 green:0.22 blue:0.37 alpha:1],
        [UIColor colorWithRed:0.47 green:0.32 blue:0.15 alpha:1],
        [UIColor colorWithRed:0.31 green:0.26 blue:0.60 alpha:1],
        [UIColor colorWithRed:0.27 green:0.36 blue:0.50 alpha:1],
        [UIColor colorWithRed:0.40 green:0.25 blue:0.47 alpha:1],
        [UIColor colorWithRed:0.17 green:0.40 blue:0.50 alpha:1],
        [UIColor colorWithRed:0.59 green:0.26 blue:0.22 alpha:1],
        [UIColor colorWithRed:0.33 green:0.40 blue:0.22 alpha:1],
    ];
}

+ (UIColor *)searchCoverBandColor {
    return [UIColor colorWithWhite:1 alpha:0.42];
}

+ (UIFont *)fontForTextStyle:(UIFontTextStyle)style {
    if ([style isEqualToString:UIFontTextStyleLargeTitle] ||
        [style isEqualToString:UIFontTextStyleTitle1] ||
        [style isEqualToString:UIFontTextStyleTitle2]) {
        return [self boldFontForTextStyle:style];
    }
    return [UIFont preferredFontForTextStyle:style];
}

+ (UIFont *)boldFontForTextStyle:(UIFontTextStyle)style {
    UIFont *font = [UIFont preferredFontForTextStyle:style];
    UIFontDescriptor *descriptor = [font.fontDescriptor fontDescriptorWithSymbolicTraits:UIFontDescriptorTraitBold];
    return descriptor ? [UIFont fontWithDescriptor:descriptor size:0] : font;
}

+ (UIFont *)timeFont {
    UIFont *font = [UIFont preferredFontForTextStyle:UIFontTextStyleCaption1];
    return [UIFont monospacedDigitSystemFontOfSize:font.pointSize weight:UIFontWeightRegular];
}

+ (UIImage *)symbol:(NSString *)name pointSize:(CGFloat)pointSize {
    UIImageSymbolConfiguration *configuration =
        [UIImageSymbolConfiguration configurationWithPointSize:pointSize weight:UIImageSymbolWeightSemibold];
    return [UIImage systemImageNamed:name withConfiguration:configuration];
}

+ (UILabel *)labelForTextStyle:(UIFontTextStyle)style color:(UIColor *)color {
    UILabel *label = [UILabel new];
    label.font = [self fontForTextStyle:style];
    label.textColor = color;
    label.adjustsFontForContentSizeCategory = YES;
    return label;
}

+ (void)configureFilterButton:(UIButton *)button title:(NSString *)title selected:(BOOL)selected {
    button.selected = selected;
    UIButtonConfiguration *style = [self filterButtonConfigurationSelected:selected];
    style.title = title;
    button.configuration = style;
}

+ (UIButtonConfiguration *)filterButtonConfigurationSelected:(BOOL)selected {
    UIButtonConfiguration *configuration = selected
        ? [UIButtonConfiguration prominentGlassButtonConfiguration]
        : [UIButtonConfiguration glassButtonConfiguration];
    configuration.buttonSize = UIButtonConfigurationSizeMini;
    configuration.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    CGFloat horizontalPadding = SpotifySpaceMedium + SpotifySpaceSmall;
    configuration.contentInsets = NSDirectionalEdgeInsetsMake(
        SpotifySpaceSmall, horizontalPadding, SpotifySpaceSmall, horizontalPadding);
    if (selected) configuration.baseBackgroundColor = SpotifyTheme.accentColor;
    configuration.baseForegroundColor = selected ? SpotifyTheme.onAccentColor : SpotifyTheme.textColor;
    configuration.titleTextAttributesTransformer = ^NSDictionary *(NSDictionary *attributes) {
        NSMutableDictionary *styled = attributes.mutableCopy;
        styled[NSFontAttributeName] = [SpotifyTheme fontForTextStyle:UIFontTextStyleFootnote];
        return styled;
    };
    return configuration;
}

@end
