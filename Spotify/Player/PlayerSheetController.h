#import <UIKit/UIKit.h>

@interface PlayerSheetController : UITableViewController
+ (void)presentFrom:(UIViewController *)presenter queue:(BOOL)queue;
@end
