#import <UIKit/UIKit.h>
#import "../AuthService.h"

@interface ProfileViewController : UIViewController
- (instancetype)initWithService:(id<AuthService>)service;
@end
