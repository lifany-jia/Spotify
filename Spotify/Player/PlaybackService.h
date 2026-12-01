#import "LyricAudioMeter.h"
#import <Foundation/Foundation.h>

@class SearchItem;

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const PlaybackServiceDidChangeNotification;

@interface PlaybackService : NSObject

@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *artist;
@property (nonatomic, readonly) NSTimeInterval duration;
@property (nonatomic, readonly) NSTimeInterval elapsed;
@property (nonatomic, readonly, getter=isPlaying) BOOL playing;
@property (nonatomic, readonly, getter=isShuffling) BOOL shuffling;
@property (nonatomic, readonly, getter=isRepeating) BOOL repeating;

@property (nonatomic, readonly) float audioLevel;
@property (nonatomic, readonly) LyricWaveform lyricWaveform;
+ (instancetype)sharedService;
+ (NSString *)displayTime:(NSTimeInterval)seconds;
- (instancetype)initForPlayback;
- (instancetype)init NS_UNAVAILABLE;
+ (instancetype)new NS_UNAVAILABLE;

- (void)togglePlayback;
- (void)seekToTime:(NSTimeInterval)seconds;
@property (nonatomic, readonly, nullable) SearchItem *currentTrack;
@property (nonatomic, copy, readonly) NSArray<SearchItem *> *recentTracks;
@property (nonatomic, readonly, nullable) NSURL *artworkURL;
@property (nonatomic, readonly, nullable) NSString *lyrics;
@property (nonatomic, readonly, nullable) NSString *statusText;
- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay;
- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay playlistTitle:(nullable NSString *)playlistTitle;
@property (nonatomic, copy, readonly, nullable) NSString *playlistTitle;
@property (nonatomic, copy, readonly) NSArray<SearchItem *> *queue;
@property (nonatomic) float playbackRate;
@property (nonatomic, copy) NSString *quality;
@property (nonatomic, readonly) NSDate *sleepDeadline;
- (void)sleepAfterMinutes:(NSInteger)minutes;
@property (nonatomic, readonly) NSRange upcomingRange;
- (void)moveTrackFrom:(NSUInteger)from to:(NSUInteger)to;
- (void)removeTrackAtIndex:(NSUInteger)index;
- (void)playPreviousTrack;
- (void)playNextTrack;
- (void)cyclePlaybackMode;
@property (nonatomic, copy, readonly) NSArray<NSString *> *lyricLines;
- (nullable NSNumber *)timeForLyricAtIndex:(NSInteger)index;
- (double)sungTextFractionAtIndex:(NSInteger)index time:(NSTimeInterval)time;
- (void)playFromLyricAtIndex:(NSInteger)index;
- (NSInteger)lyricIndexAtTime:(NSTimeInterval)time;
- (void)toggleShuffle;
- (void)toggleRepeat;

@end

NS_ASSUME_NONNULL_END
