#import "ImmichAPI.h"

NSString * const ImmichLoggedInNotification = @"ImmichLoggedInNotification";
NSString * const ImmichLoggedOutNotification = @"ImmichLoggedOutNotification";
NSString * const ImmichAssetsChangedNotification = @"ImmichAssetsChangedNotification";

static NSString *TrimServer(NSString *s) {
    s = [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (s.length == 0) return s;
    if (![s hasPrefix:@"http://"] && ![s hasPrefix:@"https://"]) s = [@"http://" stringByAppendingString:s];
    while ([s hasSuffix:@"/"]) s = [s substringToIndex:s.length - 1];
    return s;
}

@interface ImmichAPI ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation ImmichAPI

+ (instancetype)shared {
    static ImmichAPI *api;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ api = [[ImmichAPI alloc] init]; });
    return api;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 30;
        cfg.timeoutIntervalForResource = 120;
        _session = [NSURLSession sessionWithConfiguration:cfg];
        NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
        _server = TrimServer([d stringForKey:@"immich.server"] ?: @"");
        _token = [d stringForKey:@"immich.token"] ?: @"";
        _email = [d stringForKey:@"immich.email"] ?: @"";
        _userName = [d stringForKey:@"immich.name"] ?: @"";
    }
    return self;
}

- (BOOL)isLoggedIn { return self.token.length > 0 && self.server.length > 0; }

- (void)logout {
    self.token = @""; self.email = @""; self.userName = @"";
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d removeObjectForKey:@"immich.token"];
    [d removeObjectForKey:@"immich.email"];
    [d removeObjectForKey:@"immich.name"];
    [d synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:ImmichLoggedOutNotification object:nil];
}

- (void)save {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d setObject:self.server forKey:@"immich.server"];
    [d setObject:self.token forKey:@"immich.token"];
    [d setObject:self.email forKey:@"immich.email"];
    [d setObject:self.userName ?: @"" forKey:@"immich.name"];
    [d synchronize];
}

- (NSMutableURLRequest *)requestForPath:(NSString *)path method:(NSString *)method {
    NSString *url = [self.server stringByAppendingString:path];
    NSMutableURLRequest *r = [NSMutableURLRequest requestWithURL:[NSURL URLWithString:url]];
    r.HTTPMethod = method;
    if (self.token.length) [r setValue:[@"Bearer " stringByAppendingString:self.token] forHTTPHeaderField:@"Authorization"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Accept"];
    return r;
}

- (void)loginWithServer:(NSString *)server email:(NSString *)email password:(NSString *)password completion:(void (^)(BOOL, NSString *))completion {
    self.server = TrimServer(server);
    NSMutableURLRequest *r = [self requestForPath:@"/api/auth/login" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSDictionary *body = @{@"email": email ?: @"", @"password": password ?: @""};
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (code < 200 || code >= 300) {
                NSString *msg = @"Неверный адрес, e-mail или пароль";
                if (data.length) {
                    id j = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
                    if ([j isKindOfClass:[NSDictionary class]]) {
                        id m = j[@"message"] ?: j[@"error"];
                        if ([m isKindOfClass:[NSString class]]) msg = m;
                    }
                }
                completion(NO, msg); return;
            }
            id j = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if (![j isKindOfClass:[NSDictionary class]] || !j[@"accessToken"]) { completion(NO, @"Сервер вернул неожиданный ответ"); return; }
            self.token = j[@"accessToken"];
            self.email = j[@"userEmail"] ?: email;
            self.userName = j[@"name"] ?: @"";
            [self save];
            completion(YES, nil);
        });
    }];
    [t resume];
}

