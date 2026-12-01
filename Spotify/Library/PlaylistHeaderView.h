#import <UIKit/UIKit.h>
#import "../Auth/AuthService.h"

@interface PlaylistHeaderView : UIView
@property (nonatomic, readonly) UIButton *playButton;
- (instancetype)initWithTitle:(NSString *)title owner:(AuthProfile *)owner;
- (void)showArtworkURL:(NSURL *)url placeholder:(UIImage *)placeholder songCount:(NSUInteger)count;
@end
