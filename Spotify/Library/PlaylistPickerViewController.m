#import "PlaylistPickerViewController.h"
#import "NCMPlaylistRepository.h"
#import "LibraryStore.h"
#import "../Auth/NCMAccountService.h"
#import "../Search/SearchItem.h"
#import "../Theme/SpotifyTheme.h"

@interface PlaylistPickerViewController ()
@property (nonatomic, strong) SearchItem *song;
@property (nonatomic, copy) NSArray<NSString *> *localNames;
@property (nonatomic) int64_t owner;
@property (nonatomic) int64_t songID;
@property (nonatomic, strong) NCMPlaylistRepository *repository;
@property (nonatomic, copy) NSArray<SearchItem *> *playlists;
@end

@implementation PlaylistPickerViewController
- (instancetype)initWithSong:(SearchItem *)song owner:(int64_t)owner {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _song = song;
        _songID = song.songID;
        _localNames = [LibraryStore playlists];
        _owner = owner;
        _repository = [NCMPlaylistRepository new];
        self.title = @"加入歌单";
        self.navigationItem.prompt = song.title;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.backgroundColor = SpotifyTheme.backgroundColor;
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
        target:self action:@selector(close)];
    if (!self.owner || self.owner != NCMAccountService.sharedService.profile.userID) {
        return;
    }
    [self showMessage:@"正在加载歌单…"];
    __weak typeof(self) weakSelf = self;
    [self.repository loadPlaylistsForOwner:self.owner completion:^(NSArray<SearchItem *> *items, NSError *error) {
        weakSelf.playlists = items;
        [weakSelf.tableView reloadData];
        if (items.count) weakSelf.tableView.tableFooterView = nil;
        else [weakSelf showMessage:error.localizedDescription ?: @"没有可添加的歌单"];
    }];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)showMessage:(NSString *)text {
    UILabel *label = [SpotifyTheme labelForTextStyle:UIFontTextStyleBody color:SpotifyTheme.secondaryTextColor];
    label.textAlignment = NSTextAlignmentCenter;
    label.numberOfLines = 0;
    label.text = text;
    self.tableView.tableFooterView = label;
    label.frame = CGRectMake(0, 0, self.tableView.bounds.size.width, SpotifyTouchSize);
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)table { return 2; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? self.localNames.count + 1 : self.playlists.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"playlist"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"playlist"];
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    content.text = indexPath.section ? self.playlists[indexPath.row].title :
        (indexPath.row ? self.localNames[indexPath.row - 1] : @"我喜欢的音乐");
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!indexPath.section) {
        if (!indexPath.row) self.song.locallyLiked = YES;
        else [LibraryStore setItem:self.song saved:YES in:[LibraryStore playlistKey:self.localNames[indexPath.row - 1]]];
        [self close];
        return;
    }
    if (self.owner != NCMAccountService.sharedService.profile.userID) {
        self.playlists = @[];
        [tableView reloadData];
        [self showMessage:@"账号已更换，请重新选择歌单"];
        return;
    }
    SearchItem *playlist = self.playlists[indexPath.row];
    self.tableView.allowsSelection = NO;
    self.navigationItem.prompt = @"正在添加…";
    [self.repository addSong:self.songID toPlaylist:playlist.songID completion:^(NSError *error) {
        self.tableView.allowsSelection = error != nil;
        self.navigationItem.prompt = error.localizedDescription ?: [NSString stringWithFormat:@"已加入「%@」", playlist.title];
    }];
}
@end
