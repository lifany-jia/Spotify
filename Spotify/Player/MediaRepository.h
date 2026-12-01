#import "../Search/SearchItem.h"

typedef NS_ENUM(NSInteger, HomeShelf) {
    HomeShelfDailySongs, HomeShelfDailyPlaylists, HomeShelfRecommended, HomeShelfNewSongs,
    HomeShelfQuality, HomeShelfCharts, HomeShelfPodcasts
};

@interface HomePlaylist : SearchItem
@property (nonatomic) int64_t playlistID;
@end

typedef void (^HomeItemsCompletion)(NSArray<SearchItem *> *, NSError *);

@interface MediaRepository : NSObject
@property (nonatomic, readonly) int64_t homeUserID;
- (NSURLSessionDataTask *)artistWithID:(int64_t)artistID completion:(void (^)(NSString *, NSURL *, NSString *))completion;
- (void)loadShelf:(HomeShelf)shelf completion:(HomeItemsCompletion)completion;
- (void)loadFollowedItem:(SearchItem *)item completion:(HomeItemsCompletion)completion;
- (void)loadPlaylist:(HomePlaylist *)playlist completion:(HomeItemsCompletion)completion;
+ (NSArray<SearchItem *> *)itemsFromResponse:(NSDictionary *)response shelf:(HomeShelf)shelf;
- (NSURLSessionDataTask *)streamForSong:(int64_t)songID quality:(NSString *)quality completion:(void (^)(NSURL *, NSString *))completion;
- (NSURLSessionDataTask *)lyricsForSong:(int64_t)songID completion:(void (^)(NSString *))completion;
+ (NSArray<SearchItem *> *)tracksFromRecommendations:(NSArray *)rows podcasts:(BOOL)podcasts;
@end
