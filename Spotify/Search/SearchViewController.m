#import "SearchViewController.h"
#import "FakeSearchService.h"
#import "NCMSearchService.h"
#import "SearchRequestCoordinator.h"
#import "SearchBrowseView.h"
#import "SearchFilterBar.h"
#import "SearchItemCell.h"
#import "SearchListStatusView.h"
#import "SearchKeywordCell.h"
#import "../Player/PlaybackService.h"
#import "../Theme/SpotifyTheme.h"

typedef NS_ENUM(NSInteger, SearchState) {
    SearchStateBrowse,
    SearchStateRecent,
    SearchStateSuggestions,
    SearchStateResults,
};

typedef NS_ENUM(NSInteger, SearchLoadState) {
    SearchLoadStateReady,
    SearchLoadStateLoading,
    SearchLoadStateFailed,
};

static const NSTimeInterval SearchDelay = 0.3;
static NSString * const SearchCellIdentifier = @"SearchItem";
static NSString * const KeywordCellIdentifier = @"SearchKeyword";

@interface SearchViewController () <UISearchBarDelegate, UISearchControllerDelegate, UITableViewDataSource, UITableViewDelegate>

@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, strong) SearchBrowseView *browseView;
@property (nonatomic, strong) UIView *listView;
@property (nonatomic, strong) UIStackView *recentHeader;
@property (nonatomic, strong) UIButton *clearHistoryButton;
@property (nonatomic, strong) SearchFilterBar *filters;
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, strong) SearchListStatusView *statusView;
@property (nonatomic, strong) id<SearchService> searchService;
@property (nonatomic, strong) SearchRequestCoordinator *requests;
@property (nonatomic) SearchLoadState loadState;
@property (nonatomic) BOOL hasMore;
@property (nonatomic, strong) UISelectionFeedbackGenerator *feedback;
@property (nonatomic, strong) RecentSearchHistory *history;
@property (nonatomic, copy) NSArray<NSString *> *suggestions;
@property (nonatomic, copy) NSArray<SearchItem *> *previewItems;
@property (nonatomic, copy) NSString *suggestionHighlight;
@property (nonatomic, copy) NSString *submittedQuery;
@property (nonatomic, copy, nullable) NSString *pendingSubmission;
@property (nonatomic, copy) NSArray<SearchItem *> *visibleItems;
@property (nonatomic) SearchState state;
@property (nonatomic) SearchState tableState;
@property (nonatomic) BOOL searchPresentationTransitioning;
@property (nonatomic) SearchKind selectedKind;
@end
@implementation SearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.history = [RecentSearchHistory new];
    self.requests = [SearchRequestCoordinator new];
    self.searchService = [NSProcessInfo.processInfo.arguments containsObject:@"-FakeSearch"]
        ? (id<SearchService>)[FakeSearchService new] : [NCMSearchService new];
    self.feedback = [UISelectionFeedbackGenerator feedbackGeneratorForView:self.view];
    [self configureNavigationSearch];
    self.browseView = [SearchBrowseView new];
    __weak typeof(self) weakSelf = self;
    self.browseView.selectQuery = ^(NSString *query) {
        [weakSelf submitBrowseQuery:query];
    };
    self.recentHeader = [self makeRecentHeader];
    self.filters = [SearchFilterBar new];
    self.filters.contentInset = UIEdgeInsetsMake(0, SpotifySpaceLarge, 0, SpotifySpaceLarge);
    self.filters.contentOffset = CGPointMake(-SpotifySpaceLarge, 0);
    self.filters.selectKind = ^(SearchKind kind) {
        [weakSelf selectFilter:kind];
    };
    self.table = [[UITableView alloc] initWithFrame:CGRectZero style:UITableViewStylePlain];
    self.table.accessibilityIdentifier = @"search.list";
    self.table.backgroundColor = UIColor.clearColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentAutomatic;
    self.table.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    self.table.rowHeight = UITableViewAutomaticDimension;
    self.table.estimatedRowHeight = SpotifyTouchSize + 2 * SpotifySpaceMedium;
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.table registerClass:SearchItemCell.class forCellReuseIdentifier:SearchCellIdentifier];
    [self.table registerClass:SearchKeywordCell.class forCellReuseIdentifier:KeywordCellIdentifier];
    self.statusView = [[SearchListStatusView alloc] initWithRetryAction:[UIAction actionWithHandler:^(UIAction *action) {
        [weakSelf retrySearch];
    }]];
    self.table.backgroundView = self.statusView;
    self.listView = [UIView new];
    self.browseView.translatesAutoresizingMaskIntoConstraints = NO;
    self.listView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.browseView];
    [self.view addSubview:self.listView];
    for (UIView *view in @[self.table, self.filters]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.listView addSubview:view];
    }

    UILayoutGuide *safeArea = self.view.safeAreaLayoutGuide;
    UIKeyboardLayoutGuide *keyboard = self.view.keyboardLayoutGuide;
    [self.filters installPageSwipesOnView:self.listView];
    [self.filters applyTopEdgeEffectToTable:self.table];
    keyboard.usesBottomSafeArea = NO;
    [NSLayoutConstraint activateConstraints:@[
        [self.table.leadingAnchor constraintEqualToAnchor:self.listView.leadingAnchor],
        [self.table.trailingAnchor constraintEqualToAnchor:self.listView.trailingAnchor],
        [self.filters.leadingAnchor constraintEqualToAnchor:self.listView.leadingAnchor],
        [self.filters.trailingAnchor constraintEqualToAnchor:self.listView.trailingAnchor],
        [self.table.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.table.bottomAnchor constraintEqualToAnchor:self.listView.bottomAnchor],
        [self.filters.topAnchor constraintEqualToAnchor:safeArea.topAnchor constant:-SpotifySpaceSmall],
        [self.browseView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.browseView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.browseView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.browseView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.listView.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.listView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.listView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.listView.bottomAnchor constraintEqualToAnchor:keyboard.topAnchor],
    ]];
    self.listView.hidden = YES;
    self.table.alpha = 0;
    [self setContentScrollView:self.browseView forEdge:NSDirectionalRectEdgeAll];
}

