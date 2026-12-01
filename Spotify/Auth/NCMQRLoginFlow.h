#import <Foundation/Foundation.h>

@class NCMAPIClient;

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, NCMQRLoginState) {
    NCMQRLoginStateLoading,
    NCMQRLoginStateWaiting,
    NCMQRLoginStateConfirming,
    NCMQRLoginStateExpired,
    NCMQRLoginStateAuthorized,
    NCMQRLoginStateFailed,
};

@interface NCMQRLoginFlow : NSObject
@property (nonatomic, copy, nullable) void (^onUpdate)(NCMQRLoginState state, NSData * _Nullable image,
    NSString * _Nullable cookie, NSError * _Nullable error);

- (instancetype)initWithClient:(NCMAPIClient *)client pollInterval:(NSTimeInterval)pollInterval;
- (void)start;
- (void)stop;
@end

NS_ASSUME_NONNULL_END
