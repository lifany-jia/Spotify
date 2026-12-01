#import "LibrarySearch.h"

static NSString *Fold(NSString *text) {
    return [[text stringByFoldingWithOptions:NSDiacriticInsensitiveSearch | NSWidthInsensitiveSearch
        locale:[NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]] lowercaseString];
}

NSArray<NSDictionary *> *LibrarySearchRows(NSArray<NSDictionary *> *rows, NSString *query) {
    NSArray *tokens = [Fold(query ?: @"") componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *row in rows) {
        if (row[@"action"]) continue;
        NSString *text = Fold([NSString stringWithFormat:@"%@ %@", row[@"title"], row[@"detail"] ?: @""]);
        NSString *latin = Fold([text stringByApplyingTransform:NSStringTransformToLatin reverse:NO] ?: text);
        NSArray *words = [latin componentsSeparatedByCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
        NSMutableString *initials = [NSMutableString string];
        for (NSString *word in words) if (word.length) [initials appendString:[word substringWithRange:[word rangeOfComposedCharacterSequenceAtIndex:0]]];
        NSString *joined = [words componentsJoinedByString:@""];
        BOOL matched = YES;
        for (NSString *token in tokens) {
            if (token.length && ![text containsString:token] && ![joined containsString:token] && ![initials containsString:token]) {
                matched = NO;
                break;
            }
        }
        if (matched) [matches addObject:row];
    }
    return matches;
}
