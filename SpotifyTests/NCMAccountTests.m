#import <XCTest/XCTest.h>
#import "../Spotify/Auth/NCMCookieStore.h"
#import "../Spotify/Auth/NCMQRLoginFlow.h"
#import "../Spotify/Library/NCMLibraryService.h"
#import "../Spotify/Library/NCMPlaylistRepository.h"
#import "../Spotify/Library/NCMLikedSongsRepository.h"
#import "../Spotify/Networking/NCMAPIClient.h"
#import "../Spotify/Search/SearchItem.h"

@interface NCMAccountFixtureProtocol : NSURLProtocol
@end

@implementation NCMAccountFixtureProtocol

static NSUInteger checkCount;

+ (BOOL)canInitWithRequest:(NSURLRequest *)request {
    return [request.URL.host hasSuffix:@"account.test"];
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request {
    return request;
}

- (void)startLoading {
    NSURLComponents *components = [NSURLComponents componentsWithURL:self.request.URL resolvingAgainstBaseURL:NO];
    NSMutableDictionary *query = [NSMutableDictionary dictionary];
    for (NSURLQueryItem *item in components.queryItems) query[item.name] = item.value;

    NSDictionary *payload = @{@"code": @400};
    NSString *cookie = [self.request valueForHTTPHeaderField:@"Cookie"];
    BOOL bypass = [[self.request valueForHTTPHeaderField:@"X-Apicache-Bypass"] isEqual:@"true"];
    if ([components.path hasPrefix:@"/login/qr/"] && bypass && !cookie &&
        [query[@"timestamp"] longLongValue] > 0 && [query[@"noCookie"] isEqual:@"true"]) {
        if ([components.path isEqual:@"/login/qr/key"]) {
            @synchronized (NCMAccountFixtureProtocol.class) { checkCount = 0; }
            payload = @{@"code": @200, @"data": @{@"unikey": [components.host isEqual:@"expired.account.test"] ? @"expired-key" : @"fixture-key"}};
        } else if ([components.path isEqual:@"/login/qr/create"] && [@[@"fixture-key", @"expired-key"] containsObject:query[@"key"] ?: @""]) {
            payload = @{@"code": @200, @"data": @{@"qrimg": @"data:image/png;base64,AA=="}};
        } else if ([components.path isEqual:@"/login/qr/check"] && [@[@"fixture-key", @"expired-key"] containsObject:query[@"key"] ?: @""]) {
            NSNumber *status;
            @synchronized (NCMAccountFixtureProtocol.class) {
                NSArray *states = @[@801, @802, @803, @800];
                status = [query[@"key"] isEqual:@"expired-key"] ? @800 : states[MIN(checkCount, states.count - 1)];
                checkCount += 1;
            }
            payload = status.integerValue == 803 ? @{@"code": status, @"cookie": @"MUSIC_U=fixture; Path=/; HttpOnly"}
                                                 : @{@"code": status};
        }
    } else if ([components.path isEqual:@"/user/playlist"] && [query[@"uid"] isEqual:@"7"]) {
        payload = @{@"code": @200, @"playlist": @[
            @{@"id": @42, @"userId": @7, @"name": @"自己的歌单"},
            @{@"id": @43, @"userId": @8, @"name": @"收藏的歌单"}]};
    } else if ([components.path isEqual:@"/playlist/tracks"] && [self.request.HTTPMethod isEqual:@"POST"]) {
        NSData *body = self.request.HTTPBody;
        if (!body && self.request.HTTPBodyStream) {
            NSInputStream *stream = self.request.HTTPBodyStream;
            [stream open];
            uint8_t bytes[512];
            NSInteger count = [stream read:bytes maxLength:sizeof(bytes)];
            if (count > 0) body = [NSData dataWithBytes:bytes length:count];
            [stream close];
        }
        NSString *form = [[NSString alloc] initWithData:body encoding:NSUTF8StringEncoding];
        if ([form containsString:@"op=add"] && [form containsString:@"pid=42"] && [form containsString:@"tracks=123"]) {
            payload = @{@"status": @200, @"body": @{@"code": @200}};
        }
    } else if ([components.path isEqual:@"/likelist"] && [query[@"uid"] isEqual:@"7"] &&
               [cookie isEqual:@"MUSIC_U=fixture"] && bypass) {
        payload = @{@"code": @200, @"ids": @[@4567890123, @9, @4567890123]};
    } else if ([components.path isEqual:@"/song/detail"] && [query[@"ids"] isEqual:@"4567890123,9"] &&
               [cookie isEqual:@"MUSIC_U=fixture"] && bypass) {
        payload = @{@"code": @200, @"songs": @[
            @{@"id": @9, @"name": @"第二首"},
            @{@"id": @4567890123, @"name": @"第一首", @"dt": @2000,
              @"ar": @[@{@"name": @"歌手"}], @"al": @{@"picUrl": @"http://example.com/cover.jpg"}}
        ]};
    }

    NSHTTPURLResponse *response = [[NSHTTPURLResponse alloc] initWithURL:self.request.URL statusCode:200
        HTTPVersion:@"HTTP/1.1" headerFields:@{@"Content-Type": @"application/json"}];
    NSData *data = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    [self.client URLProtocol:self didReceiveResponse:response cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    [self.client URLProtocol:self didLoadData:data];
    [self.client URLProtocolDidFinishLoading:self];
}

- (void)stopLoading {}

@end

@interface NCMAccountTests : XCTestCase
@end

@implementation NCMAccountTests

- (NCMAPIClient *)fixtureClient {
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.protocolClasses = @[NCMAccountFixtureProtocol.class];
    return [[NCMAPIClient alloc] initWithBaseURL:[NSURL URLWithString:@"https://account.test"]
                           sessionConfiguration:configuration];
}

- (void)testAddSongToOwnedPlaylist {
    NCMPlaylistRepository *repository = [[NCMPlaylistRepository alloc] initWithClient:self.fixtureClient];
    XCTestExpectation *added = [self expectationWithDescription:@"Added selected song"];
    [repository loadPlaylistsForOwner:7 completion:^(NSArray<SearchItem *> *items, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqual(items.count, 1);
        XCTAssertEqualObjects(items.firstObject.title, @"自己的歌单");
        [repository addSong:123 toPlaylist:items.firstObject.songID completion:^(NSError *writeError) {
            XCTAssertNil(writeError);
            [added fulfill];
        }];
    }];
    [self waitForExpectationsWithTimeout:3 handler:nil];
}

- (void)testQRCodeWaitsForScanAndConfirmationThenStopsAfterAuthorization {
    NCMAPIClient *client = [self fixtureClient];
    client.sessionCookie = @"MUSIC_U=prior-fixture";
    NCMQRLoginFlow *flow = [[NCMQRLoginFlow alloc] initWithClient:client pollInterval:0.01];
    XCTestExpectation *authorized = [self expectationWithDescription:@"Authorized"];
    XCTestExpectation *unexpected = [self expectationWithDescription:@"No polling after authorization"];
    unexpected.inverted = YES;
    NSMutableArray<NSNumber *> *states = [NSMutableArray array];
    flow.onUpdate = ^(NCMQRLoginState state, NSData *image, NSString *cookie, NSError *error) {
        XCTAssertNil(error);
        if ([states.lastObject isEqual:@(NCMQRLoginStateAuthorized)]) [unexpected fulfill];
        [states addObject:@(state)];
        if (state == NCMQRLoginStateWaiting || state == NCMQRLoginStateConfirming) XCTAssertGreaterThan(image.length, 0);
        if (state == NCMQRLoginStateAuthorized) {
            XCTAssertEqualObjects(cookie, @"MUSIC_U=fixture");
            [authorized fulfill];
        }
    };
    [flow start];
    [self waitForExpectationsWithTimeout:1 handler:nil];
    XCTAssertEqualObjects(states, (@[@(NCMQRLoginStateLoading), @(NCMQRLoginStateWaiting), @(NCMQRLoginStateWaiting),
                                  @(NCMQRLoginStateConfirming), @(NCMQRLoginStateAuthorized)]));
    [flow stop];
}

- (void)testQRStopWhileWaitingPreventsAnotherState {
    NCMQRLoginFlow *flow = [[NCMQRLoginFlow alloc] initWithClient:[self fixtureClient] pollInterval:0.01];
    XCTestExpectation *waiting = [self expectationWithDescription:@"QR displayed"];
    XCTestExpectation *unexpected = [self expectationWithDescription:@"Stopped flow emits no updates"];
    unexpected.inverted = YES;
    __weak NCMQRLoginFlow *weakFlow = flow;
    __block BOOL stopped = NO;
    flow.onUpdate = ^(NCMQRLoginState state, NSData *image, NSString *cookie, NSError *error) {
        if (stopped) [unexpected fulfill];
        else if (state == NCMQRLoginStateWaiting) {
            stopped = YES;
            [weakFlow stop];
            [waiting fulfill];
        }
    };
    [flow start];
    [self waitForExpectationsWithTimeout:1 handler:nil];
    [flow stop];
}

- (void)testExpiredQRCodeStopsAndCanRefresh {
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.protocolClasses = @[NCMAccountFixtureProtocol.class];
    NCMAPIClient *client = [[NCMAPIClient alloc] initWithBaseURL:[NSURL URLWithString:@"https://expired.account.test"]
                                          sessionConfiguration:configuration];
    NCMQRLoginFlow *flow = [[NCMQRLoginFlow alloc] initWithClient:client pollInterval:0.01];
    XCTestExpectation *expired = [self expectationWithDescription:@"QR expired after each refresh"];
    expired.expectedFulfillmentCount = 2;
    __block NSUInteger count = 0;
    __weak NCMQRLoginFlow *weakFlow = flow;
    flow.onUpdate = ^(NCMQRLoginState state, NSData *image, NSString *cookie, NSError *error) {
        XCTAssertNil(error);
        if (state != NCMQRLoginStateExpired) return;
        XCTAssertNil(image);
        XCTAssertNil(cookie);
        count += 1;
        [expired fulfill];
        if (count == 1) [weakFlow start];
    };
    [flow start];
    [self waitForExpectationsWithTimeout:2 handler:nil];
    [flow stop];
}

- (void)testKeychainCookieRoundTripReplacementAndDeletion {
    NSString *service = [@"com.fanyli.spotify.tests." stringByAppendingString:NSUUID.UUID.UUIDString];
    NCMCookieStore *store = [[NCMCookieStore alloc] initWithService:service];
    [self addTeardownBlock:^{ [store deleteCookieWithError:nil]; }];
    NSError *error = nil;
    XCTAssertNil([store loadCookieWithError:&error]);
    XCTAssertNil(error);
    XCTAssertTrue([store saveCookie:@"MUSIC_U=fixture" error:&error]);
    NCMCookieStore *reopened = [[NCMCookieStore alloc] initWithService:service];
    XCTAssertEqualObjects([reopened loadCookieWithError:&error], @"MUSIC_U=fixture");
    XCTAssertTrue([store saveCookie:@"MUSIC_U=replaced-fixture" error:&error]);
    XCTAssertEqualObjects([reopened loadCookieWithError:&error], @"MUSIC_U=replaced-fixture");
    XCTAssertTrue([store deleteCookieWithError:&error]);
    XCTAssertTrue([store deleteCookieWithError:&error]);
    XCTAssertNil([reopened loadCookieWithError:&error]);
    XCTAssertNil(error);
}

- (void)testCookieNormalizationDropsSetCookieAttributes {
    XCTAssertEqualObjects([NCMCookieStore requestCookieFromLoginResponse:@"__csrf=fixture; Path=/; MUSIC_U=fixture; HttpOnly"],
                          @"MUSIC_U=fixture; __csrf=fixture");
    XCTAssertNil([NCMCookieStore requestCookieFromLoginResponse:@"MUSIC_A=guest"]);
    XCTAssertNil([NCMCookieStore requestCookieFromLoginResponse:@"MUSIC_U=fixture\r\nX-Injected: value"]);
}

- (void)testLikedSongsUseCookieAndPreserveIDOrder {
    NCMAPIClient *client = [self fixtureClient];
    client.sessionCookie = @"MUSIC_U=fixture";
    NCMLibraryService *library = [[NCMLibraryService alloc] initWithRepository:
        [[NCMLikedSongsRepository alloc] initWithClient:client]];
    XCTestExpectation *loaded = [self expectationWithDescription:@"Liked songs"];
    [library loadLikedSongsForUser:7 completion:^(NSArray<SearchItem *> *songs, NSError *error) {
        XCTAssertNil(error);
        XCTAssertEqualObjects([songs valueForKey:@"songID"], (@[@4567890123, @9]));
        XCTAssertEqualObjects(songs.firstObject.title, @"第一首");
        XCTAssertEqualObjects(songs.firstObject.subtitle, @"歌手");
        XCTAssertEqualObjects(songs.firstObject.artworkURL.absoluteString, @"https://example.com/cover.jpg");
        XCTAssertEqualWithAccuracy(songs.firstObject.duration, 2, 0.001);
        [loaded fulfill];
    }];
    [self waitForExpectationsWithTimeout:5 handler:nil];
    [library cancel];
}

@end
