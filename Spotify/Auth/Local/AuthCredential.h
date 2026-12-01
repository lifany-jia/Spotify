#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
NSData * _Nullable AuthRandomData(NSUInteger size);
NSDictionary * _Nullable AuthMakeCredential(NSString *secret);
BOOL AuthMatchesCredential(NSString *secret, NSDictionary *credential);
NS_ASSUME_NONNULL_END
