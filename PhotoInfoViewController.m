#import "PhotoInfoViewController.h"
#import "ImmichAPI.h"
#import "Icons.h"
#import "Theme.h"
#import "LockedHelper.h"
#import <Photos/Photos.h>

static id NilIfNull(id v) { return v == [NSNull null] ? nil : v; }
static NSString *Str(id v) { v = NilIfNull(v); return [v isKindOfClass:[NSString class]] ? v : nil; }
static NSNumber *Num(id v) { v = NilIfNull(v); return [v isKindOfClass:[NSNumber class]] ? v : nil; }

@interface PhotoInfoViewController ()
@property (nonatomic, strong) NSDictionary *asset;
@property (nonatomic, strong) NSArray<NSArray *> *rows;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@end

@implementation PhotoInfoViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Информация";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];
    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:self.spinner];
    self.rows = @[];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [self load];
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

- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)load {
    [self.spinner startAnimating];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchAssetDetails:self.assetId completion:^(NSDictionary *asset, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        [self.spinner stopAnimating];
        if (asset) { self.asset = asset; [self buildRows]; }
        [self.tableView reloadData];
    }];
}

- (void)buildRows {
    NSMutableArray *out = [NSMutableArray array];
    NSDictionary *exif = self.asset[@"exifInfo"];
    if (![exif isKindOfClass:[NSDictionary class]]) exif = @{};
    NSString *name = Str(self.asset[@"originalFileName"]) ?: self.fallbackFileName;
    if (name.length) [out addObject:@[@"Файл", name]];
    NSString *created = Str(self.asset[@"fileCreatedAt"]);
    if (created.length) [out addObject:@[@"Дата", [self formatDate:created]]];
    NSNumber *w = Num(self.asset[@"width"]); NSNumber *h = Num(self.asset[@"height"]);
    if (w && h) [out addObject:@[@"Размер", [NSString stringWithFormat:@"%@ × %@", w, h]]];
    NSNumber *size = Num(exif[@"fileSizeInByte"]);
    if (size) [out addObject:@[@"Вес", [NSByteCountFormatter stringFromByteCount:size.longLongValue countStyle:NSByteCountFormatterCountStyleFile]]];
    NSString *type = Str(self.asset[@"type"]);
    if (type.length) [out addObject:@[@"Тип", [type isEqualToString:@"VIDEO"] ? @"Видео" : @"Фото"]];
    NSString *make = Str(exif[@"make"]); NSString *model = Str(exif[@"model"]);
    if (make.length || model.length) [out addObject:@[@"Камера", [NSString stringWithFormat:@"%@ %@", make ?: @"", model ?: @""]]];
    if (Str(exif[@"lensModel"])) [out addObject:@[@"Объектив", Str(exif[@"lensModel"])]];
    if (Num(exif[@"fNumber"])) [out addObject:@[@"Диафрагма", [NSString stringWithFormat:@"ƒ/%@", Num(exif[@"fNumber"])]]];
    if (Str(exif[@"exposureTime"])) [out addObject:@[@"Выдержка", [NSString stringWithFormat:@"%@ с", Str(exif[@"exposureTime"])]]];
    if (Num(exif[@"iso"])) [out addObject:@[@"ISO", [NSString stringWithFormat:@"%@", Num(exif[@"iso"])]]];
    if (Num(exif[@"focalLength"])) [out addObject:@[@"Фокусное", [NSString stringWithFormat:@"%@ мм", Num(exif[@"focalLength"])]]];
    NSString *city = Str(exif[@"city"]); NSString *country = Str(exif[@"country"]);
    if (city.length || country.length) [out addObject:@[@"Место", [NSString stringWithFormat:@"%@ %@", city ?: @"", country ?: @""]]];
    self.rows = out;
}

