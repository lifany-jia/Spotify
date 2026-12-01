#import "PlaybackService.h"
#import "LyricAudioMeter.h"
#import "FakePlaybackService.h"
#import "MediaRepository.h"
#import "SystemMusicSession.h"
#import <AVFoundation/AVFoundation.h>

NSNotificationName const PlaybackServiceDidChangeNotification = @"PlaybackServiceDidChangeNotification";

@interface LyricWord : NSObject
@property (nonatomic) double start;
@property (nonatomic) double duration;
@property (nonatomic) NSRange characters;
@end
@implementation LyricWord
@end

@interface PlaybackService ()
@property (nonatomic, copy, readwrite) NSString *playlistTitle;
@property (nonatomic, strong) LyricAudioMeter *meter;
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) SystemMusicSession *systemMusic;
@property (nonatomic, strong) id timeObserver;
@property (nonatomic, strong) MediaRepository *media;
@property (nonatomic, copy, readwrite) NSArray<SearchItem *> *queue;
@property (nonatomic, strong) NSTimer *sleepTimer;
@property (nonatomic, strong) SearchItem *song;
@property (nonatomic, copy, readwrite) NSArray<SearchItem *> *recentTracks;
@property (nonatomic, strong) NSURLSessionDataTask *streamRequest;
@property (nonatomic, strong) NSURLSessionDataTask *lyricsRequest;
@property (nonatomic) NSUInteger generation;
@property (nonatomic) BOOL wantsPlayback;
@property (nonatomic, strong) NSNumber *pendingSeek;
@property (nonatomic) NSUInteger seekRevision;
@property (nonatomic) BOOL resumeAfterInterruption;
@property (nonatomic, copy, readwrite) NSString *lyrics;
@property (nonatomic, copy, readwrite) NSArray<NSString *> *lyricLines;
@property (nonatomic, copy) NSArray<NSNumber *> *lyricTimes;
@property (nonatomic, copy) NSDictionary<NSNumber *, NSArray<LyricWord *> *> *wordTimings;
@property (nonatomic, copy, readwrite) NSString *statusText;
@property (nonatomic, readwrite, getter=isShuffling) BOOL shuffling;
@property (nonatomic, readwrite, getter=isRepeating) BOOL repeating;
@end

@implementation PlaybackService
+ (instancetype)sharedService {
    if ([NSProcessInfo.processInfo.arguments containsObject:@"-FakeSearch"]) return FakePlaybackService.sharedService;
    static PlaybackService *service;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ service = [[self alloc] initLive]; });
    return service;
}

- (instancetype)initForPlayback { self = [super init];
    if (self) {
        _playbackRate = 1;
        _quality = @"standard";
        _queue = @[];
    }
    return self; }

- (instancetype)initLive {
    self = [self initForPlayback];
    if (!self) return nil;
    _player = [AVPlayer new];
    _systemMusic = [[SystemMusicSession alloc] initWithPlayer:_player playback:self];
    _media = [MediaRepository new];
    __weak typeof(self) weakSelf = self;
    _timeObserver = [_player addPeriodicTimeObserverForInterval:CMTimeMake(1, 2) queue:dispatch_get_main_queue()
                                   usingBlock:^(CMTime time) { [weakSelf notify]; }];
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserver:self selector:@selector(ended:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
    [center addObserver:self selector:@selector(interrupted:) name:AVAudioSessionInterruptionNotification object:nil];
    [center addObserver:self selector:@selector(routeChanged:) name:AVAudioSessionRouteChangeNotification object:nil];
    [_player addObserver:self forKeyPath:@"currentItem.status" options:NSKeyValueObservingOptionNew context:nil];
    return self;
}

- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.player.currentItem.status == AVPlayerItemStatusFailed) {
            self.statusText = self.player.currentItem.error.localizedDescription ?: @"播放失败，点播放重试";
            self.wantsPlayback = NO;
        }
        [self notify];
    });
}

