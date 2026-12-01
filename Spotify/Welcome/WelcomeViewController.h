#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, WelcomeAction) {
    WelcomeActionRegister,
    WelcomeActionPhone,
    WelcomeActionApple,
    WelcomeActionNetEase,
    WelcomeActionLogin,
#if DEBUG
    WelcomeActionQuickTestLogin,
#endif
};

@interface WelcomeViewController : UIViewController
@property (nonatomic, copy) void (^onSelectAction)(WelcomeAction action);
@end
