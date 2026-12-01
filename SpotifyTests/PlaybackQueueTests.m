#import <XCTest/XCTest.h>
#import "../Spotify/Player/PlaybackService.h"
#import "../Spotify/Search/SearchItem.h"

@interface PlaybackQueueTests : XCTestCase
@end
@implementation PlaybackQueueTests
- (void)testUpcomingOrderDrivesBothTransportDirectionsInShuffleMode {
    PlaybackService *service = [[PlaybackService alloc] initForPlayback];
    NSMutableArray *songs = [NSMutableArray array];
    for (NSInteger i = 1; i <= 6; i++) {
        SearchItem *song = [[SearchItem alloc] initWithTitle:@(i).stringValue subtitle:@"" kind:SearchKindSong artworkURL:nil];
        song.songID = i;
        [songs addObject:song];
    }
    [service setQueue:songs selected:songs[2] autoplay:NO];
    [service cyclePlaybackMode];
    [service cyclePlaybackMode];
    XCTAssertTrue(service.shuffling);
    NSRange upcoming = service.upcomingRange;
    XCTAssertTrue(NSEqualRanges(upcoming, NSMakeRange(3, 3)));
    SearchItem *next = service.queue.lastObject;
    [service moveTrackFrom:NSMaxRange(upcoming) - 1 to:upcoming.location];
    [service playNextTrack];
    XCTAssertEqual(service.currentTrack, next);
    XCTAssertEqual(service.upcomingRange.length, 2u);
    [service playPreviousTrack];
    XCTAssertEqual(service.currentTrack, songs[2]);
    [service playNextTrack];
    XCTAssertEqual(service.currentTrack, next);
}

- (void)testMovingAndRemovingCurrentTrack {
    PlaybackService *service = [[PlaybackService alloc] initForPlayback];
    SearchItem *first = [[SearchItem alloc] initWithTitle:@"A" subtitle:@"" kind:SearchKindSong artworkURL:nil];
    SearchItem *second = [[SearchItem alloc] initWithTitle:@"B" subtitle:@"" kind:SearchKindSong artworkURL:nil];
    first.songID = 1;
    second.songID = 2;
    [service setQueue:@[first, second] selected:first autoplay:NO playlistTitle:@"测试"];
    [service moveTrackFrom:1 to:0];
    XCTAssertEqualObjects(service.queue, (@[second, first]));
    XCTAssertEqual(service.currentTrack, first);
    [service removeTrackAtIndex:1];
    XCTAssertEqual(service.currentTrack, second);
    XCTAssertFalse(service.playing);
    XCTAssertEqualObjects(service.playlistTitle, @"测试");
    [service removeTrackAtIndex:0];
    XCTAssertEqual(service.queue.count, 0u);
    XCTAssertNil(service.currentTrack);
}
@end
