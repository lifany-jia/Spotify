#import "LibraryStore.h"
#import "../Auth/AuthService.h"

@implementation LibraryStore
static NSString *account;

+ (void)useProfile:(AuthProfile *)profile {
    account = profile.netEaseUserID ? @(profile.netEaseUserID).stringValue : profile.email ?: profile.phone;
}
+ (NSString *)key:(NSString *)collection {
    return [NSString stringWithFormat:@"library.%@/%@", account ?: @"guest", collection];
}
+ (NSString *)playlistKey:(NSString *)name { return [@"playlist/" stringByAppendingString:name]; }
+ (NSArray *)playlists { return [NSUserDefaults.standardUserDefaults arrayForKey:[self key:@"lists"]] ?: @[]; }
+ (BOOL)createPlaylist:(NSString *)name {
    name = [name stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!name.length || [[self playlists] containsObject:name]) return NO;
    [NSUserDefaults.standardUserDefaults setObject:[[self playlists] arrayByAddingObject:name] forKey:[self key:@"lists"]];
    return YES;
}
+ (NSString *)identity:(SearchItem *)item {
    return item.songID ? [NSString stringWithFormat:@"%ld/%lld",(long)item.kind,item.songID] : [NSString stringWithFormat:@"%@·%@",item.title,item.subtitle];
}
+ (NSArray *)records:(NSString *)collection {
    return [NSUserDefaults.standardUserDefaults arrayForKey:[self key:collection]] ?: @[];
}
+ (BOOL)contains:(SearchItem *)item in:(NSString *)collection {
    return [[[self records:collection] valueForKey:@"key"] containsObject:[self identity:item]];
}
+ (void)setItem:(SearchItem *)item saved:(BOOL)saved in:(NSString *)collection {
    NSMutableArray *rows = [[self records:collection] mutableCopy];
    NSString *identity = [self identity:item];
    [rows removeObjectsAtIndexes:[rows indexesOfObjectsPassingTest:^BOOL(NSDictionary *row, NSUInteger i, BOOL *stop) {
        return [row[@"key"] isEqual:identity];
    }]];
    if (saved) [rows insertObject:@{@"key":identity, @"id":@(item.songID), @"artist":@(item.artistID),
        @"title":item.title, @"subtitle":item.subtitle, @"url":item.artworkURL.absoluteString ?: @"",
        @"duration":@(item.duration), @"kind":@(item.kind)} atIndex:0];
    [NSUserDefaults.standardUserDefaults setObject:rows forKey:[self key:collection]];
}
+ (NSArray *)itemsIn:(NSString *)collection {
    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *row in [self records:collection]) {
        SearchItem *item = [[SearchItem alloc] initWithTitle:row[@"title"] subtitle:row[@"subtitle"]
            kind:[row[@"kind"] integerValue] artworkURL:[NSURL URLWithString:row[@"url"]]];
        item.songID = [row[@"id"] longLongValue];
        item.artistID = [row[@"artist"] longLongValue];
        item.duration = [row[@"duration"] doubleValue];
        [items addObject:item];
    }
    return items;
}
@end
