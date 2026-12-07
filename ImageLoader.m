#import "ImageLoader.h"
#import "ImmichAPI.h"
#import <webp/decode.h>

static void FreeWebPPixels(void *info, const void *data, size_t size) { WebPFree((void *)data); }

static UIImage *DecodeImage(NSData *data) {
    if (!data.length) return nil;
    UIImage *fast = [UIImage imageWithData:data];
    if (fast) return fast;
    int w = 0, h = 0;
    uint8_t *rgba = WebPDecodeRGBA((const uint8_t *)data.bytes, data.length, &w, &h);
    if (!rgba || w <= 0 || h <= 0) { if (rgba) WebPFree(rgba); return nil; }
    CGDataProviderRef provider = CGDataProviderCreateWithData(NULL, rgba, (size_t)w * (size_t)h * 4, FreeWebPPixels);
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGImageRef cg = CGImageCreate(w, h, 8, 32, (size_t)w * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrderDefault, provider, NULL, false, kCGRenderingIntentDefault);
    UIImage *out = cg ? [UIImage imageWithCGImage:cg] : nil;
    if (cg) CGImageRelease(cg);
    CGColorSpaceRelease(cs);
    CGDataProviderRelease(provider);
    return out;
}

@interface ImageLoader ()
@property (nonatomic, strong) NSCache *cache;
@end



@implementation ImageLoader
+ (instancetype)shared {
    static ImageLoader *l; static dispatch_once_t once;
    dispatch_once(&once, ^{ l = [[ImageLoader alloc] init]; });
    return l;
}
- (instancetype)init {
    self = [super init];
    if (self) { _cache = [[NSCache alloc] init]; _cache.countLimit = 400; }
    return self;
}
- (NSString *)keyForAsset:(NSString *)assetId size:(NSString *)size {
    return [NSString stringWithFormat:@"%@|%@", size, assetId];
}
- (UIImage *)cachedImageForAsset:(NSString *)assetId size:(NSString *)size {
    if (!assetId.length) return nil;
    return [self.cache objectForKey:[self keyForAsset:assetId size:size]];
}
- (NSURLSessionDataTask *)loadImageForAsset:(NSString *)assetId size:(NSString *)size completion:(void (^)(UIImage *, NSError *))completion {
    UIImage *cached = [self cachedImageForAsset:assetId size:size];
    if (cached) { completion(cached, nil); return nil; }
    if (!assetId.length) { completion(nil, nil); return nil; }
    NSString *key = [self keyForAsset:assetId size:size];
    __block NSURLSessionDataTask *task = nil;
    task = [[ImmichAPI shared] loadImageDataForAsset:assetId size:size completion:^(NSData *data, NSError *err) {
        if (err || data.length == 0) { completion(nil, err); return; }
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = DecodeImage(data);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (img) [self.cache setObject:img forKey:key];
                completion(img, img ? nil : [NSError errorWithDomain:@"Immich" code:-1 userInfo:nil]);
            });
        });
    }];
    return task;
}
- (void)loadPersonThumbnail:(NSString *)personId completion:(void (^)(UIImage *))completion {
    if (!personId.length) { completion(nil); return; }
    NSString *key = [@"person|" stringByAppendingString:personId];
    UIImage *cached = [self.cache objectForKey:key];
    if (cached) { completion(cached); return; }
    [[ImmichAPI shared] loadPersonThumbnail:personId completion:^(NSData *data, NSError *error) {
        if (!data.length) { completion(nil); return; }
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            UIImage *img = DecodeImage(data);
            dispatch_async(dispatch_get_main_queue(), ^{
                if (img) [self.cache setObject:img forKey:key];
                completion(img);
            });
        });
    }];
}

@end
