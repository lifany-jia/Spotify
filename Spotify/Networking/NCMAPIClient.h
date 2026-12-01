#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

FOUNDATION_EXPORT NSErrorDomain const NCMAPIErrorDomain;
FOUNDATION_EXPORT NSErrorUserInfoKey const NCMAPIResponseCodeKey;

typedef NS_ERROR_ENUM(NCMAPIErrorDomain, NCMAPIError) {
    NCMAPIErrorRequestFailed = 1,
    NCMAPIErrorTimedOut,
    NCMAPIErrorInvalidResponse,
    NCMAPIErrorRejected,
};

typedef void (^NCMAPICompletion)(NSDictionary<NSString *, id> * _Nullable response,
                                 NSError * _Nullable error);

@interface NCMAPIClient : NSObject

@property (class, nonatomic, readonly) NCMAPIClient *sharedClient;
@property (atomic, copy, nullable) NSString *sessionCookie;

- (instancetype)init NS_UNAVAILABLE;
- (instancetype)initWithBaseURL:(NSURL *)baseURL
           sessionConfiguration:(NSURLSessionConfiguration *)configuration NS_DESIGNATED_INITIALIZER;

// Paths are relative to the configured API base URL. Completion is delivered on the main queue.
- (NSURLSessionDataTask * _Nullable)requestWithMethod:(NSString *)method
                     path:(NSString *)path
               parameters:(nullable NSDictionary<NSString *, id> *)parameters
                  headers:(nullable NSDictionary<NSString *, NSString *> *)headers
               completion:(NCMAPICompletion)completion;

- (NSURLSessionDataTask * _Nullable)requestLoginPath:(NSString *)path
                                         parameters:(nullable NSDictionary<NSString *, id> *)parameters
                                             cookie:(nullable NSString *)cookie
                                      acceptedCodes:(NSSet<NSNumber *> *)acceptedCodes
                                         completion:(NCMAPICompletion)completion;

@end

NS_ASSUME_NONNULL_END
