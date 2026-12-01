#import <XCTest/XCTest.h>

@interface PlayerUITests : XCTestCase
@end

@implementation PlayerUITests

- (void)testTabsAndSharedPlayback {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];

    XCUIElement *mini = app.buttons[@"mini.open"];
    XCUIElement *miniPlay = app.buttons[@"mini.play"];
    XCUIElement *progress = [[app descendantsMatchingType:XCUIElementTypeAny]
                           matchingIdentifier:@"mini.progress"].firstMatch;
    for (NSString *title in @[@"首页", @"搜索", @"音乐库", @"首页"]) {
        [app.tabBars.buttons[title] tap];
        XCUIElement *page = [title isEqualToString:@"搜索"] ? app.navigationBars[@"search.navigation"]
            : ([title isEqualToString:@"首页"] ? app.buttons[@"全部"] : app.navigationBars[title]);
        XCTAssertTrue([page waitForExistenceWithTimeout:3]);
        XCTAssertTrue(mini.hittable);
    }

    XCTAssertEqualObjects(miniPlay.label, @"播放");
    [miniPlay tap];
    XCTAssertEqualObjects(miniPlay.label, @"暂停");
    [mini tap];

    XCUIElement *fullPlay = app.buttons[@"player.play"];
    XCTAssertTrue([fullPlay waitForExistenceWithTimeout:3]);
    XCTAssertEqualObjects(fullPlay.label, @"暂停");
    [fullPlay tap];
    XCTAssertEqualObjects(fullPlay.label, @"播放");

    XCUIElement *scrubber = [[app descendantsMatchingType:XCUIElementTypeAny] matchingIdentifier:@"player.scrubber"].firstMatch;
    [[scrubber coordinateWithNormalizedOffset:CGVectorMake(0.6, 0.5)] tap];
    NSString *elapsed = app.staticTexts[@"player.elapsed"].label;
    XCTAssertNotEqualObjects(elapsed, @"0:00");

    XCUIElement *close = app.buttons[@"player.close"];
    XCTAssertTrue(close.hittable);
    [close tap];
    XCTAssertTrue([close waitForNonExistenceWithTimeout:3]);
    XCTAssertTrue(mini.hittable);
    XCTAssertEqualObjects(miniPlay.label, @"播放");
    XCTAssertEqualObjects(progress.value, elapsed);

    [mini tap];
    XCTAssertTrue([fullPlay waitForExistenceWithTimeout:3]);
    XCTAssertEqualObjects(app.staticTexts[@"player.elapsed"].label, elapsed);
}

- (void)testHomeScrollsPlaylistsAndKeepsMiniPlayerVisible {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];

    XCTAssertTrue([app.staticTexts[@"收藏的歌曲"] waitForExistenceWithTimeout:5]);
    XCTAssertTrue(app.staticTexts[@"收藏的歌曲"].hittable);
    XCTAssertTrue(app.staticTexts[@"最近播放"].hittable);

    XCUIElement *firstRow = app.scrollViews[@"home.playlists.0"];
    XCUIElement *lastPlaylist = firstRow.staticTexts[@"周末漫游"];
    XCTAssertFalse(lastPlaylist.hittable);
    [firstRow swipeLeft];
    XCTAssertTrue(lastPlaylist.hittable);

    XCUIElement *feed = app.scrollViews[@"home.feed"];
    XCUIElement *navigation = app.navigationBars[@"home.navigation"];
    XCUIElement *mini = app.buttons[@"mini.open"];
    XCTAssertTrue(navigation.exists);
    XCTAssertEqualWithAccuracy(CGRectGetMinY(feed.frame), CGRectGetMinY(app.frame), 1);
    XCTAssertEqualWithAccuracy(CGRectGetMaxY(feed.frame), CGRectGetMaxY(app.frame), 1);
    XCTAssertGreaterThan(CGRectGetMinY(app.staticTexts[@"收藏的歌曲"].frame), CGRectGetMaxY(navigation.frame));
    XCUIElement *slowHeading = feed.staticTexts[@"慢下来"];
    XCUIElement *slowRow = feed.scrollViews[@"home.playlists.1"];
    XCUIElement *firstSlowPlaylist = slowRow.staticTexts[@"窗边爵士"];
    XCTAssertTrue(slowHeading.hittable);
    XCTAssertTrue(firstSlowPlaylist.exists);
    XCTAssertEqualWithAccuracy(CGRectGetMinX(firstSlowPlaylist.frame), CGRectGetMinX(slowHeading.frame), 1);

    XCUICoordinate *start = [feed coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.64)];
    [self dragFrom:start verticalDistance:-325];
    XCTAssertTrue(navigation.buttons[@"全部"].hittable);
    XCTAssertTrue(firstSlowPlaylist.hittable);
    XCTAssertTrue(slowRow.staticTexts[@"钢琴、贝斯与刷鼓"].hittable);
    XCTAssertTrue(feed.staticTexts[@"换个节奏"].hittable);
    XCTAssertTrue(mini.hittable);

    XCTAttachment *glass = [XCTAttachment attachmentWithScreenshot:app.screenshot];
    glass.name = @"Home glass while scrolled";
    glass.lifetime = XCTAttachmentLifetimeKeepAlways;
    [self addAttachment:glass];
}

