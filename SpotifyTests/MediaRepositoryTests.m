#import <XCTest/XCTest.h>
#import "../Spotify/Player/MediaRepository.h"

@interface MediaRepositoryTests : XCTestCase
@end
@implementation MediaRepositoryTests
- (void)testRecommendationsKeepPlayableSongIdentifierAndCover {
    NSDictionary *song = @{@"id": @123, @"name": @"夜", @"duration": @3000, @"artists": @[@{@"name": @"林"}]};
    NSDictionary *entry = @{@"id": @999, @"picUrl": @"http://example.com/cover.jpg", @"song": song,
                            @"program": @{@"mainSong": song, @"dj": @{@"nickname": @"电台"}}};
    for (NSNumber *podcasts in @[@YES, @NO]) {
        NSArray *tracks = [MediaRepository tracksFromRecommendations:@[NSNull.null, entry] podcasts:podcasts.boolValue];
        XCTAssertEqual(tracks.count, 1);
        SearchItem *track = tracks.firstObject;
        XCTAssertEqual(track.songID, 123);
        XCTAssertEqual(track.duration, 3);
        XCTAssertEqualObjects(track.subtitle, podcasts.boolValue ? @"电台" : @"林");
        XCTAssertEqualObjects(track.artworkURL.scheme, @"https");
    }
}
- (void)testPlaylistShelvesReadTheirOwnEnvelope {
    NSDictionary *row = @{@"id": @712, @"name": @"榜单", @"coverImgUrl": @"http://example.com/chart"};
    NSDictionary *keys = @{@(HomeShelfDailyPlaylists): @"recommend", @(HomeShelfRecommended): @"result",
                           @(HomeShelfQuality): @"playlists", @(HomeShelfCharts): @"list"};
    for (NSNumber *shelf in keys) {
        NSDictionary *response = @{keys[shelf]: @[NSNull.null, row]};
        NSArray *items = [MediaRepository itemsFromResponse:response shelf:shelf.integerValue];
        XCTAssertEqual(items.count, 1);
        HomePlaylist *playlist = items.firstObject;
        XCTAssertEqual(playlist.kind, SearchKindPlaylist);
        XCTAssertEqual(playlist.playlistID, 712);
        XCTAssertEqualObjects(playlist.artworkURL.scheme, @"https");
    }
}

- (void)testDailySongsReadAlbumArtistsAndDuration {
    NSDictionary *song = @{@"id": @87, @"name": @"晨光", @"dt": @3200, @"ar": @[@{@"name": @"林", @"id": @51}, @{@"name": @"方", @"id": @72}],
                           @"al": @{@"picUrl": @"http://example.com/album"}};
    NSDictionary *response = @{@"data": @{@"dailySongs": @[NSNull.null, song]}};
    NSArray *items = [MediaRepository itemsFromResponse:response shelf:HomeShelfDailySongs];
    XCTAssertEqual(items.count, 1);
    SearchItem *track = items.firstObject;
    XCTAssertEqual(track.songID, 87);
    XCTAssertEqualWithAccuracy(track.duration, 3.2, 0.001);
    XCTAssertEqualObjects(track.subtitle, @"林, 方");
    XCTAssertEqual(track.artistID, 51);
    XCTAssertEqualObjects(track.artworkURL.scheme, @"https");
}
@end
