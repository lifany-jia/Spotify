#import <Foundation/Foundation.h>

@class NCMAPIClient;
@class SearchItem;

@interface NCMPlaylistRepository : NSObject
- (instancetype)initWithClient:(NCMAPIClient *)client;
- (void)loadPlaylistsForOwner:(int64_t)owner completion:(void (^)(NSArray<SearchItem *> *, NSError *))completion;
- (void)addSong:(int64_t)songID toPlaylist:(int64_t)playlistID completion:(void (^)(NSError *))completion;
@end
