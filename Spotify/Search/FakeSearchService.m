#import "FakeSearchService.h"
#import "NCMSearchModels.h"

static const NSUInteger SongPageSize = 10;
static const NSUInteger RecentSearchLimit = 12;
static const NSUInteger SuggestionLimit = 7;
static const NSUInteger PreviewLimit = 4;

@interface FakeSearchItem : SearchItem
@property (nonatomic, copy) NSString *categories;
@property (nonatomic, copy, nullable) NSString *previewSongTitle;
@end

@implementation FakeSearchItem
@end

@implementation FakeSearchService

- (dispatch_block_t)searchSuggestionsForQuery:(NSString *)query completion:(SearchSuggestionsCompletion)completion {
    NSArray *keywords = [FakeSearchService suggestionsForQuery:query];
    NSArray *items = [FakeSearchService previewItemsForQuery:query];
    dispatch_block_t delivery = dispatch_block_create(0, ^{ completion(keywords, items, nil); });
    dispatch_async(dispatch_get_main_queue(), delivery);
    return ^{ dispatch_block_cancel(delivery); };
}

- (dispatch_block_t)searchResultsForQuery:(NSString *)query kind:(SearchKind)kind
                                   offset:(NSUInteger)offset completion:(SearchResultsCompletion)completion {
    NSArray<SearchItem *> *matches = [FakeSearchService resultsForQuery:query kind:kind];
    NSArray<SearchItem *> *page = kind == SearchKindSong
        ? [FakeSearchService songPageFromResults:matches offset:offset] : matches;
    BOOL hasMore = kind == SearchKindSong && offset + page.count < matches.count;
    dispatch_block_t delivery = dispatch_block_create(0, ^{ completion(page, hasMore, nil); });
    dispatch_async(dispatch_get_main_queue(), delivery);
    return ^{ dispatch_block_cancel(delivery); };
}

- (SearchItem *)playableItemForItem:(SearchItem *)item {
    return [FakeSearchService playableSongForItem:item];
}


- (void)searchSongsForQuery:(NSString *)query completion:(SongSearchCompletion)completion {
    NSArray<SearchItem *> *results = [FakeSearchService resultsForQuery:query kind:SearchKindSong];
    NSMutableArray<NCMSong *> *songs = [NSMutableArray arrayWithCapacity:results.count];
    NSArray<SearchItem *> *catalog = [FakeSearchService catalog][SearchKindSong];
    for (SearchItem *item in results) {
        NCMArtist *artist = [NCMArtist new];
        artist.name = item.subtitle;
        NCMSong *song = [NCMSong new];
        song.songID = -((int64_t)[catalog indexOfObjectIdenticalTo:item] + 1);
        song.name = item.title;
        song.artists = @[artist];
        [songs addObject:song];
    }
    NSArray<NCMSong *> *snapshot = [songs copy];
    dispatch_async(dispatch_get_main_queue(), ^{ completion(snapshot, nil); });
}

+ (NSArray<SearchItem *> *)resultsForQuery:(NSString *)query kind:(SearchKind)kind {
    if (kind >= [self catalog].count) return @[];
    NSArray<SearchItem *> *items = [self catalog][kind];
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) return @[];
    NSArray<NSString *> *tokens = [term componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];

    NSPredicate *matches = [NSPredicate predicateWithBlock:^BOOL(FakeSearchItem *item, NSDictionary *bindings) {
        for (NSString *token in tokens) {
            if (token.length == 0) continue;
            if (![item.title localizedStandardContainsString:token] &&
                ![item.subtitle localizedStandardContainsString:token] &&
                ![item.categories localizedStandardContainsString:token]) return NO;
        }
        return YES;
    }];
    return [items filteredArrayUsingPredicate:matches];
}

+ (NSString *)titleForKind:(SearchKind)kind {
    return SearchKindTitle(kind);
}