- (void)testHomeFiltersSwitchLocalContent {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];

    XCUIElement *all = app.buttons[@"全部"];
    XCUIElement *music = app.buttons[@"音乐"];
    XCUIElement *podcasts = app.buttons[@"播客"];
    XCUIElement *musicHeading = app.staticTexts[@"今天听这些"];
    XCUIElement *podcastsHeading = app.staticTexts[@"播客推荐"];
    XCTAssertTrue([musicHeading waitForExistenceWithTimeout:5]);
    XCTAssertTrue(all.selected);
    XCTAssertTrue(podcastsHeading.exists);

    [podcasts tap];
    XCTAssertTrue(podcasts.selected);
    XCTAssertTrue(podcastsHeading.hittable);
    XCTAssertFalse(musicHeading.exists);

    [music tap];
    XCTAssertTrue(music.selected);
    XCTAssertTrue(musicHeading.hittable);
    XCTAssertFalse(podcastsHeading.exists);

    [all tap];
    XCTAssertTrue(all.selected);
    XCTAssertTrue(musicHeading.hittable);
    XCTAssertTrue(podcastsHeading.exists);
}

- (void)testPanOpensClosesAndReturnsAfterShortDrags {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];

    XCUIElement *mini = app.buttons[@"mini.open"];
    XCUIElement *close = app.buttons[@"player.close"];
    XCTAssertTrue([mini waitForExistenceWithTimeout:3]);

    XCUICoordinate *miniCenter = [mini coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.5)];
    [self dragFrom:miniCenter verticalDistance:-52];
    XCTAssertTrue([close waitForNonExistenceWithTimeout:3]);
    XCTAssertTrue(mini.hittable);

    [self dragFrom:miniCenter verticalDistance:-320];
    XCTAssertTrue([close waitForExistenceWithTimeout:3]);
    XCTAssertTrue(close.hittable);
    XCUICoordinate *artwork = [app coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.35)];
    [self dragFrom:artwork verticalDistance:56];
    XCTAssertTrue([close waitForExistenceWithTimeout:3]);
    XCTAssertTrue(close.hittable);

    [self dragFrom:artwork verticalDistance:320];
    XCTAssertTrue([close waitForNonExistenceWithTimeout:3]);
    XCTAssertTrue(mini.hittable);
}

- (void)dragFrom:(XCUICoordinate *)coordinate verticalDistance:(CGFloat)distance {
    XCUICoordinate *destination = [coordinate coordinateWithOffset:CGVectorMake(0, distance)];
    [coordinate pressForDuration:0.06 thenDragToCoordinate:destination
                    withVelocity:XCUIGestureVelocitySlow thenHoldForDuration:0.15];
}

@end
