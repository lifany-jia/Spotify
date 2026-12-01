#import <Foundation/Foundation.h>

@class AVPlayer, AVPlayerItem, PlaybackService, SearchItem;

@interface SystemMusicSession : NSObject
- (instancetype)initWithPlayer:(AVPlayer *)player playback:(PlaybackService *)service;
- (void)prepareItem:(AVPlayerItem *)item song:(SearchItem *)song;
- (void)activate;
@end