- (NSString *)formatDate:(NSString *)raw {
    static NSDateFormatter *in; static NSDateFormatter *out; static dispatch_once_t once;
    dispatch_once(&once, ^{
        in = [[NSDateFormatter alloc] init];
        in.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        in.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSZ";
        out = [[NSDateFormatter alloc] init];
        out.locale = [NSLocale localeWithLocaleIdentifier:@"ru_RU"];
        out.dateFormat = @"d MMMM yyyy, HH:mm";
    });
    NSDate *d = [in dateFromString:raw];
    if (!d) { in.dateFormat = @"yyyy-MM-dd'T'HH:mm:ssZ"; d = [in dateFromString:raw]; in.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSZ"; }
    return d ? [out stringFromDate:d] : raw;
}

- (NSString *)visibility { return Str(self.asset[@"visibility"]) ?: @"timeline"; }

- (BOOL)isTrashedAsset { return [Num(self.asset[@"isTrashed"]) boolValue]; }

- (NSArray *)actionTitles {
    if ([self isTrashedAsset]) return @[@"Поделиться", @"Восстановить", @"Удалить навсегда"];
    BOOL locked = [[self visibility] isEqualToString:@"locked"];
    BOOL archived = [[self visibility] isEqualToString:@"archive"];
    BOOL fav = [Num(self.asset[@"isFavorite"]) boolValue];
    return @[@"Поделиться",
             @"Добавить в альбом",
             locked ? @"Убрать из личной папки" : @"В личную папку",
             archived ? @"Убрать из архива" : @"В архив",
             fav ? @"Убрать из избранного" : @"В избранное",
             @"Удалить"];
}
- (NSArray *)actionIcons {
    if ([self isTrashedAsset]) return @[[Icons shareIcon], [Icons uploadIcon], [Icons trashIcon]];
    BOOL locked = [[self visibility] isEqualToString:@"locked"];
    BOOL archived = [[self visibility] isEqualToString:@"archive"];
    BOOL fav = [Num(self.asset[@"isFavorite"]) boolValue];
    return @[[Icons shareIcon], [Icons photosIcon], [Icons folderIcon], [Icons archiveIcon],
             fav ? [Icons heartFillIcon] : [Icons heartIcon], [Icons trashIcon]];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section { return section == 0 ? [self actionTitles].count : self.rows.count; }
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section { return section == 0 ? nil : @"Детали"; }

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:indexPath.section == 0 ? UITableViewCellStyleDefault : UITableViewCellStyleValue1 reuseIdentifier:nil];
    cell.backgroundColor = [Theme cellBackground];
    cell.textLabel.textColor = [Theme text];
    cell.detailTextLabel.textColor = [Theme secondaryText];
    if (indexPath.section == 0) {
        cell.textLabel.textColor = [Theme tint];
        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 25, 25)];
        iv.contentMode = UIViewContentModeScaleAspectFit;
        cell.textLabel.text = [self actionTitles][indexPath.row];
        iv.image = [self actionIcons][indexPath.row];
        if (indexPath.row == 5) { cell.textLabel.textColor = [UIColor redColor]; }
        iv.tintColor = cell.textLabel.textColor;
        cell.accessoryView = iv;
    } else {
        NSArray *row = self.rows[indexPath.row];
        cell.textLabel.text = row[0];
        cell.detailTextLabel.text = row.count > 1 ? row[1] : @"";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section != 0) return;
    if ([self isTrashedAsset]) {
        if (indexPath.row == 0) [self share];
        else if (indexPath.row == 1) [self restoreSelf];
        else [self permanentDeleteSelf];
        return;
    }
    if (indexPath.row == 0) [self share];
    else if (indexPath.row == 1) [self addToAlbum];
    else if (indexPath.row == 2) [self toggleLocked];
    else if (indexPath.row == 3) [self toggleArchive];
    else if (indexPath.row == 4) [self toggleFavorite];
    else [self confirmDelete];
}

- (void)toggleFavorite {
    BOOL fav = ![Num(self.asset[@"isFavorite"]) boolValue];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] setFavorite:fav assetId:self.assetId completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (ok) { NSMutableDictionary *a = [self.asset mutableCopy]; a[@"isFavorite"] = @(fav); self.asset = a; [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone]; if (self.onChanged) self.onChanged(); }
        else [self alert:@"Не удалось" message:error];
    }];
}

