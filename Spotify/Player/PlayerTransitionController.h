#import <UIKit/UIKit.h>

@class MiniPlayerView;

NS_ASSUME_NONNULL_BEGIN

@interface PlayerTransitionController : NSObject

- (instancetype)initWithContainer:(UIViewController *)container miniPlayer:(MiniPlayerView *)miniPlayer NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;

@end

NS_ASSUME_NONNULL_END
