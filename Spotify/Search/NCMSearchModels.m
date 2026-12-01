#import "NCMSearchModels.h"
#import "SearchItem.h"

@implementation NCMArtist

+ (NSDictionary *)modelCustomPropertyMapper {
    return @{@"artistID": @"id"};
}

@end

@implementation NCMAlbum

+ (NSDictionary *)modelCustomPropertyMapper {
    return @{@"albumID": @"id", @"artworkURL": @"picUrl"};
}

- (BOOL)modelCustomTransformFromDictionary:(NSDictionary *)dictionary {
    self.artworkURL = SearchArtworkURL(self.artworkURL);
    return YES;
}

@end

@implementation NCMSong

+ (NSDictionary *)modelCustomPropertyMapper {
    return @{@"songID": @"id", @"durationMilliseconds": @"dt", @"artists": @"ar", @"album": @"al"};
}

+ (NSDictionary *)modelContainerPropertyGenericClass {
    return @{@"artists": NCMArtist.class};
}

- (BOOL)modelCustomTransformFromDictionary:(NSDictionary *)dictionary {
    if (!self.artists) self.artists = @[];
    return self.songID > 0 && self.name.length > 0;
}

- (SearchItem *)playableItem {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NCMArtist *artist in self.artists) if (artist.name.length) [names addObject:artist.name];
    SearchItem *item = [[SearchItem alloc] initWithTitle:self.name subtitle:[names componentsJoinedByString:@", "]
                                                  kind:SearchKindSong artworkURL:self.album.artworkURL];
    item.songID = self.songID;
    item.artistID = self.artists.firstObject.artistID;
    item.duration = self.durationMilliseconds / 1000.0;
    return item;
}

@end
