#import "NCMCookieStore.h"
#import <Security/Security.h>

@interface NCMCookieStore ()
@property (nonatomic, copy) NSDictionary *query;
@end

@implementation NCMCookieStore

- (instancetype)initWithService:(NSString *)service {
    self = [super init];
    if (self) {
        _query = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                   (__bridge id)kSecAttrService: service,
                   (__bridge id)kSecAttrAccount: @"ncm-session"};
    }
    return self;
}

- (NSString *)loadCookieWithError:(NSError **)error {
    NSMutableDictionary *query = [self.query mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecItemNotFound) return nil;
    if (![self checkStatus:status error:error]) return nil;
    NSData *data = CFBridgingRelease(result);
    return [[NSString alloc] initWithData:data encoding:NSUTF8StringEncoding];
}

- (BOOL)saveCookie:(NSString *)cookie error:(NSError **)error {
    NSDictionary *attributes = @{(__bridge id)kSecValueData: [cookie dataUsingEncoding:NSUTF8StringEncoding],
                                 (__bridge id)kSecAttrAccessible: (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly};
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)self.query, (__bridge CFDictionaryRef)attributes);
    if (status == errSecItemNotFound) {
        NSMutableDictionary *item = [self.query mutableCopy];
        [item addEntriesFromDictionary:attributes];
        status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
    }
    return [self checkStatus:status error:error];
}

- (BOOL)deleteCookieWithError:(NSError **)error {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)self.query);
    return status == errSecItemNotFound || [self checkStatus:status error:error];
}

- (BOOL)checkStatus:(OSStatus)status error:(NSError **)error {
    if (status == errSecSuccess) return YES;
    if (error) {
        *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status
                                userInfo:@{NSLocalizedDescriptionKey: @"无法访问登录凭据，请重试"}];
    }
    return NO;
}

+ (NSString *)requestCookieFromLoginResponse:(id)value {
    if (![value isKindOfClass:NSString.class] ||
        [value rangeOfCharacterFromSet:NSCharacterSet.controlCharacterSet].location != NSNotFound) return nil;

    NSMutableDictionary<NSString *, NSString *> *cookies = [NSMutableDictionary dictionary];
    for (NSString *segment in [value componentsSeparatedByString:@";"]) {
        NSString *pair = [segment stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        NSRange equals = [pair rangeOfString:@"="];
        if (equals.location == NSNotFound || NSMaxRange(equals) == pair.length) continue;
        NSString *name = [pair substringToIndex:equals.location];
        if ([name isEqualToString:@"MUSIC_U"] || [name isEqualToString:@"__csrf"]) cookies[name] = pair;
    }
    if (!cookies[@"MUSIC_U"]) return nil;
    return cookies[@"__csrf"] ? [@[cookies[@"MUSIC_U"], cookies[@"__csrf"]] componentsJoinedByString:@"; "]
                              : cookies[@"MUSIC_U"];
}

@end
