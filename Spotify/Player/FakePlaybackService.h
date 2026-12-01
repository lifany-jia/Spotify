#import "PlaybackService.h"

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const FakePlaybackServiceDidChangeNotification;

@interface FakePlaybackService : PlaybackService

@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *artist;
@property (nonatomic, readonly) NSTimeInterval duration;
@property (nonatomic, readonly) NSTimeInterval elapsed;
@property (nonatomic, readonly, getter=isPlaying) BOOL playing;
@property (nonatomic, readonly, getter=isShuffling) BOOL shuffling;
@property (nonatomic, readonly, getter=isRepeating) BOOL repeating;

+ (instancetype)sharedService;
+ (NSString *)displayTime:(NSTimeInterval)seconds;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

- (void)togglePlayback;
- (void)seekToTime:(NSTimeInterval)seconds;
- (void)selectTrackWithTitle:(NSString *)title artist:(NSString *)artist;
- (void)playPreviousTrack;
- (void)playNextTrack;
- (void)toggleShuffle;
- (void)toggleRepeat;

@end

NS_ASSUME_NONNULL_END
