#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@protocol AuthSecretStore <NSObject>
- (nullable NSData *)readWithError:(NSError **)error;
- (BOOL)writeData:(NSData *)data error:(NSError **)error;
- (BOOL)deleteWithError:(NSError **)error;
@end

@interface AuthKeychainStore : NSObject <AuthSecretStore>
- (instancetype)initWithService:(NSString *)service;
@end

NS_ASSUME_NONNULL_END
