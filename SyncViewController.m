#import "SyncViewController.h"
#import "ImmichAPI.h"
#import "ImageLoader.h"
#import "Theme.h"
#import "Icons.h"
#import "ImmichUploader.h"
#import "PhotoPickerViewController.h"
#import <Photos/Photos.h>

static NSDateFormatter *DayFormatter(void) {
    static NSDateFormatter *f; static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [[NSDateFormatter alloc] init];
        f.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        f.dateFormat = @"yyyy-MM-dd";
        f.timeZone = [NSTimeZone timeZoneWithAbbreviation:@"UTC"];
    });
    return f;
}
static NSDate *ParseISO(NSString *s) {
    if (![s isKindOfClass:[NSString class]]) return nil;
    static NSDateFormatter *a, *b; static dispatch_once_t once;
    dispatch_once(&once, ^{
        a = [[NSDateFormatter alloc] init]; a.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; a.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSZ";
        b = [[NSDateFormatter alloc] init]; b.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"]; b.dateFormat = @"yyyy-MM-dd'T'HH:mm:ssZ";
    });
    return [a dateFromString:s] ?: [b dateFromString:s];
}
static NSString *KeyFor(NSString *name, NSDate *date) {
    NSString *n = [name isKindOfClass:[NSString class]] ? name.lowercaseString : @"";
    return [NSString stringWithFormat:@"%@|%@", n, date ? [DayFormatter() stringFromDate:date] : @""];
}

@interface SyncCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, copy) NSString *token;
@end
@implementation SyncCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = YES;
        _thumbView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        _thumbView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        _thumbView.clipsToBounds = YES;
        [self.contentView addSubview:_thumbView];
    }
    return self;
}
- (void)prepareForReuse { [super prepareForReuse]; self.thumbView.image = nil; self.token = nil; }
- (void)layoutSubviews { [super layoutSubviews]; self.thumbView.frame = self.contentView.bounds; }
@end

@interface SyncViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, PhotoPickerDelegate>
@property (nonatomic, strong) UIView *header;
@property (nonatomic, strong) UIView *card;
@property (nonatomic, strong) UIButton *pickButton;
@property (nonatomic, strong) UIButton *syncButton;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UISegmentedControl *segment;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) PHCachingImageManager *imageManager;
@property (nonatomic, strong) NSDictionary *deviceByKey;
@property (nonatomic, strong) NSDictionary *serverByKey;
@property (nonatomic, strong) NSArray *deviceOnly;
@property (nonatomic, strong) NSArray *bothAssets;
@property (nonatomic, strong) NSArray *cloudOnly;
@property (nonatomic, assign) BOOL scanning;
@property (nonatomic, assign) BOOL syncing;
@property (nonatomic, assign) BOOL autoSyncArmed;
@end

@implementation SyncViewController {
    CGFloat _headerHeight;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Синхронизация";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.edgesForExtendedLayout = UIRectEdgeNone;
    self.extendedLayoutIncludesOpaqueBars = NO;
    self.imageManager = [[PHCachingImageManager alloc] init];
    self.autoSyncArmed = YES;
    _headerHeight = 206;

    self.header = [[UIView alloc] init];
    [self.view addSubview:self.header];

    self.card = [[UIView alloc] init];
    self.card.layer.cornerRadius = 10;
    self.card.clipsToBounds = YES;
    [self.header addSubview:self.card];

    self.pickButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.pickButton setTitle:@"Выбрать фото вручную" forState:UIControlStateNormal];
    self.pickButton.titleLabel.font = [UIFont systemFontOfSize:16];
    [self.pickButton addTarget:self action:@selector(pickManual) forControlEvents:UIControlEventTouchUpInside];
    [self.card addSubview:self.pickButton];

    self.syncButton = [UIButton buttonWithType:UIButtonTypeSystem];
    [self.syncButton setTitle:@"Синхронизировать" forState:UIControlStateNormal];
    self.syncButton.titleLabel.font = [UIFont boldSystemFontOfSize:16];
    [self.syncButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    self.syncButton.layer.cornerRadius = 10;
    [self.syncButton addTarget:self action:@selector(syncNow) forControlEvents:UIControlEventTouchUpInside];
    [self.card addSubview:self.syncButton];

    self.progressView = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    self.progressView.progress = 0;
    [self.card addSubview:self.progressView];

    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.font = [UIFont systemFontOfSize:12];
    self.statusLabel.text = @"Готово";
    [self.card addSubview:self.statusLabel];

    self.segment = [[UISegmentedControl alloc] initWithItems:@[@"Устройство", @"Везде", @"Облако"]];
    self.segment.selectedSegmentIndex = 0;
    [self.segment addTarget:self action:@selector(segmentChanged) forControlEvents:UIControlEventValueChanged];
    [self.header addSubview:self.segment];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 2;
    layout.minimumLineSpacing = 2;
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    [self.collectionView registerClass:[SyncCell class] forCellWithReuseIdentifier:@"sync"];
    [self.view addSubview:self.collectionView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(scan) forControlEvents:UIControlEventValueChanged];
    [self.collectionView addSubview:self.refreshControl];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(scan) name:ImmichAssetsChangedNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
    if (!self.deviceByKey && !self.scanning) [self scan];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.view.bounds.size.width;
    self.header.frame = CGRectMake(0, 0, w, _headerHeight);
    self.card.frame = CGRectMake(12, 10, w - 24, 140);
    self.pickButton.frame = CGRectMake(16, 12, w - 56, 28);
    self.syncButton.frame = CGRectMake(16, 48, w - 56, 44);
    self.progressView.frame = CGRectMake(16, 106, w - 56, 2);
    self.statusLabel.frame = CGRectMake(16, 112, w - 56, 14);
    self.segment.frame = CGRectMake(12, 164, w - 24, 30);
    self.collectionView.frame = CGRectMake(0, _headerHeight, w, self.view.bounds.size.height - _headerHeight);
    UICollectionViewFlowLayout *l = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    CGFloat item = floor((w - 4) / 3.0);
    if (fabs(l.itemSize.width - item) > 0.5) { l.itemSize = CGSizeMake(item, item); [l invalidateLayout]; }
}

- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.header.backgroundColor = [Theme groupedBackground];
    self.card.backgroundColor = [Theme cellBackground];
    self.collectionView.backgroundColor = [Theme groupedBackground];
    self.statusLabel.textColor = [Theme secondaryText];
    self.pickButton.tintColor = [Theme tint];
    self.syncButton.backgroundColor = [Theme tint];
    self.progressView.progressTintColor = [Theme tint];
    [Theme applyToNavigationController:self.navigationController];
    [self.collectionView reloadData];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)setStatus:(NSString *)text { self.statusLabel.text = text; }

- (void)scan {
    if (self.scanning || ![[ImmichAPI shared] isLoggedIn]) { [self.refreshControl endRefreshing]; return; }
    self.scanning = YES;
    [self setStatus:@"Сканирование…"];
    PHAuthorizationStatus st = [PHPhotoLibrary authorizationStatus];
    void (^go)(void) = ^{
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
            PHFetchOptions *opts = [[PHFetchOptions alloc] init];
            opts.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
            PHFetchResult<PHAsset *> *fr = [PHAsset fetchAssetsWithOptions:opts];
            NSMutableDictionary *dev = [NSMutableDictionary dictionaryWithCapacity:fr.count];
            [fr enumerateObjectsUsingBlock:^(PHAsset *asset, NSUInteger idx, BOOL *stop) {
                NSString *fn = [PHAssetResource assetResourcesForAsset:asset].firstObject.originalFilename ?: asset.localIdentifier;
                NSString *key = KeyFor(fn, asset.creationDate);
                if (key) dev[key] = asset;
            }];
            dispatch_async(dispatch_get_main_queue(), ^{
                self.deviceByKey = dev;
                [self fetchServerPage:1 server:[NSMutableDictionary dictionary]];
            });
        });
    };
    if (st == PHAuthorizationStatusAuthorized) go();
    else [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus s) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (s == PHAuthorizationStatusAuthorized) go();
            else { self.scanning = NO; [self.refreshControl endRefreshing]; [self setStatus:@"Нет доступа к Фото"]; }
        });
    }];
}

- (void)fetchServerPage:(NSInteger)page server:(NSMutableDictionary *)server {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] searchAssetsPage:page size:1000 completion:^(NSArray *items, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (error) { [self classifyWithServer:server]; return; }
        for (NSDictionary *a in items) {
            if (![a isKindOfClass:[NSDictionary class]]) continue;
            NSString *key = KeyFor(a[@"originalFileName"], ParseISO(a[@"fileCreatedAt"]));
            if (key) server[key] = a;
        }
        if (items.count >= 1000 && page < 100) [self fetchServerPage:page + 1 server:server];
        else [self classifyWithServer:server];
    }];
}

- (void)classifyWithServer:(NSDictionary *)server {
    self.serverByKey = server;
    NSMutableArray *deviceOnly = [NSMutableArray array];
    NSMutableArray *both = [NSMutableArray array];
    for (NSString *key in self.deviceByKey) {
        if (server[key]) [both addObject:self.deviceByKey[key]];
        else [deviceOnly addObject:self.deviceByKey[key]];
    }
    NSMutableArray *cloudOnly = [NSMutableArray array];
    for (NSString *key in server) if (!self.deviceByKey[key]) [cloudOnly addObject:server[key]];
    self.deviceOnly = deviceOnly;
    self.bothAssets = both;
    self.cloudOnly = cloudOnly;
    self.scanning = NO;
    [self.refreshControl endRefreshing];
    [self updateSummary];
    [self setStatus:deviceOnly.count ? [NSString stringWithFormat:@"Не загружено: %lu", (unsigned long)deviceOnly.count] : @"Всё синхронизировано"];
    if ([[NSUserDefaults standardUserDefaults] boolForKey:@"immich.autosync"] && deviceOnly.count > 0 && !self.syncing && self.autoSyncArmed) {
        self.autoSyncArmed = NO;
        [self startSync];
    }
}

