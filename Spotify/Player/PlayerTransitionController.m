#import "PlayerTransitionController.h"
#import "MiniPlayerView.h"
#import "PlayerProgressControl.h"
#import "NowPlayingViewController.h"
#import "PlayerArtworkView.h"
#import "../Theme/SpotifyTheme.h"
#import <math.h>

static const CGFloat GestureTravelRatio = 0.55;
static const CGFloat CompletionThreshold = 0.43;
static const CGFloat FlickThreshold = 850;
static const CGFloat MinimumFlickProgress = 0.14;
static const NSTimeInterval TransitionDuration = 0.36;

@interface PlayerTransitionController () <UIGestureRecognizerDelegate>

@property (nonatomic, weak) UIViewController *container;
@property (nonatomic, strong) MiniPlayerView *miniPlayer;
@property (nonatomic, strong) NowPlayingViewController *player;
@property (nonatomic, strong) UIPanGestureRecognizer *openPan;
@property (nonatomic, strong) PlayerArtworkView *flyingArtwork;
@property (nonatomic) CGRect miniArtworkFrame;
@property (nonatomic) CGRect fullArtworkFrame;
@property (nonatomic) BOOL playerVisible;
@property (nonatomic) BOOL transitioning;

@end

@implementation PlayerTransitionController

- (instancetype)initWithContainer:(UIViewController *)container miniPlayer:(MiniPlayerView *)miniPlayer {
    self = [super init];
    if (self) {
        _container = container;
        _miniPlayer = miniPlayer;
        __weak typeof(self) weakSelf = self;
        miniPlayer.openPlayer = ^{ [weakSelf animatePlayerOpen:YES]; };
        _openPan = [self addPlayerPanToView:miniPlayer];
    }
    return self;
}

- (void)embedPlayerInContainer:(UIViewController *)container {
    [container addChildViewController:self.player];
    UIView *content = self.player.view;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [container.view addSubview:content];
    [NSLayoutConstraint activateConstraints:@[
        [content.topAnchor constraintEqualToAnchor:container.view.topAnchor],
        [content.bottomAnchor constraintEqualToAnchor:container.view.bottomAnchor],
        [content.leadingAnchor constraintEqualToAnchor:container.view.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:container.view.trailingAnchor],
    ]];
    [self.player didMoveToParentViewController:container];
}