- (void)fetchBucketsWithCompletion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/timeline/buckets?order=desc&withStacked=true" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            if (![j isKindOfClass:[NSArray class]]) { completion(nil, @"Неожиданный ответ сервера"); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)fetchBucket:(NSString *)timeBucket completion:(void (^)(NSArray *, NSString *))completion {
    NSString *enc = [timeBucket stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSString *path = [NSString stringWithFormat:@"/api/timeline/bucket?timeBucket=%@&order=desc&withStacked=true", enc];
    NSMutableURLRequest *r = [self requestForPath:path method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            if (![j isKindOfClass:[NSDictionary class]]) { completion(nil, @"Неожиданный ответ сервера"); return; }
            NSArray *ids = j[@"id"];
            if (![ids isKindOfClass:[NSArray class]]) { completion(@[], nil); return; }
            NSMutableArray *out = [NSMutableArray arrayWithCapacity:ids.count];
            for (NSUInteger i = 0; i < ids.count; i++) {
                NSMutableDictionary *a = [NSMutableDictionary dictionary];
                a[@"id"] = ids[i];
                for (NSString *k in @[@"ratio", @"isImage", @"isFavorite", @"fileCreatedAt", @"createdAt", @"duration", @"livePhotoVideoId", @"visibility"]) {
                    NSArray *arr = j[k];
                    if ([arr isKindOfClass:[NSArray class]] && i < arr.count && arr[i] != [NSNull null]) a[k] = arr[i];
                }
                [out addObject:a];
            }
            completion(out, nil);
        });
    }];
    [t resume];
}

- (NSURLSessionDataTask *)loadImageDataForAsset:(NSString *)assetId size:(NSString *)size completion:(void (^)(NSData *, NSError *))completion {
    NSString *enc = [assetId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSString *path = [NSString stringWithFormat:@"/api/assets/%@/thumbnail?size=%@", enc, size];
    NSMutableURLRequest *r = [self requestForPath:path method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (err) completion(nil, err);
            else if (code < 200 || code >= 300 || data.length == 0) completion(nil, [NSError errorWithDomain:@"Immich" code:code userInfo:nil]);
            else completion(data, nil);
        });
    }];
    [t resume];
    return t;
}

- (NSURLSessionDataTask *)loadOriginalDataForAsset:(NSString *)assetId completion:(void (^)(NSData *, NSError *))completion {
    NSString *enc = [assetId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/assets/%@/original", enc] method:@"GET"];
    r.timeoutInterval = 300;
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (err) completion(nil, err);
            else if (code < 200 || code >= 300 || data.length == 0) completion(nil, [NSError errorWithDomain:@"Immich" code:code userInfo:nil]);
            else completion(data, nil);
        });
    }];
    [t resume];
    return t;
}

- (void)uploadAssetData:(NSData *)data filename:(NSString *)filename createdAt:(NSDate *)createdAt completion:(void (^)(BOOL, NSString *))completion {
    NSString *boundary = @"----ImmichLegacyBoundary7MA4YWxkTrZu0gW";
    NSMutableData *body = [NSMutableData data];
    void (^append)(NSString *) = ^(NSString *s) { [body appendData:[s dataUsingEncoding:NSUTF8StringEncoding]]; };
    NSISO8601DateFormatter *iso = [[NSISO8601DateFormatter alloc] init];
    iso.formatOptions = NSISO8601DateFormatWithInternetDateTime | NSISO8601DateFormatWithFractionalSeconds;
    NSString *date = [iso stringFromDate:createdAt ?: [NSDate date]];

    append([NSString stringWithFormat:@"--%@\r\n", boundary]);
    append([NSString stringWithFormat:@"Content-Disposition: form-data; name=\"assetData\"; filename=\"%@\"\r\n", filename ?: @"upload.jpg"]);
    append(@"Content-Type: application/octet-stream\r\n\r\n");
    [body appendData:data];
    append(@"\r\n");
    append([NSString stringWithFormat:@"--%@\r\n", boundary]);
    append(@"Content-Disposition: form-data; name=\"fileCreatedAt\"\r\n\r\n");
    append([date stringByAppendingString:@"\r\n"]);
    append([NSString stringWithFormat:@"--%@\r\n", boundary]);
    append(@"Content-Disposition: form-data; name=\"fileModifiedAt\"\r\n\r\n");
    append([date stringByAppendingString:@"\r\n"]);
    if (filename.length) {
        append([NSString stringWithFormat:@"--%@\r\n", boundary]);
        append(@"Content-Disposition: form-data; name=\"filename\"\r\n\r\n");
        append([filename stringByAppendingString:@"\r\n"]);
    }
    append([NSString stringWithFormat:@"--%@--\r\n", boundary]);

    NSMutableURLRequest *r = [self requestForPath:@"/api/assets" method:@"POST"];
    [r setValue:[@"multipart/form-data; boundary=" stringByAppendingString:boundary] forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = body;
    r.timeoutInterval = 300;
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *respData, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (code == 200 || code == 201) { completion(YES, nil); return; }
            NSString *msg = [NSString stringWithFormat:@"HTTP %ld", (long)code];
            if (respData.length) {
                id j = [NSJSONSerialization JSONObjectWithData:respData options:0 error:nil];
                if ([j isKindOfClass:[NSDictionary class]] && [j[@"message"] isKindOfClass:[NSString class]]) msg = j[@"message"];
            }
            completion(NO, msg);
        });
    }];
    [t resume];
}

