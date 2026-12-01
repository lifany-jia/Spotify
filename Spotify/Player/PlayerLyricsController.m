#import "PlayerLyricsController.h"
#import "PlaybackService.h"
#import "PlayerProgressControl.h"
#import "../Theme/SpotifyTheme.h"

// Draw only the active line by glyph so the highlight follows wrapped text.
@interface SingingLyricLabel : UILabel
@property (nonatomic) CGFloat fraction;
@property (nonatomic) BOOL singing;
@end

@implementation SingingLyricLabel {
    NSTextStorage *_storage;
    NSLayoutManager *_layout;
    NSTextContainer *_container;
}
- (void)setSinging:(BOOL)singing {
    _singing = singing;
    _storage = nil;
    [self setNeedsDisplay];
}
- (void)setFraction:(CGFloat)fraction {
    if (_fraction == fraction) return;
    _fraction = fraction;
    [self setNeedsDisplay];
}
- (void)drawTextInRect:(CGRect)rect {
    if (!self.singing) {
        [super drawTextInRect:rect];
        return;
    }
    if (!_storage) {
        _storage = [[NSTextStorage alloc] initWithString:self.text ?: @"" attributes:@{
            NSFontAttributeName:self.font, NSForegroundColorAttributeName:SpotifyTheme.textColor
        }];
        _layout = [NSLayoutManager new];
        _container = [[NSTextContainer alloc] initWithSize:CGSizeZero];
        _container.lineFragmentPadding = 0;
        [_layout addTextContainer:_container];
        [_storage addLayoutManager:_layout];
    }
    _container.size = CGSizeMake(rect.size.width, CGFLOAT_MAX);
    NSRange glyphs = [_layout glyphRangeForTextContainer:_container];
    if (!glyphs.length) return;
    CGFloat character = self.fraction * _storage.length;
    NSUInteger boundary = MIN((NSUInteger)character, _storage.length);
    NSUInteger active = boundary < _storage.length ? [_layout glyphIndexForCharacterAtIndex:boundary] : glyphs.length;
    CGFloat front = glyphs.length;
    if (active < glyphs.length) {
        NSRange span = [_layout characterRangeForGlyphRange:NSMakeRange(active, 1) actualGlyphRange:NULL];
        front = active + MIN(1, MAX(0, (character - span.location) / MAX(1, span.length)));
    }
    CGFloat baseline = MAX(0, (rect.size.height - [_layout usedRectForTextContainer:_container].size.height) / 2);
    CGContextRef context = UIGraphicsGetCurrentContext();
    BOOL motion = !UIAccessibilityIsReduceMotionEnabled();
    for (NSUInteger i = 0; i < glyphs.length; i++) {
        NSRange glyph = NSMakeRange(i, 1);
        CGFloat distance = MIN(1, fabs(i + 0.5 - front) / 1.8);
        CGFloat lift = motion && front > 0 && front < glyphs.length ? (1 + cos(distance * M_PI)) * SpotifySpaceSmall * 0.48 : 0;
        CGPoint origin = CGPointMake(0, baseline - lift);
        CGContextSaveGState(context);
        CGContextSetAlpha(context, i < active ? 1 : 0.36);
        [_layout drawGlyphsForGlyphRange:glyph atPoint:origin];
        CGContextRestoreGState(context);
        if (i == active && front > active) {
            CGRect ink = [_layout boundingRectForGlyphRange:glyph inTextContainer:_container];
            ink.origin.y += origin.y;
            ink.size.width *= front - active;
            CGContextSaveGState(context);
            CGContextClipToRect(context, ink);
            [_layout drawGlyphsForGlyphRange:glyph atPoint:origin];
            CGContextRestoreGState(context);
        }
    }
}
@end

