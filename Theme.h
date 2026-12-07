#import <UIKit/UIKit.h>

extern NSString * const ThemeChangedNotification;

@interface Theme : NSObject
+ (BOOL)isDark;
+ (void)setDark:(BOOL)dark;
+ (UIColor *)background;
+ (UIColor *)groupedBackground;
+ (UIColor *)cellBackground;
+ (UIColor *)text;
+ (UIColor *)secondaryText;
+ (UIColor *)separator;
+ (UIColor *)tint;
+ (UIBarStyle)barStyle;
+ (void)applyToNavigationController:(UINavigationController *)nav;
+ (void)applyToTabBar:(UITabBar *)tabBar;
+ (void)styleTableHeaderFooterView:(UIView *)view;
@end