+ (NSString *)displayTime:(NSTimeInterval)seconds {
    NSInteger whole = isfinite(seconds) ? MAX(0, seconds) : 0;
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(whole / 60), (long)(whole % 60)];
}

- (SearchItem *)currentTrack { return self.song; }
- (NSString *)title { return self.song.title ?: @"选择一首歌"; }
- (NSString *)artist { return self.song.subtitle ?: @""; }
- (NSURL *)artworkURL { return self.song.artworkURL; }
- (LyricWaveform)lyricWaveform {
    if (!self.meter || self.player.timeControlStatus != AVPlayerTimeControlStatusPlaying) return (LyricWaveform){0};
    return self.meter.waveform;
}
- (float)audioLevel { return self.player.timeControlStatus == AVPlayerTimeControlStatusPlaying ? self.meter.level : 0; }
- (BOOL)isPlaying { return self.wantsPlayback; }
- (NSTimeInterval)duration {
    double duration = self.player.currentItem ? CMTimeGetSeconds(self.player.currentItem.duration) : 0;
    return isfinite(duration) && duration > 0 ? duration : self.song.duration;
}
- (NSTimeInterval)elapsed {
    if (self.pendingSeek) return self.pendingSeek.doubleValue;
    double time = CMTimeGetSeconds(self.player.currentTime);
    return isfinite(time) ? MAX(0,time) : 0;
}
- (void)notify {
    [NSNotificationCenter.defaultCenter postNotificationName:PlaybackServiceDidChangeNotification object:self];
}

- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay {
    [self setQueue:queue selected:song autoplay:autoplay playlistTitle:nil];
}

- (void)setQueue:(NSArray<SearchItem *> *)queue selected:(SearchItem *)song autoplay:(BOOL)autoplay playlistTitle:(NSString *)playlistTitle {
    if (!song.songID) return;
    BOOL newQueue = queue != self.queue;
    self.playlistTitle = playlistTitle;
    self.queue = [queue containsObject:song] ? queue : @[song];
    self.song = song;
    if (newQueue && self.isShuffling) [self shuffleUpcoming];
    self.seekRevision++;
    self.pendingSeek = nil;
    NSUInteger generation = ++self.generation;
    [self.streamRequest cancel];
    self.streamRequest = nil;
    [self.lyricsRequest cancel];
    [self.player replaceCurrentItemWithPlayerItem:nil];
    self.resumeAfterInterruption = NO;
    self.wantsPlayback = NO;
    self.statusText = nil;
    self.lyrics = @"正在加载歌词…";
    self.lyricsRequest = [self.media lyricsForSong:song.songID completion:^(NSString *lyrics) {
        if (generation != self.generation) return;
        self.lyrics = lyrics;
        [self notify];
    }];
    if (autoplay) [self togglePlayback];
    else [self notify];
}

- (void)togglePlayback {
    if (!self.song) return;
    self.resumeAfterInterruption = NO;
    self.wantsPlayback = !self.wantsPlayback;
    if (!self.wantsPlayback) {
        [self.player pause];
    } else if (self.player.currentItem && self.player.currentItem.status != AVPlayerItemStatusFailed) {
        [self startAudio];
    } else if (!self.streamRequest) {
        self.statusText = @"正在加载音频…";
        NSUInteger generation = self.generation;
        self.streamRequest = [self.media streamForSong:self.song.songID quality:self.quality completion:^(NSURL *url, NSString *error) {
            if (generation != self.generation) return;
            self.streamRequest = nil;
            self.statusText = error;
            if (url) {
                AVPlayerItem *item = [AVPlayerItem playerItemWithURL:url];
                self.meter = [LyricAudioMeter new];
                [self.meter observeItem:item];
                [self.systemMusic prepareItem:item song:self.song];
                [self.player replaceCurrentItemWithPlayerItem:item];
                if (self.pendingSeek) {
                    [self seekToTime:self.pendingSeek.doubleValue];
                }
                if (self.wantsPlayback) [self startAudio];
            } else self.wantsPlayback = NO;
            [self notify];
        }];
    }
    [self notify];
}

