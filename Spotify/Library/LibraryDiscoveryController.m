#import "LibraryDiscoveryController.h"
#import "LibraryStore.h"
#import "../Search/NCMSearchService.h"
#import "../Theme/SpotifyTheme.h"

@implementation LibraryDiscoveryController {
    NSArray<SearchItem *> *_results;
    NCMSearchService *_service;
    dispatch_block_t _cancel;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    _service = [NCMSearchService new];
    self.title = self.kind == SearchKindArtist ? @"添加艺人" : @"添加播客";
    UISearchBar *bar = [UISearchBar new];
    bar.placeholder = self.kind == SearchKindArtist ? @"搜索艺人" : @"搜索播客";
    bar.delegate = self;
    [bar sizeToFit];
    self.tableView.tableHeaderView = bar;
    self.tableView.backgroundColor = SpotifyTheme.backgroundColor;
}
- (void)searchBarSearchButtonClicked:(UISearchBar *)bar {
    [bar resignFirstResponder];
    if (_cancel) _cancel();
    __weak typeof(self) weakSelf = self;
    _cancel = [_service searchResultsForQuery:bar.text kind:self.kind offset:0 completion:^(NSArray *items, BOOL more, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self) return;
        self->_results = items;
        self.navigationItem.prompt = error.localizedDescription ?: (items.count ? nil : @"没有找到结果");
        [self.tableView reloadData];
    }];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return _results.count; }
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [table dequeueReusableCellWithIdentifier:@"result"] ?: [[UITableViewCell alloc] initWithStyle:0 reuseIdentifier:@"result"];
    SearchItem *item = _results[path.row];
    cell.textLabel.text = item.title;
    cell.accessoryType = [LibraryStore contains:item in:@"following"] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    SearchItem *item = _results[path.row];
    [LibraryStore setItem:item saved:![LibraryStore contains:item in:@"following"] in:@"following"];
    [table reloadRowsAtIndexPaths:@[path] withRowAnimation:UITableViewRowAnimationNone];
}
@end
