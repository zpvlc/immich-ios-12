#import <UIKit/UIKit.h>

@interface ImageLoader : NSObject
+ (instancetype)shared;
- (UIImage *)cachedImageForAsset:(NSString *)assetId size:(NSString *)size;
- (NSURLSessionDataTask *)loadImageForAsset:(NSString *)assetId
                                      size:(NSString *)size
                                completion:(void (^)(UIImage *image, NSError *error))completion;
- (void)loadPersonThumbnail:(NSString *)personId completion:(void (^)(UIImage *image))completion;
@end
