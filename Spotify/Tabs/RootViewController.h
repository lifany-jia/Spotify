#import <UIKit/UIKit.h>

@protocol AuthService;

@interface RootViewController : UIViewController
@property (nonatomic, strong) id<AuthService> authService;
@property (nonatomic, copy) void (^onReturnToWelcome)(void);
@end
