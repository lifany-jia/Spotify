#import <Foundation/Foundation.h>

@class NCMLikedSongsRepository;
@class SearchItem;

NS_ASSUME_NONNULL_BEGIN

@interface NCMLibraryService : NSObject
- (instancetype)initWithRepository:(NCMLikedSongsRepository *)repository;
- (void)loadLikedSongsForUser:(int64_t)userID
    completion:(void (^)(NSArray<SearchItem *> * _Nullable songs, NSError * _Nullable error))completion;
- (void)cancel;
@end

NS_ASSUME_NONNULL_END