@interface PlayerLyricsController () <UIScrollViewDelegate>
@property (nonatomic, strong) UILabel *lyricSong;
@property (nonatomic, strong) UILabel *lyricArtist;
@property (nonatomic, strong) UIScrollView *lyricWindow;
@property (nonatomic, strong) UIStackView *lines;
@property (nonatomic, strong) NSArray<NSString *> *displayedLines;
@property (nonatomic) NSInteger activeLine;
@property (nonatomic, strong) NSArray<CAGradientLayer *> *halos;
@property (nonatomic) double phase;
@property (nonatomic) CGFloat energy;
@property (nonatomic) CFTimeInterval lastFrame;
@property (nonatomic, strong) CAGradientLayer *fade;
@property (nonatomic, strong) UIView *viewport;
@property (nonatomic, strong) UIStackView *header;
@property (nonatomic, strong) UIStackView *transport;
@property (nonatomic, strong) NSLayoutConstraint *fullProgressWidth;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, strong) PlayerProgressControl *progress;
@property (nonatomic, strong) CADisplayLink *clock;
@property (nonatomic) BOOL browsing;
@property (nonatomic) BOOL compact;
@property (nonatomic, strong) UIStackView *times;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@end

@implementation PlayerLyricsController {
    CGFloat _haloSeeds[3];
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = UIColor.blackColor;
    NSMutableArray *halos = [NSMutableArray array];
    for (NSUInteger i = 0; i < 3; i++) {
        _haloSeeds[i] = arc4random_uniform(10000) / 10000.0;
        CAGradientLayer *halo = [CAGradientLayer layer];
        halo.type = kCAGradientLayerRadial;
        halo.startPoint = CGPointMake(0.5, 0.5);
        halo.endPoint = CGPointMake(1, 1);
        halo.locations = @[@0, @0.22, @0.48, @0.76, @1];
        for (NSUInteger j = 0; j < 12; j++) {
            CAGradientLayer *mote = [CAGradientLayer layer];
            mote.type = kCAGradientLayerRadial;
            mote.startPoint = halo.startPoint;
            mote.endPoint = halo.endPoint;
            mote.locations = @[@0, @0.12, @0.32, @0.62, @1];
            CGFloat diameter = SpotifySpaceSmall * (1.25 + 0.30 * ((i + j) % 4));
            mote.bounds = CGRectMake(0, 0, diameter, diameter * 0.76);
            [halo addSublayer:mote];
        }
        [self.view.layer addSublayer:halo];
        [halos addObject:halo];
    }
    self.halos = halos;
    self.lyricSong = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle1 color:SpotifyTheme.textColor];
    self.lyricSong.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle1];
    self.lyricArtist = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    self.lyricWindow = [UIScrollView new];
    self.lines = [UIStackView new];
    self.lines.axis = UILayoutConstraintAxisVertical;
    self.lines.spacing = 2 * SpotifySpaceXLarge;
    self.lyricWindow.showsVerticalScrollIndicator = NO;
    self.lines.translatesAutoresizingMaskIntoConstraints = NO;
    [self.lyricWindow addSubview:self.lines];
    UILayoutGuide *lyricContent = self.lyricWindow.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [self.lines.topAnchor constraintEqualToAnchor:lyricContent.topAnchor],
        [self.lines.bottomAnchor constraintEqualToAnchor:lyricContent.bottomAnchor],
        [self.lines.leadingAnchor constraintEqualToAnchor:lyricContent.leadingAnchor],
        [self.lines.trailingAnchor constraintEqualToAnchor:lyricContent.trailingAnchor],
        [self.lines.widthAnchor constraintEqualToAnchor:self.lyricWindow.frameLayoutGuide.widthAnchor],
    ]];
    UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handleBackEdge:)];
    edge.edges = UIRectEdgeLeft;
    [self.view addGestureRecognizer:edge];
    [self.lyricWindow.panGestureRecognizer requireGestureRecognizerToFail:edge];
    self.lyricWindow.delegate = self;
    self.lyricWindow.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.viewport = [UIView new];
    self.lyricWindow.frame = self.viewport.bounds;
    self.lyricWindow.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.viewport addSubview:self.lyricWindow];
    self.fade = [CAGradientLayer layer];
    CGColorRef ink = SpotifyTheme.textColor.CGColor;
    CGColorRef clear = UIColor.clearColor.CGColor;
    self.fade.colors = @[(__bridge id)clear, (__bridge id)ink, (__bridge id)ink, (__bridge id)clear];
    self.fade.locations = @[@0, @0.15, @0.8, @1];
    self.viewport.layer.mask = self.fade;
    self.header = [[UIStackView alloc] initWithArrangedSubviews:@[self.lyricSong, self.lyricArtist]];
    self.header.axis = UILayoutConstraintAxisVertical;
    self.header.spacing = SpotifySpaceSmall;
    self.progress = [PlayerProgressControl new];
    self.progress.opaque = NO;
    self.progress.waveform = YES;
    [edge requireGestureRecognizerToFail:self.progress.scrubPan];
    self.coverColor = _coverColor;
    self.progress.isAccessibilityElement = YES;
    self.progress.accessibilityLabel = @"播放进度";
    self.progress.accessibilityTraits = UIAccessibilityTraitAdjustable;
    [self.progress addTarget:self action:@selector(seek) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventPrimaryActionTriggered];
    self.playButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playButton.tintColor = SpotifyTheme.backgroundColor;
    self.playButton.backgroundColor = SpotifyTheme.textColor;
    self.playButton.layer.cornerRadius = SpotifyTouchSize / 2;
    [self.playButton.widthAnchor constraintEqualToConstant:SpotifyTouchSize].active = YES;
    [self.playButton.heightAnchor constraintEqualToAnchor:self.playButton.widthAnchor].active = YES;
    [self.playButton addTarget:self action:@selector(togglePlayback) forControlEvents:UIControlEventTouchUpInside];
    self.elapsedLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
    self.remainingLabel = [SpotifyTheme labelForTextStyle:UIFontTextStyleCaption1 color:SpotifyTheme.secondaryTextColor];
    self.elapsedLabel.font = self.remainingLabel.font = SpotifyTheme.timeFont;
    self.times = [[UIStackView alloc] initWithArrangedSubviews:@[self.elapsedLabel, [UIView new], self.remainingLabel]];
    self.times.layoutMarginsRelativeArrangement = YES;
    self.times.layoutMargins = UIEdgeInsetsMake(0, SpotifySpaceSmall, 0, SpotifySpaceSmall);
    UIStackView *timeline = [[UIStackView alloc] initWithArrangedSubviews:@[self.progress, self.times]];
    timeline.axis = UILayoutConstraintAxisVertical;
    [self.progress addTarget:self action:@selector(updateTimes) forControlEvents:UIControlEventValueChanged];
    UIStackView *transport = [[UIStackView alloc] initWithArrangedSubviews:@[timeline, self.playButton]];
    self.transport = transport;
    transport.axis = UILayoutConstraintAxisVertical;
    transport.alignment = UIStackViewAlignmentCenter;
    transport.spacing = SpotifySpaceLarge;
    self.fullProgressWidth = [timeline.widthAnchor constraintEqualToAnchor:transport.widthAnchor];
    self.fullProgressWidth.active = YES;
    UIStackView *lyricsCard = [[UIStackView alloc] initWithArrangedSubviews:@[self.header, self.viewport, transport]];
    lyricsCard.axis = UILayoutConstraintAxisVertical;
    lyricsCard.spacing = SpotifySpaceLarge;
    UIButton *back = [UIButton buttonWithType:UIButtonTypeSystem];
    back.tintColor = SpotifyTheme.textColor;
    back.accessibilityLabel = @"收起歌词";
    [back setImage:[UIImage systemImageNamed:@"chevron.down"] forState:UIControlStateNormal];
    [back addTarget:self action:@selector(close) forControlEvents:UIControlEventTouchUpInside];
    for (UIView *view in @[back, lyricsCard]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:view];
    }
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [back.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [back.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:SpotifySpaceLarge],
        [back.widthAnchor constraintEqualToConstant:SpotifyTouchSize],
        [back.heightAnchor constraintEqualToAnchor:back.widthAnchor],
        [lyricsCard.topAnchor constraintEqualToAnchor:back.bottomAnchor],
        [lyricsCard.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:SpotifySpaceXLarge],
        [lyricsCard.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-SpotifySpaceXLarge],
        [lyricsCard.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
    ]];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(update:) name:PlaybackServiceDidChangeNotification object:PlaybackService.sharedService];
}
- (void)viewIsAppearing:(BOOL)animated {
    [super viewIsAppearing:animated];
    self.clock = [CADisplayLink displayLinkWithTarget:self selector:@selector(updateWave)];
    self.clock.preferredFramesPerSecond = 30;
    [self.clock addToRunLoop:NSRunLoop.mainRunLoop forMode:NSRunLoopCommonModes];
    [self update:nil];
    self.progress.alpha = UIAccessibilityIsReduceMotionEnabled() ? 1 : 0;
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self update:nil];
    [self.progress revealWaveformFromCurrentProgress];
    self.progress.alpha = 1;
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.clock invalidate];
    self.clock = nil;
    [NSObject cancelPreviousPerformRequestsWithTarget:self];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    [self positionHalos];
    self.fade.frame = self.viewport.bounds;
    CGFloat height = self.lyricWindow.bounds.size.height;
    UIEdgeInsets inset = UIEdgeInsetsMake(height * 0.4, 0, height * 0.6, 0);
    if (!UIEdgeInsetsEqualToEdgeInsets(self.lyricWindow.contentInset, inset)) self.lyricWindow.contentInset = inset;
    [self styleVisibleLines];
}
- (void)update:(NSNotification *)note {
    PlaybackService *service = PlaybackService.sharedService;
    self.lyricSong.text = service.title;
    self.lyricArtist.text = service.artist;
    self.progress.maximumValue = service.duration;
    self.progress.enabled = service.duration > 0;
    if (!self.progress.isScrubbing) self.progress.value = service.elapsed;
    [self updateTimes];
    self.playButton.accessibilityLabel = service.isPlaying ? @"暂停" : @"播放";
    [self.playButton setImage:[UIImage systemImageNamed:service.isPlaying ? @"pause.fill" : @"play.fill"] forState:UIControlStateNormal];
    [self renderLyrics:service];
    self.clock.paused = UIAccessibilityIsReduceMotionEnabled();
    [self updateWave];
}
- (void)updateTimes {
    self.elapsedLabel.text = [PlaybackService displayTime:self.progress.value];
    self.remainingLabel.text = self.progress.enabled ? [@"−" stringByAppendingString:
        [PlaybackService displayTime:MAX(0, self.progress.maximumValue - self.progress.value)]] : @"--:--";
}
- (void)handleBackEdge:(UIScreenEdgePanGestureRecognizer *)edge {
    if (edge.state != UIGestureRecognizerStateEnded) return;
    CGFloat distance = [edge translationInView:self.view].x;
    if (distance >= SpotifyTouchSize || (distance > SpotifySpaceMedium && [edge velocityInView:self.view].x > 650)) [self close];
}
- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }
- (BOOL)accessibilityPerformEscape { [self close]; return YES; }
- (void)renderLyrics:(PlaybackService *)service {
    NSArray *lines = service.lyricLines;
    if (!lines.count) lines = @[@"暂无歌词"];
    BOOL changed = ![lines isEqual:self.displayedLines];
    NSInteger index = [service lyricIndexAtTime:service.elapsed];
    if (index < 0 && [service timeForLyricAtIndex:0]) index = 0;
    if (!changed && index == self.activeLine) return;
    if (changed) {
        [NSObject cancelPreviousPerformRequestsWithTarget:self];
        self.browsing = NO;
        [self setCompactLayout:NO];
        for (UIView *view in self.lines.arrangedSubviews) [view removeFromSuperview];
        for (NSString *text in lines) {
            SingingLyricLabel *line = [SingingLyricLabel new];
            line.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleTitle1];
            line.textColor = SpotifyTheme.secondaryTextColor;
            line.tag = self.lines.arrangedSubviews.count;
            if ([service timeForLyricAtIndex:line.tag]) {
                line.userInteractionEnabled = YES;
                [line addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapLine:)]];
            }
            line.alpha = 0.43;
            line.numberOfLines = 0;
            line.text = text;
            [self.lines addArrangedSubview:line];
        }
        self.displayedLines = lines;
        [self.lyricWindow setContentOffset:CGPointZero animated:NO];
    } else if (self.activeLine >= 0) {
        SingingLyricLabel *previous = self.lines.arrangedSubviews[self.activeLine];
        previous.singing = NO;
        previous.textColor = SpotifyTheme.secondaryTextColor;
        previous.font = [SpotifyTheme fontForTextStyle:UIFontTextStyleTitle1];
        previous.alpha = 0.43;
    }
    self.activeLine = index;

    if (index >= 0) {
        SingingLyricLabel *line = self.lines.arrangedSubviews[index];
        line.singing = YES;
        line.textColor = SpotifyTheme.textColor;
        line.alpha = 1;
        line.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle1];
        if (!self.browsing) [self centerActiveLine:!changed];
        [self styleVisibleLines];
    }
}