- (void)startAudio {
    NSError *error = nil;
    AVAudioSession *audio = AVAudioSession.sharedInstance;
    if (![audio setCategory:AVAudioSessionCategoryPlayback error:&error] || ![audio setActive:YES error:&error]) {
        self.statusText = error.localizedDescription;
        self.wantsPlayback = NO;
        return;
    }
    self.player.rate = self.playbackRate;
    [self.systemMusic activate];
    if (self.recentTracks.firstObject.songID != self.song.songID) {
        NSMutableArray *recent = [NSMutableArray arrayWithObject:self.song];
        for (SearchItem *track in self.recentTracks) {
            if (track.songID != self.song.songID && recent.count < 50) [recent addObject:track];
        }
        self.recentTracks = recent;
    }
}

- (void)seekToTime:(NSTimeInterval)seconds {
    if (!isfinite(seconds)) return;
    double duration = self.duration;
    double position = MAX(0, duration > 0 ? MIN(seconds, duration) : seconds);
    NSUInteger revision = ++self.seekRevision;
    self.pendingSeek = @(position);
    if (self.player.currentItem && self.player.currentItem.status != AVPlayerItemStatusFailed) {
        [self.player seekToTime:CMTimeMakeWithSeconds(position, 600)
                toleranceBefore:kCMTimeZero toleranceAfter:kCMTimeZero completionHandler:^(BOOL finished) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (revision != self.seekRevision) return;
                self.pendingSeek = nil;
                [self notify];
            });
        }];
    }
    [self notify];
}
- (void)setPlaybackRate:(float)rate {
    _playbackRate = rate;
    if (self.player.rate > 0) self.player.rate = rate;
    [self notify];
}

- (NSDate *)sleepDeadline { return self.sleepTimer.fireDate; }

- (void)sleepAfterMinutes:(NSInteger)minutes {
    [self.sleepTimer invalidate];
    self.sleepTimer = nil;
    if (minutes > 0) {
        self.sleepTimer = [NSTimer scheduledTimerWithTimeInterval:minutes * 60 repeats:NO block:^(NSTimer *timer) {
            self.sleepTimer = nil;
            self.resumeAfterInterruption = NO;
            if (self.isPlaying) [self togglePlayback];
            [self notify];
        }];
    }
    [self notify];
}

- (void)moveTrackFrom:(NSUInteger)from to:(NSUInteger)to {
    if (from >= self.queue.count || to >= self.queue.count || from == to) return;
    NSMutableArray *tracks = self.queue.mutableCopy;
    SearchItem *track = tracks[from];
    [tracks removeObjectAtIndex:from];
    [tracks insertObject:track atIndex:to];
    self.queue = tracks;
    [self notify];
}

- (void)removeTrackAtIndex:(NSUInteger)index {
    if (index >= self.queue.count) return;
    NSMutableArray *tracks = self.queue.mutableCopy;
    BOOL current = tracks[index] == self.currentTrack;
    [tracks removeObjectAtIndex:index];
    self.queue = tracks;
    if (current && tracks.count) {
        [self setQueue:self.queue selected:tracks[index % tracks.count] autoplay:self.isPlaying playlistTitle:self.playlistTitle];
        return;
    }
    if (current) {
        self.generation++;
        self.seekRevision++;
        [self.streamRequest cancel];
        self.streamRequest = nil;
        [self.lyricsRequest cancel];
        [self.player replaceCurrentItemWithPlayerItem:nil];
        self.song = nil;
        self.wantsPlayback = NO;
        self.resumeAfterInterruption = NO;
        self.pendingSeek = nil;
        self.playlistTitle = nil;
        self.lyrics = nil;
        self.statusText = nil;
    }
    [self notify];
}

- (NSRange)upcomingRange {
    NSUInteger current = [self.queue indexOfObject:self.currentTrack];
    if (current == NSNotFound) return NSMakeRange(self.queue.count, 0);
    return NSMakeRange(current + 1, self.queue.count - current - 1);
}

