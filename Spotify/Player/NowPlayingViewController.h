#import <UIKit/UIKit.h>

@interface NowPlayingViewController : UIViewController

@property (nonatomic, strong, readonly) UIView *artworkView;
@property (nonatomic, strong, readonly) UIColor *coverColor;
@property (nonatomic, strong, readonly) UIScrollView *scrollView;
@property (nonatomic, copy) void (^closePlayer)(void);

@end
