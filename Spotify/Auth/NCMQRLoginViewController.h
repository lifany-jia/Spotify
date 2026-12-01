#import <UIKit/UIKit.h>

@class NCMProfile;

@interface NCMQRLoginViewController : UIViewController
@property (nonatomic) int64_t expectedUserID;
@property (nonatomic, copy, nullable) NSError * _Nullable (^onAuthorized)(NCMProfile * _Nonnull profile);
@end