- (void)shuffleUpcoming {
    NSRange range = self.upcomingRange;
    if (range.length < 2) return;
    NSMutableArray *order = self.queue.mutableCopy;
    for (NSUInteger remaining = range.length; remaining > 1; remaining--) {
        NSUInteger random = arc4random_uniform((uint32_t)remaining);
        [order exchangeObjectAtIndex:range.location + remaining - 1 withObjectAtIndex:range.location + random];
    }
    self.queue = order;
}

- (void)playNextTrack {
    NSUInteger count = self.queue.count;
    if (!count) return;
    NSUInteger index = ([self.queue indexOfObject:self.song] + 1) % count;
    [self setQueue:self.queue selected:self.queue[index] autoplay:YES playlistTitle:self.playlistTitle];
}
- (void)playPreviousTrack {
    if (!self.queue.count) return;
    NSUInteger index = ([self.queue indexOfObject:self.song] + self.queue.count - 1) % self.queue.count;
    [self setQueue:self.queue selected:self.queue[index] autoplay:YES playlistTitle:self.playlistTitle];
}
- (void)cyclePlaybackMode {
    BOOL wasRepeating = self.isRepeating;
    self.repeating = !self.isShuffling && !wasRepeating;
    self.shuffling = wasRepeating;
    if (self.shuffling) [self shuffleUpcoming];
    [self notify];
}