- (void)configureNavigationSearch {
    self.navigationItem.title = @"搜索";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.navigationItem.preferredSearchBarPlacement = UINavigationItemSearchBarPlacementStacked;
    self.navigationItem.searchBarPlacementAllowsToolbarIntegration = NO;
    self.definesPresentationContext = YES;

    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.delegate = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.hidesNavigationBarDuringPresentation = YES;
    UISearchBar *bar = self.searchController.searchBar;
    bar.delegate = self;
    bar.placeholder = @"搜索单曲、歌单、歌手或专辑";
    bar.autocapitalizationType = UITextAutocapitalizationTypeNone;
    bar.autocorrectionType = UITextAutocorrectionTypeNo;
    bar.searchTextField.accessibilityIdentifier = @"search.query";
    bar.searchTextField.clearButtonMode = UITextFieldViewModeAlways;
    self.navigationItem.searchController = self.searchController;
}

- (UIStackView *)makeRecentHeader {
    UILabel *heading = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
    heading.text = @"最近搜索";
    heading.accessibilityTraits |= UIAccessibilityTraitHeader;

    self.clearHistoryButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.clearHistoryButton.tintColor = SpotifyTheme.textColor;
    [self.clearHistoryButton setTitle:@"清除全部" forState:UIControlStateNormal];
    self.clearHistoryButton.titleLabel.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleSubheadline];
    [self.clearHistoryButton addTarget:self action:@selector(clearHistory) forControlEvents:UIControlEventTouchUpInside];
    [self.clearHistoryButton.heightAnchor constraintGreaterThanOrEqualToConstant:SpotifyTouchSize].active = YES;
    [self.clearHistoryButton setContentCompressionResistancePriority:UILayoutPriorityRequired
                                                             forAxis:UILayoutConstraintAxisHorizontal];
    UIStackView *header = [[UIStackView alloc] initWithArrangedSubviews:@[heading, self.clearHistoryButton]];
    header.alignment = UIStackViewAlignmentCenter;
    header.distribution = UIStackViewDistributionEqualSpacing;
    header.layoutMarginsRelativeArrangement = YES;
    header.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(0, SpotifySpaceLarge, 0, 0);
    header.spacing = SpotifySpaceMedium;
    return header;
}

- (NSString *)query {
    return [self.searchController.searchBar.text
        stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet] ?: @"";
}

