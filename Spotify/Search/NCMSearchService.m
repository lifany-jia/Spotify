#import "NCMSearchService.h"
#import "SearchRepository.h"
#import "../Networking/NCMAPIClient.h"

@interface NCMSearchService ()
@property (nonatomic, strong) SearchRepository *repository;
@end

@implementation NCMSearchService

- (instancetype)init {
    return [self initWithRepository:[[SearchRepository alloc] initWithAPIClient:NCMAPIClient.sharedClient]];
}

- (instancetype)initWithRepository:(SearchRepository *)repository {
    self = [super init];
    if (self) _repository = repository;
    return self;
}

- (void)searchSongsForQuery:(NSString *)query completion:(SongSearchCompletion)completion {
    NSString *term = [query stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (term.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], nil); });
        return;
    }
    [self.repository fetchSongsMatchingQuery:term completion:completion];
}

- (dispatch_block_t)searchSuggestionsForQuery:(NSString *)query completion:(SearchSuggestionsCompletion)completion {
    dispatch_group_t group = dispatch_group_create();
    __block NSArray<NSString *> *keywords;
    __block NSArray<SearchItem *> *songs;
    __block NSError *keywordsError;
    __block NSError *songsError;
    dispatch_group_enter(group);
    NSURLSessionDataTask *suggestions = [self.repository fetchKeywordsMatchingQuery:query completion:
        ^(NSArray<NSString *> *matches, NSError *error) {
        keywords = matches;
        keywordsError = error;
        dispatch_group_leave(group);
    }];
    dispatch_group_enter(group);
    NSURLSessionDataTask *preview = [self.repository fetchResultsMatchingQuery:query kind:SearchKindSong
        offset:0 limit:4 completion:^(NSArray<SearchItem *> *items, BOOL hasMore, NSError *error) {
        songs = items;
        songsError = error;
        dispatch_group_leave(group);
    }];
    dispatch_group_notify(group, dispatch_get_main_queue(), ^{
        completion(keywords, songs, keywordsError ?: songsError);
    });
    return ^{
        [suggestions cancel];
        [preview cancel];
    };
}

- (dispatch_block_t)searchResultsForQuery:(NSString *)query kind:(SearchKind)kind
                                   offset:(NSUInteger)offset completion:(SearchResultsCompletion)completion {
    NSURLSessionDataTask *task = [self.repository fetchResultsMatchingQuery:query kind:kind
        offset:offset limit:kind == SearchKindSong ? 10 : 30 completion:completion];
    return ^{ [task cancel]; };
}

- (SearchItem *)playableItemForItem:(SearchItem *)item {
    return item.kind == SearchKindSong ? item : nil;
}

@end
