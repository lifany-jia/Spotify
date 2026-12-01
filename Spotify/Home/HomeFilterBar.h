#import <UIKit/UIKit.h>

@interface HomeFilterBar : UIStackView
@property (nonatomic, copy) void (^selectionChanged)(NSInteger index);
@property(nonatomic,copy) void (^openAccount)(void);
@end