- (void)showState:(SearchState)state {
    if (self.state == state) return;
    BOOL wasBrowsing = self.state == SearchStateBrowse;
    self.state = state;
    BOOL browsing = state == SearchStateBrowse;
    if (wasBrowsing != browsing) {
        [self setContentScrollView:browsing ? self.browseView : self.table forEdge:NSDirectionalRectEdgeAll];
    }
    self.browseView.userInteractionEnabled = browsing;
    self.listView.userInteractionEnabled = !browsing;
    self.browseView.accessibilityElementsHidden = !browsing;
    self.listView.accessibilityElementsHidden = browsing;
    BOOL showsFilters = state == SearchStateResults;
    self.filters.hidden = !showsFilters;

    if (browsing) {
        self.browseView.hidden = NO;
    } else {
        self.tableState = state;
        self.listView.hidden = NO;
        if (state == SearchStateRecent) {
            CGSize size = [self.recentHeader systemLayoutSizeFittingSize:UILayoutFittingCompressedSize];
            self.recentHeader.frame = CGRectMake(0, 0, CGRectGetWidth(self.table.bounds), size.height + SpotifySpaceMedium);
            self.table.tableHeaderView = self.recentHeader;
        } else {
            self.table.tableHeaderView = nil;
        }
        CGFloat inset = showsFilters ? SpotifyHomeGlassControlSize + 2 * SpotifySpaceMedium - SpotifySpaceSmall : 0;
        self.table.contentInset = UIEdgeInsetsMake(inset, 0, 0, 0);
        self.table.verticalScrollIndicatorInsets = self.table.contentInset;
        [self.listView layoutIfNeeded];
        [self reloadList];
        [self.table setContentOffset:CGPointMake(0, -self.table.adjustedContentInset.top) animated:NO];
        if (!wasBrowsing) self.table.alpha = 0;
    }

    NSTimeInterval duration = UIAccessibilityIsReduceMotionEnabled() ? 0 : SpotifySearchFadeDuration;
    [UIView animateWithDuration:duration delay:0
                        options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                     animations:^{
        self.browseView.alpha = browsing ? 1 : 0;
        self.table.alpha = browsing ? 0 : 1;
    } completion:^(BOOL finished) {
        if (!finished || self.state != state) return;
        self.browseView.hidden = !browsing;
        self.listView.hidden = browsing;
    }];
}

- (void)reloadList {
    BOOL recent = self.tableState == SearchStateRecent;
    BOOL suggesting = self.tableState == SearchStateSuggestions;
    NSUInteger count = recent ? self.history.queries.count
        : suggesting ? self.suggestions.count + self.previewItems.count : self.visibleItems.count;
    self.clearHistoryButton.enabled = self.history.queries.count > 0;
    BOOL retry = !recent && self.loadState == SearchLoadStateFailed;
    NSString *message = recent ? @"搜索你想听的歌" :
        suggesting ? @"没有联想，按搜索查看结果" : @"没有匹配的内容";
    if (!recent && self.loadState == SearchLoadStateLoading) message = @"正在搜索…";
    if (retry) message = @"搜索失败，点此重试";
    [self.statusView showMessage:message canRetry:retry];
    self.statusView.hidden = count > 0;
    [self.table reloadData];
}

- (void)retrySearch {
    if (self.state == SearchStateSuggestions) [self scheduleSuggestions];
    else if (self.state == SearchStateResults) [self requestResultsAtOffset:self.visibleItems.count];
}

- (void)willPresentSearchController:(UISearchController *)searchController {
    self.searchPresentationTransitioning = YES;
    __weak typeof(self) weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (self.searchPresentationTransitioning && searchController.isActive &&
            self.state == SearchStateBrowse && !self.pendingSubmission && self.query.length == 0) {
            [self showState:SearchStateRecent];
        }
    });
}

- (void)didPresentSearchController:(UISearchController *)searchController {
    self.searchPresentationTransitioning = NO;
    NSString *submission = self.pendingSubmission;
    self.pendingSubmission = nil;
    if (submission) {
        [self submitQuery:submission];
    } else {
        [self showState:SearchStateRecent];
        if (self.query.length > 0) [self scheduleSuggestions];
    }
}

- (void)willDismissSearchController:(UISearchController *)searchController {
    self.searchPresentationTransitioning = YES;
    [self returnToBrowse];
}

- (void)didDismissSearchController:(UISearchController *)searchController {
    self.searchPresentationTransitioning = NO;
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    if (self.state != SearchStateBrowse) [self scheduleSuggestions];
}

