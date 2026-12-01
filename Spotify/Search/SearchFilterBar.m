#import "SearchFilterBar.h"
#import "../Theme/SpotifyFilterButton.h"
#import "../Theme/SpotifyTheme.h"

@interface SearchFilterBar () <UIGestureRecognizerDelegate>
@property (nonatomic, copy) NSArray<UIButton *> *filterButtons;
@end

@implementation SearchFilterBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) return nil;
    self.clipsToBounds = NO;
    self.directionalLockEnabled = YES;
    self.alwaysBounceVertical = NO;
    self.showsVerticalScrollIndicator = NO;
    self.showsHorizontalScrollIndicator = NO;
    self.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    UIStackView *row = [UIStackView new];
    row.spacing = SpotifySpaceMedium;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    NSMutableArray<UIButton *> *buttons = [NSMutableArray array];
    for (NSInteger kind = SearchKindSong; kind <= SearchKindUser; kind++) {
        UIButton *button = [[SpotifyFilterButton alloc] initWithTitle:SearchKindTitle(kind)];
        button.tag = kind;
        [button addTarget:self action:@selector(filterTapped:) forControlEvents:UIControlEventTouchUpInside];
        [row addArrangedSubview:button];
        [buttons addObject:button];
    }
    self.filterButtons = buttons;
    [self updateButtons];

    [self addSubview:row];
    UILayoutGuide *area = self.contentLayoutGuide;
    NSLayoutConstraint *filterHeight = [self.heightAnchor constraintEqualToConstant:SpotifyHomeGlassControlSize + 2 * SpotifySpaceMedium];
    filterHeight.priority = UILayoutPriorityDefaultHigh;
    [NSLayoutConstraint activateConstraints:@[
        filterHeight,
        [row.topAnchor constraintEqualToAnchor:area.topAnchor constant:SpotifySpaceMedium],
        [row.bottomAnchor constraintEqualToAnchor:area.bottomAnchor constant:-SpotifySpaceMedium],
        [row.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [area.heightAnchor constraintEqualToAnchor:self.frameLayoutGuide.heightAnchor],
    ]];
    return self;
}

- (void)updateButtons {
    for (UIButton *button in self.filterButtons) {
        BOOL selected = button.tag == self.selectedKind;
        button.selected = selected;
    }
}

- (void)setSelectedKind:(SearchKind)selectedKind {
    _selectedKind = selectedKind;
    [self updateButtons];
    UIButton *button = self.filterButtons[selectedKind];
    [self scrollRectToVisible:[button convertRect:button.bounds toView:self] animated:!UIAccessibilityIsReduceMotionEnabled()];
}

- (void)applyTopEdgeEffectToTable:(UITableView *)table {
    table.topEdgeEffect.style = UIScrollEdgeEffectStyle.softStyle;
    UIScrollEdgeElementContainerInteraction *edge = [UIScrollEdgeElementContainerInteraction new];
    edge.scrollView = table;
    edge.edge = UIRectEdgeTop;
    [self addInteraction:edge];
}

- (void)installPageSwipesOnView:(UIView *)view {
    for (NSNumber *direction in @[@(UISwipeGestureRecognizerDirectionLeft), @(UISwipeGestureRecognizerDirectionRight)]) {
        UISwipeGestureRecognizer *swipe = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(pageSwiped:)];
        swipe.delegate = self;
        swipe.direction = direction.unsignedIntegerValue;
        [view addGestureRecognizer:swipe];
    }
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    return [other.view isKindOfClass:UITableView.class];
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gesture shouldReceiveTouch:(UITouch *)touch {
    if (gesture.view == self) return YES;
    return !self.hidden && ![touch.view isDescendantOfView:self];
}

- (void)pageSwiped:(UISwipeGestureRecognizer *)swipe {
    if (self.hidden) return;
    NSInteger next = self.selectedKind + (swipe.direction == UISwipeGestureRecognizerDirectionLeft ? 1 : -1);
    if (next >= SearchKindSong && next <= SearchKindUser && self.selectKind) self.selectKind(next);
}

- (void)filterTapped:(UIButton *)button {
    if (self.selectKind) self.selectKind((SearchKind)button.tag);
}

@end
