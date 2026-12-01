#import <XCTest/XCTest.h>
#import "../Spotify/Player/LyricAudioMeter.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>
#import "../Spotify/Player/SystemMusicSession.h"
#import "../Spotify/Theme/SpotifyTheme.h"
#import "../Spotify/Player/FakePlaybackService.h"
#import "../Spotify/Search/FakeSearchService.h"

#import "../Spotify/Home/HomeViewController.h"

@interface HomeFeedFixture : HomeViewController
@property (nonatomic) NSUInteger loadCount;
@end

@implementation HomeFeedFixture
// Suppress the initial network request to inspect the completed, empty feed.
- (void)loadHome { self.loadCount++; }
@end

@interface SpotifyTests : XCTestCase
@end

@implementation SpotifyTests

- (void)testElapsedKeepsLatestSeekWhileWaitingForAudio {
    PlaybackService *service = [[PlaybackService alloc] initForPlayback];
    [service seekToTime:80];
    XCTAssertEqual(service.elapsed, 80);
    [service seekToTime:12];
    XCTAssertEqual(service.elapsed, 12);
}

- (void)testLyricWaveformKeepsShortStereoPulseInItsOwnBar {
    float samples[LyricWaveformCount * 4] = {0};
    samples[17 * 4 + 1] = -1;
    LyricWaveform wave = LyricMeasureWaveform(samples, LyricWaveformCount * 2, 2);
    for (NSUInteger i = 0; i < LyricWaveformCount; i++) {
        if (i == 17) XCTAssertGreaterThan(wave.bars[i], 0.75);
        else XCTAssertEqual(wave.bars[i], 0);
    }
}

- (void)testLyricAudioLevelMeasuresEnergyAcrossBothPolarities {
    float signal[] = {-0.2f, 0.2f};
    float silence[] = {0, 0};
    XCTAssertEqual(LyricSampleLevel(silence, 2), 0);
    XCTAssertEqualWithAccuracy(LyricSampleLevel(signal, 2), 0.5, 0.001);
}

- (void)testSystemMusicUsesCurrentSongMetadataWithoutArtwork {
    SearchItem *song = [[SearchItem alloc] initWithTitle:@"冬天又来临" subtitle:@"罗言" kind:SearchKindSong artworkURL:nil];
    AVPlayerItem *item = [AVPlayerItem playerItemWithURL:[NSURL fileURLWithPath:@"/sample.mp3"]];
    [[SystemMusicSession new] prepareItem:item song:song];
    XCTAssertEqualObjects(item.nowPlayingInfo[MPMediaItemPropertyTitle], song.title);
    XCTAssertEqualObjects(item.nowPlayingInfo[MPMediaItemPropertyArtist], song.subtitle);
}

- (void)testWordHighlightWaitsAcrossVocalPauses {
    PlaybackService *service = [[PlaybackService alloc] initForPlayback];
    [service setValue:@"[1000,4000](1000,500,0)你(3000,2000,0)好" forKey:@"lyrics"];
    XCTAssertEqualObjects(service.lyricLines.firstObject, @"你好");
    XCTAssertEqualWithAccuracy([service sungTextFractionAtIndex:0 time:1.25], 0.25, 0.001);
    XCTAssertEqualWithAccuracy([service sungTextFractionAtIndex:0 time:2.5], 0.5, 0.001);
    XCTAssertEqualWithAccuracy([service sungTextFractionAtIndex:0 time:4], 0.75, 0.001);
    XCTAssertEqual([service sungTextFractionAtIndex:0 time:5], 1);
}

- (void)testLyricsFollowTimestampsAndPlaybackModesCycle {
    PlaybackService *service = [[PlaybackService alloc] initForPlayback];
    [service setValue:@"[00:05.50][00:20.00]副歌\n[00:01.00]开头" forKey:@"lyrics"];
    XCTAssertEqualObjects(service.lyricLines, (@[@"开头", @"副歌", @"副歌"]));
    XCTAssertNil([service timeForLyricAtIndex:-1]);
    XCTAssertNil([service timeForLyricAtIndex:3]);
    XCTAssertEqualObjects([service timeForLyricAtIndex:1], @5.5);
    [service playFromLyricAtIndex:2];
    XCTAssertEqualObjects([service valueForKey:@"pendingSeek"], @20);
    XCTAssertEqual([service sungTextFractionAtIndex:0 time:0], 0);
    XCTAssertEqualWithAccuracy([service sungTextFractionAtIndex:0 time:3.25], 0.5, 0.001);
    XCTAssertEqual([service lyricIndexAtTime:0], -1);
    XCTAssertEqual([service lyricIndexAtTime:5.5], 1);
    XCTAssertEqual([service lyricIndexAtTime:21], 2);
    [service cyclePlaybackMode];
    XCTAssertTrue(service.isRepeating);
    [service cyclePlaybackMode];
    XCTAssertTrue(service.isShuffling);
    XCTAssertFalse(service.isRepeating);
    [service cyclePlaybackMode];
    XCTAssertFalse(service.isRepeating || service.isShuffling);
}

