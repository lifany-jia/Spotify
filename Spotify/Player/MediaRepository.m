#import "MediaRepository.h"
#import "../Auth/NCMAccountService.h"
#import "../Networking/NCMAPIClient.h"

static NSDictionary *Dictionary(id value) {
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}
static NSString *Text(id value) {
    return [value isKindOfClass:NSString.class] ? value : @"";
}

@implementation HomePlaylist
@end

static NSArray *Rows(id value) {
    return [value isKindOfClass:NSArray.class] ? value : @[];
}

static int64_t FirstArtistID(id artists) {
    id identifier = Dictionary(Rows(artists).firstObject)[@"id"];
    return [identifier isKindOfClass:NSNumber.class] ? [identifier longLongValue] : 0;
}

@implementation MediaRepository

- (NSURLSessionDataTask *)artistWithID:(int64_t)artistID completion:(void (^)(NSString *, NSURL *, NSString *))completion {
    return [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:@"artist/detail" parameters:@{@"id": @(artistID)}
        headers:nil completion:^(NSDictionary *response, NSError *error) {
        NSDictionary *artist = Dictionary(Dictionary(response[@"data"])[@"artist"]);
        NSString *cover = Text(artist[@"cover"]);
        completion(Text(artist[@"name"]), cover.length ? SearchArtworkURL([NSURL URLWithString:cover]) : nil,
                   Text(artist[@"briefDesc"]));
    }];
}


- (int64_t)homeUserID {
    return NCMAccountService.sharedService.profile.userID;
}

+ (NSArray<SearchItem *> *)tracksFromRecommendations:(NSArray *)rows podcasts:(BOOL)podcasts {
    NSMutableArray *tracks = [NSMutableArray array];
    for (id row in rows) {
        NSDictionary *entry = Dictionary(row);
        NSDictionary *program = Dictionary(entry[@"program"]);
        NSDictionary *song = Dictionary(podcasts ? program[@"mainSong"] : entry[@"song"]);
        NSNumber *identifier = song[@"id"];
        NSString *title = Text(song[@"name"]);
        if (![identifier isKindOfClass:NSNumber.class] || identifier.longLongValue <= 0 || !title.length) continue;
        NSMutableArray *names = [NSMutableArray array];
        if ([song[@"artists"] isKindOfClass:NSArray.class]) {
            for (id artist in song[@"artists"]) {
                NSString *name = Text(Dictionary(artist)[@"name"]);
                if (name.length) [names addObject:name];
            }
        }
        NSString *artist = podcasts ? Text(Dictionary(program[@"dj"])[@"nickname"]) : [names componentsJoinedByString:@", "];
        NSString *cover = Text(entry[@"picUrl"]);
        SearchItem *track = [[SearchItem alloc] initWithTitle:title subtitle:artist kind:SearchKindSong
                                                 artworkURL:cover.length ? [NSURL URLWithString:cover] : nil];
        track.songID = identifier.longLongValue;
        track.artistID = podcasts ? 0 : FirstArtistID(song[@"artists"]);
        track.duration = [song[@"duration"] isKindOfClass:NSNumber.class] ? [song[@"duration"] doubleValue] / 1000 : 0;
        [tracks addObject:track];
    }
    return tracks;
}

+ (NSArray<SearchItem *> *)songsFromRows:(NSArray *)rows {
    NSMutableArray *songs = [NSMutableArray array];
    for (id value in rows) {
        NSDictionary *row = Dictionary(value);
        NSNumber *identifier = row[@"id"];
        if (![identifier isKindOfClass:NSNumber.class] || identifier.longLongValue <= 0 || !Text(row[@"name"]).length) continue;
        NSMutableArray *artists = [NSMutableArray array];
        for (id artist in Rows(row[@"ar"])) {
            NSString *name = Text(Dictionary(artist)[@"name"]);
            if (name.length) [artists addObject:name];
        }
        SearchItem *song = [[SearchItem alloc] initWithTitle:row[@"name"] subtitle:[artists componentsJoinedByString:@", "]
            kind:SearchKindSong artworkURL:[NSURL URLWithString:Text(Dictionary(row[@"al"])[@"picUrl"])]];
        song.songID = identifier.longLongValue;
        song.artistID = FirstArtistID(row[@"ar"]);
        song.duration = [row[@"dt"] isKindOfClass:NSNumber.class] ? [row[@"dt"] doubleValue] / 1000 : 0;
        [songs addObject:song];
    }
    return songs;
}

