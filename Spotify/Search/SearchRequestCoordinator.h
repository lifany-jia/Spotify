#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef BOOL (^SearchRequestIsCurrent)(void);
typedef dispatch_block_t _Nonnull (^SearchRequestStart)(SearchRequestIsCurrent isCurrent);

// Used on the main thread. The predicate guards callbacks delivered after cancellation.
@interface SearchRequestCoordinator : NSObject
- (void)scheduleAfterDelay:(NSTimeInterval)delay start:(SearchRequestStart)start;
- (void)cancel;
@end

NS_ASSUME_NONNULL_END