- (void)updateSummary {
    [self.syncButton setTitle:(self.deviceOnly.count ? [NSString stringWithFormat:@"Загрузить %lu", (unsigned long)self.deviceOnly.count] : @"Всё загружено") forState:UIControlStateNormal];
    self.syncButton.enabled = self.deviceOnly.count > 0;
    [self.collectionView reloadData];
}

- (NSArray *)currentItems {
    switch (self.segment.selectedSegmentIndex) {
        case 0: return self.deviceOnly ?: @[];
        case 1: return self.bothAssets ?: @[];
        default: return self.cloudOnly ?: @[];
    }
}

- (void)segmentChanged { [self.collectionView reloadData]; }

- (void)pickManual {
    PhotoPickerViewController *picker = [[PhotoPickerViewController alloc] init];
    picker.delegate = self;
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:picker];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)photoPicker:(PhotoPickerViewController *)picker didSelectAssets:(NSArray<PHAsset *> *)assets {
    if (assets.count) [self uploadAssets:assets];
}

- (void)syncNow { if (self.deviceOnly.count) [self uploadAssets:self.deviceOnly]; }
- (void)startSync { [self syncNow]; }

- (void)uploadAssets:(NSArray<PHAsset *> *)assets {
    if (self.syncing || !assets.count) return;
    self.syncing = YES;
    self.progressView.progress = 0;
    __weak typeof(self) weakSelf = self;
    [[ImmichUploader shared] uploadAssets:assets progress:^(NSUInteger done, NSUInteger total, NSString *name) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.progressView.progress = total ? (float)done / (float)total : 0;
        [self setStatus:[NSString stringWithFormat:@"Загрузка %lu из %lu…", (unsigned long)(done + 1), (unsigned long)total]];
    } completion:^(NSUInteger success, NSUInteger fail, BOOL cancelled) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.syncing = NO;
        self.progressView.progress = 1.0;
        if (cancelled) { [self setStatus:@"Остановлено"]; return; }
        if (success == 0 && fail > 0) {
            [[NSUserDefaults standardUserDefaults] setBool:NO forKey:@"immich.autosync"];
            [[NSUserDefaults standardUserDefaults] synchronize];
            self.autoSyncArmed = NO;
            [self setStatus:@"Ошибки — автозагрузка выключена в Настройках"];
            [self scan];
            return;
        }
        [self setStatus:[NSString stringWithFormat:@"Загружено: %lu, ошибок: %lu", (unsigned long)success, (unsigned long)fail]];
        if (success > 0) {
            [[NSNotificationCenter defaultCenter] postNotificationName:@"ImmichUploadFinished" object:nil];
            [self scan];
        }
    }];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section { return [self currentItems].count; }

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    SyncCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"sync" forIndexPath:indexPath];
    NSArray *items = [self currentItems];
    if (indexPath.item >= items.count) return cell;
    id item = items[indexPath.item];
    cell.backgroundColor = [Theme isDark] ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.9 alpha:1];
    if ([item isKindOfClass:[PHAsset class]]) {
        PHAsset *asset = item;
        cell.token = asset.localIdentifier;
        __weak typeof(cell) weakCell = cell;
        PHImageRequestOptions *o = [[PHImageRequestOptions alloc] init];
        o.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
        o.resizeMode = PHImageRequestOptionsResizeModeFast;
        o.networkAccessAllowed = YES;
        [self.imageManager requestImageForAsset:asset targetSize:CGSizeMake(160, 160) contentMode:PHImageContentModeAspectFill options:o resultHandler:^(UIImage *result, NSDictionary *info) {
            if ([weakCell.token isEqualToString:asset.localIdentifier]) weakCell.thumbView.image = result;
        }];
    } else {
        NSDictionary *a = item;
        NSString *aid = a[@"id"];
        cell.token = aid;
        cell.thumbView.image = nil;
        __weak typeof(cell) weakCell = cell;
        [[ImageLoader shared] loadImageForAsset:aid size:@"thumbnail" completion:^(UIImage *image, NSError *error) {
            if ([weakCell.token isEqualToString:aid]) weakCell.thumbView.image = image;
        }];
    }
    return cell;
}

@end
