#import <XCTest/XCTest.h>
#import "../Spotify/Search/SearchRequestCoordinator.h"

@interface SearchRequestCoordinatorTests : XCTestCase
@end

@implementation SearchRequestCoordinatorTests

- (void)testSupersededDebounceDoesNotStart {
    SearchRequestCoordinator *requests = [SearchRequestCoordinator new];
    XCTestExpectation *oldRequest = [self expectationWithDescription:@"Superseded request"];
    oldRequest.inverted = YES;
    XCTestExpectation *newRequest = [self expectationWithDescription:@"Latest request"];
    [requests scheduleAfterDelay:0.02 start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        [oldRequest fulfill];
        return ^{};
    }];
    [requests scheduleAfterDelay:0.02 start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        XCTAssertTrue(isCurrent());
        [newRequest fulfill];
        return ^{};
    }];
    [self waitForExpectationsWithTimeout:0.2 handler:nil];
}

- (void)testReplacementCancelsTransportAndInvalidatesLateCallback {
    SearchRequestCoordinator *requests = [SearchRequestCoordinator new];
    __block SearchRequestIsCurrent oldRequest;
    __block SearchRequestIsCurrent newRequest;
    __block NSUInteger cancellationCount = 0;
    [requests scheduleAfterDelay:0 start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        oldRequest = isCurrent;
        return ^{
            XCTAssertFalse(isCurrent());
            cancellationCount++;
        };
    }];
    XCTAssertTrue(oldRequest());
    [requests scheduleAfterDelay:0 start:^dispatch_block_t(SearchRequestIsCurrent isCurrent) {
        newRequest = isCurrent;
        return ^{ cancellationCount++; };
    }];
    XCTAssertEqual(cancellationCount, 1);
    XCTAssertFalse(oldRequest());
    XCTAssertTrue(newRequest());
    [requests cancel];
    XCTAssertEqual(cancellationCount, 2);
    XCTAssertFalse(newRequest());
}

@end