- (void)scheduleSuggestions {
    [self.requests cancel];
    if (self.searchPresentationTransitioning || self.searchController.searchBar.searchTextField.markedTextRange) return;
    NSString *query = self.query;
    if (query.length == 0) {
        [self showState:SearchStateRecent];
        return;
    }
    self.suggestions = @[];
    self.previewItems = @[];
    self.loadState = SearchLoadStateLoading;
    if (self.state == SearchStateSuggestions) [self reloadList];
    else [self showState:SearchStateSuggestions];

    __weak typeof(self) weakSelf = self;
    [self.requests scheduleAfterDelay:SearchDelay start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        SearchViewController *self = weakSelf;
        if (!self || self.searchController.searchBar.searchTextField.markedTextRange) return ^{};
        return [self.searchService searchSuggestionsForQuery:query
            completion:^(NSArray<NSString *> *keywords, NSArray<SearchItem *> *items, NSError *error) {
            SearchViewController *self = weakSelf;
            if (!isCurrent() || ![self.query isEqualToString:query] ||
                self.searchController.searchBar.searchTextField.markedTextRange) return;
            self.suggestionHighlight = query;
            self.suggestions = error ? @[] : keywords;
            self.previewItems = error ? @[] : items;
            self.loadState = error ? SearchLoadStateFailed : SearchLoadStateReady;
            [self reloadList];
        }];
    }];
}

- (void)searchBarCancelButtonClicked:(UISearchBar *)searchBar {
    self.searchController.active = NO;
}

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    if (!searchBar.searchTextField.markedTextRange) [self submitQuery:self.query];
}

- (void)submitBrowseQuery:(NSString *)query {
    self.pendingSubmission = query;
    self.searchController.searchBar.text = query;
    self.searchController.active = YES;
}

- (void)submitQuery:(NSString *)query {
    if (query.length == 0) return;
    if (self.searchPresentationTransitioning) {
        self.pendingSubmission = query;
        return;
    }
    [self.requests cancel];
    self.submittedQuery = query;
    self.searchController.searchBar.text = query;
    [self.searchController.searchBar.searchTextField resignFirstResponder];
    [self.history recordQuery:query];
    self.selectedKind = SearchKindSong;
    [self requestResultsAtOffset:0];
}

- (void)returnToBrowse {
    [self.requests cancel];
    self.pendingSubmission = nil;
    self.searchController.searchBar.text = @"";
    [self showState:SearchStateBrowse];
}

- (void)selectFilter:(SearchKind)kind {
    if (self.selectedKind == kind) return;
    [self.feedback selectionChanged];
    self.selectedKind = kind;
    [self requestResultsAtOffset:0];
}

- (void)requestResultsAtOffset:(NSUInteger)offset {
    if (self.searchController.searchBar.searchTextField.markedTextRange) return;
    self.filters.selectedKind = self.selectedKind;
    self.loadState = SearchLoadStateLoading;
    if (!offset) {
        self.visibleItems = @[];
        self.hasMore = NO;
    }
    if (self.state != SearchStateResults) {
        [self showState:SearchStateResults];
    } else {
        [self reloadList];
        if (!offset) [self.table setContentOffset:CGPointMake(0, -self.table.adjustedContentInset.top) animated:NO];
    }

    NSString *query = self.submittedQuery;
    SearchKind kind = self.selectedKind;
    __weak typeof(self) weakSelf = self;
    [self.requests scheduleAfterDelay:0 start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        return [weakSelf.searchService searchResultsForQuery:query kind:kind offset:offset
            completion:^(NSArray<SearchItem *> *items, BOOL hasMore, NSError *error) {
            if (!isCurrent()) return;
            SearchViewController *self = weakSelf;
            self.loadState = error ? SearchLoadStateFailed : SearchLoadStateReady;
            if (!error) {
                self.hasMore = hasMore;
                self.visibleItems = [self.visibleItems arrayByAddingObjectsFromArray:items];
            }
            [self reloadList];
        }];
    }];
}