- (void)fetchAssetDetails:(NSString *)assetId completion:(void (^)(NSDictionary *, NSString *))completion {
    NSString *enc = [assetId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/assets/%@", enc] method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSDictionary class]]) {
                completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return;
            }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)deleteAsset:(NSString *)assetId completion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/assets" method:@"DELETE"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"ids": @[assetId], @"force": @NO} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)setFavorite:(BOOL)favorite assetId:(NSString *)assetId completion:(void (^)(BOOL, NSString *))completion {
    NSString *enc = [assetId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/assets/%@", enc] method:@"PUT"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"isFavorite": @(favorite)} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)searchAssetsPage:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/search/metadata" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    NSDictionary *body = @{@"page": @(page), @"size": @(size), @"withExif": @NO, @"withStacked": @NO, @"order": @"desc"};
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSDictionary class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            NSArray *items = nil;
            id payload = j[@"assets"];
            if ([payload isKindOfClass:[NSDictionary class]]) items = payload[@"items"];
            if (![items isKindOfClass:[NSArray class]]) items = j[@"items"];
            completion([items isKindOfClass:[NSArray class]] ? items : @[], nil);
        });
    }];
    [t resume];
}

- (void)fetchExploreWithCompletion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/search/explore" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSArray class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)fetchPeopleWithCompletion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/people?size=200" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            NSArray *people = nil;
            if ([j isKindOfClass:[NSDictionary class]]) people = j[@"people"];
            completion([people isKindOfClass:[NSArray class]] ? people : @[], nil);
        });
    }];
    [t resume];
}

- (void)searchMetadata:(NSDictionary *)body page:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *, NSString *))completion {
    NSMutableDictionary *b = [body mutableCopy] ?: [NSMutableDictionary dictionary];
    b[@"page"] = @(page); b[@"size"] = @(size);
    NSMutableURLRequest *r = [self requestForPath:@"/api/search/metadata" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSDictionary class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            id payload = j[@"assets"];
            NSArray *items = [payload isKindOfClass:[NSDictionary class]] ? payload[@"items"] : nil;
            if (![items isKindOfClass:[NSArray class]]) items = j[@"items"];
            completion([items isKindOfClass:[NSArray class]] ? items : @[], nil);
        });
    }];
    [t resume];
}

- (void)searchSmart:(NSString *)query page:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *, NSString *))completion {
    NSDictionary *b = @{@"query": query ?: @"", @"page": @(page), @"size": @(size)};
    NSMutableURLRequest *r = [self requestForPath:@"/api/search/smart" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:b options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSDictionary class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            id payload = j[@"assets"];
            NSArray *items = [payload isKindOfClass:[NSDictionary class]] ? payload[@"items"] : nil;
            if (![items isKindOfClass:[NSArray class]]) items = j[@"items"];
            completion([items isKindOfClass:[NSArray class]] ? items : @[], nil);
        });
    }];
    [t resume];
}

