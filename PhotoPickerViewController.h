#import <UIKit/UIKit.h>
#import <Photos/Photos.h>

@class PhotoPickerViewController;

@protocol PhotoPickerDelegate <NSObject>
- (void)photoPicker:(PhotoPickerViewController *)picker didSelectAssets:(NSArray<PHAsset *> *)assets;
@end

@interface PhotoPickerViewController : UIViewController
@property (nonatomic, weak) id<PhotoPickerDelegate> delegate;
@end
