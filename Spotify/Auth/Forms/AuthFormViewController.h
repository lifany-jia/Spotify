#import <UIKit/UIKit.h>
#import "../AuthService.h"

typedef NS_ENUM(NSInteger, AuthFormKind) {
    AuthFormKindRegister,
    AuthFormKindLogin,
    AuthFormKindPhone,
};

@interface AuthFormViewController : UIViewController
- (instancetype)initWithKind:(AuthFormKind)kind service:(id<AuthService>)service onSignedIn:(void (^)(void))onSignedIn;
@end
