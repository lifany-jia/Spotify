#import "SearchItem.h"
#import "../Library/LibraryStore.h"

NSString *SearchKindTitle(SearchKind kind) {
    return @[@"单曲", @"歌单", @"歌手", @"专辑", @"MV", @"视频", @"电台", @"用户"][kind];
}

NSURL *SearchArtworkURL(NSURL *url) {
    if (!url) return nil;
    NSURLComponents *components = [NSURLComponents componentsWithURL:url resolvingAgainstBaseURL:NO];
    if ([components.scheme.lowercaseString isEqualToString:@"http"]) components.scheme = @"https";
    return [components.scheme.lowercaseString isEqualToString:@"https"] && components.host.length
        ? components.URL : nil;
}

@implementation SearchItem

- (NSString *)localLikeKey {
    NSString *identity = self.songID ? @(self.songID).stringValue :
        [NSString stringWithFormat:@"%@·%@", self.title, self.subtitle];
    return [@"search.liked." stringByAppendingString:identity];
}

- (BOOL)isLocallyLiked {
    if ([NSUserDefaults.standardUserDefaults boolForKey:self.localLikeKey]) self.locallyLiked = YES;
    return [LibraryStore contains:self in:@"likes"];
}

- (void)setLocallyLiked:(BOOL)liked {
    [LibraryStore setItem:self saved:liked in:@"likes"];
    [NSUserDefaults.standardUserDefaults removeObjectForKey:self.localLikeKey];
}

- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle
                         kind:(SearchKind)kind artworkURL:(NSURL *)artworkURL {
    self = [super init];
    if (self) {
        _title = [title copy];
        _subtitle = [subtitle copy];
        _kind = kind;
        _artworkURL = [SearchArtworkURL(artworkURL) copy];
    }
    return self;
}

@end
