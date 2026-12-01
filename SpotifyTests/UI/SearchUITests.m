#import <XCTest/XCTest.h>

@interface SearchUITests : XCTestCase
@end

@implementation SearchUITests

- (void)testRecentSearchSuggestionsAndSubmittedResults {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];
    [app.tabBars.buttons[@"搜索"] tap];

    XCUIElement *browseHeading = app.staticTexts[@"浏览全部"];
    XCUIElement *field = [[app descendantsMatchingType:XCUIElementTypeAny]
                          matchingIdentifier:@"search.query"].firstMatch;
    XCUIElement *list = app.tables[@"search.list"];
    XCTAssertTrue([browseHeading waitForExistenceWithTimeout:3]);
    CGFloat browseFieldY = CGRectGetMinY(field.frame);

    [field tap];
    XCTAssertTrue([app.buttons[@"清除全部"] waitForExistenceWithTimeout:3]);
    XCTAssertTrue(list.staticTexts[@"搜索你想听的歌"].exists);
    XCTAssertFalse(browseHeading.exists);

    [field typeText:@"Blue"];
    XCUIElement *fill = list.buttons[@"填入Blue Hours"];
    XCTAssertTrue([fill waitForExistenceWithTimeout:3]);
    XCTAssertLessThan(CGRectGetMinY(field.frame), browseFieldY);
    XCTAssertFalse(app.buttons[@"单曲"].exists);
    [fill tap];
    XCTAssertEqualObjects(field.value, @"Blue Hours");
    XCTAssertFalse(app.buttons[@"单曲"].exists);

    [field typeText:@"\n"];
    XCTAssertTrue([app.buttons[@"单曲"] waitForExistenceWithTimeout:3]);
    XCTAssertTrue(app.buttons[@"单曲"].selected);
    [app.buttons[@"专辑"] tap];
    XCTAssertTrue([list.staticTexts[@"After the Last Train"] waitForExistenceWithTimeout:3]);
    XCTAssertFalse(list.staticTexts[@"Window Lights"].exists);

    [app.buttons[@"单曲"] tap];
    [list.staticTexts[@"Window Lights"] tap];
    XCTAssertEqualObjects(app.buttons[@"mini.open"].label, @"Window Lights，Blue Hours");

    [field.buttons.firstMatch tap];
    XCUIElement *remove = list.buttons[@"删除Blue Hours"];
    XCTAssertTrue([remove waitForExistenceWithTimeout:3]);
    [remove tap];
    XCTAssertFalse(remove.exists);
    [field tap];
    [field typeText:@"Blue Hours\n"];
    XCTAssertTrue([app.buttons[@"单曲"] waitForExistenceWithTimeout:3]);
    [field.buttons.firstMatch tap];
    XCTAssertTrue([remove waitForExistenceWithTimeout:3]);
    [app.buttons[@"清除全部"] tap];
    XCTAssertTrue(list.staticTexts[@"搜索你想听的歌"].exists);

    NSPredicate *cancelLabel = [NSPredicate predicateWithFormat:@"label IN %@", @[@"Close", @"关闭", @"Cancel", @"取消"]];
    [[app.buttons matchingPredicate:cancelLabel].firstMatch tap];
    XCTAssertTrue([browseHeading waitForExistenceWithTimeout:3]);
}

- (void)testSuggestedAlbumPlaysWithoutOpeningResults {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];
    [app.tabBars.buttons[@"搜索"] tap];
    XCUIElement *field = [[app descendantsMatchingType:XCUIElementTypeAny]
                          matchingIdentifier:@"search.query"].firstMatch;
    [field tap];
    [field typeText:@"After the Last Train"];
    XCUIElement *list = app.tables[@"search.list"];
    XCUIElement *album = list.cells[@"search.preview"].staticTexts[@"After the Last Train"];
    XCTAssertTrue([album waitForExistenceWithTimeout:3]);
    [album tap];
    XCTAssertEqualObjects(app.buttons[@"mini.open"].label, @"Midnight Transit，Blue Hours");
    XCTAssertEqualObjects(app.buttons[@"mini.play"].label, @"暂停");
    XCTAssertFalse(app.buttons[@"单曲"].exists);
}

- (void)testSongResultsLoadMoreOnScroll {
    self.continueAfterFailure = NO;
    XCUIApplication *app = [XCUIApplication new];
    app.launchArguments = @[@"-FakeSearch", @"--ui-test-session"];
    [app launch];
    [app.tabBars.buttons[@"搜索"] tap];
    [self tapChineseCategoryInApp:app];

    XCUIElement *list = app.tables[@"search.list"];
    [app.buttons[@"单曲"] tap];
    XCUIElement *lastSong = list.staticTexts[@"穿过屋顶"];
    XCTAssertTrue([list.staticTexts[@"海岸线以北"] waitForExistenceWithTimeout:3]);
    XCTAssertFalse(lastSong.exists);
    for (NSUInteger swipe = 0; swipe < 3 && !lastSong.hittable; swipe++) {
        [list swipeUp];
    }
    XCTAssertTrue(lastSong.hittable);
}

- (void)tapChineseCategoryInApp:(XCUIApplication *)app {
    XCUIElement *category = app.buttons[@"华语"];
    XCUIElement *browse = app.scrollViews[@"search.browse"];
    for (NSUInteger swipe = 0; swipe < 2 && !category.hittable; swipe++) {
        [browse swipeUp];
    }
    [category tap];
}

@end