- (void)setLyrics:(NSString *)lyrics {
    _lyrics = [lyrics copy];
    NSRegularExpression *stamp = [NSRegularExpression regularExpressionWithPattern:@"\\[(\\d+):(\\d+(?:\\.\\d+)?)\\]" options:0 error:nil];
    NSMutableDictionary<NSNumber *, NSString *> *timed = [NSMutableDictionary dictionary];
    NSRegularExpression *lineStamp = [NSRegularExpression regularExpressionWithPattern:@"^\\[(\\d+),\\d+\\]" options:0 error:nil];
    NSRegularExpression *wordStamp = [NSRegularExpression regularExpressionWithPattern:@"\\((\\d+),(\\d+),\\d+\\)" options:0 error:nil];
    NSMutableDictionary *wordTimings = [NSMutableDictionary dictionary];
    NSMutableArray *plain = [NSMutableArray array];
    for (NSString *line in [lyrics componentsSeparatedByCharactersInSet:NSCharacterSet.newlineCharacterSet]) {
        NSRange full = NSMakeRange(0, line.length);
        NSTextCheckingResult *header = [lineStamp firstMatchInString:line options:0 range:full];
        if (header) {
            NSNumber *start = @([[line substringWithRange:[header rangeAtIndex:1]] doubleValue] / 1000);
            NSArray<NSTextCheckingResult *> *tokens = [wordStamp matchesInString:line options:0 range:full];
            NSMutableString *text = [NSMutableString string];
            NSMutableArray *words = [NSMutableArray array];
            for (NSUInteger i = 0; i < tokens.count; i++) {
                NSTextCheckingResult *token = tokens[i];
                NSUInteger begin = NSMaxRange(token.range);
                NSUInteger end = i + 1 < tokens.count ? tokens[i + 1].range.location : line.length;
                LyricWord *word = [LyricWord new];
                word.start = [[line substringWithRange:[token rangeAtIndex:1]] doubleValue] / 1000;
                word.duration = [[line substringWithRange:[token rangeAtIndex:2]] doubleValue] / 1000;
                word.characters = NSMakeRange(text.length, end - begin);
                [text appendString:[line substringWithRange:NSMakeRange(begin, end - begin)]];
                [words addObject:word];
            }
            if (text.length) {
                timed[start] = text;
                wordTimings[start] = words;
            }
            continue;
        }
        NSArray<NSTextCheckingResult *> *matches = [stamp matchesInString:line options:0 range:NSMakeRange(0, line.length)];
        NSString *text = [[line substringFromIndex:NSMaxRange(matches.lastObject.range)] stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (!text.length) continue;
        if (!matches.count && ![text hasPrefix:@"["]) [plain addObject:text];
        for (NSTextCheckingResult *match in matches) {
            double minutes = [[line substringWithRange:[match rangeAtIndex:1]] doubleValue];
            double seconds = [[line substringWithRange:[match rangeAtIndex:2]] doubleValue];
            timed[@(60 * minutes + seconds)] = text;
        }
    }
    self.wordTimings = wordTimings;
    self.lyricTimes = [timed.allKeys sortedArrayUsingSelector:@selector(compare:)];
    self.lyricLines = timed.count ? [timed objectsForKeys:self.lyricTimes notFoundMarker:@""] : plain;
}

- (NSNumber *)timeForLyricAtIndex:(NSInteger)index {
    return index >= 0 && index < (NSInteger)self.lyricTimes.count ? self.lyricTimes[index] : nil;
}

- (double)sungTextFractionAtIndex:(NSInteger)index time:(NSTimeInterval)time {
    NSNumber *lineStart = [self timeForLyricAtIndex:index];
    if (!lineStart) return 1;
    NSArray *words = self.wordTimings[lineStart];
    if (!words.count) {
        NSNumber *next = [self timeForLyricAtIndex:index + 1];
        double end = next ? next.doubleValue : self.duration;
        double span = end - lineStart.doubleValue;
        return span > 0 ? MIN(1, MAX(0, (time - lineStart.doubleValue) / span)) : (time >= lineStart.doubleValue);
    }
    for (LyricWord *word in words) {
        if (time >= word.start + word.duration) continue;
        double phase = word.duration > 0 ? MAX(0, (time - word.start) / word.duration) : 0;
        return (word.characters.location + word.characters.length * phase) / self.lyricLines[index].length;
    }
    return 1;
}

- (void)playFromLyricAtIndex:(NSInteger)index {
    NSNumber *start = [self timeForLyricAtIndex:index];
    if (!start) return;
    [self seekToTime:start.doubleValue];
    if (!self.isPlaying) [self togglePlayback];
}

- (NSInteger)lyricIndexAtTime:(NSTimeInterval)time {
    NSUInteger after = [self.lyricTimes indexOfObject:@(time) inSortedRange:NSMakeRange(0, self.lyricTimes.count)
        options:NSBinarySearchingInsertionIndex | NSBinarySearchingLastEqual usingComparator:^NSComparisonResult(NSNumber *a, NSNumber *b) {
            return [a compare:b];
        }];
    return (NSInteger)after - 1;
}

- (void)toggleShuffle { self.shuffling = !self.shuffling; if (self.shuffling) [self shuffleUpcoming]; [self notify]; }
- (void)toggleRepeat { self.repeating = !self.repeating; [self notify]; }
- (void)ended:(NSNotification *)note {
    if (note.object != self.player.currentItem || !self.wantsPlayback) return;
    if (self.repeating) {
        [self seekToTime:0];
        self.player.rate = self.playbackRate;
    } else [self playNextTrack];
}
- (void)interrupted:(NSNotification *)note {
    dispatch_async(dispatch_get_main_queue(), ^{
        if ([note.userInfo[AVAudioSessionInterruptionTypeKey] integerValue] == AVAudioSessionInterruptionTypeBegan) {
            self.resumeAfterInterruption = self.wantsPlayback;
            self.wantsPlayback = NO;
            [self.player pause];
        } else if (self.resumeAfterInterruption &&
                   ([note.userInfo[AVAudioSessionInterruptionOptionKey] integerValue] & AVAudioSessionInterruptionOptionShouldResume)) {
            [self togglePlayback];
        }
        [self notify];
    });
}
- (void)routeChanged:(NSNotification *)note {
    if ([note.userInfo[AVAudioSessionRouteChangeReasonKey] integerValue] == AVAudioSessionRouteChangeReasonOldDeviceUnavailable) {
        dispatch_async(dispatch_get_main_queue(), ^{
            self.resumeAfterInterruption = NO;
            if (self.wantsPlayback) [self togglePlayback];
        });
    }
}
@end
