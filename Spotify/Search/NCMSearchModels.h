#import <Foundation/Foundation.h>

@class SearchItem;

NS_ASSUME_NONNULL_BEGIN

@interface NCMArtist : NSObject
@property (nonatomic) int64_t artistID;
@property (nonatomic, copy) NSString *name;
@end

@interface NCMAlbum : NSObject
@property (nonatomic) int64_t albumID;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy, nullable) NSURL *artworkURL;
@end

@interface NCMSong : NSObject
@property (nonatomic) int64_t songID;
@property (nonatomic) NSInteger durationMilliseconds;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSArray<NCMArtist *> *artists;
@property (nonatomic, strong, nullable) NCMAlbum *album;
- (SearchItem *)playableItem;
@end

NS_ASSUME_NONNULL_END
