#import <XCTest/XCTest.h>
#import "../Spotify/Library/LibrarySearch.h"
#import "../Spotify/Library/LibraryStore.h"
@interface LibraryStoreTests : XCTestCase
@end
@implementation LibraryStoreTests
- (void)testLibrarySearchMatchesPinyinInitialsAndMultipleTokens {
    NSDictionary *artist = @{@"title":@"周杰伦", @"detail":@"艺人"};
    NSArray *rows = @[artist, @{@"title":@"添加艺人", @"action":@"添加艺人"}];
    for (NSString *query in @[@"ＺＪＬ", @"zhoujie", @"艺人 杰伦"]) XCTAssertEqualObjects(LibrarySearchRows(rows,query), (@[artist]));
    XCTAssertEqual(LibrarySearchRows(rows,@"杰伦 播客").count,0);
}
- (void)testFirstSavedItemSuppliesMostRecentArtwork {
    NSString *key = NSUUID.UUID.UUIDString;
    for (NSString *name in @[@"first",@"latest"]) {
        NSURL *url = [NSURL URLWithString:[@"https://example.org/" stringByAppendingString:name]];
        SearchItem *song = [[SearchItem alloc] initWithTitle:name subtitle:@"" kind:SearchKindSong artworkURL:url];
        [LibraryStore setItem:song saved:YES in:key];
    }
    NSArray *songs = [LibraryStore itemsIn:key];
    XCTAssertEqualObjects([[songs.firstObject artworkURL] lastPathComponent],@"latest");
    for (SearchItem *song in songs) [LibraryStore setItem:song saved:NO in:key];
}
- (void)testSavingSameSongTwiceRetainsOnePlayableCopy {
    NSString *key = NSUUID.UUID.UUIDString;
    SearchItem *song = [[SearchItem alloc] initWithTitle:@"测试" subtitle:@"艺人" kind:SearchKindSong artworkURL:nil];
    song.songID = 42;
    [LibraryStore setItem:song saved:YES in:key];
    [LibraryStore setItem:song saved:YES in:key];
    NSArray<SearchItem *> *songs = [LibraryStore itemsIn:key];
    XCTAssertEqual(songs.count,1);
    XCTAssertEqual(songs.firstObject.songID,42);
    [LibraryStore setItem:song saved:NO in:key];
    XCTAssertFalse([LibraryStore contains:song in:key]);
}
@end