- (void)clearHistory {
    [self.feedback selectionChanged];
    [self.history removeAllQueries];
    [self reloadList];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.tableState == SearchStateSuggestions && self.previewItems.count > 0 ? 2 : 1;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (self.tableState) {
        case SearchStateBrowse: return 0;
        case SearchStateRecent: return self.history.queries.count;
        case SearchStateSuggestions: return section == 0 ? self.suggestions.count : self.previewItems.count;
        case SearchStateResults: return self.visibleItems.count + [self showsPaginationStatus];
    }
    return 0;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.tableState != SearchStateSuggestions || section != 1) return nil;
    for (SearchItem *item in self.previewItems) if (item.kind == SearchKindAlbum) return @"歌曲和专辑";
    return @"歌曲";
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BOOL recent = self.tableState == SearchStateRecent;
    BOOL preview = self.tableState == SearchStateSuggestions && indexPath.section == 1;
    if (recent || (self.tableState == SearchStateSuggestions && !preview)) {
        NSString *keyword = recent ? self.history.queries[indexPath.row] : self.suggestions[indexPath.row];
        return [self keywordCellAtIndexPath:indexPath keyword:keyword recent:recent];
    }

    if (self.tableState == SearchStateResults && indexPath.row == self.visibleItems.count) {
        return [SearchListStatusView paginationCellWithRetry:self.loadState == SearchLoadStateFailed];
    }
    SearchItemCell *cell = [tableView dequeueReusableCellWithIdentifier:SearchCellIdentifier forIndexPath:indexPath];
    SearchItem *item = preview ? self.previewItems[indexPath.row] : self.visibleItems[indexPath.row];
    [cell configureWithItem:item preview:preview];
    return cell;
}

- (SearchKeywordCell *)keywordCellAtIndexPath:(NSIndexPath *)indexPath keyword:(NSString *)keyword recent:(BOOL)recent {
    SearchKeywordCell *cell = [self.table dequeueReusableCellWithIdentifier:KeywordCellIdentifier forIndexPath:indexPath];
    __weak typeof(self) weakSelf = self;
    UIAction *action = [UIAction actionWithHandler:^(UIAction *action) {
        [weakSelf.feedback selectionChanged];
        if (recent) {
            [weakSelf.history removeQuery:keyword];
            [weakSelf reloadList];
        } else {
            UISearchBar *bar = weakSelf.searchController.searchBar;
            bar.text = keyword;
            [bar.searchTextField becomeFirstResponder];
            [weakSelf scheduleSuggestions];
        }
    }];
    [cell configureWithKeyword:keyword recent:recent highlight:recent ? nil : self.suggestionHighlight action:action];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.state == SearchStateRecent) {
        [self submitQuery:self.history.queries[indexPath.row]];
    } else if (self.state == SearchStateSuggestions && indexPath.section == 0) {
        [self submitQuery:self.suggestions[indexPath.row]];
    } else if (self.state == SearchStateSuggestions) {
        SearchItem *item = self.previewItems[indexPath.row];
        [self playItem:item fromPreview:YES];
    } else if (self.state == SearchStateResults && self.selectedKind == SearchKindSong) {
        if (indexPath.row < self.visibleItems.count) {
            [self playItem:self.visibleItems[indexPath.row] fromPreview:NO];
        } else if (self.loadState == SearchLoadStateFailed) {
            [self retrySearch];
        }
    }
}

- (void)playItem:(SearchItem *)item fromPreview:(BOOL)preview {
    SearchItem *song = [self.searchService playableItemForItem:item];
    if (!song) return;
    [self.feedback selectionChanged];
    PlaybackService *playback = PlaybackService.sharedService;
    [playback setQueue:preview ? self.previewItems : self.visibleItems selected:song autoplay:YES];
    if (preview) {
        [self.history recordQuery:item.title];
    }
    [self.searchController.searchBar.searchTextField resignFirstResponder];
}

- (BOOL)showsPaginationStatus {
    return self.visibleItems.count > 0 && self.loadState != SearchLoadStateReady;
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    if (self.state != SearchStateResults || self.selectedKind != SearchKindSong ||
        !self.hasMore || self.loadState != SearchLoadStateReady ||
        (!scrollView.isDragging && !scrollView.isDecelerating)) return;

    CGFloat bottom = scrollView.contentOffset.y + CGRectGetHeight(scrollView.bounds) - scrollView.adjustedContentInset.bottom;
    if (bottom >= scrollView.contentSize.height - SpotifyTouchSize) {
        [self requestResultsAtOffset:self.visibleItems.count];
    }
}

@end
