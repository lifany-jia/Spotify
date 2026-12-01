#import "SearchService.h"

@class SearchRepository;

NS_ASSUME_NONNULL_BEGIN

@interface NCMSearchService : NSObject <SearchService>
- (instancetype)init;
- (instancetype)initWithRepository:(SearchRepository *)repository NS_DESIGNATED_INITIALIZER;
@end

NS_ASSUME_NONNULL_END
