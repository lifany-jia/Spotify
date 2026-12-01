#import <UIKit/UIKit.h>

@interface LibraryEntryCell : UITableViewCell
- (void)showTitle:(NSString *)title detail:(NSString *)detail artwork:(NSURL *)url
      placeholder:(UIImage *)placeholder round:(BOOL)round;
@end
