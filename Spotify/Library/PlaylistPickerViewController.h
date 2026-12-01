#import <UIKit/UIKit.h>
@class SearchItem;

@interface PlaylistPickerViewController : UITableViewController
- (instancetype)initWithSong:(SearchItem *)song owner:(int64_t)owner;
@end