+ (NSArray<SearchItem *> *)itemsFromResponse:(NSDictionary *)response shelf:(HomeShelf)shelf {
    NSString *key;
    switch (shelf) {
        case HomeShelfDailySongs: return [self songsFromRows:Rows(Dictionary(response[@"data"])[@"dailySongs"])];
        case HomeShelfPodcasts:
        case HomeShelfNewSongs: return [self tracksFromRecommendations:Rows(response[@"result"]) podcasts:shelf == HomeShelfPodcasts];
        case HomeShelfQuality: key = @"playlists"; break;
        case HomeShelfCharts: key = @"list"; break;
        case HomeShelfRecommended: key = @"result"; break;
        case HomeShelfDailyPlaylists: key = @"recommend"; break;
    }
    NSMutableArray *items = [NSMutableArray array];
    for (id value in Rows(response[key])) {
        NSDictionary *row = Dictionary(value);
        NSNumber *identifier = row[@"id"];
        if (![identifier isKindOfClass:NSNumber.class] || identifier.longLongValue <= 0 || !Text(row[@"name"]).length) continue;
        NSString *subtitle = Text(row[@"copywriter"]);
        if (!subtitle.length) subtitle = Text(row[@"description"]);
        HomePlaylist *item = [[HomePlaylist alloc] initWithTitle:row[@"name"] subtitle:subtitle kind:SearchKindPlaylist
            artworkURL:[NSURL URLWithString:Text(row[@"picUrl"] ?: row[@"coverImgUrl"])]];
        item.playlistID = identifier.longLongValue;
        [items addObject:item];
        if (items.count == 24) break;
    }
    return items;
}

- (void)loadShelf:(HomeShelf)shelf completion:(HomeItemsCompletion)completion {
    NSArray *paths = @[@"recommend/songs", @"recommend/resource", @"personalized", @"personalized/newsong",
                       @"top/playlist/highquality", @"toplist", @"personalized/djprogram"];
    NSDictionary *params = @{@"limit": @24, @"timestamp": @((int64_t)(NSDate.date.timeIntervalSince1970 * 1000))};
    [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:paths[shelf] parameters:params headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        completion([MediaRepository itemsFromResponse:response shelf:shelf], error);
    }];
}

- (void)loadFollowedItem:(SearchItem *)item completion:(HomeItemsCompletion)completion {
    BOOL radio = item.kind == SearchKindRadio;
    [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:radio ? @"dj/program" : @"artist/top/song"
        parameters:@{(radio ? @"rid" : @"id"): @(item.songID)} headers:nil completion:^(NSDictionary *response, NSError *error) {
        if (!radio) { completion([MediaRepository songsFromRows:Rows(response[@"songs"])], error); return; }
        NSMutableArray *entries = [NSMutableArray array];
        for (id program in Rows(response[@"programs"])) [entries addObject:@{@"program":Dictionary(program)}];
        completion([MediaRepository tracksFromRecommendations:entries podcasts:YES],error);
    }];
}

- (void)loadPlaylist:(HomePlaylist *)playlist completion:(HomeItemsCompletion)completion {
    [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:@"playlist/track/all"
        parameters:@{@"id": @(playlist.playlistID), @"limit": @50} headers:nil completion:^(NSDictionary *response, NSError *error) {
        completion([MediaRepository songsFromRows:Rows(response[@"songs"])], error);
    }];
}

- (NSURLSessionDataTask *)streamForSong:(int64_t)songID quality:(NSString *)quality completion:(void (^)(NSURL *, NSString *))completion {
    return [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:@"song/url/v1"
        parameters:@{@"id": @(songID), @"level": quality} headers:nil completion:^(NSDictionary *response, NSError *error) {
        NSArray *rows = response[@"data"];
        NSDictionary *row = [rows isKindOfClass:NSArray.class] ? Dictionary(rows.firstObject) : nil;
        NSString *address = Text(row[@"url"]);
        NSURL *url = address.length ? SearchArtworkURL([NSURL URLWithString:address]) : nil;
        completion(url, error.localizedDescription ?: (url ? nil : @"当前账号没有可播放音源"));
    }];
}

- (NSURLSessionDataTask *)lyricsForSong:(int64_t)songID completion:(void (^)(NSString *))completion {
    return [NCMAPIClient.sharedClient requestWithMethod:@"GET" path:@"lyric/new" parameters:@{@"id": @(songID)} headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        NSString *lrc = Text(Dictionary(response[@"lrc"])[@"lyric"]);
        NSString *words = Text(Dictionary(response[@"yrc"])[@"lyric"]);
        BOOL timed = [words rangeOfString:@"(?m)^\\[\\d+,\\d+\\]\\(\\d+,\\d+," options:NSRegularExpressionSearch].location != NSNotFound;
        completion(error ? @"歌词加载失败" : (timed ? words : (lrc.length ? lrc : @"暂无歌词")));
    }];
}
@end
