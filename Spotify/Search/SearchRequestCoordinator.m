#import "SearchRequestCoordinator.h"

@interface SearchRequestCoordinator ()
@property (nonatomic, strong, nullable) NSTimer *timer;
@property (nonatomic, copy, nullable) dispatch_block_t cancelRequest;
@property (nonatomic) NSUInteger generation;
@end

@implementation SearchRequestCoordinator

- (void)scheduleAfterDelay:(NSTimeInterval)delay start:(SearchRequestStart)start {
    [self cancel];
    NSUInteger generation = self.generation;
    __weak typeof(self) weakSelf = self;
    SearchRequestIsCurrent isCurrent = ^BOOL {
        SearchRequestCoordinator *self = weakSelf;
        return self && self.generation == generation;
    };
    dispatch_block_t begin = ^{
        SearchRequestCoordinator *self = weakSelf;
        if (!self || !isCurrent()) return;
        self.timer = nil;
        dispatch_block_t cancel = start(isCurrent);
        if (isCurrent()) self.cancelRequest = cancel;
        else if (cancel) cancel();
    };
    if (delay <= 0) begin();
    else self.timer = [NSTimer scheduledTimerWithTimeInterval:delay repeats:NO block:^(NSTimer *timer) { begin(); }];
}

- (void)cancel {
    self.generation++;
    [self.timer invalidate];
    self.timer = nil;
    dispatch_block_t cancel = self.cancelRequest;
    self.cancelRequest = nil;
    if (cancel) cancel();
}

- (void)dealloc {
    [_timer invalidate];
    if (_cancelRequest) _cancelRequest();
}

@end
