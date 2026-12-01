#import <UIKit/UIKit.h>

@interface PlayerArtworkView : UIView

- (instancetype)initWithSmallArtwork:(BOOL)small;
- (instancetype)initWithSmallArtwork:(BOOL)small colorHandler:(void (^)(UIColor *color))handler;

@end
