#import "NCMLikedSongsRepository.h"
#import "../Networking/NCMAPIClient.h"
#import "../Search/NCMSearchModels.h"
#import "../Search/SearchItem.h"
#import <YYModel/YYModel.h>

static NSError *InvalidLikedSongs(void) {
    return [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
                           userInfo:@{NSLocalizedDescriptionKey: @"网易云返回的喜欢歌曲数据无效"}];
}

@interface NCMLikedSongsRepository ()
@property (nonatomic, strong) NCMAPIClient *client;
@end

@implementation NCMLikedSongsRepository

- (instancetype)initWithClient:(NCMAPIClient *)client {
    self = [super init];
    if (self) _client = client;
    return self;
}

- (NSURLSessionDataTask *)loadLikedIDsForUser:(int64_t)userID
    completion:(void (^)(NSArray<NSNumber *> *, NSError *))completion {
    return [self.client requestWithMethod:@"GET" path:@"likelist" parameters:@{@"uid": @(userID)} headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        NSArray *rows = response[@"ids"];
        if (error || ![rows isKindOfClass:NSArray.class]) {
            completion(nil, error ?: InvalidLikedSongs());
            return;
        }
        NSMutableOrderedSet<NSNumber *> *identifiers = [NSMutableOrderedSet orderedSet];
        for (id identifier in rows) {
            if (![identifier isKindOfClass:NSNumber.class] || [identifier longLongValue] <= 0) {
                completion(nil, InvalidLikedSongs());
                return;
            }
            [identifiers addObject:identifier];
        }
        completion(identifiers.array, nil);
    }];
}

- (NSURLSessionDataTask *)loadDetailsForIDs:(NSArray<NSNumber *> *)identifiers
    completion:(void (^)(NSArray<SearchItem *> *, NSError *))completion {
    NSString *ids = [identifiers componentsJoinedByString:@","];
    return [self.client requestWithMethod:@"GET" path:@"song/detail" parameters:@{@"ids": ids} headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        NSArray *rows = response[@"songs"];
        if (error || ![rows isKindOfClass:NSArray.class]) {
            completion(nil, error ?: InvalidLikedSongs());
            return;
        }
        NSArray<NCMSong *> *songs = [NSArray yy_modelArrayWithClass:NCMSong.class json:rows];
        if (songs.count != rows.count) {
            completion(nil, InvalidLikedSongs());
            return;
        }
        NSMutableDictionary<NSNumber *, SearchItem *> *songsByID = [NSMutableDictionary dictionary];
        for (NCMSong *song in songs) songsByID[@(song.songID)] = song.playableItem;

        NSMutableArray<SearchItem *> *orderedSongs = [NSMutableArray array];
        for (NSNumber *identifier in identifiers) {
            SearchItem *song = songsByID[identifier];
            if (song) [orderedSongs addObject:song];
        }
        completion(orderedSongs, nil);
    }];
}

@end
