#import <UIKit/UIKit.h>

@interface LockedHelper : NSObject
+ (void)ensureUnlockedFrom:(UIViewController *)vc completion:(void (^)(BOOL ok))completion;
@end
