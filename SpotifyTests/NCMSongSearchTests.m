#import <XCTest/XCTest.h>
#import "../Spotify/Networking/NCMAPIClient.h"
#import "../Spotify/Search/FakeSearchService.h"
#import "../Spotify/Search/NCMSearchModels.h"
#import "../Spotify/Search/NCMSearchService.h"
#import "../Spotify/Search/SearchRepository.h"

@interface CloudSearchFixtureProtocol : NSURLProtocol
@end

@implementation CloudSearchFixtureProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return [request.URL.host isEqualToString:@"ncm.test"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

- (void)startLoading {
    NSURLComponents *url = [NSURLComponents componentsWithURL:self.request.URL resolvingAgainstBaseURL:NO];
    NSMutableDictionary *query = [NSMutableDictionary dictionary];
    for (NSURLQueryItem *item in url.queryItems) query[item.name] = item.value;
    NSData *body;
    if ([query[@"keywords"] isEqual:@"timeout"] || [query[@"keywords"] isEqual:@"offline"]) {
        NSInteger code = [query[@"keywords"] isEqual:@"timeout"]
            ? NSURLErrorTimedOut : NSURLErrorNotConnectedToInternet;
        [self.client URLProtocol:self didFailWithError:[NSError errorWithDomain:NSURLErrorDomain code:code userInfo:nil]];
        return;
    }
    if ([query[@"type"] isEqual:@"1014"] && [query[@"keywords"] isEqual:@"video"]) {
        NSDictionary *video = @{@"title": @"夜车", @"coverUrl": @"http://example.com/video.jpg"};
        body = [NSJSONSerialization dataWithJSONObject:@{@"code": @200, @"result": @{@"videos": @[video]}}
                                              options:0 error:nil];
    } else if (![self.request.HTTPMethod isEqual:@"GET"] || ![url.path isEqual:@"/cloudsearch"] ||
        ![query[@"type"] isEqual:@"1"] || [self.request valueForHTTPHeaderField:@"Cookie"]) {
        body = [@"{\"code\":400}" dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([query[@"keywords"] isEqual:@"窗边 & 夜车"]) {
        NSURL *fixture = [[NSBundle bundleForClass:self.class] URLForResource:@"CloudSearch" withExtension:@"json"];
        body = fixture ? [NSData dataWithContentsOfURL:fixture] : nil;
    } else if ([query[@"keywords"] isEqual:@"empty"]) {
        body = [@"{\"code\":200,\"result\":{\"songCount\":0}}" dataUsingEncoding:NSUTF8StringEncoding];
    } else if ([query[@"keywords"] isEqual:@"malformed"]) {
        body = [@"{\"code\":200,\"result\":{\"songs\":[null]}}" dataUsingEncoding:NSUTF8StringEncoding];
    } else {
        body = [@"{\"code\":503}" dataUsingEncoding:NSUTF8StringEncoding];
    }
    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:self.request.URL statusCode:200
                                                          HTTPVersion:@"HTTP/1.1"
                                                         headerFields:@{@"Content-Type": @"application/json"}];
    [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    if (body) [self.client URLProtocol:self didLoadData:body];
    [self.client URLProtocolDidFinishLoading:self];
}

- (void)stopLoading {}

@end

@interface NCMSongSearchTests : XCTestCase
@end

@implementation NCMSongSearchTests

- (id<SearchService>)fixtureService {
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.protocolClasses = @[CloudSearchFixtureProtocol.class];
    NCMAPIClient *client = [[NCMAPIClient alloc] initWithBaseURL:[NSURL URLWithString:@"https://ncm.test"]
                                          sessionConfiguration:configuration];
    return [[NCMSearchService alloc] initWithRepository:[[SearchRepository alloc] initWithAPIClient:client]];
}

- (void)testCloudSearchParsesSongsFromLocalJSON {
    XCTestExpectation *finished = [self expectationWithDescription:@"Search result"];
    [[self fixtureService] searchSongsForQuery:@"  窗边 & 夜车  " completion:^(NSArray<NCMSong *> *songs, NSError *error) {
        XCTAssertTrue(NSThread.isMainThread);
        XCTAssertNil(error);
        XCTAssertEqual(songs.count, 2);
        NCMSong *song = songs.firstObject;
        XCTAssertEqual(song.songID, INT64_C(4567890123));
        XCTAssertEqualObjects(song.name, @"窗边");
        XCTAssertEqualObjects([song.artists valueForKey:@"name"], (@[@"海盐电台", @"周屿"]));
        XCTAssertEqual(song.artists.firstObject.artistID, 101);
        XCTAssertEqual(song.album.albumID, 201);
        XCTAssertEqualObjects(song.album.name, @"潮汐");
        XCTAssertEqualObjects(song.album.artworkURL.absoluteString, @"https://example.com/album.jpg?size=300");
        XCTAssertNil(songs.lastObject.album);
        [finished fulfill];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testVideoFilterLoadsVideoTitlesAndArtwork {
    XCTestExpectation *finished = [self expectationWithDescription:@"Video results"];
    [[self fixtureService] searchResultsForQuery:@"video" kind:SearchKindVideo offset:0
        completion:^(NSArray<SearchItem *> *items, BOOL hasMore, NSError *error) {
            XCTAssertNil(error);
            XCTAssertEqualObjects(items.firstObject.title, @"夜车");
            XCTAssertEqualObjects(items.firstObject.artworkURL.scheme, @"https");
            XCTAssertEqual(items.firstObject.kind, SearchKindVideo);
            [finished fulfill];
        }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testEmptySearchReturnsAnEmptyList {
    XCTestExpectation *finished = [self expectationWithDescription:@"Empty result"];
    [[self fixtureService] searchSongsForQuery:@"empty" completion:^(NSArray<NCMSong *> *songs, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqualObjects(songs, @[]);
        [finished fulfill];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testSearchReturnsUnifiedErrors {
    NSDictionary<NSString *, NSNumber *> *expected = @{
        @"rejected": @(NCMAPIErrorRejected),
        @"timeout": @(NCMAPIErrorTimedOut),
        @"offline": @(NCMAPIErrorRequestFailed),
        @"malformed": @(NCMAPIErrorInvalidResponse)
    };
    id<SearchService> service = [self fixtureService];
    for (NSString *query in expected) {
        XCTestExpectation *finished = [self expectationWithDescription:query];
        [service searchSongsForQuery:query completion:^(NSArray<NCMSong *> *songs, NSError *error) {
            XCTAssertNil(songs);
            XCTAssertEqualObjects(error.domain, NCMAPIErrorDomain);
            XCTAssertEqual(error.code, expected[query].integerValue);
            if (error.code == NCMAPIErrorRejected) {
                XCTAssertEqualObjects(error.userInfo[NCMAPIResponseCodeKey], @503);
            }
            [finished fulfill];
        }];
    }
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

- (void)testFakeServiceSuppliesMatchingSongsThroughTheSameProtocol {
    id<SearchService> service = [FakeSearchService new];
    XCTestExpectation *finished = [self expectationWithDescription:@"Fake search result"];
    [service searchSongsForQuery:@"Midnight Blue" completion:^(NSArray<NCMSong *> *songs, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(songs.count, 1);
        XCTAssertEqualObjects(songs.firstObject.name, @"Midnight Transit");
        XCTAssertEqualObjects(songs.firstObject.artists.firstObject.name, @"Blue Hours");
        [finished fulfill];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
}

@end