- (void)testPlayerColorUsesDominantCoverRegionAndDarkensBrightArtwork {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(32, 32)];
    UIImage *cover = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [UIColor.redColor setFill];
        UIRectFill(CGRectMake(0, 0, 32, 32));
        [UIColor.blueColor setFill];
        UIRectFill(CGRectMake(0, 0, 8, 32));
    }];
    CGFloat red, green, blue;
    XCTAssertTrue([[SpotifyTheme playerColorForArtwork:cover] getRed:&red green:&green blue:&blue alpha:NULL]);
    XCTAssertGreaterThan(red, 0.3);
    XCTAssertLessThan(red, 0.5);
    XCTAssertLessThan(green, 0.01);
    XCTAssertLessThan(blue, 0.01);
    XCTAssertEqualObjects([SpotifyTheme playerColorForArtwork:nil], SpotifyTheme.playerColor);
}

- (void)testPlayerColorKeepsVividAccentOnNeutralCover {
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(32, 32)];
    UIImage *cover = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [UIColor.lightGrayColor setFill];
        UIRectFill(CGRectMake(0, 0, 32, 32));
        [[UIColor colorWithRed:0 green:0.6 blue:1 alpha:1] setFill];
        UIRectFill(CGRectMake(8, 8, 8, 8));
    }];
    CGFloat red, green, blue;
    XCTAssertTrue([[SpotifyTheme playerColorForArtwork:cover] getRed:&red green:&green blue:&blue alpha:NULL]);
    XCTAssertLessThan(red, 0.02);
    XCTAssertGreaterThan(blue, 0.3);
    XCTAssertLessThan(blue, 0.5);
    XCTAssertEqualWithAccuracy(green, blue * 0.6, 0.03);
}

- (void)testLocalLikesUseExistingSongIdentifierAcrossViews {
    SearchItem *search = [[SearchItem alloc] initWithTitle:@"搜索" subtitle:@"" kind:SearchKindSong artworkURL:nil];
    SearchItem *player = [[SearchItem alloc] initWithTitle:@"播放" subtitle:@"" kind:SearchKindSong artworkURL:nil];
    search.songID = player.songID = 9876543210123;
    NSString *key = @"search.liked.9876543210123";
    [NSUserDefaults.standardUserDefaults setBool:YES forKey:key];
    XCTAssertTrue(player.isLocallyLiked);
    player.locallyLiked = NO;
    XCTAssertFalse(search.isLocallyLiked);
    [NSUserDefaults.standardUserDefaults removeObjectForKey:key];
}

- (void)testEmptyRecommendationsRetainShortcutAndSectionPlaceholders {
    HomeFeedFixture *home = [HomeFeedFixture new];
    [home loadViewIfNeeded];
    [home performSelector:@selector(renderFeed)];
    UIScrollView *feedScroll = [home valueForKey:@"feedScroll"];
    NSUInteger initialLoads = home.loadCount;
    XCTAssertNotNil(feedScroll.refreshControl);
    [feedScroll.refreshControl sendActionsForControlEvents:UIControlEventValueChanged];
    XCTAssertEqual(home.loadCount, initialLoads + 1);
    UIStackView *feed = [home valueForKey:@"feed"];
    XCTAssertEqual(feed.arrangedSubviews.count, 3);
    if (feed.arrangedSubviews.count != 3) return;
    UIStackView *grid = (UIStackView *)feed.arrangedSubviews.firstObject;
    XCTAssertEqual(grid.arrangedSubviews.count, 3);
    for (UIStackView *section in [feed.arrangedSubviews subarrayWithRange:NSMakeRange(1, 2)]) {
        UIStackView *header = (UIStackView *)section.arrangedSubviews.firstObject;
        XCTAssertEqual(header.arrangedSubviews.count, 1);
        XCTAssertTrue([header.arrangedSubviews.firstObject isKindOfClass:UILabel.class]);
        UIScrollView *scroll = (UIScrollView *)section.arrangedSubviews.lastObject;
        UIStackView *cards = (UIStackView *)scroll.subviews.firstObject;
        XCTAssertEqual(cards.arrangedSubviews.count, 4);
        XCTAssertFalse(scroll.userInteractionEnabled);
    }
}

- (void)testSuggestionsPreferPrefixAndStayWithinLimit {
    NSArray<NSString *> *suggestions = [FakeSearchService suggestionsForQuery:@" Blue "];
    XCTAssertEqualObjects(suggestions.firstObject, @"Blue Hours");
    XCTAssertEqual(suggestions.count, 7);
    XCTAssertEqual([FakeSearchService suggestionsForQuery:@"   "].count, 0);
    NSArray<SearchItem *> *songs = [FakeSearchService resultsForQuery:@"Midnight   Blue" kind:SearchKindSong];
    XCTAssertEqualObjects(songs.firstObject.title, @"Midnight Transit");
}

