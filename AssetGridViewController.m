#import "AssetGridViewController.h"
#import "ImmichAPI.h"
#import "ImmichAsset.h"
#import "ImageLoader.h"
#import "Theme.h"
#import "PhotoViewerViewController.h"
#import "Icons.h"

@interface GridCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, copy) NSString *assetId;
- (void)configureWithAsset:(NSDictionary *)asset;
@end
@implementation GridCell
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
- (void)prepareForReuse { [super prepareForReuse]; self.thumbView.image = nil; self.assetId = nil; }
- (void)layoutSubviews { [super layoutSubviews]; self.thumbView.frame = self.contentView.bounds; }
- (void)configureWithAsset:(NSDictionary *)asset {
    NSString *aid = asset[@"id"];
    self.assetId = aid;
    self.backgroundColor = [Theme isDark] ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
    UIImage *cached = [[ImageLoader shared] cachedImageForAsset:aid size:@"thumbnail"];
    if (cached) { self.thumbView.image = cached; return; }
    self.thumbView.image = nil;
    __weak typeof(self) weakSelf = self;
    [[ImageLoader shared] loadImageForAsset:aid size:@"thumbnail" completion:^(UIImage *image, NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || ![self.assetId isEqualToString:aid]) return;
        if (image) self.thumbView.image = image;
    }];
}
@end

@interface AssetGridViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) NSMutableArray *items;
@property (nonatomic, assign) BOOL loading;
@property (nonatomic, assign) NSInteger page;
@property (nonatomic, strong) UIActivityIndicatorView *navSpinner;
@end

@implementation AssetGridViewController

- (instancetype)initWithTitle:(NSString *)title {
    self = [super initWithNibName:nil bundle:nil];
    if (self) self.title = title;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [Theme background];
    self.items = [NSMutableArray array];
    self.page = 0;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 2;
    layout.minimumLineSpacing = 2;
    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    [self.collectionView registerClass:[GridCell class] forCellWithReuseIdentifier:@"grid"];
    [self.view addSubview:self.collectionView];
    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(reloadAll) forControlEvents:UIControlEventValueChanged];
    [self.collectionView addSubview:self.refreshControl];

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.emptyLabel.text = @"Пусто";
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.textColor = [Theme secondaryText];
    self.emptyLabel.hidden = YES;
    [self.view addSubview:self.emptyLabel];

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    [self.collectionView addGestureRecognizer:lp];
    self.navSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:self.navSpinner];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAll) name:ImmichAssetsChangedNotification object:nil];
    [self applyTheme];
    [self reloadAll];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)applyTheme {
    self.view.backgroundColor = [Theme background];
    self.collectionView.backgroundColor = [Theme background];
    self.emptyLabel.textColor = [Theme secondaryText];
    [self.collectionView reloadData];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGFloat w = self.collectionView.bounds.size.width;
    self.emptyLabel.frame = CGRectMake(20, self.view.bounds.size.height / 2 - 12, w - 40, 24);
    UICollectionViewFlowLayout *l = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    CGFloat item = floor((w - 4) / 3.0);
    if (fabs(l.itemSize.width - item) > 0.5) { l.itemSize = CGSizeMake(item, item); [l invalidateLayout]; }
}

- (BOOL)isTrash { return self.folderPath == nil && self.smartQuery == nil && self.searchBody[@"trashedAfter"] != nil; }

- (void)reloadAll {
    if (self.loading) { [self.refreshControl endRefreshing]; return; }
    self.page = 0;
    [self.items removeAllObjects];
    [self.collectionView reloadData];
    self.emptyLabel.hidden = YES;
    [self.navSpinner startAnimating];
    [self loadPage:1];
}

- (void)loadPage:(NSInteger)page {
    if (self.loading) return;
    self.loading = YES;
    __weak typeof(self) weakSelf = self;
    void (^done)(NSArray *, NSString *) = ^(NSArray *raw, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.loading = NO;
        if (error) { [self finishLoading]; return; }
        for (NSDictionary *a in raw) {
            NSMutableDictionary *n = NormalizeAsset(a);
            if (n) [self.items addObject:n];
        }
        self.page = page;
        if (raw.count >= 100 && page < 100) {
            dispatch_async(dispatch_get_main_queue(), ^{ [self loadPage:page + 1]; });
        } else {
            [self finishLoading];
        }
    };
    if (self.folderPath) [[ImmichAPI shared] fetchFolderAssets:self.folderPath completion:done];
    else if (self.smartQuery.length) [[ImmichAPI shared] searchSmart:self.smartQuery page:page size:100 completion:done];
    else [[ImmichAPI shared] searchMetadata:self.searchBody ?: @{} page:page size:100 completion:done];
}

- (void)finishLoading {
    [self.refreshControl endRefreshing];
    [self.navSpinner stopAnimating];
    [self.collectionView reloadData];
    self.emptyLabel.hidden = (self.items.count > 0);
}

- (void)handleLongPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan || !self.isTrash) return;
    CGPoint p = [g locationInView:self.collectionView];
    NSIndexPath *ip = [self.collectionView indexPathForItemAtPoint:p];
    if (!ip || ip.item >= (NSInteger)self.items.count) return;
    NSDictionary *asset = self.items[ip.item];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:asset[@"originalFileName"] message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"Восстановить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ [weakSelf restoreAsset:asset]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Удалить навсегда" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [weakSelf permanentDelete:asset]; }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = self.collectionView;
    sheet.popoverPresentationController.sourceRect = [self.collectionView cellForItemAtIndexPath:ip].frame;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)restoreAsset:(NSDictionary *)asset {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] restoreAssets:@[asset[@"id"]] completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || !ok) return;
        [self.items removeObject:asset];
        [self finishLoading];
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
    }];
}

- (void)permanentDelete:(NSDictionary *)asset {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] deleteAssetsPermanently:@[asset[@"id"]] completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || !ok) return;
        [self.items removeObject:asset];
        [self finishLoading];
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
    }];
}

- (void)emptyTrash {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Очистить корзину?" message:@"Все файлы будут удалены навсегда." preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить всё" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){
        __strong typeof(weakSelf) self = weakSelf;
        [[ImmichAPI shared] emptyTrashWithCompletion:^(BOOL ok, NSString *error) {
            if (!self || !ok) return;
            [self.items removeAllObjects];
            [self finishLoading];
            [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
        }];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    if (self.isTrash && !self.navigationItem.leftBarButtonItem) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[Icons trashIcon] style:UIBarButtonItemStylePlain target:self action:@selector(emptyTrash)];
    }
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section { return self.items.count; }
- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    GridCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"grid" forIndexPath:indexPath];
    if (indexPath.item < (NSInteger)self.items.count) [cell configureWithAsset:self.items[indexPath.item]];
    return cell;
}
- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    PhotoViewerViewController *viewer = [[PhotoViewerViewController alloc] initWithAssets:self.items index:indexPath.item];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:viewer];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:nav animated:YES completion:nil];
}

@end
