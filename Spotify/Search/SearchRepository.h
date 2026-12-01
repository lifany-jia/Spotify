#import "SearchService.h"

@class NCMAPIClient;

NS_ASSUME_NONNULL_BEGIN

@interface SearchRepository : NSObject

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithAPIClient:(NCMAPIClient *)client NS_DESIGNATED_INITIALIZER;
- (nullable NSURLSessionDataTask *)fetchSongsMatchingQuery:(NSString *)query completion:(SongSearchCompletion)completion;

- (nullable NSURLSessionDataTask *)fetchKeywordsMatchingQuery:(NSString *)query
    completion:(void (^)(NSArray<NSString *> * _Nullable keywords, NSError * _Nullable error))completion;
- (nullable NSURLSessionDataTask *)fetchResultsMatchingQuery:(NSString *)query kind:(SearchKind)kind
                                                      offset:(NSUInteger)offset limit:(NSUInteger)limit
                                                  completion:(SearchResultsCompletion)completion;
@end

NS_ASSUME_NONNULL_END
