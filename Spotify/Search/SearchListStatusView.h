#import <UIKit/UIKit.h>

@interface SearchListStatusView : UIView
- (instancetype)initWithRetryAction:(UIAction *)retryAction;
- (void)showMessage:(NSString *)message canRetry:(BOOL)canRetry;
+ (UITableViewCell *)paginationCellWithRetry:(BOOL)retry;
@end
