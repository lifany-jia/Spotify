#import "SearchService.h"

NS_ASSUME_NONNULL_BEGIN

@interface FakeSearchService : NSObject <SearchService>

+ (NSArray<NSString *> *)suggestionsForQuery:(NSString *)query;
+ (NSArray<SearchItem *> *)previewItemsForQuery:(NSString *)query;
+ (nullable SearchItem *)playableSongForItem:(SearchItem *)item;
+ (NSString *)titleForKind:(SearchKind)kind;
+ (NSArray<SearchItem *> *)resultsForQuery:(NSString *)query kind:(SearchKind)kind;
+ (NSArray<SearchItem *> *)songPageFromResults:(NSArray<SearchItem *> *)results offset:(NSUInteger)offset;

@end

@interface RecentSearchHistory : NSObject

@property (nonatomic, copy, readonly) NSArray<NSString *> *queries;

- (instancetype)initWithDefaults:(NSUserDefaults *)defaults;
- (void)recordQuery:(NSString *)query;
- (void)removeQuery:(NSString *)query;
- (void)removeAllQueries;

@end

NS_ASSUME_NONNULL_END
