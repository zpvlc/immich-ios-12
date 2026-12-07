#import "AppDelegate.h"
#import "ImmichAPI.h"
#import "Icons.h"
#import "LoginViewController.h"
#import "PhotosViewController.h"
#import "SyncViewController.h"
#import "ExploreViewController.h"
#import "LibraryViewController.h"
#import "SettingsViewController.h"
#import "Theme.h"

@interface MainTabBarController : UITabBarController
@end

@implementation MainTabBarController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];

    PhotosViewController *photos = [[PhotosViewController alloc] init];
    UINavigationController *photosNav = [[UINavigationController alloc] initWithRootViewController:photos];
    photosNav.navigationBar.prefersLargeTitles = YES;
    photosNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Фото" image:[Icons photosIcon] tag:0];

    ExploreViewController *explore = [[ExploreViewController alloc] init];
    UINavigationController *exploreNav = [[UINavigationController alloc] initWithRootViewController:explore];
    exploreNav.navigationBar.prefersLargeTitles = YES;
    exploreNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Поиск" image:[Icons searchIcon] tag:1];

    LibraryViewController *library = [[LibraryViewController alloc] init];
    UINavigationController *libraryNav = [[UINavigationController alloc] initWithRootViewController:library];
    libraryNav.navigationBar.prefersLargeTitles = YES;
    libraryNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Библиотека" image:[Icons libraryIcon] tag:2];

    SettingsViewController *settings = [[SettingsViewController alloc] init];
    UINavigationController *settingsNav = [[UINavigationController alloc] initWithRootViewController:settings];
    settingsNav.navigationBar.prefersLargeTitles = YES;
    settingsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"Настройки" image:[Icons settingsIcon] tag:3];

    self.viewControllers = @[photosNav, exploreNav, libraryNav, settingsNav];
    [Theme applyToTabBar:self.tabBar];
}
- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }
@end

@interface AppDelegate ()
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.tintColor = [UIColor colorWithRed:0 green:0.478 blue:1 alpha:1];
    self.window.backgroundColor = [UIColor whiteColor];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(showMain) name:ImmichLoggedInNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(showLogin) name:ImmichLoggedOutNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];

    if ([[ImmichAPI shared] isLoggedIn]) [self showMain]; else [self showLogin];
    [self.window makeKeyAndVisible];
    return YES;
}

- (void)setRoot:(UIViewController *)vc {
    if (!vc) return;
    self.window.rootViewController = vc;
    [UIView transitionWithView:self.window duration:0.28 options:UIViewAnimationOptionTransitionCrossDissolve animations:nil completion:nil];
}

- (void)showMain {
    [self setRoot:[[MainTabBarController alloc] init]];
    [self applyTheme];
}

- (void)showLogin {
    LoginViewController *login = [[LoginViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
    nav.navigationBar.prefersLargeTitles = YES;
    [self setRoot:nav];
    [self applyTheme];
}

- (void)applyTheme {
    UIViewController *root = self.window.rootViewController;
    if ([root isKindOfClass:[UINavigationController class]]) {
        [Theme applyToNavigationController:(UINavigationController *)root];
    } else if ([root isKindOfClass:[UITabBarController class]]) {
        UITabBarController *tabs = (UITabBarController *)root;
        [Theme applyToTabBar:tabs.tabBar];
        for (UIViewController *vc in tabs.viewControllers) {
            if ([vc isKindOfClass:[UINavigationController class]]) [Theme applyToNavigationController:(UINavigationController *)vc];
        }
    }
    self.window.backgroundColor = [Theme background];
    [root setNeedsStatusBarAppearanceUpdate];
}

@end