- (void)toggleArchive {
    BOOL archived = [[self visibility] isEqualToString:@"archive"];
    [self setVisibility:(archived ? @"timeline" : @"archive") successMessage:(archived ? @"Убрано из архива" : @"Добавлено в архив")];
}

- (void)toggleLocked {
    BOOL locked = [[self visibility] isEqualToString:@"locked"];
    if (locked) { [self setVisibility:@"timeline" successMessage:@"Убрано из личной папки"]; return; }
    __weak typeof(self) weakSelf = self;
    [LockedHelper ensureUnlockedFrom:self completion:^(BOOL ok) {
        if (ok) [weakSelf setVisibility:@"locked" successMessage:@"Добавлено в личную папку"];
    }];
}

- (void)setVisibility:(NSString *)visibility successMessage:(NSString *)message {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] bulkUpdateAssets:@[self.assetId] visibility:visibility completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (!ok) { [self alert:@"Не удалось" message:error]; return; }
        NSMutableDictionary *a = [self.asset mutableCopy]; a[@"visibility"] = visibility; self.asset = a;
        [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
        if (self.onChanged) self.onChanged();
        [self alert:message message:nil];
    }];
}

- (void)addToAlbum {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchAlbumsWithCompletion:^(NSArray *albums, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"Добавить в альбом" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSDictionary *al in albums) {
            NSString *name = al[@"albumName"] ?: @"Альбом";
            NSString *aid = al[@"id"];
            [sheet addAction:[UIAlertAction actionWithTitle:name style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self addToAlbumId:aid name:name]; }]];
        }
        [sheet addAction:[UIAlertAction actionWithTitle:@"Новый альбом…" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [self promptNewAlbum]; }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = self.view;
        sheet.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:sheet animated:YES completion:nil];
    }];
}

- (void)promptNewAlbum {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Новый альбом" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.placeholder = @"Название"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"Создать" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
        NSString *name = a.textFields.firstObject.text ?: @"Альбом";
        [[ImmichAPI shared] createAlbumWithName:name completion:^(NSString *albumId, NSString *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (albumId) [self addToAlbumId:albumId name:name];
            else [self alert:@"Не удалось создать" message:error];
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)addToAlbumId:(NSString *)albumId name:(NSString *)name {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] addAssets:@[self.assetId] toAlbum:albumId completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (ok) [self alert:[NSString stringWithFormat:@"Добавлено в «%@»", name] message:nil];
        else [self alert:@"Не удалось добавить" message:error];
    }];
}

- (void)restoreSelf {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] restoreAssets:@[self.assetId] completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (!ok) { [self alert:@"Не удалось" message:error]; return; }
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
        if (self.onDeleted) self.onDeleted();
        [self dismissViewControllerAnimated:YES completion:nil];
    }];
}

- (void)permanentDeleteSelf {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Удалить навсегда?" message:@"Файл будет удалён без возможности восстановления." preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить навсегда" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){
        __strong typeof(weakSelf) self = weakSelf;
        [[ImmichAPI shared] deleteAssetsPermanently:@[self.assetId] completion:^(BOOL ok, NSString *error) {
            if (!self) return;
            if (!ok) { [self alert:@"Не удалось" message:error]; return; }
            [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
            if (self.onDeleted) self.onDeleted();
            [self dismissViewControllerAnimated:YES completion:nil];
        }];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)confirmDelete {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Удалить из Immich?" message:@"Файл будет перемещён в корзину на сервере." preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [self doDelete]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)doDelete {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] deleteAsset:self.assetId completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (ok) {
            [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
            if (self.onDeleted) self.onDeleted();
            [self dismissViewControllerAnimated:YES completion:nil];
        } else [self alert:@"Не удалось удалить" message:error];
    }];
}

- (void)share {
    if (!self.previewImage) { [self alert:@"Нет изображения" message:nil]; return; }
    UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[self.previewImage] applicationActivities:nil];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)alert:(NSString *)title message:(NSString *)message {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:message preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end
