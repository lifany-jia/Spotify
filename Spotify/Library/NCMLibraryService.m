#import "NCMLibraryService.h"
#import "NCMLikedSongsRepository.h"
#import "../Networking/NCMAPIClient.h"

typedef void (^LikedSongsCompletion)(NSArray<SearchItem *> *, NSError *);

@interface NCMLibraryService ()
@property (nonatomic, strong) NCMLikedSongsRepository *repository;
@property (nonatomic, strong) NSURLSessionDataTask *task;
@property (nonatomic) NSUInteger generation;
@end

@implementation NCMLibraryService

- (instancetype)init {
    return [self initWithRepository:[[NCMLikedSongsRepository alloc] initWithClient:NCMAPIClient.sharedClient]];
}

- (instancetype)initWithRepository:(NCMLikedSongsRepository *)repository {
    self = [super init];
    if (self) _repository = repository;
    return self;
}

- (void)dealloc {
    [_task cancel];
}

- (void)cancel {
    self.generation += 1;
    [self.task cancel];
    self.task = nil;
}

- (void)loadLikedSongsForUser:(int64_t)userID completion:(LikedSongsCompletion)completion {
    [self cancel];
    NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;
    self.task = [self.repository loadLikedIDsForUser:userID completion:^(NSArray<NSNumber *> *identifiers, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self || generation != self.generation) return;
        self.task = nil;
        if (error) completion(nil, error);
        else [self loadDetailsForIDs:identifiers offset:0 results:[NSMutableArray array]
                          generation:generation completion:completion];
    }];
}

- (void)loadDetailsForIDs:(NSArray<NSNumber *> *)identifiers offset:(NSUInteger)offset
                 results:(NSMutableArray<SearchItem *> *)results generation:(NSUInteger)generation
              completion:(LikedSongsCompletion)completion {
    if (offset == identifiers.count) {
        completion([results copy], nil);
        return;
    }
    const NSUInteger batchSize = 200;
    NSUInteger count = MIN(batchSize, identifiers.count - offset);
    NSArray<NSNumber *> *batch = [identifiers subarrayWithRange:NSMakeRange(offset, count)];
    __weak typeof(self) weakSelf = self;
    self.task = [self.repository loadDetailsForIDs:batch completion:^(NSArray<SearchItem *> *songs, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self || generation != self.generation) return;
        self.task = nil;
        if (error) {
            completion(nil, error);
            return;
        }
        [results addObjectsFromArray:songs];
        [self loadDetailsForIDs:identifiers offset:offset + count results:results generation:generation completion:completion];
    }];
}

@end
