#import "PlayerProgressControl.h"
#import "PlaybackService.h"
#import "../Theme/SpotifyTheme.h"

@implementation PlayerProgressControl {
    LyricWaveform _displayed;
    CFTimeInterval _launchTime[LyricWaveformCount];
    CGFloat _launchStrength[LyricWaveformCount];
    CGFloat _revealOrigin;
    CFTimeInterval _revealStart;
}
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _scrubPan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handleScrub:)];
        [self addGestureRecognizer:_scrubPan];
    }
    return self;
}
- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gesture {
    if (gesture == self.scrubPan) {
        CGPoint velocity = [self.scrubPan velocityInView:self];
        return self.enabled && fabs(velocity.x) >= fabs(velocity.y);
    }
    return [super gestureRecognizerShouldBegin:gesture];
}
- (BOOL)isScrubbing {
    return self.isTracking || self.scrubPan.state == UIGestureRecognizerStateBegan ||
        self.scrubPan.state == UIGestureRecognizerStateChanged;
}
- (void)handleScrub:(UIPanGestureRecognizer *)pan {
    if (pan.state == UIGestureRecognizerStateCancelled || pan.state == UIGestureRecognizerStateFailed) return;
    [self updatePositionAtX:[pan locationInView:self].x];
    if (pan.state == UIGestureRecognizerStateEnded) {
        [self sendActionsForControlEvents:UIControlEventPrimaryActionTriggered];
    }
}
- (void)revealWaveformFromCurrentProgress {
    _revealOrigin = self.maximumValue > 0 ? self.value / self.maximumValue : 0;
    _revealStart = UIAccessibilityIsReduceMotionEnabled() ? 0 : CACurrentMediaTime();
    [self setNeedsDisplay];
}
- (void)displayWaveform:(LyricWaveform)waveform {
    CFTimeInterval now = CACurrentMediaTime();
    for (NSUInteger i = 0; i < LyricWaveformCount; i++) {
        CGFloat rise = waveform.bars[i] - _displayed.bars[i];
        if (rise > 0.035 && now - _launchTime[i] >= 0.32) {
            _launchStrength[i] = sqrt(MIN(1, 2.5 * rise));
            _launchTime[i] = now;
        }
        // Catch the attack immediately and leave a short release between frames.
        _displayed.bars[i] = MAX(waveform.bars[i], _displayed.bars[i] * 0.69f);
    }
    [self setNeedsDisplay];
}
- (CGSize)intrinsicContentSize { return CGSizeMake(UIViewNoIntrinsicMetric, SpotifyTouchSize); }
- (void)setValue:(double)value {
    _value = MAX(0, MIN(value, self.maximumValue));
    self.accessibilityValue = [PlaybackService displayTime:_value];
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    CGFloat radius = SpotifySpaceSmall;
    CGFloat width = MAX(0, CGRectGetWidth(self.bounds) - 2 * radius);
    CGFloat progress = self.maximumValue > 0 ? width * self.value / self.maximumValue : 0;
    CGFloat y = CGRectGetHeight(self.bounds) - SpotifySpaceMedium;
    if (self.waveform) {
        NSInteger bars = MAX(1, MIN(64, floor(width / SpotifySpaceSmall)));
        CGFloat spacing = width / bars;
        CGFloat reveal = 1;
        if (_revealStart > 0) {
            CGFloat t = MIN(1, (CACurrentMediaTime() - _revealStart) / 0.95);
            if (t >= 1 || self.isScrubbing || UIAccessibilityIsReduceMotionEnabled()) {
                _revealStart = 0;
            } else {
                CGFloat phase = t - 0.28 * t * (1 - t) * (1 - t);
                reveal = 0.5 - 0.5 * cos(M_PI * phase);
            }
        }
        CGFloat reach = MAX(3 * spacing, width * 0.14);
        CGFloat baseline = CGRectGetHeight(self.bounds) - SpotifySpaceSmall;
        UIColor *unplayedColor = [self.tintColor colorWithAlphaComponent:0.4];
        CFTimeInterval now = CACurrentMediaTime();
        BOOL showSparks = !UIAccessibilityIsReduceMotionEnabled();
        CGContextRef context = UIGraphicsGetCurrentContext();
        for (NSInteger i = 0; i < bars; i++) {
            CGFloat x = radius + (i + 0.5) * width / bars;
            CGFloat lift = 1;
            if (reveal < 1) {
                CGFloat origin = radius + width * _revealOrigin;
                CGFloat side = x < origin ? origin - radius : radius + width - origin;
                CGFloat feather = MAX(1, 2 * spacing);
                CGFloat front = spacing + reveal * (side + feather);
                lift = MIN(1, MAX(0, (front - fabs(x - origin)) / feather));
                if (lift <= 0) continue;
            }
            BOOL played = x <= radius + progress;
            CGFloat distance = fabs(x - radius - progress);
            CGFloat proximity = MAX(0, 1 - distance / MAX(1, reach));
            CGFloat focus = proximity * proximity * (3 - 2 * proximity);
            CGFloat envelope = played ? 0.76 + 0.24 * focus : 0.30 + 0.70 * focus;
            NSUInteger window = i * LyricWaveformCount / bars;
            CGFloat amplitude = _displayed.bars[window];
            // Give ordinary beats more lift at the playhead while preserving peak headroom.
            amplitude += 0.48 * focus * focus * amplitude * (1 - amplitude);
            CGFloat height = SpotifyProgressHeight + SpotifySpaceMedium * 4 * amplitude * envelope;
            [(played ? self.tintColor : unplayedColor) setFill];
            CGFloat top = baseline - height * lift;
            UIRectFill(CGRectMake(x - 1, top, 2, height * lift));
            if (!showSparks) continue;
            for (NSUInteger j = 0; j < 2; j++) {
                CGFloat t = MIN(1, (now - _launchTime[window]) / (0.24 + 0.08 * j));
                CGFloat arc = 4 * t * (1 - t) * _launchStrength[window] * lift;
                CGFloat spread = (j ? 1 : -1) * spacing * (0.10 + 0.24 * arc);
                CGFloat diameter = SpotifySpaceSmall * (j ? 0.34 : 0.46) * lift;
                CGFloat headroom = MAX(0, top - diameter);
                CGFloat jump = MIN(headroom, SpotifySpaceMedium * (2 + j) * envelope);
                CGFloat y = headroom - jump * arc;
                CGContextFillEllipseInRect(context, CGRectMake(x + spread - diameter / 2, y, diameter, diameter));
            }
        }
        return;
    }
    CGRect track = CGRectMake(radius, y - SpotifyProgressHeight / 2, width, SpotifyProgressHeight);
    [SpotifyTheme.progressTrackColor setFill];
    UIRectFill(track);
    [SpotifyTheme.textColor setFill];
    track.size.width = progress;
    UIRectFill(track);
    [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(progress, y - radius, 2 * radius, 2 * radius)] fill];
}
- (void)updatePositionAtX:(CGFloat)x {
    CGFloat width = MAX(1, self.bounds.size.width - 2 * SpotifySpaceSmall);
    self.value = (x - SpotifySpaceSmall) / width * self.maximumValue;
    [self sendActionsForControlEvents:UIControlEventValueChanged];
}
- (BOOL)beginTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event { [self updatePositionAtX:[touch locationInView:self].x]; return YES; }
- (BOOL)continueTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event { [self updatePositionAtX:[touch locationInView:self].x]; return YES; }
- (void)endTrackingWithTouch:(UITouch *)touch withEvent:(UIEvent *)event {
    if (touch) [self updatePositionAtX:[touch locationInView:self].x];
    [super endTrackingWithTouch:touch withEvent:event];
}
- (void)accessibilityIncrement { self.value += 5; [self sendActionsForControlEvents:UIControlEventTouchUpInside]; }
- (void)accessibilityDecrement { self.value -= 5; [self sendActionsForControlEvents:UIControlEventTouchUpInside]; }
@end

