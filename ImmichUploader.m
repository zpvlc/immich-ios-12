#import "ImmichUploader.h"
#import "ImmichAPI.h"

@interface ImmichUploader ()
@property (nonatomic, strong) NSArray<PHAsset *> *assets;
@property (nonatomic, assign) NSUInteger cursor;
@property (nonatomic, assign) NSUInteger success;
@property (nonatomic, assign) NSUInteger fail;
@property (nonatomic, assign) BOOL running;
@property (nonatomic, assign) BOOL cancelled;
@property (nonatomic, copy) void (^progressBlock)(NSUInteger, NSUInteger, NSString *);
@property (nonatomic, copy) void (^completionBlock)(NSUInteger, NSUInteger, BOOL);
@end

@implementation ImmichUploader
+ (instancetype)shared { static ImmichUploader *u; static dispatch_once_t once; dispatch_once(&once, ^{ u = [[ImmichUploader alloc] init]; }); return u; }

- (void)cancel {
    if (!self.running) return;
    self.cancelled = YES;
}

- (void)uploadAssets:(NSArray<PHAsset *> *)assets
           progress:(void (^)(NSUInteger, NSUInteger, NSString *))progress
         completion:(void (^)(NSUInteger, NSUInteger, BOOL))completion {
    if (self.running) { if (completion) completion(0, 0, YES); return; }
    self.assets = assets ?: @[];
    self.cursor = 0; self.success = 0; self.fail = 0; self.cancelled = NO;
    self.progressBlock = progress; self.completionBlock = completion;
    self.running = YES;
    [self next];
}

- (void)next {
    if (self.cancelled || self.cursor >= self.assets.count) { [self finish]; return; }
    PHAsset *asset = self.assets[self.cursor];
    NSUInteger n = self.cursor + 1;
    if (self.progressBlock) self.progressBlock(self.cursor, self.assets.count, nil);

    NSArray<PHAssetResource *> *resources = [PHAssetResource assetResourcesForAsset:asset];
    PHAssetResource *resource = resources.firstObject;
    if (!resource) { self.fail++; self.cursor++; [self next]; return; }
    PHAssetResourceRequestOptions *opts = [[PHAssetResourceRequestOptions alloc] init];
    opts.networkAccessAllowed = YES;
    __weak typeof(self) weakSelf = self;
    NSMutableData *buffer = [NSMutableData data];
    [[PHAssetResourceManager defaultManager] requestDataForAssetResource:resource options:opts dataReceivedHandler:^(NSData *chunk) {
        if (chunk.length) [buffer appendData:chunk];
    } completionHandler:^(NSError *error) {
        NSData *data = [buffer copy];
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            if (self.cancelled) { [self finish]; return; }
            if (error || data.length == 0) { self.fail++; self.cursor++; [self next]; return; }
            NSString *name = resource.originalFilename ?: [NSString stringWithFormat:@"IMG_%lu", (unsigned long)n];
            NSDate *date = asset.creationDate ?: [NSDate date];
            if (self.progressBlock) self.progressBlock(self.cursor, self.assets.count, name);
            [[ImmichAPI shared] uploadAssetData:data filename:name createdAt:date completion:^(BOOL ok, NSString *err) {
                if (ok) self.success++; else self.fail++;
                self.cursor++;
                [self next];
            }];
        });
    }];
}

- (void)finish {
    self.running = NO;
    BOOL cancelled = self.cancelled;
    void (^cb)(NSUInteger, NSUInteger, BOOL) = self.completionBlock;
    self.progressBlock = nil; self.completionBlock = nil;
    if (cb) cb(self.success, self.fail, cancelled);
}
@end
