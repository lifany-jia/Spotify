#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface SearchBrowseView : UIScrollView

@property (nonatomic, copy, nullable) void (^selectQuery)(NSString *query);

@end

NS_ASSUME_NONNULL_END
