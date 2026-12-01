#import <UIKit/UIKit.h>

@class SearchItem;

@interface MiniPlayerView : UIView

@property (nonatomic, strong, readonly) UIView *artworkView;
@property (nonatomic, copy) void (^addToPlaylist)(SearchItem *song);
@property (nonatomic, copy) void (^openPlayer)(void);

@end
