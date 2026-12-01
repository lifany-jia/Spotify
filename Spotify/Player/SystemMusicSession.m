#import "SystemMusicSession.h"
#import "PlaybackService.h"
#import "../Search/SearchItem.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import <SDWebImage/SDWebImageManager.h>

@implementation SystemMusicSession {
    MPNowPlayingSession *_session;
    id<SDWebImageOperation> _artRequest;
}

- (instancetype)initWithPlayer:(AVPlayer *)player playback:(PlaybackService *)service {
    self = [super init];
    if (!self) return nil;
    _session = [[MPNowPlayingSession alloc] initWithPlayers:@[player]];
    _session.automaticallyPublishesNowPlayingInfo = YES;
    MPRemoteCommandCenter *center = _session.remoteCommandCenter;
    __weak PlaybackService *playback = service;
    [self bind:center.playCommand action:^(MPRemoteCommandEvent *event) {
        if (!playback.isPlaying) [playback togglePlayback];
    }];
    [self bind:center.pauseCommand action:^(MPRemoteCommandEvent *event) {
        if (playback.isPlaying) [playback togglePlayback];
    }];
    [self bind:center.togglePlayPauseCommand action:^(MPRemoteCommandEvent *event) { [playback togglePlayback]; }];
    [self bind:center.nextTrackCommand action:^(MPRemoteCommandEvent *event) { [playback playNextTrack]; }];
    [self bind:center.previousTrackCommand action:^(MPRemoteCommandEvent *event) { [playback playPreviousTrack]; }];
    [self bind:center.changePlaybackPositionCommand action:^(MPRemoteCommandEvent *event) {
        [playback seekToTime:((MPChangePlaybackPositionCommandEvent *)event).positionTime];
    }];
    return self;
}

- (void)bind:(MPRemoteCommand *)command action:(void (^)(MPRemoteCommandEvent *))action {
    command.enabled = YES;
    [command addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        dispatch_async(dispatch_get_main_queue(), ^{ action(event); });
        return MPRemoteCommandHandlerStatusSuccess;
    }];
}

- (void)activate {
    [_session becomeActiveIfPossibleWithCompletion:nil];
}

- (void)prepareItem:(AVPlayerItem *)item song:(SearchItem *)song {
    [_artRequest cancel];
    NSDictionary *info = @{MPMediaItemPropertyTitle: song.title, MPMediaItemPropertyArtist: song.subtitle};
    item.nowPlayingInfo = info;
    if (!song.artworkURL) return;
    __weak AVPlayerItem *target = item;
    _artRequest = [SDWebImageManager.sharedManager loadImageWithURL:SearchArtworkURL(song.artworkURL)
        options:0 progress:nil completed:^(UIImage *image, NSData *data, NSError *error,
        SDImageCacheType cacheType, BOOL finished, NSURL *url) {
        if (!finished || !image || !target) return;
        NSMutableDictionary *withCover = [info mutableCopy];
        withCover[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithBoundsSize:image.size
            requestHandler:^UIImage *(CGSize size) { return image; }];
        target.nowPlayingInfo = withCover;
    }];
}
@end
