#import <UIKit/UIKit.h>

@interface PhotoInfoViewController : UITableViewController
@property (nonatomic, copy) NSString *assetId;
@property (nonatomic, copy) NSString *fallbackFileName;
@property (nonatomic, assign) BOOL isVideo;
@property (nonatomic, strong) UIImage *previewImage;
@property (nonatomic, copy) void (^onChanged)(void);
@property (nonatomic, copy) void (^onDeleted)(void);
@end
