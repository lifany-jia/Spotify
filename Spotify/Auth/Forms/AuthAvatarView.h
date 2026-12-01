#import <UIKit/UIKit.h>
#import "../AuthService.h"

@interface AuthAvatarView : UIImageView
- (instancetype)initWithSize:(CGFloat)size;
- (void)showProfile:(AuthProfile *)profile;
- (void)showPhotoData:(NSData *)data;
@end
