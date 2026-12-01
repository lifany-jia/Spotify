#import "NCMPlaylistRepository.h"
#import "../Networking/NCMAPIClient.h"
#import "../Search/SearchItem.h"

@interface NCMPlaylistRepository ()
@property (nonatomic, strong) NCMAPIClient *client;
@end

@implementation NCMPlaylistRepository
- (instancetype)initWithClient:(NCMAPIClient *)client {
    self = [super init];
    if (self) _client = client;
    return self;
}

- (instancetype)init {
    return [self initWithClient:NCMAPIClient.sharedClient];
}

- (void)loadPlaylistsForOwner:(int64_t)owner completion:(void (^)(NSArray<SearchItem *> *, NSError *))completion {
    [self loadPageForOwner:owner offset:0 items:[NSMutableArray array] completion:completion];
}

- (void)loadPageForOwner:(int64_t)owner offset:(NSUInteger)offset items:(NSMutableArray *)items
              completion:(void (^)(NSArray<SearchItem *> *, NSError *))completion {
    [self.client requestWithMethod:@"GET" path:@"user/playlist"
        parameters:@{@"uid": @(owner), @"offset": @(offset), @"limit": @100} headers:nil
        completion:^(NSDictionary *response, NSError *error) {
        NSArray *rows = response[@"playlist"];
        if (error || ![rows isKindOfClass:NSArray.class]) {
            completion(nil, error ?: [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
                userInfo:@{NSLocalizedDescriptionKey: @"无法读取歌单列表"}]);
            return;
        }
        for (NSDictionary *row in rows) {
            if (![row isKindOfClass:NSDictionary.class] || ![row[@"userId"] isEqual:@(owner)] ||
                ![row[@"id"] isKindOfClass:NSNumber.class] || [row[@"id"] longLongValue] <= 0 ||
                ![row[@"name"] isKindOfClass:NSString.class]) continue;
            SearchItem *item = [[SearchItem alloc] initWithTitle:row[@"name"] subtitle:@"" kind:SearchKindPlaylist artworkURL:[row[@"coverImgUrl"] isKindOfClass:NSString.class] ? [NSURL URLWithString:row[@"coverImgUrl"]] : nil];
            item.songID = [row[@"id"] longLongValue];
            [items addObject:item];
        }
        if (rows.count && [response[@"more"] isEqual:@YES]) {
            [self loadPageForOwner:owner offset:offset + rows.count items:items completion:completion];
        } else {
            completion([items copy], nil);
        }
    }];
}

- (void)addSong:(int64_t)songID toPlaylist:(int64_t)playlistID completion:(void (^)(NSError *))completion {
    [self.client requestWithMethod:@"POST" path:@"playlist/tracks"
        parameters:@{@"op": @"add", @"pid": @(playlistID), @"tracks": @(songID).stringValue} headers:nil
        completion:^(NSDictionary *response, NSError *error) { completion(error); }];
}
@end
