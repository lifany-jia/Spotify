#import "ViewController.h"
#import "Theme/SpotifyTheme.h"
#import "Player/PlaybackService.h"
#import "Search/SearchItemCell.h"
#import "Search/SearchItem.h"

@interface ViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *table;
@property (nonatomic, copy) NSArray<SearchItem *> *tracks;
@end

@implementation ViewController
- (instancetype)initWithPageTitle:(NSString *)title {
    self = [super initWithNibName:nil bundle:nil];
    if (self) self.title = title;
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = SpotifyTheme.backgroundColor;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.table = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.table.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.table.backgroundColor = SpotifyTheme.backgroundColor;
    self.table.dataSource = self;
    self.table.delegate = self;
    [self.table registerClass:SearchItemCell.class forCellReuseIdentifier:@"track"];
    [self.view addSubview:self.table];
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(refresh:)
        name:PlaybackServiceDidChangeNotification object:PlaybackService.sharedService];
    [self refresh:nil];
}
- (void)refresh:(NSNotification *)notification {
    NSArray *tracks = PlaybackService.sharedService.recentTracks;
    if (self.tracks == tracks) return;
    self.tracks = tracks;
    [self.table reloadData];
}
- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return self.tracks.count; }
- (NSString *)tableView:(UITableView *)table titleForHeaderInSection:(NSInteger)section {
    return self.tracks.count ? @"本次最近播放" : @"播放过的歌曲会显示在这里";
}
- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    SearchItemCell *cell = [table dequeueReusableCellWithIdentifier:@"track" forIndexPath:path];
    [cell configureWithItem:self.tracks[path.row] preview:NO];
    return cell;
}
- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    [PlaybackService.sharedService setQueue:self.tracks selected:self.tracks[path.row] autoplay:YES];
}
@end
