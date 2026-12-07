#import "ImmichAsset.h"

NSMutableDictionary *NormalizeAsset(NSDictionary *src) {
    if (![src isKindOfClass:[NSDictionary class]]) return nil;
    NSMutableDictionary *m = [NSMutableDictionary dictionary];
    id aid = src[@"id"];
    if (![aid isKindOfClass:[NSString class]]) return nil;
    m[@"id"] = aid;
    NSString *type = src[@"type"];
    m[@"isImage"] = @(![type isKindOfClass:[NSString class]] || ![type isEqualToString:@"VIDEO"]);
    for (NSString *k in @[@"originalFileName", @"fileCreatedAt", @"isFavorite", @"isImage", @"type", @"duration"]) {
        id v = src[k];
        if (v && v != [NSNull null]) m[k] = v;
    }
    return m;
}
