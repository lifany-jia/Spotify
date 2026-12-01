#import "FakePlaybackService.h"
#import <math.h>
#import "../Search/SearchItem.h"

NSNotificationName const FakePlaybackServiceDidChangeNotification = @"FakePlaybackServiceDidChangeNotification";

typedef struct {
    NSString * __unsafe_unretained title;
    NSString * __unsafe_unretained artist;
    NSTimeInterval duration;
} DemoTrack;

static const DemoTrack Tracks[] = {
    {@"Midnight Transit", @"Blue Hours", 214},
    {@"Window Lights", @"Blue Hours", 191},
    {@"Last Train Home", @"Northbound", 243},
};

static const NSUInteger TrackCount = sizeof(Tracks) / sizeof(Tracks[0]);
static const NSTimeInterval TickInterval = 0.2;
static const NSTimeInterval SearchTrackDuration = 210;

@interface FakePlaybackService ()

@property (nonatomic) NSUInteger trackIndex;
@property (nonatomic, strong) SearchItem *demoSong;
@property (nonatomic, copy) NSString *demoPlaylistTitle;
@property (nonatomic, copy) NSString *selectedTitle;
@property (nonatomic, copy) NSString *selectedArtist;
@property (nonatomic, readwrite) NSTimeInterval elapsed;
@property (nonatomic, readwrite, getter=isPlaying) BOOL playing;
@property (nonatomic, readwrite, getter=isShuffling) BOOL shuffling;
@property (nonatomic, readwrite, getter=isRepeating) BOOL repeating;
@property (nonatomic) NSTimeInterval lastTick;
@property (nonatomic, strong) NSTimer *timer;

@end

@implementation FakePlaybackService
@synthesize elapsed = _elapsed, playing = _playing, shuffling = _shuffling, repeating = _repeating;

+ (instancetype)sharedService {
    static FakePlaybackService *service;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        service = [[self alloc] initPrivate];
    });
    return service;
}

- (instancetype)initPrivate {
    return [super initForPlayback];
}

+ (NSString *)displayTime:(NSTimeInterval)seconds {
    NSInteger whole = (NSInteger)seconds;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(whole / 60), (long)(whole % 60)];
}

- (SearchItem *)currentTrack {
    if (!self.demoSong) {
        self.demoSong = [[SearchItem alloc] initWithTitle:self.title subtitle:self.artist kind:SearchKindSong artworkURL:nil];
    }
    return self.demoSong;
}
- (NSString *)playlistTitle { return self.demoPlaylistTitle; }
- (NSString *)title { return self.selectedTitle ?: Tracks[self.trackIndex].title; }
- (NSString *)artist { return self.selectedArtist ?: Tracks[self.trackIndex].artist; }
- (NSTimeInterval)duration { return self.selectedTitle ? SearchTrackDuration : Tracks[self.trackIndex].duration; }

- (void)togglePlayback {
    if (self.isPlaying) {
        [self captureElapsedTime];
        [self.timer invalidate];
        self.timer = nil;
        self.playing = NO;
    } else {
        if (self.elapsed >= self.duration) self.elapsed = 0;
        self.playing = YES;
        self.lastTick = NSProcessInfo.processInfo.systemUptime;
        self.timer = [NSTimer timerWithTimeInterval:TickInterval target:self selector:@selector(tick:)
                                           userInfo:nil repeats:YES];
        [NSRunLoop.mainRunLoop addTimer:self.timer forMode:NSRunLoopCommonModes];
    }
    [self notifyObservers];
}

- (void)seekToTime:(NSTimeInterval)seconds {
    if (!isfinite(seconds)) return;
    self.elapsed = MIN(MAX(0, seconds), self.duration);
    self.lastTick = NSProcessInfo.processInfo.systemUptime;
    [self notifyObservers];
}

- (void)selectTrackWithTitle:(NSString *)title artist:(NSString *)artist {
    self.demoSong = nil;
    self.demoPlaylistTitle = nil;
    self.selectedTitle = title;
    self.selectedArtist = artist;
    [self seekToTime:0];
}

- (void)playPreviousTrack {
    [self moveToDemoTrackAtIndex:(self.trackIndex + TrackCount - 1) % TrackCount];
}

- (void)playNextTrack {
    NSUInteger offset = 1;
    if (self.isShuffling) offset += arc4random_uniform((uint32_t)(TrackCount - 1));
    [self moveToDemoTrackAtIndex:(self.trackIndex + offset) % TrackCount];
}

- (void)moveToDemoTrackAtIndex:(NSUInteger)index {
    self.selectedTitle = nil;
    self.selectedArtist = nil;
    self.demoSong = nil;
    self.demoPlaylistTitle = nil;
    self.trackIndex = index;
    [self seekToTime:0];
}

- (void)toggleShuffle {
    self.shuffling = !self.isShuffling;
    [self notifyObservers];
}

- (void)toggleRepeat {
    self.repeating = !self.isRepeating;
    [self notifyObservers];
}

- (void)tick:(NSTimer *)timer {
    [self captureElapsedTime];
    if (self.elapsed < self.duration) {
        [self notifyObservers];
    } else if (self.isRepeating) {
        [self seekToTime:0];
    } else {
        [self playNextTrack];
    }
}

- (void)captureElapsedTime {
    NSTimeInterval now = NSProcessInfo.processInfo.systemUptime;
    self.elapsed = MIN(self.elapsed + now - self.lastTick, self.duration);
    self.lastTick = now;
}

- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay playlistTitle:(NSString *)playlistTitle {
    self.selectedTitle = song.title;
    self.selectedArtist = song.subtitle;
    self.demoSong = song;
    self.demoPlaylistTitle = playlistTitle;
    [self seekToTime:0];
    if (autoplay && !self.isPlaying) [self togglePlayback];
}

- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay {
    [self setQueue:queue selected:song autoplay:autoplay playlistTitle:nil];
}

- (void)notifyObservers {
    [NSNotificationCenter.defaultCenter postNotificationName:PlaybackServiceDidChangeNotification object:self];
    [NSNotificationCenter.defaultCenter postNotificationName:FakePlaybackServiceDidChangeNotification object:self];
}

@end
