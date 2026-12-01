#import <UIKit/UIKit.h>

@protocol AuthService;
@interface HomeViewController : UIViewController
@property(nonatomic,strong) id<AuthService> authService;
@property(nonatomic,copy) void (^onReturnToWelcome)(void);
@end
