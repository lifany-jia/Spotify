#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, SearchKind) {
    SearchKindSong,
    SearchKindPlaylist,
    SearchKindArtist,
    SearchKindAlbum,
    SearchKindMV,
    SearchKindVideo,
    SearchKindRadio,
    SearchKindUser,
};

FOUNDATION_EXPORT NSString *SearchKindTitle(SearchKind kind);
FOUNDATION_EXPORT NSURL * _Nullable SearchArtworkURL(NSURL * _Nullable url);

@interface SearchItem : NSObject
@property (nonatomic, getter=isLocallyLiked) BOOL locallyLiked;
@property (nonatomic) int64_t songID;
@property (nonatomic) int64_t artistID;
@property (nonatomic) NSTimeInterval duration;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *subtitle;
@property (nonatomic, readonly) SearchKind kind;
@property (nonatomic, copy, nullable, readonly) NSURL *artworkURL;

- (instancetype)initWithTitle:(NSString *)title subtitle:(NSString *)subtitle
                         kind:(SearchKind)kind artworkURL:(nullable NSURL *)artworkURL;
@end

NS_ASSUME_NONNULL_END
