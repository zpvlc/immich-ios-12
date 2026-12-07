#import <UIKit/UIKit.h>

@interface AssetGridViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title;
@property (nonatomic, strong) NSDictionary *searchBody;   // /api/search/metadata body
@property (nonatomic, copy) NSString *smartQuery;         // /api/search/smart
@property (nonatomic, copy) NSString *folderPath;         // /api/view/folder
@end
