#import <Foundation/Foundation.h>

@class NCMAPIClient;
@class SearchItem;

NS_ASSUME_NONNULL_BEGIN

@interface NCMLikedSongsRepository : NSObject
- (instancetype)initWithClient:(NCMAPIClient *)client;
- (nullable NSURLSessionDataTask *)loadLikedIDsForUser:(int64_t)userID
    completion:(void (^)(NSArray<NSNumber *> * _Nullable identifiers, NSError * _Nullable error))completion;
- (nullable NSURLSessionDataTask *)loadDetailsForIDs:(NSArray<NSNumber *> *)identifiers
    completion:(void (^)(NSArray<SearchItem *> * _Nullable songs, NSError * _Nullable error))completion;
@end

NS_ASSUME_NONNULL_END
