#import "PlayerTimerController.h"
#import "PlaybackService.h"
#import "../Theme/SpotifyTheme.h"

@interface PlayerTimerController ()
@property (nonatomic, copy) NSArray<NSNumber *> *minutes;
@end

@implementation PlayerTimerController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.minutes = @[@0, @5, @10, @15, @20, @30, @45, @60, @90, @120];
    self.tableView.backgroundColor = UIColor.clearColor;
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = SpotifyMiniPlayerHeight;
    UILabel *title = [SpotifyTheme labelForTextStyle:UIFontTextStyleTitle2 color:SpotifyTheme.textColor];
    title.font = [SpotifyTheme boldFontForTextStyle:UIFontTextStyleTitle2];
    title.text = @"定时关闭";
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, self.tableView.bounds.size.width, SpotifyPlaySize)];
    title.translatesAutoresizingMaskIntoConstraints = NO;
    [header addSubview:title];
    [NSLayoutConstraint activateConstraints:@[
        [title.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:SpotifySpaceLarge],
        [title.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-SpotifySpaceMedium]
    ]];
    self.tableView.tableHeaderView = header;
}

- (NSInteger)tableView:(UITableView *)table numberOfRowsInSection:(NSInteger)section { return self.minutes.count + 1; }

- (UITableViewCell *)tableView:(UITableView *)table cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.backgroundColor = UIColor.clearColor;
    UIListContentConfiguration *content = cell.defaultContentConfiguration;
    if (path.row == self.minutes.count) content.text = @"自定义";
    else content.text = path.row ? [NSString stringWithFormat:@"%@ 分钟", self.minutes[path.row]] : @"关闭定时";
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)table didSelectRowAtIndexPath:(NSIndexPath *)path {
    [table deselectRowAtIndexPath:path animated:YES];
    if (path.row < self.minutes.count) {
        [PlaybackService.sharedService sleepAfterMinutes:self.minutes[path.row].integerValue];
        [self dismissViewControllerAnimated:YES completion:nil];
        return;
    }
    UIViewController *custom = [UIViewController new];
    custom.title = @"自定义";
    custom.view.backgroundColor = SpotifyTheme.backgroundColor;
    UIDatePicker *picker = [UIDatePicker new];
    picker.datePickerMode = UIDatePickerModeCountDownTimer;
    picker.countDownDuration = 30 * 60;
    picker.translatesAutoresizingMaskIntoConstraints = NO;
    [custom.view addSubview:picker];
    [NSLayoutConstraint activateConstraints:@[
        [picker.centerXAnchor constraintEqualToAnchor:custom.view.centerXAnchor],
        [picker.centerYAnchor constraintEqualToAnchor:custom.view.centerYAnchor]
    ]];
    __weak typeof(self) weakSelf = self;
    custom.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithPrimaryAction:[UIAction actionWithTitle:@"开始" image:nil identifier:nil handler:^(UIAction *action) {
        [PlaybackService.sharedService sleepAfterMinutes:MAX(1, lround(picker.countDownDuration / 60))];
        [weakSelf dismissViewControllerAnimated:YES completion:nil];
    }]];
    [self.navigationController setNavigationBarHidden:NO animated:YES];
    [self.navigationController pushViewController:custom animated:YES];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:YES animated:animated];
}
@end
