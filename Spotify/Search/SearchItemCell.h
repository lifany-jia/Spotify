#import <UIKit/UIKit.h>

@class SearchItem;

NS_ASSUME_NONNULL_BEGIN

@interface SearchItemCell : UITableViewCell

- (void)configureWithItem:(SearchItem *)item preview:(BOOL)preview;

@end

NS_ASSUME_NONNULL_END