- (void)centerActiveLine:(BOOL)animated {
    if (self.activeLine < 0 || self.activeLine >= (NSInteger)self.lines.arrangedSubviews.count) return;
    [self.view layoutIfNeeded];
    UILabel *line = self.lines.arrangedSubviews[self.activeLine];
    CGFloat y = line.center.y - self.lyricWindow.bounds.size.height * 0.4;
    y = MAX(-self.lyricWindow.contentInset.top, y);
    [self.lyricWindow setContentOffset:CGPointMake(0, y) animated:animated && !UIAccessibilityIsReduceMotionEnabled()];
}
- (void)scrollViewDidScroll:(UIScrollView *)scrollView { [self styleVisibleLines]; }

- (void)styleVisibleLines {
    CGFloat height = self.lyricWindow.bounds.size.height;
    if (height <= 0) return;
    CGFloat focus = self.lyricWindow.contentOffset.y + height * 0.4;
    for (UILabel *line in self.lines.arrangedSubviews) {
        CGFloat delta = line.center.y - focus;
        CGFloat distance = MIN(1, fabs(delta) / (height * (delta < 0 ? 0.4 : 0.6)));
        CGFloat scale = 1 - 0.32 * distance;
        // Keep the leading edge aligned while the apparent font size changes.
        CGFloat shift = -line.bounds.size.width * (1 - scale) / 2;
        line.transform = CGAffineTransformMake(scale, 0, 0, scale, shift, 0);
        line.alpha = (line.tag == self.activeLine ? 1 : 0.77) * (1 - 0.72 * distance);
    }
}
- (void)setCoverColor:(UIColor *)coverColor {
    _coverColor = coverColor;
    UIColor *ink = [SpotifyTheme lyricAccentForPlayerColor:coverColor];
    self.progress.tintColor = ink;
    [self.progress setNeedsDisplay];
    NSArray *glow = @[(id)ink.CGColor, (id)[ink colorWithAlphaComponent:0.78].CGColor,
                      (id)[ink colorWithAlphaComponent:0.33].CGColor,
                      (id)[ink colorWithAlphaComponent:0.075].CGColor,
                      (id)[ink colorWithAlphaComponent:0].CGColor];
    // The broad wash stays translucent while dust keeps the full artwork hue.
    NSArray *wash = @[(id)[ink colorWithAlphaComponent:0.17].CGColor,
                      (id)[ink colorWithAlphaComponent:0.13].CGColor,
                      (id)[ink colorWithAlphaComponent:0.065].CGColor,
                      (id)[ink colorWithAlphaComponent:0.018].CGColor,
                      (id)[ink colorWithAlphaComponent:0].CGColor];
    for (CAGradientLayer *halo in self.halos) {
        halo.colors = wash;
        for (CAGradientLayer *mote in halo.sublayers) mote.colors = glow;
    }
}
- (void)positionHalos {
    CGSize size = self.view.bounds.size;
    [CATransaction begin];
    [CATransaction setDisableActions:YES];
    static const CGPoint centers[] = {{0.07, 0.07}, {1.01, 0.47}, {0.03, 0.89}};
    static const CGFloat widths[] = {0.98, 1.10, 0.85};
    CGFloat shortSide = MIN(size.width, size.height);
    for (NSUInteger i = 0; i < self.halos.count; i++) {
        CALayer *halo = self.halos[i];
        CGFloat seed = _haloSeeds[i];
        CGFloat phase = self.phase * (1.5 + seed) + 2 * M_PI * seed;
        CGFloat scale = 1 + 0.14 * sin(phase) + 0.06 * sin(1.63 * phase + i);
        CGFloat breath = UIAccessibilityIsReduceMotionEnabled() ? 0 : self.energy;
        scale += 0.12 * breath;
        CGFloat width = shortSide * widths[i] * scale;
        halo.bounds = CGRectMake(0, 0, width, width * (0.72 + i * 0.12));
        halo.position = CGPointMake(size.width * centers[i].x + shortSide * 0.095 * (sin(phase * 0.81) + 0.4 * sin(phase * 1.31)),
                                    size.height * centers[i].y + shortSide * 0.085 * cos(phase * 1.13 + i));
        halo.opacity = 0.76 + 0.07 * cos(phase) + 0.16 * self.energy;
        NSUInteger j = 0;
        for (CALayer *mote in halo.sublayers) {
            CGFloat angle = phase * (0.32 + 0.06 * j) + 2.40 * j;
            CGFloat radius = 0.10 + 0.025 * j;
            mote.position = CGPointMake(width * (0.5 + radius * cos(angle)),
                                       halo.bounds.size.height * (0.5 + radius * sin(angle * 1.12)));
            mote.opacity = 0.82 + 0.17 * sin(angle + j);
            j++;
        }
    }
    [CATransaction commit];
}
- (void)updateWave {
    CFTimeInterval now = CACurrentMediaTime();
    double dt = MIN(0.1, now - self.lastFrame);
    if (dt >= 1.0/60 || self.clock.paused) {
        self.lastFrame = now;
        float level = PlaybackService.sharedService.audioLevel;
        self.energy += (level - self.energy) * (1 - exp(-2 * dt));
        if (!UIAccessibilityIsReduceMotionEnabled()) self.phase += dt * (0.16 + 0.12 * self.energy);
        [self positionHalos];
        [self.progress displayWaveform:PlaybackService.sharedService.lyricWaveform];
    }
    if (self.activeLine < 0 || self.activeLine >= (NSInteger)self.lines.arrangedSubviews.count) return;
    SingingLyricLabel *line = self.lines.arrangedSubviews[self.activeLine];
    PlaybackService *service = PlaybackService.sharedService;
    line.fraction = [service sungTextFractionAtIndex:self.activeLine time:service.elapsed];
}
- (void)setCompactLayout:(BOOL)compact {
    if (self.compact == compact) return;
    [self.view layoutIfNeeded];
    self.compact = compact;
    NSTimeInterval duration = UIAccessibilityIsReduceMotionEnabled() ? 0 : 0.32;
    [UIView animateWithDuration:duration delay:0 options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseInOut animations:^{
        self.times.hidden = compact;
        if (compact) self.fullProgressWidth.active = NO;
        self.transport.axis = compact ? UILayoutConstraintAxisHorizontal : UILayoutConstraintAxisVertical;
        if (!compact) self.fullProgressWidth.active = YES;
        self.header.axis = compact ? UILayoutConstraintAxisHorizontal : UILayoutConstraintAxisVertical;
        self.header.alignment = compact ? UIStackViewAlignmentFirstBaseline : UIStackViewAlignmentFill;
        self.lyricSong.font = [SpotifyTheme boldFontForTextStyle:compact ? UIFontTextStyleHeadline : UIFontTextStyleTitle1];
        self.lyricArtist.font = [SpotifyTheme fontForTextStyle:compact ? UIFontTextStyleCaption1 : UIFontTextStyleBody];
        [self.view layoutIfNeeded];
    } completion:nil];
}
- (void)scrollViewWillBeginDragging:(UIScrollView *)scrollView {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(resumeFollowing) object:nil];
    self.browsing = YES;
    [self setCompactLayout:YES];
}
- (void)scrollViewDidEndDragging:(UIScrollView *)scrollView willDecelerate:(BOOL)decelerate {
    if (!decelerate) [self scheduleFollowing];
}
- (void)scrollViewDidEndDecelerating:(UIScrollView *)scrollView { [self scheduleFollowing]; }
- (void)scheduleFollowing {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(resumeFollowing) object:nil];
    [self performSelector:@selector(resumeFollowing) withObject:nil afterDelay:1.2];
}
- (void)resumeFollowing {
    if (self.lyricWindow.isTracking || self.lyricWindow.isDecelerating) { [self scheduleFollowing]; return; }
    self.browsing = NO;
    [self setCompactLayout:NO];
    [self centerActiveLine:YES];
}
- (void)tapLine:(UITapGestureRecognizer *)tap {
    [NSObject cancelPreviousPerformRequestsWithTarget:self selector:@selector(resumeFollowing) object:nil];
    self.browsing = NO;
    [self setCompactLayout:NO];
    [PlaybackService.sharedService playFromLyricAtIndex:tap.view.tag];
    if (tap.view.tag == self.activeLine) [self centerActiveLine:YES];
}
- (void)togglePlayback { [PlaybackService.sharedService togglePlayback]; }
- (void)seek {
    self.browsing = NO;
    [self setCompactLayout:NO];
    [PlaybackService.sharedService seekToTime:self.progress.value];
    [self centerActiveLine:NO];
}
@end
