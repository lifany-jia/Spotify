#import <UIKit/UIKit.h>
#import "../Auth/AuthService.h"
@interface LibraryDrawerController : UIViewController
+ (void)showFrom:(UIViewController *)host service:(id<AuthService>)service status:(NSString *)status onReturn:(void (^)(void))onReturn;
@end
