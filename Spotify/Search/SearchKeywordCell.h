#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SearchKeywordCell : UITableViewCell

- (void)configureWithKeyword:(NSString *)keyword
                      recent:(BOOL)recent
                   highlight:(nullable NSString *)highlight
                      action:(UIAction *)action;

@end

NS_ASSUME_NONNULL_END
