#import <UIKit/UIKit.h>
#import "../Search/SearchItem.h"
@interface LibraryDiscoveryController : UITableViewController <UISearchBarDelegate>
@property(nonatomic) SearchKind kind;
@end