+ (NSArray<NSString *> *)suggestionsForQuery:(NSString *)query {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) return @[];

    NSMutableOrderedSet<NSString *> *direct = [NSMutableOrderedSet orderedSet];
    NSMutableOrderedSet<NSString *> *related = [NSMutableOrderedSet orderedSet];
    for (NSInteger kind = SearchKindSong; kind <= SearchKindAlbum; kind++) {
        for (FakeSearchItem *item in [self resultsForQuery:term kind:kind]) {
            NSArray<NSString *> *tags = [item.categories componentsSeparatedByString:@" "];
            NSMutableArray<NSString *> *keywords = [NSMutableArray arrayWithObject:item.title];
            if (item.kind != SearchKindArtist) [keywords addObject:item.subtitle];
            [keywords addObjectsFromArray:tags];
            for (NSString *keyword in keywords) {
                if ([keyword localizedStandardContainsString:term]) [direct addObject:keyword];
                else [related addObject:keyword];
            }
        }
    }

    NSArray<NSString *> *sorted = [direct.array sortedArrayUsingComparator:^NSComparisonResult(NSString *left,
                                                                                               NSString *right) {
        NSInteger leftScore = [self titleMatchScore:left query:term];
        NSInteger rightScore = [self titleMatchScore:right query:term];
        if (leftScore != rightScore) return leftScore > rightScore ? NSOrderedAscending : NSOrderedDescending;
        return [left localizedStandardCompare:right];
    }];
    NSMutableOrderedSet<NSString *> *suggestions = [NSMutableOrderedSet orderedSetWithArray:sorted];
    [suggestions addObjectsFromArray:related.array];
    return [suggestions.array subarrayWithRange:NSMakeRange(0, MIN(suggestions.count, SuggestionLimit))];
}

+ (NSInteger)titleMatchScore:(NSString *)title query:(NSString *)query {
    if ([title localizedCaseInsensitiveCompare:query] == NSOrderedSame) return 2;
    return [title rangeOfString:query options:NSCaseInsensitiveSearch | NSDiacriticInsensitiveSearch |
                                              NSAnchoredSearch].location != NSNotFound ? 1 : 0;
}

+ (NSArray<SearchItem *> *)previewItemsForQuery:(NSString *)query {
    NSArray<SearchItem *> *songs = [self resultsForQuery:query kind:SearchKindSong];
    NSArray<SearchItem *> *albums = [self resultsForQuery:query kind:SearchKindAlbum];
    NSMutableArray<SearchItem *> *items = [NSMutableArray array];
    for (NSUInteger index = 0; items.count < PreviewLimit && index < MAX(songs.count, albums.count); index++) {
        if (index < songs.count) [items addObject:songs[index]];
        if (items.count < PreviewLimit && index < albums.count) [items addObject:albums[index]];
    }
    return [items copy];
}

+ (SearchItem *)playableSongForItem:(SearchItem *)item {
    if (item.kind == SearchKindSong) return item;
    if (![item isKindOfClass:FakeSearchItem.class]) return nil;
    NSString *previewTitle = ((FakeSearchItem *)item).previewSongTitle;
    if (!previewTitle) return nil;
    for (SearchItem *song in [self catalog][SearchKindSong]) {
        if ([song.title isEqualToString:previewTitle]) return song;
    }
    return nil;
}

+ (NSArray<SearchItem *> *)songPageFromResults:(NSArray<SearchItem *> *)results offset:(NSUInteger)offset {
    if (offset >= results.count) return @[];
    NSUInteger length = MIN(SongPageSize, results.count - offset);
    return [results subarrayWithRange:NSMakeRange(offset, length)];
}

