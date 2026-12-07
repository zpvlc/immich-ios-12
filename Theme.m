#import "Theme.h"

NSString * const ThemeChangedNotification = @"ThemeChangedNotification";
static NSString * const kDarkKey = @"immich.dark";

@implementation Theme
+ (BOOL)isDark { return [[NSUserDefaults standardUserDefaults] boolForKey:kDarkKey]; }
+ (void)setDark:(BOOL)dark {
    [[NSUserDefaults standardUserDefaults] setBool:dark forKey:kDarkKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    [[NSNotificationCenter defaultCenter] postNotificationName:ThemeChangedNotification object:nil];
}
+ (UIColor *)colorLight:(UIColor *)l dark:(UIColor *)d { return [self isDark] ? d : l; }
+ (UIColor *)background { return [self colorLight:[UIColor whiteColor] dark:[UIColor colorWithRed:0 green:0 blue:0 alpha:1]]; }
+ (UIColor *)groupedBackground { return [self colorLight:[UIColor groupTableViewBackgroundColor] dark:[UIColor colorWithRed:0 green:0 blue:0 alpha:1]]; }
+ (UIColor *)cellBackground { return [self colorLight:[UIColor whiteColor] dark:[UIColor colorWithRed:0.11 green:0.11 blue:0.118 alpha:1]]; }
+ (UIColor *)text { return [self colorLight:[UIColor blackColor] dark:[UIColor whiteColor]]; }
+ (UIColor *)secondaryText { return [UIColor colorWithRed:0.557 green:0.557 blue:0.576 alpha:1]; }
+ (UIColor *)separator { return [self colorLight:[UIColor colorWithRed:0.776 green:0.776 blue:0.784 alpha:1] dark:[UIColor colorWithRed:0.22 green:0.22 blue:0.227 alpha:1]]; }
+ (UIColor *)tint { return [self colorLight:[UIColor colorWithRed:0 green:0.478 blue:1 alpha:1] dark:[UIColor colorWithRed:0.039 green:0.518 blue:1 alpha:1]]; }
+ (UIBarStyle)barStyle { return [self isDark] ? UIBarStyleBlack : UIBarStyleDefault; }
+ (void)applyToNavigationController:(UINavigationController *)nav {
    if (!nav) return;
    nav.navigationBar.barStyle = [self barStyle];
    nav.navigationBar.barTintColor = [self isDark] ? [UIColor colorWithRed:0.07 green:0.07 blue:0.07 alpha:1] : nil;
    nav.navigationBar.tintColor = [self tint];
    UIColor *text = [self text];
    nav.navigationBar.titleTextAttributes = @{NSForegroundColorAttributeName: text};
    nav.navigationBar.largeTitleTextAttributes = @{NSForegroundColorAttributeName: text};
}
+ (void)applyToTabBar:(UITabBar *)tabBar {
    if (!tabBar) return;
    tabBar.barStyle = [self barStyle];
    tabBar.barTintColor = [self isDark] ? [UIColor colorWithRed:0.07 green:0.07 blue:0.07 alpha:1] : nil;
    tabBar.tintColor = [self tint];
}
+ (void)styleTableHeaderFooterView:(UIView *)view {
    if (![view isKindOfClass:[UITableViewHeaderFooterView class]]) return;
    UITableViewHeaderFooterView *h = (UITableViewHeaderFooterView *)view;
    h.textLabel.textColor = [self secondaryText];
    h.contentView.backgroundColor = [self groupedBackground];
}
@end
