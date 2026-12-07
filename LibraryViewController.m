#import "LibraryViewController.h"
#import "ImmichAPI.h"
#import "ImageLoader.h"
#import "Theme.h"
#import "Icons.h"
#import "AssetGridViewController.h"
#import "LockedHelper.h"

@interface AlbumsViewController : UITableViewController
@end
@interface FoldersViewController : UITableViewController
@end

@implementation LibraryViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Библиотека";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self applyTheme]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.tableView.backgroundColor = [Theme groupedBackground];
    self.tableView.separatorColor = [Theme separator];
    [Theme applyToNavigationController:self.navigationController];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? 4 : 1; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return section == 0 ? @"Коллекции" : @"Альбомы"; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.backgroundColor = [Theme cellBackground];
    cell.textLabel.textColor = [Theme text];
    UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 25, 25)];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.tintColor = [Theme tint];
    if (indexPath.section == 0) {
        NSArray *titles = @[@"Избранное", @"Корзина", @"Архив", @"Личная папка"];
        NSArray *icons = @[[Icons heartIcon], [Icons trashIcon], [Icons archiveIcon], [Icons folderIcon]];
        cell.textLabel.text = titles[indexPath.row];
        iv.image = icons[indexPath.row];
    } else {
        cell.textLabel.text = @"Альбомы";
        iv.image = [Icons photosIcon];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    cell.accessoryView = iv;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        AssetGridViewController *grid = nil;
        if (indexPath.row == 0) grid = [[AssetGridViewController alloc] initWithTitle:@"Избранное"];
        else if (indexPath.row == 1) grid = [[AssetGridViewController alloc] initWithTitle:@"Корзина"];
        else if (indexPath.row == 2) grid = [[AssetGridViewController alloc] initWithTitle:@"Архив"];
        if (indexPath.row == 0) grid.searchBody = @{@"isFavorite": @YES};
        else if (indexPath.row == 1) grid.searchBody = @{@"trashedAfter": @"2000-01-01T00:00:00.000Z", @"withDeleted": @YES};
        else if (indexPath.row == 2) grid.searchBody = @{@"visibility": @"archive"};
        if (indexPath.row == 3) {
            __weak typeof(self) weakSelf = self;
            [LockedHelper ensureUnlockedFrom:self completion:^(BOOL ok) {
                if (!ok) return;
                AssetGridViewController *locked = [[AssetGridViewController alloc] initWithTitle:@"Личная папка"];
                locked.searchBody = @{@"visibility": @"locked"};
                [weakSelf.navigationController pushViewController:locked animated:YES];
            }];
        } else if (grid) {
            [self.navigationController pushViewController:grid animated:YES];
        }
    } else {
        [self.navigationController pushViewController:[[AlbumsViewController alloc] initWithStyle:UITableViewStyleGrouped] animated:YES];
    }
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section { [Theme styleTableHeaderFooterView:view]; }
- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section { [Theme styleTableHeaderFooterView:view]; }

@end

@interface AlbumsViewController ()
@property (nonatomic, strong) NSArray *albums;
@end
@implementation AlbumsViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Альбомы";
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [self load];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self applyTheme]; }
- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.tableView.backgroundColor = [Theme groupedBackground];
    self.tableView.separatorColor = [Theme separator];
    [self.tableView reloadData];
}
- (void)load {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchAlbumsWithCompletion:^(NSArray *albums, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self) { self.albums = albums ?: @[]; [self.tableView reloadData]; }
    }];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.albums.count ? self.albums.count : 1; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = [Theme cellBackground];
    if (!self.albums.count) {
        cell.textLabel.text = @"Нет альбомов";
        cell.textLabel.textColor = [Theme secondaryText];
    } else {
        NSDictionary *a = self.albums[indexPath.row];
        cell.textLabel.text = a[@"albumName"] ?: @"Альбом";
        cell.textLabel.textColor = [Theme text];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ объектов", a[@"assetCount"] ?: @0];
        cell.detailTextLabel.textColor = [Theme secondaryText];
        NSString *tid = a[@"albumThumbnailAssetId"];
        if ([tid isKindOfClass:[NSString class]]) {
            [[ImageLoader shared] loadImageForAsset:tid size:@"thumbnail" completion:^(UIImage *image, NSError *error) {
                cell.imageView.image = image;
                [cell setNeedsLayout];
            }];
        }
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.albums.count) return;
    NSDictionary *a = self.albums[indexPath.row];
    AssetGridViewController *grid = [[AssetGridViewController alloc] initWithTitle:a[@"albumName"] ?: @"Альбом"];
    grid.searchBody = @{@"albumIds": @[a[@"id"]]};
    [self.navigationController pushViewController:grid animated:YES];
}
@end

@interface FoldersViewController ()
@property (nonatomic, strong) NSArray *paths;
@end
@implementation FoldersViewController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Личная папка";
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [self load];
}
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self applyTheme]; }
- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.tableView.backgroundColor = [Theme groupedBackground];
    self.tableView.separatorColor = [Theme separator];
    [self.tableView reloadData];
}
- (void)load {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchFolderPathsWithCompletion:^(NSArray *paths, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self) { self.paths = paths ?: @[]; [self.tableView reloadData]; }
    }];
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return self.paths.count ? self.paths.count : 1; }
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.backgroundColor = [Theme cellBackground];
    if (!self.paths.count) {
        cell.textLabel.text = @"Нет папок";
        cell.textLabel.textColor = [Theme secondaryText];
        return cell;
    }
    NSString *path = self.paths[indexPath.row];
    NSArray *parts = [path componentsSeparatedByString:@"/"];
    cell.textLabel.text = parts.lastObject;
    cell.textLabel.textColor = [Theme text];
    cell.detailTextLabel.text = path;
    cell.detailTextLabel.textColor = [Theme secondaryText];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.paths.count) return;
    NSString *path = self.paths[indexPath.row];
    AssetGridViewController *grid = [[AssetGridViewController alloc] initWithTitle:[path componentsSeparatedByString:@"/"].lastObject];
    grid.folderPath = path;
    [self.navigationController pushViewController:grid animated:YES];
}
@end
