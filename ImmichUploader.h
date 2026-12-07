#import <Foundation/Foundation.h>
#import <Photos/Photos.h>

@interface ImmichUploader : NSObject
+ (instancetype)shared;
@property (nonatomic, assign, readonly) BOOL running;
- (void)uploadAssets:(NSArray<PHAsset *> *)assets
           progress:(void (^)(NSUInteger done, NSUInteger total, NSString *name))progress
         completion:(void (^)(NSUInteger success, NSUInteger fail, BOOL cancelled))completion;
- (void)cancel;
@end
