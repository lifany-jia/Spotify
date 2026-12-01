#import "../Search/SearchItem.h"
@class AuthProfile;
@interface LibraryStore : NSObject
+ (void)useProfile:(AuthProfile *)profile;
+ (NSArray<NSString *> *)playlists;
+ (BOOL)createPlaylist:(NSString *)name;
+ (NSArray<SearchItem *> *)itemsIn:(NSString *)collection;
+ (void)setItem:(SearchItem *)item saved:(BOOL)saved in:(NSString *)collection;
+ (BOOL)contains:(SearchItem *)item in:(NSString *)collection;
+ (NSString *)playlistKey:(NSString *)name;
@end