+ (NSArray<NSArray<SearchItem *> *> *)catalog {
    static NSArray<NSArray<SearchItem *> *> *catalog;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSArray *songs = @[
            @[@"Window Lights", @"Blue Hours", @"流行 夜晚 节奏布鲁斯 蓝调 为你推荐"],
            @[@"Midnight Transit", @"Blue Hours", @"电子 夜晚 游戏音乐 深夜电台"],
            @[@"Last Train Home", @"Northbound", @"流行 通勤 摇滚 旅行"],
            @[@"海岸线以北", @"海盐电台", @"华语 独立 民谣 原声 为你推荐"],
            @[@"下雨的站台", @"周屿", @"华语 通勤 轻音乐 电影原声"],
            @[@"纸月亮", @"陈听", @"华语 夜晚 古典 新歌速递"],
            @[@"慢速漂流", @"灰岛", @"独立 夜晚"],
            @[@"树影之间", @"海盐电台", @"独立 华语 乡村 民谣"],
            @[@"周五以后", @"周屿", @"流行 华语 嘻哈 周末"],
            @[@"末班车的回声", @"灰岛", @"电子 通勤 舞曲 深夜电台"],
            @[@"薄雾散场", @"陈听", @"爵士 华语 蓝调 原声"],
            @[@"Soft Signals", @"Blue Hours", @"电子 独立 舞曲 新歌速递"],
            @[@"十一点的告别", @"陈听", @"爵士 夜晚"],
            @[@"没有风的早晨", @"周屿", @"华语 专注"],
            @[@"码头旅馆", @"海盐电台", @"独立 夜晚"],
            @[@"Streetlight Waltz", @"Northbound", @"爵士 通勤"],
            @[@"又一个路口", @"灰岛", @"电子 运动 说唱 嘻哈"],
            @[@"日落之前", @"海盐电台", @"华语 流行 周末 旅行"],
            @[@"灯塔外面", @"陈听", @"华语 专注"],
            @[@"Quiet Mile", @"Northbound", @"运动 独立"],
            @[@"潮水下的信", @"海盐电台", @"华语 夜晚"],
            @[@"凌晨便利店", @"周屿", @"华语 夜晚 节奏布鲁斯 深夜电台"],
            @[@"穿过屋顶", @"灰岛", @"华语 运动"],
        ];
        NSArray *playlists = @[
            @[@"蓝色时段选集", @"Blue Hours", @"独立 电子 夜晚"],
            @[@"华语新声", @"海盐电台", @"华语 流行"],
            @[@"窗边爵士", @"陈听", @"爵士 专注"],
            @[@"下班路上", @"Northbound", @"通勤 流行"],
            @[@"天亮前的跑步歌单", @"灰岛", @"运动 电子"],
        ];
        NSArray *artists = @[
            @[@"Blue Hours", @"歌手", @"独立 电子 夜晚"],
            @[@"Northbound", @"歌手", @"通勤 流行 运动"],
            @[@"海盐电台", @"歌手", @"华语 独立"],
            @[@"陈听", @"歌手", @"华语 爵士 专注"],
            @[@"周屿", @"歌手", @"华语 流行"],
            @[@"灰岛", @"歌手", @"电子 独立 运动"],
        ];
        NSArray *albums = @[
            @[@"After the Last Train", @"Blue Hours", @"电子 夜晚", @"Midnight Transit"],
            @[@"潮汐回信", @"海盐电台", @"华语 独立 原声", @"潮水下的信"],
            @[@"站台以外", @"周屿", @"华语 流行 通勤", @"下雨的站台"],
            @[@"Northbound Sessions", @"Northbound", @"爵士 旅行", @"Streetlight Waltz"],
        ];
        catalog = @[[self itemsFromRows:songs kind:SearchKindSong],
                    [self itemsFromRows:playlists kind:SearchKindPlaylist],
                    [self itemsFromRows:artists kind:SearchKindArtist],
                    [self itemsFromRows:albums kind:SearchKindAlbum]];
    });
    return catalog;
}

+ (NSArray<SearchItem *> *)itemsFromRows:(NSArray<NSArray<NSString *> *> *)rows kind:(SearchKind)kind {
    NSMutableArray<SearchItem *> *items = [NSMutableArray arrayWithCapacity:rows.count];
    for (NSArray<NSString *> *row in rows) {
        FakeSearchItem *item = [[FakeSearchItem alloc] initWithTitle:row[0] subtitle:row[1] kind:kind artworkURL:nil];
        item.categories = row[2];
        if (kind == SearchKindAlbum) item.previewSongTitle = row[3];
        [items addObject:item];
    }
    return [items copy];
}

@end

static NSString * const RecentSearchQueriesKey = @"recentSearchQueries";

@interface RecentSearchHistory ()
@property (nonatomic, strong) NSUserDefaults *defaults;
@end

@implementation RecentSearchHistory

- (instancetype)init {
    NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
#if DEBUG
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--ui-test-session"]) {
        defaults = [[NSUserDefaults alloc] initWithSuiteName:@"com.fanyli.spotify.search-ui-tests"];
        static dispatch_once_t onceToken;
        dispatch_once(&onceToken, ^{
            [defaults removeObjectForKey:RecentSearchQueriesKey];
        });
    }
#endif
    return [self initWithDefaults:defaults];
}

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults {
    self = [super init];
    if (self) _defaults = defaults;
    return self;
}

- (NSArray<NSString *> *)queries {
    return [self.defaults stringArrayForKey:RecentSearchQueriesKey] ?: @[];
}

- (NSMutableArray<NSString *> *)entriesExcludingQuery:(NSString *)query {
    NSMutableArray *entries = [self.queries mutableCopy];
    NSUInteger index = [entries indexOfObjectPassingTest:
        ^BOOL(NSString *entry, NSUInteger position, BOOL *stop) {
            return [entry localizedCaseInsensitiveCompare:query] == NSOrderedSame;
        }];
    if (index != NSNotFound) [entries removeObjectAtIndex:index];
    return entries;
}

- (void)recordQuery:(NSString *)query {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) return;
    NSMutableArray *entries = [self entriesExcludingQuery:term];
    [entries insertObject:term atIndex:0];
    if (entries.count > RecentSearchLimit) [entries removeLastObject];
    [self.defaults setObject:entries forKey:RecentSearchQueriesKey];
}

- (void)removeQuery:(NSString *)query {
    [self.defaults setObject:[self entriesExcludingQuery:query] forKey:RecentSearchQueriesKey];
}

- (void)removeAllQueries {
    [self.defaults removeObjectForKey:RecentSearchQueriesKey];
}

@end
