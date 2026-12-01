#import <UIKit/UIKit.h>
#import "SearchItem.h"

NS_ASSUME_NONNULL_BEGIN

@interface SearchFilterBar : UIScrollView

@property (nonatomic) SearchKind selectedKind;
@property (nonatomic, copy, nullable) void (^selectKind)(SearchKind kind);

- (void)applyTopEdgeEffectToTable:(UITableView *)table;
- (void)installPageSwipesOnView:(UIView *)view;

@end

NS_ASSUME_NONNULL_END