- (UIPanGestureRecognizer *)addPlayerPanToView:(UIView *)view {
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
    pan.delegate = self;
    [view addGestureRecognizer:pan];
    return pan;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gestureRecognizer shouldReceiveTouch:(UITouch *)touch {
    // Keep a drag on the scrubber in the player.
    for (UIView *view = touch.view; view; view = view.superview) {
        if ([view isKindOfClass:PlayerProgressControl.class]) return NO;
    }
    return YES;
}

- (BOOL)gestureRecognizerShouldBegin:(UIPanGestureRecognizer *)pan {
    if (self.transitioning) return NO;
    CGPoint velocity = [pan velocityInView:self.container.view];
    if ([pan isKindOfClass:UIScreenEdgePanGestureRecognizer.class]) {
        return self.playerVisible && velocity.x > fabs(velocity.y);
    }
    BOOL opening = pan == self.openPan;
    if (!opening && self.player.scrollView.contentOffset.y > 0) return NO;
    BOOL correctDirection = opening ? velocity.y < 0 : velocity.y > 0;
    return opening != self.playerVisible && correctDirection && fabs(velocity.y) > fabs(velocity.x);
}

- (void)handlePan:(UIPanGestureRecognizer *)pan {
    BOOL opening = pan == self.openPan;
    CGFloat direction = opening ? -1 : 1;
    BOOL edge = [pan isKindOfClass:UIScreenEdgePanGestureRecognizer.class];
    CGSize size = self.container.view.bounds.size;
    CGFloat travel = (edge ? size.width : size.height) * GestureTravelRatio;
    CGPoint translation = [pan translationInView:self.container.view];
    CGFloat distance = edge ? translation.x : direction * translation.y;
    CGFloat progress = MIN(MAX(distance / travel, 0), 1);
    switch (pan.state) {
        case UIGestureRecognizerStateBegan:
            [self beginPlayerTransition];
            [self applyOpenness:opening ? progress : 1 - progress];
            break;
        case UIGestureRecognizerStateChanged:
            [self applyOpenness:opening ? progress : 1 - progress];
            break;
        case UIGestureRecognizerStateEnded: {
            CGPoint velocity = [pan velocityInView:self.container.view];
            CGFloat speed = edge ? velocity.x : direction * velocity.y;
            BOOL finish = progress >= CompletionThreshold ||
                (progress >= MinimumFlickProgress && speed > FlickThreshold);
            [self settlePlayerOpen:finish ? opening : !opening];
            break;
        }
        case UIGestureRecognizerStateCancelled:
        case UIGestureRecognizerStateFailed:
            [self settlePlayerOpen:self.playerVisible];
            break;
        default:
            break;
    }
}

- (void)animatePlayerOpen:(BOOL)open {
    if (self.transitioning || self.playerVisible == open) return;
    [self beginPlayerTransition];
    [self settlePlayerOpen:open];
}

- (void)beginPlayerTransition {
    UIViewController *container = self.container;
    if (!container) return;
    self.transitioning = YES;
    if (!self.player) {
        self.player = [NowPlayingViewController new];
        __weak typeof(self) weakSelf = self;
        self.player.closePlayer = ^{ [weakSelf animatePlayerOpen:NO]; };
        [self embedPlayerInContainer:container];
        UIPanGestureRecognizer *closePan = [self addPlayerPanToView:self.player.view];
        UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePan:)];
        edge.edges = UIRectEdgeLeft;
        edge.delegate = self;
        [self.player.view addGestureRecognizer:edge];
        [closePan requireGestureRecognizerToFail:edge];
        [self.player.scrollView.panGestureRecognizer requireGestureRecognizerToFail:closePan];
        [self.player.scrollView.panGestureRecognizer requireGestureRecognizerToFail:edge];
    }

    [self.container.view layoutIfNeeded];
    [self.container.view bringSubviewToFront:self.player.view];
    self.miniArtworkFrame = [self.miniPlayer.artworkView convertRect:self.miniPlayer.artworkView.bounds toView:self.container.view];
    self.fullArtworkFrame = [self.player.artworkView convertRect:self.player.artworkView.bounds toView:self.container.view];
    self.miniPlayer.artworkView.hidden = YES;
    self.player.artworkView.hidden = YES;
    self.flyingArtwork = [[PlayerArtworkView alloc] initWithSmallArtwork:!self.playerVisible];
    self.flyingArtwork.userInteractionEnabled = NO;
    [self.container.view addSubview:self.flyingArtwork];
    [self applyOpenness:self.playerVisible ? 1 : 0];
    [self.flyingArtwork layoutIfNeeded];
}

- (void)applyOpenness:(CGFloat)openness {
    self.player.view.alpha = openness;
    CGFloat offset = UIAccessibilityIsReduceMotionEnabled() ? 0 : 4 * SpotifySpaceXLarge;
    self.player.view.transform = CGAffineTransformMakeTranslation(0, (1 - openness) * offset);

    CGRect small = self.miniArtworkFrame;
    CGRect large = self.fullArtworkFrame;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        self.flyingArtwork.alpha = 0;
    }
    self.flyingArtwork.frame = CGRectMake(
        small.origin.x + openness * (large.origin.x - small.origin.x),
        small.origin.y + openness * (large.origin.y - small.origin.y),
        small.size.width + openness * (large.size.width - small.size.width),
        small.size.height + openness * (large.size.height - small.size.height)
    );
    self.flyingArtwork.layer.cornerRadius =
        SpotifyMiniCoverRadius + openness * (SpotifyCoverRadius - SpotifyMiniCoverRadius);
    [self.flyingArtwork layoutIfNeeded];
}

- (void)settlePlayerOpen:(BOOL)open {
    if (!self.transitioning) return;
    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    NSTimeInterval duration = reduceMotion ? 0.15 : TransitionDuration;
    CGFloat damping = (open == self.playerVisible && !reduceMotion) ? 0.78 : 1;
    [UIView animateWithDuration:duration delay:0 usingSpringWithDamping:damping initialSpringVelocity:0
                        options:UIViewAnimationOptionBeginFromCurrentState
                     animations:^{
        [self applyOpenness:open ? 1 : 0];
    } completion:^(BOOL finished) {
        BOOL visibilityChanged = self.playerVisible != open;
        self.playerVisible = open;
        self.transitioning = NO;
        [self.flyingArtwork removeFromSuperview];
        self.flyingArtwork = nil;
        self.miniPlayer.artworkView.hidden = NO;
        self.player.artworkView.hidden = NO;
        if (!open) {
            [self.player willMoveToParentViewController:nil];
            [self.player.view removeFromSuperview];
            [self.player removeFromParentViewController];
            self.player = nil;
        }
        if (visibilityChanged) {
            UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification,
                                            open ? nil : self.miniPlayer);
        }
    }];
}

@end
