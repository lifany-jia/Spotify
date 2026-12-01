#import "SearchItem.h"

@class NCMSong;

NS_ASSUME_NONNULL_BEGIN

typedef void (^SongSearchCompletion)(NSArray<NCMSong *> * _Nullable songs, NSError * _Nullable error);

typedef void (^SearchSuggestionsCompletion)(NSArray<NSString *> * _Nullable keywords,
                                            NSArray<SearchItem *> * _Nullable items, NSError * _Nullable error);
typedef void (^SearchResultsCompletion)(NSArray<SearchItem *> * _Nullable items, BOOL hasMore,
                                        NSError * _Nullable error);

@protocol SearchService <NSObject>
// A blank query returns an empty list. Completion is always delivered on the main queue.
- (void)searchSongsForQuery:(NSString *)query completion:(SongSearchCompletion)completion;
// Returned blocks cancel in-flight work. Completion is delivered on the main queue.
- (dispatch_block_t)searchSuggestionsForQuery:(NSString *)query completion:(SearchSuggestionsCompletion)completion;
- (dispatch_block_t)searchResultsForQuery:(NSString *)query kind:(SearchKind)kind
                                   offset:(NSUInteger)offset completion:(SearchResultsCompletion)completion;
- (nullable SearchItem *)playableItemForItem:(SearchItem *)item;
@end

NS_ASSUME_NONNULL_END
