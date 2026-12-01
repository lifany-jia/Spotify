#import "AuthCredential.h"
#import <CommonCrypto/CommonCryptoError.h>
#import <CommonCrypto/CommonKeyDerivation.h>
#import <Security/Security.h>

static const uint32_t AuthPBKDFRounds = 600000;

NSData *AuthRandomData(NSUInteger size) {
    NSMutableData *data = [NSMutableData dataWithLength:size];
    return SecRandomCopyBytes(kSecRandomDefault, size, data.mutableBytes) == errSecSuccess ? data : nil;
}

static NSData *Derive(NSString *secret, NSData *salt) {
    NSData *input = [secret dataUsingEncoding:NSUTF8StringEncoding];
    if (!input) return nil;
    NSMutableData *result = [NSMutableData dataWithLength:32];
    int status = CCKeyDerivationPBKDF(kCCPBKDF2, input.bytes, input.length, salt.bytes, salt.length,
                                    kCCPRFHmacAlgSHA256, AuthPBKDFRounds, result.mutableBytes, result.length);
    return status == kCCSuccess ? result : nil;
}

NSDictionary *AuthMakeCredential(NSString *secret) {
    NSData *salt = AuthRandomData(16);
    NSData *hash = salt ? Derive(secret, salt) : nil;
    return hash ? @{@"salt": salt, @"hash": hash} : nil;
}

BOOL AuthMatchesCredential(NSString *secret, NSDictionary *credential) {
    NSData *salt = credential[@"salt"];
    NSData *expected = credential[@"hash"];
    if (salt.length != 16 || expected.length != 32) return NO;
    NSData *candidate = Derive(secret, salt);
    if (candidate.length != expected.length) return NO;
    const uint8_t *a = candidate.bytes;
    const uint8_t *b = expected.bytes;
    uint8_t difference = 0;
    for (NSUInteger i = 0; i < expected.length; i++) difference |= a[i] ^ b[i];
    return difference == 0;
}
