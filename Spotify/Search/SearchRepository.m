#import "SearchRepository.h"
#import "NCMSearchModels.h"
#import "../Networking/NCMAPIClient.h"
#import <YYModel/YYModel.h>

static NSDictionary *SearchDictionary(id value) {
    return [value isKindOfClass:NSDictionary.class] ? value : nil;
}

static NSString *SearchText(id value) {
    return [value isKindOfClass:NSString.class] ? value : @"";
}

static NSError *InvalidSearchResponse(void) {
    return [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
                           userInfo:@{NSLocalizedDescriptionKey: @"网易云搜索结果格式无效"}];
}

static NSArray<NCMSong *> *ParseSongs(NSArray *rows) {
    if (!rows) return nil;
    NSArray<NCMSong *> *songs = [NSArray yy_modelArrayWithClass:NCMSong.class json:rows];
    return songs.count == rows.count ? songs : nil;
}

static NSArray *SearchRows(NSDictionary *result, NSString *key, NSString *countKey) {
    id rows = result[key];
    if ([rows isKindOfClass:NSArray.class]) return rows;
    if (result && (!rows || rows == NSNull.null) &&
        (result.count == 0 || [@0 isEqual:result[countKey]])) return @[];
    return nil;
}

@interface SearchRepository ()
@property (nonatomic, strong) NCMAPIClient *client;
@end

@implementation SearchRepository

- (instancetype)initWithAPIClient:(NCMAPIClient *)client {
    self = [super init];
    if (self) _client = client;
    return self;
}

- (NSURLSessionDataTask *)fetchSongsMatchingQuery:(NSString *)query completion:(SongSearchCompletion)completion {
    return [self fetchCloudSearchForQuery:query type:@1 offset:0 limit:30 completion:^(NSDictionary *result, NSError *error) {
        NSArray *songs = ParseSongs(SearchRows(result, @"songs", @"songCount"));
        completion(songs, error ?: (songs ? nil : InvalidSearchResponse()));
    }];
}

- (NSURLSessionDataTask *)fetchKeywordsMatchingQuery:(NSString *)query
    completion:(void (^)(NSArray<NSString *> *, NSError *))completion {
    return [self.client requestWithMethod:@"GET" path:@"search/suggest"
        parameters:@{@"keywords": query, @"type": @"mobile"} headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        NSDictionary *result = SearchDictionary(response[@"result"]);
        id rows = result[@"allMatch"];
        if (error || (rows && rows != NSNull.null && ![rows isKindOfClass:NSArray.class])) {
            completion(nil, error ?: InvalidSearchResponse());
            return;
        }
        NSMutableOrderedSet<NSString *> *keywords = [NSMutableOrderedSet orderedSet];
        if ([rows isKindOfClass:NSArray.class]) {
            for (id row in rows) {
                NSString *keyword = SearchText(SearchDictionary(row)[@"keyword"]);
                if (keyword.length) [keywords addObject:keyword];
                if (keywords.count == 7) break;
            }
        }
        completion(keywords.array, nil);
    }];
}

- (NSURLSessionDataTask *)fetchResultsMatchingQuery:(NSString *)query kind:(SearchKind)kind
                                             offset:(NSUInteger)offset limit:(NSUInteger)limit
                                         completion:(SearchResultsCompletion)completion {
    NSNumber *type = @[@1, @1000, @100, @10, @1004, @1014, @1009, @1002][kind];
    NSString *key = @[@"songs", @"playlists", @"artists", @"albums", @"mvs", @"videos", @"djRadios", @"userprofiles"][kind];
    NSString *countKey = @[@"songCount", @"playlistCount", @"artistCount", @"albumCount", @"mvCount", @"videoCount", @"djRadiosCount", @"userprofileCount"][kind];
    return [self fetchCloudSearchForQuery:query type:type offset:offset limit:limit
        completion:^(NSDictionary *result, NSError *error) {
        NSArray *rows = SearchRows(result, key, countKey);
        NSArray *items = rows ? [self itemsFromRows:rows kind:kind] : nil;
        if (error || !items) {
            completion(nil, NO, error ?: InvalidSearchResponse());
            return;
        }
        id count = result[countKey];
        BOOL hasMore = rows.count == limit && (![count isKindOfClass:NSNumber.class] ||
            offset + rows.count < [count unsignedIntegerValue]);
        completion(items, hasMore, nil);
    }];
}

- (NSURLSessionDataTask *)fetchCloudSearchForQuery:(NSString *)query type:(NSNumber *)type
                                            offset:(NSUInteger)offset limit:(NSUInteger)limit
                                        completion:(NCMAPICompletion)completion {
    return [self.client requestWithMethod:@"GET" path:@"cloudsearch"
        parameters:@{@"keywords": query, @"type": type, @"offset": @(offset), @"limit": @(limit)}
        headers:nil completion:^(NSDictionary *response, NSError *error) {
        completion(SearchDictionary(response[@"result"]), error);
    }];
}

- (NSArray<SearchItem *> *)itemsFromRows:(NSArray *)rows kind:(SearchKind)kind {
    NSMutableArray<SearchItem *> *items = [NSMutableArray arrayWithCapacity:rows.count];
    if (kind == SearchKindSong) {
        NSArray<NCMSong *> *songs = ParseSongs(rows);
        if (!songs) return nil;
        for (NCMSong *song in songs) [items addObject:song.playableItem];
        return items;
    }
    for (id value in rows) {
        NSDictionary *row = SearchDictionary(value);
        NSString *titleKey = kind == SearchKindVideo ? @"title" : kind == SearchKindUser ? @"nickname" : @"name";
        NSString *title = SearchText(row[titleKey]);
        if (!title.length) return nil;
        NSString *subtitle = @"";
        NSString *artwork = SearchText(row[@"picUrl"]);
        if (kind == SearchKindPlaylist) {
            artwork = SearchText(row[@"coverImgUrl"]);
            subtitle = SearchText(SearchDictionary(row[@"creator"])[@"nickname"]);
        } else if (kind == SearchKindAlbum) {
            subtitle = SearchText(SearchDictionary(row[@"artist"])[@"name"]);
        } else if (kind == SearchKindMV) {
            artwork = SearchText(row[@"cover"]);
            subtitle = SearchText(row[@"artistName"]);
        } else if (kind == SearchKindVideo) {
            artwork = SearchText(row[@"coverUrl"]);
        } else if (kind == SearchKindRadio) {
            subtitle = SearchText(SearchDictionary(row[@"dj"])[@"nickname"]);
        } else if (kind == SearchKindUser) {
            artwork = SearchText(row[@"avatarUrl"]);
        } else if (!artwork.length) {
            artwork = SearchText(row[@"img1v1Url"]);
        }
        NSURL *url = artwork.length ? [NSURL URLWithString:artwork] : nil;
        SearchItem *item = [[SearchItem alloc] initWithTitle:title subtitle:subtitle kind:kind artworkURL:url];
        if ((kind == SearchKindArtist || kind == SearchKindRadio) && [row[@"id"] isKindOfClass:NSNumber.class])
            item.songID = [row[@"id"] longLongValue];
        [items addObject:item];
    }
    return items;
}

@end
