#import "NCMQRLoginFlow.h"
#import "NCMCookieStore.h"
#import "../Networking/NCMAPIClient.h"

static NSString *QRString(NSDictionary *response, NSString *key) {
    id data = response[@"data"];
    id value = [data isKindOfClass:NSDictionary.class] ? data[key] : nil;
    return [value isKindOfClass:NSString.class] ? value : nil;
}

@interface NCMQRLoginFlow ()
@property (nonatomic, strong) NCMAPIClient *client;
@property (nonatomic) NSTimeInterval interval;
@property (nonatomic, strong) NSURLSessionDataTask *task;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) NSUInteger generation;
@property (nonatomic, copy) NSData *image;
@end

@implementation NCMQRLoginFlow

- (instancetype)init {
    return [self initWithClient:NCMAPIClient.sharedClient pollInterval:2];
}

- (instancetype)initWithClient:(NCMAPIClient *)client pollInterval:(NSTimeInterval)pollInterval {
    self = [super init];
    if (self) {
        _client = client;
        _interval = pollInterval;
    }
    return self;
}

- (void)dealloc {
    [_timer invalidate];
    [_task cancel];
}

- (void)stop {
    self.generation += 1;
    [self.timer invalidate];
    self.timer = nil;
    [self.task cancel];
    self.task = nil;
    self.image = nil;
}

- (void)start {
    [self stop];
    NSUInteger generation = self.generation;
    [self emit:NCMQRLoginStateLoading cookie:nil error:nil];
    if (generation != self.generation) return;

    __weak typeof(self) weakSelf = self;
    self.task = [self.client requestLoginPath:@"login/qr/key" parameters:nil cookie:nil
        acceptedCodes:[NSSet setWithObject:@200] completion:^(NSDictionary *response, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self || generation != self.generation) return;
        NSString *key = QRString(response, @"unikey");
        if (key.length) [self createImageForKey:key generation:generation];
        else [self failWithError:error];
    }];
}

- (void)createImageForKey:(NSString *)key generation:(NSUInteger)generation {
    __weak typeof(self) weakSelf = self;
    self.task = [self.client requestLoginPath:@"login/qr/create" parameters:@{@"key": key, @"qrimg": @"true"}
        cookie:nil acceptedCodes:[NSSet setWithObject:@200] completion:^(NSDictionary *response, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self || generation != self.generation) return;
        NSString *encoded = QRString(response, @"qrimg");
        NSString *prefix = @"data:image/png;base64,";
        if ([encoded hasPrefix:prefix]) {
            self.image = [[NSData alloc] initWithBase64EncodedString:[encoded substringFromIndex:prefix.length] options:0];
        }
        if (!self.image.length) {
            [self failWithError:error];
            return;
        }
        [self emit:NCMQRLoginStateWaiting cookie:nil error:nil];
        [self schedulePollForKey:key generation:generation];
    }];
}

- (void)schedulePollForKey:(NSString *)key generation:(NSUInteger)generation {
    if (generation != self.generation) return;
    __weak typeof(self) weakSelf = self;
    self.timer = [NSTimer timerWithTimeInterval:self.interval repeats:NO block:^(NSTimer *timer) {
        [weakSelf pollKey:key generation:generation];
    }];
    [NSRunLoop.mainRunLoop addTimer:self.timer forMode:NSRunLoopCommonModes];
}

- (void)pollKey:(NSString *)key generation:(NSUInteger)generation {
    if (generation != self.generation) return;
    self.timer = nil;
    __weak typeof(self) weakSelf = self;
    self.task = [self.client requestLoginPath:@"login/qr/check" parameters:@{@"key": key} cookie:nil
        acceptedCodes:[NSSet setWithArray:@[@800, @801, @802, @803]] completion:^(NSDictionary *response, NSError *error) {
        typeof(self) self = weakSelf;
        if (!self || generation != self.generation) return;
        self.task = nil;
        switch ([response[@"code"] integerValue]) {
            case 800:
                [self stop];
                [self emit:NCMQRLoginStateExpired cookie:nil error:nil];
                break;
            case 801:
            case 802:
                [self emit:[response[@"code"] integerValue] == 801 ? NCMQRLoginStateWaiting : NCMQRLoginStateConfirming
                    cookie:nil error:nil];
                [self schedulePollForKey:key generation:generation];
                break;
            case 803: {
                NSString *cookie = [NCMCookieStore requestCookieFromLoginResponse:response[@"cookie"]];
                if (!cookie) {
                    [self failWithError:nil];
                    break;
                }
                [self stop];
                [self emit:NCMQRLoginStateAuthorized cookie:cookie error:nil];
                break;
            }
            default:
                [self failWithError:error];
                break;
        }
    }];
}

- (void)failWithError:(NSError *)error {
    [self stop];
    NSError *displayError = error ?: [NSError errorWithDomain:NCMAPIErrorDomain code:NCMAPIErrorInvalidResponse
        userInfo:@{NSLocalizedDescriptionKey: @"网易云返回的扫码数据无效"}];
    [self emit:NCMQRLoginStateFailed cookie:nil error:displayError];
}

- (void)emit:(NCMQRLoginState)state cookie:(NSString *)cookie error:(NSError *)error {
    if (self.onUpdate) self.onUpdate(state, self.image, cookie, error);
}

@end