- (void)fetchAlbumsWithCompletion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/albums" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSArray class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)fetchFolderPathsWithCompletion:(void (^)(NSArray *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/view/folder/unique-paths" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSArray class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)fetchFolderAssets:(NSString *)path completion:(void (^)(NSArray *, NSString *))completion {
    NSString *enc = [path stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/view/folder?path=%@", enc] method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSArray class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (NSURLSessionDataTask *)loadPersonThumbnail:(NSString *)personId completion:(void (^)(NSData *, NSError *))completion {
    NSString *enc = [personId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/people/%@/thumbnail?size=thumbnail", enc] method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (err) completion(nil, err);
            else if (code < 200 || code >= 300 || data.length == 0) completion(nil, [NSError errorWithDomain:@"Immich" code:code userInfo:nil]);
            else completion(data, nil);
        });
    }];
    [t resume];
    return t;
}

- (void)fetchAuthStatusWithCompletion:(void (^)(NSDictionary *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/auth/status" method:@"GET"];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code < 200 || code >= 300 || ![j isKindOfClass:[NSDictionary class]]) { completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]); return; }
            completion(j, nil);
        });
    }];
    [t resume];
}

- (void)unlockSessionWithPIN:(NSString *)pin completion:(void (^)(BOOL, NSString *))completion {
    [self unlockSessionBody:(pin.length ? @{@"pinCode": pin} : @{}) completion:completion];
}
- (void)unlockSessionWithPassword:(NSString *)password completion:(void (^)(BOOL, NSString *))completion {
    [self unlockSessionBody:(password.length ? @{@"password": password} : @{}) completion:completion];
}
- (void)unlockSessionBody:(NSDictionary *)body completion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/auth/session/unlock" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            if (code >= 200 && code < 300) { completion(YES, nil); return; }
            NSString *msg = (code == 401) ? @"Неверный код или пароль" : [NSString stringWithFormat:@"HTTP %ld", (long)code];
            completion(NO, msg);
        });
    }];
    [t resume];
}

- (void)bulkUpdateAssets:(NSArray *)assetIds visibility:(NSString *)visibility completion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/assets" method:@"PUT"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"ids": assetIds ?: @[], @"visibility": visibility ?: @"timeline"} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)addAssets:(NSArray *)assetIds toAlbum:(NSString *)albumId completion:(void (^)(BOOL, NSString *))completion {
    NSString *enc = [albumId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/albums/%@/assets", enc] method:@"PUT"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"ids": assetIds ?: @[]} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)createAlbumWithName:(NSString *)name completion:(void (^)(NSString *, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/albums" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"albumName": name ?: @"Альбом"} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(nil, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            id j = data.length ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
            if (code >= 200 && code < 300 && [j isKindOfClass:[NSDictionary class]] && j[@"id"]) { completion(j[@"id"], nil); return; }
            completion(nil, [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)renamePerson:(NSString *)personId name:(NSString *)name completion:(void (^)(BOOL, NSString *))completion {
    NSString *enc = [personId stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLPathAllowedCharacterSet]];
    NSMutableURLRequest *r = [self requestForPath:[NSString stringWithFormat:@"/api/people/%@", enc] method:@"PUT"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"name": name ?: @""} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)restoreAssets:(NSArray *)assetIds completion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/trash/restore/assets" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"ids": assetIds ?: @[]} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)emptyTrashWithCompletion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/trash/empty" method:@"POST"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

- (void)deleteAssetsPermanently:(NSArray *)assetIds completion:(void (^)(BOOL, NSString *))completion {
    NSMutableURLRequest *r = [self requestForPath:@"/api/assets" method:@"DELETE"];
    [r setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    r.HTTPBody = [NSJSONSerialization dataWithJSONObject:@{@"ids": assetIds ?: @[], @"force": @YES} options:0 error:nil];
    NSURLSessionDataTask *t = [self.session dataTaskWithRequest:r completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err) { completion(NO, err.localizedDescription); return; }
            NSInteger code = [(NSHTTPURLResponse *)resp statusCode];
            completion(code >= 200 && code < 300, code >= 200 && code < 300 ? nil : [NSString stringWithFormat:@"HTTP %ld", (long)code]);
        });
    }];
    [t resume];
}

@end