#import "AuthSecretStore.h"
#import <Security/Security.h>

@interface AuthKeychainStore ()
@property (nonatomic, copy) NSDictionary *query;
@end

@implementation AuthKeychainStore

- (instancetype)initWithService:(NSString *)service {
    self = [super init];
    if (self) {
        _query = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
                   (__bridge id)kSecAttrService: service,
                   (__bridge id)kSecAttrAccount: @"local-auth"};
    }
    return self;
}

- (NSData *)readWithError:(NSError **)error {
    NSMutableDictionary *query = [self.query mutableCopy];
    query[(__bridge id)kSecReturnData] = @YES;
    query[(__bridge id)kSecMatchLimit] = (__bridge id)kSecMatchLimitOne;
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching((__bridge CFDictionaryRef)query, &result);
    if (status == errSecItemNotFound || ![self checkStatus:status error:error]) return nil;
    return CFBridgingRelease(result);
}

- (BOOL)writeData:(NSData *)data error:(NSError **)error {
    NSDictionary *attributes = @{(__bridge id)kSecValueData: data};
    OSStatus status = SecItemUpdate((__bridge CFDictionaryRef)self.query, (__bridge CFDictionaryRef)attributes);
    if (status == errSecItemNotFound) {
        NSMutableDictionary *item = [self.query mutableCopy];
        [item addEntriesFromDictionary:attributes];
        item[(__bridge id)kSecAttrAccessible] = (__bridge id)kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly;
        status = SecItemAdd((__bridge CFDictionaryRef)item, NULL);
    }
    return [self checkStatus:status error:error];
}

- (BOOL)deleteWithError:(NSError **)error {
    OSStatus status = SecItemDelete((__bridge CFDictionaryRef)self.query);
    return status == errSecItemNotFound || [self checkStatus:status error:error];
}

- (BOOL)checkStatus:(OSStatus)status error:(NSError **)error {
    if (status == errSecSuccess) return YES;
    if (error) {
        *error = [NSError errorWithDomain:NSOSStatusErrorDomain code:status
                                userInfo:@{NSLocalizedDescriptionKey: @"无法访问本机钥匙串，请重试"}];
    }
    return NO;
}

@end