- (void)testSuggestedAlbumResolvesToPlayableSong {
    NSArray<SearchItem *> *items = [FakeSearchService previewItemsForQuery:@"Blue Hours"];
    XCTAssertEqual(items[1].kind, SearchKindAlbum);
    SearchItem *song = [FakeSearchService playableSongForItem:items[1]];
    XCTAssertEqualObjects(song.title, @"Midnight Transit");
    XCTAssertEqualObjects(song.subtitle, @"Blue Hours");
}

- (void)testRecentSearchMovesKeywordToFrontWithoutDuplicates {
    NSString *suite = NSUUID.UUID.UUIDString;
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:suite];
    [self addTeardownBlock:^{ [defaults removePersistentDomainForName:suite]; }];
    RecentSearchHistory *(^reload)(void) = ^{
        return [[RecentSearchHistory alloc] initWithDefaults:[[NSUserDefaults alloc] initWithSuiteName:suite]];
    };
    RecentSearchHistory *history = reload();
    XCTAssertEqual(history.queries.count, 0);
    [history recordQuery:@" Midnight Transit "];
    XCTAssertEqualObjects(reload().queries, @[@"Midnight Transit"]);
    [history recordQuery:@"Blue Hours"];
    [history recordQuery:@"midnight transit"];
    XCTAssertEqualObjects(reload().queries, (@[@"midnight transit", @"Blue Hours"]));
    [history removeQuery:@"MIDNIGHT TRANSIT"];
    XCTAssertEqualObjects(reload().queries, @[@"Blue Hours"]);
    [history removeAllQueries];
    XCTAssertEqual(reload().queries.count, 0);
}

- (void)testSongPaginationPreservesOrderAndStopsAtEnd {
    NSArray<SearchItem *> *matches = [FakeSearchService resultsForQuery:@" 华语 " kind:SearchKindSong];
    XCTAssertGreaterThan(matches.count, 10);
    NSArray<SearchItem *> *firstPage = [FakeSearchService songPageFromResults:matches offset:0];
    XCTAssertEqual(firstPage.count, 10);
    NSArray<SearchItem *> *secondPage = [FakeSearchService songPageFromResults:matches offset:firstPage.count];
    XCTAssertGreaterThan(secondPage.count, 0);
    XCTAssertEqualObjects([firstPage arrayByAddingObjectsFromArray:secondPage], matches);
    XCTAssertEqual([FakeSearchService songPageFromResults:matches offset:matches.count].count, 0);
    XCTAssertEqual([FakeSearchService songPageFromResults:matches offset:NSUIntegerMax].count, 0);
}

- (void)testFakePlaybackTicksAndKeepsPositionWhenPaused {
    FakePlaybackService *service = FakePlaybackService.sharedService;
    XCTAssertEqual(service, FakePlaybackService.sharedService);
    if (service.isPlaying) [service togglePlayback];
    [service seekToTime:12];

    [self expectationForNotification:FakePlaybackServiceDidChangeNotification object:service
                             handler:^BOOL(NSNotification *notification) {
        return service.elapsed > 12 && service.isPlaying;
    }];
    [service togglePlayback];
    [self waitForExpectationsWithTimeout:2 handler:nil];
    [service togglePlayback];

    NSTimeInterval pausedTime = service.elapsed;
    XCTAssertGreaterThan(pausedTime, 12);
    XCTAssertFalse(service.isPlaying);
    XCTestExpectation *unexpectedTick = [self expectationForNotification:FakePlaybackServiceDidChangeNotification
                                                                    object:service handler:nil];
    unexpectedTick.inverted = YES;
    [self waitForExpectationsWithTimeout:0.35 handler:nil];
    XCTAssertEqual(service.elapsed, pausedTime);
    [service seekToTime:0];
}

- (void)testFakePlaybackClampsSeekAndResetsProgressOnTrackChange {
    FakePlaybackService *service = FakePlaybackService.sharedService;
    if (service.isPlaying) [service togglePlayback];
    if (service.isShuffling) [service toggleShuffle];
    NSString *firstTitle = service.title;

    [service seekToTime:-1];
    XCTAssertEqual(service.elapsed, 0);
    [service seekToTime:service.duration + 10];
    XCTAssertEqual(service.elapsed, service.duration);
    [service playNextTrack];
    XCTAssertNotEqualObjects(service.title, firstTitle);
    XCTAssertEqual(service.elapsed, 0);
    [service playPreviousTrack];
    XCTAssertEqualObjects(service.title, firstTitle);
}

@end
