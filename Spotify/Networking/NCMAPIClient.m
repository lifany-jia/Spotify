#import "NCMAPIClient.h"
#import <AFNetworking/AFHTTPSessionManager.h>

NSErrorDomain const NCMAPIErrorDomain = @"NCMAPIErrorDomain";
NSErrorUserInfoKey const NCMAPIResponseCodeKey = @"NCMAPIResponseCode";

@interface NCMAPIClient ()
@property (nonatomic, strong) AFHTTPSessionManager *manager;
@end

@implementation NCMAPIClient

+ (NCMAPIClient *)sharedClient {
    static NCMAPIClient *client;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSString *baseURL = [NSBundle.mainBundle objectForInfoDictionaryKey:@"NCMAPIBaseURL"];
        NSURLComponents *components = [NSURLComponents componentsWithString:baseURL];
        NSURL *resource = [NSBundle.mainBundle URLForResource:@"NCMHost" withExtension:@"txt"];
        NSString *host = resource ? [NSString stringWithContentsOfURL:resource encoding:NSUTF8StringEncoding error:nil] : nil;
        if ([components.host isEqual:@"localhost"] && host.length) components.host = host;
        client = [[NCMAPIClient alloc] initWithBaseURL:components.URL
                                 sessionConfiguration:NSURLSessionConfiguration.ephemeralSessionConfiguration];
    });
    return client;
}

- (instancetype)initWithBaseURL:(NSURL *)baseURL
           sessionConfiguration:(NSURLSessionConfiguration *)configuration {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *session = [configuration copy];
        session.HTTPShouldSetCookies = NO;
        session.HTTPCookieStorage = nil;
        session.URLCache = nil;
        _manager = [[AFHTTPSessionManager alloc] initWithBaseURL:baseURL sessionConfiguration:session];
        _manager.requestSerializer.timeoutInterval = 15;
        [_manager setTaskWillPerformHTTPRedirectionBlock:^NSURLRequest *(NSURLSession *session,
            NSURLSessionTask *task, NSURLResponse *response, NSURLRequest *request) {
            return [task.originalRequest valueForHTTPHeaderField:@"Cookie"] ? nil : request;
        }];
    }
    return self;
}

- (NSURLSessionDataTask * _Nullable)requestWithMethod:(NSString *)method
                     path:(NSString *)path
               parameters:(NSDictionary<NSString *, id> *)parameters
                  headers:(NSDictionary<NSString *, NSString *> *)headers
               completion:(NCMAPICompletion)completion {
    return [self requestWithMethod:method path:path parameters:parameters headers:headers
                    acceptedCodes:[NSSet setWithObject:@200] completion:completion];
}

- (NSURLSessionDataTask *)requestLoginPath:(NSString *)path parameters:(NSDictionary *)parameters
                                   cookie:(NSString *)cookie acceptedCodes:(NSSet<NSNumber *> *)acceptedCodes
                               completion:(NCMAPICompletion)completion {
    NSMutableDictionary *query = [parameters mutableCopy] ?: [NSMutableDictionary dictionary];
    query[@"timestamp"] = @((int64_t)(NSDate.date.timeIntervalSince1970 * 1000));
    query[@"noCookie"] = @"true";
    return [self requestWithMethod:@"GET" path:path parameters:query
                           headers:@{@"Cookie": cookie ?: @"", @"X-Apicache-Bypass": @"true"}
                     acceptedCodes:acceptedCodes completion:completion];
}

- (NSURLSessionDataTask *)requestWithMethod:(NSString *)method path:(NSString *)path
                                parameters:(NSDictionary *)parameters headers:(NSDictionary *)headers
                             acceptedCodes:(NSSet<NSNumber *> *)acceptedCodes completion:(NCMAPICompletion)completion {
    NSMutableDictionary *requestHeaders = [headers mutableCopy] ?: [NSMutableDictionary dictionary];
    NSString *cookie = requestHeaders[@"Cookie"] ?: self.sessionCookie;
    if (cookie.length) {
        requestHeaders[@"Cookie"] = cookie;
        requestHeaders[@"X-Apicache-Bypass"] = @"true";
    } else {
        [requestHeaders removeObjectForKey:@"Cookie"];
    }
    NSURLSessionDataTask *dataTask = [self.manager dataTaskWithHTTPMethod:method
                               URLString:path
                               parameters:parameters
                                  headers:requestHeaders
                           uploadProgress:nil
                         downloadProgress:nil
                                  success:^(NSURLSessionDataTask *task, id responseObject) {
        NSDictionary *response = [responseObject isKindOfClass:NSDictionary.class] ? responseObject : nil;
        // playlist/tracks wraps the upstream response on a successful write.
        if ([path isEqualToString:@"playlist/tracks"] && [response[@"body"] isKindOfClass:NSDictionary.class]) {
            response = response[@"body"];
        }
        id code = response[@"code"];
        if (!code && [path isEqualToString:@"login/status"] && [response[@"data"] isKindOfClass:NSDictionary.class]) {
            code = response[@"data"][@"code"];
        }
        if (![code isKindOfClass:NSNumber.class]) {
            completion(nil, [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
                                            userInfo:@{NSLocalizedDescriptionKey: @"网易云返回的数据格式无效"}]);
            return;
        }
        if (![acceptedCodes containsObject:code]) {
            completion(nil, [self rejectionWithCode:code underlyingError:nil]);
            return;
        }
        completion(response, nil);
    } failure:^(NSURLSessionDataTask *task, NSError *error) {
        NSHTTPURLResponse *response = (NSHTTPURLResponse *)task.response;
        NSInteger status = [response isKindOfClass:NSHTTPURLResponse.class] ? response.statusCode : 0;
        if (status >= 300) {
            completion(nil, [self rejectionWithCode:@(status) underlyingError:error]);
            return;
        }
        NCMAPIError code = NCMAPIErrorRequestFailed;
        NSString *description = @"网易云请求失败";
        if ([error.domain isEqualToString:NSURLErrorDomain] && error.code == NSURLErrorTimedOut) {
            code = NCMAPIErrorTimedOut;
            description = @"网易云请求超时";
        }
        completion(nil, [NSError errorWithDomain:NCMAPIErrorDomain code:code
                                        userInfo:@{NSLocalizedDescriptionKey: description,
                                                   NSUnderlyingErrorKey: error}]);
    }];
    [dataTask resume];
    return dataTask;
}

- (NSError *)rejectionWithCode:(NSNumber *)code underlyingError:(nullable NSError *)error {
    NSMutableDictionary *details = [@{NSLocalizedDescriptionKey:
                                          [NSString stringWithFormat:@"网易云接口返回错误码 %@", code],
                                      NCMAPIResponseCodeKey: code} mutableCopy];
    details[NSUnderlyingErrorKey] = error;
    return [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorRejected userInfo:details];
}

@end
