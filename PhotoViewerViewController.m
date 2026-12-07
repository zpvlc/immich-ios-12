#import "PhotoViewerViewController.h"
#import "ImmichAPI.h"
#import "ImageLoader.h"
#import "Icons.h"
#import "PhotoInfoViewController.h"
#import <AVKit/AVKit.h>

@interface ViewerCell : UICollectionViewCell <UIScrollViewDelegate>
@property (nonatomic, strong) UIScrollView *zoomScrollView;
@property (nonatomic, strong) UIImageView *imageView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIButton *playButton;
@property (nonatomic, copy) NSString *assetId;
@property (nonatomic, copy) void (^onPlay)(NSString *assetId);
@property (nonatomic, copy) void (^onZoomChanged)(BOOL zoomed);
@property (nonatomic, copy) void (^onTap)(void);
@property (nonatomic, copy) void (^onSwipeUp)(void);
@end

@implementation ViewerCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [UIColor blackColor];
        _zoomScrollView = [[UIScrollView alloc] initWithFrame:self.contentView.bounds];
        _zoomScrollView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _zoomScrollView.backgroundColor = [UIColor blackColor];
        _zoomScrollView.minimumZoomScale = 1.0;
        _zoomScrollView.maximumZoomScale = 4.0;
        _zoomScrollView.showsHorizontalScrollIndicator = NO;
        _zoomScrollView.showsVerticalScrollIndicator = NO;
        _zoomScrollView.decelerationRate = UIScrollViewDecelerationRateFast;
        _zoomScrollView.delegate = self;
        [self.contentView addSubview:_zoomScrollView];

        _imageView = [[UIImageView alloc] initWithFrame:_zoomScrollView.bounds];
        _imageView.contentMode = UIViewContentModeScaleAspectFit;
        _imageView.backgroundColor = [UIColor blackColor];
        [_zoomScrollView addSubview:_imageView];

        _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleWhiteLarge];
        _spinner.hidesWhenStopped = YES;
        _spinner.center = CGPointMake(frame.size.width / 2, frame.size.height / 2);
        _spinner.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleRightMargin | UIViewAutoresizingFlexibleTopMargin | UIViewAutoresizingFlexibleBottomMargin;
        [self.contentView addSubview:_spinner];

        _playButton = [UIButton buttonWithType:UIButtonTypeCustom];
        _playButton.frame = CGRectMake(0, 0, 74, 74);
        _playButton.center = _spinner.center;
        _playButton.autoresizingMask = _spinner.autoresizingMask;
        _playButton.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
        _playButton.layer.cornerRadius = 37;
        _playButton.layer.borderWidth = 1.5;
        _playButton.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.9].CGColor;
        [_playButton setTitle:@"▶" forState:UIControlStateNormal];
        [_playButton setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
        _playButton.titleLabel.font = [UIFont systemFontOfSize:30];
        _playButton.contentEdgeInsets = UIEdgeInsetsMake(0, 4, 0, 0);
        _playButton.hidden = YES;
        [_playButton addTarget:self action:@selector(playTapped) forControlEvents:UIControlEventTouchUpInside];
        [self.contentView addSubview:_playButton];

        UITapGestureRecognizer *single = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(singleTapped)];
        [_zoomScrollView addGestureRecognizer:single];
        UITapGestureRecognizer *doubleTap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(doubleTapped:)];
        doubleTap.numberOfTapsRequired = 2;
        [_zoomScrollView addGestureRecognizer:doubleTap];
        [single requireGestureRecognizerToFail:doubleTap];
        UISwipeGestureRecognizer *up = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(swipeUp)];
        up.direction = UISwipeGestureRecognizerDirectionUp;
        up.cancelsTouchesInView = NO;
        [_zoomScrollView addGestureRecognizer:up];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.zoomScrollView.frame = self.contentView.bounds;
    if (self.zoomScrollView.zoomScale <= 1.001) {
        self.imageView.frame = self.zoomScrollView.bounds;
    }
    self.spinner.center = CGPointMake(self.contentView.bounds.size.width / 2, self.contentView.bounds.size.height / 2);
    self.playButton.center = self.spinner.center;
}
- (void)prepareForReuse {
    [super prepareForReuse];
    self.zoomScrollView.zoomScale = 1.0;
    self.imageView.frame = self.zoomScrollView.bounds;
    self.imageView.image = nil;
    self.assetId = nil;
    self.playButton.hidden = YES;
    [self.spinner stopAnimating];
}
- (UIView *)viewForZoomingInScrollView:(UIScrollView *)scrollView { return self.imageView; }
- (void)scrollViewDidZoom:(UIScrollView *)scrollView {
    if (self.onZoomChanged) self.onZoomChanged(scrollView.zoomScale > 1.01);
}
- (void)playTapped { if (self.onPlay && self.assetId) self.onPlay(self.assetId); }
- (void)singleTapped { if (self.onTap) self.onTap(); }
- (void)swipeUp { if (self.onSwipeUp) self.onSwipeUp(); }
- (void)doubleTapped:(UITapGestureRecognizer *)g {
    if (self.zoomScrollView.zoomScale > 1.05) {
        [self.zoomScrollView setZoomScale:1.0 animated:YES];
    } else {
        CGPoint p = [g locationInView:self.imageView];
        [self.zoomScrollView zoomToRect:CGRectMake(p.x - 60, p.y - 60, 120, 120) animated:YES];
    }
}
- (void)configureWithAsset:(NSDictionary *)asset {
    NSString *aid = asset[@"id"];
    self.assetId = aid;
    id isImage = asset[@"isImage"];
    self.playButton.hidden = (isImage == nil || [isImage boolValue]);
    [self.zoomScrollView setZoomScale:1.0 animated:NO];
    self.imageView.frame = self.zoomScrollView.bounds;
    UIImage *cached = [[ImageLoader shared] cachedImageForAsset:aid size:@"preview"];
    if (cached) { self.imageView.image = cached; [self.spinner stopAnimating]; return; }
    self.imageView.image = nil;
    [self.spinner startAnimating];
    __weak typeof(self) weakSelf = self;
    [[ImageLoader shared] loadImageForAsset:aid size:@"preview" completion:^(UIImage *image, NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || ![self.assetId isEqualToString:aid]) return;
        [self.spinner stopAnimating];
        if (image) self.imageView.image = image;
    }];
}
@end

@interface PhotoViewerViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) NSMutableArray *assets;
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, assign) NSInteger index;
@property (nonatomic, assign) BOOL barsHidden;
@property (nonatomic, assign) BOOL didInitialScroll;
@property (nonatomic, strong) UIBarButtonItem *favoriteItem;
@end

@implementation PhotoViewerViewController

- (instancetype)initWithAssets:(NSArray *)assets index:(NSInteger)index {
    self = [super initWithNibName:nil bundle:nil];
    if (self) {
        _assets = [NSMutableArray arrayWithArray:assets ?: @[]];
        _index = MAX(0, MIN(index, (NSInteger)_assets.count - 1));
        self.modalPresentationStyle = UIModalPresentationFullScreen;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor blackColor];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.scrollDirection = UICollectionViewScrollDirectionHorizontal;
    layout.minimumLineSpacing = 0;
    layout.minimumInteritemSpacing = 0;
    layout.sectionInset = UIEdgeInsetsZero;
    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.backgroundColor = [UIColor blackColor];
    self.collectionView.pagingEnabled = YES;
    self.collectionView.showsHorizontalScrollIndicator = NO;
    self.collectionView.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[ViewerCell class] forCellWithReuseIdentifier:@"viewer"];
    [self.view addSubview:self.collectionView];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];

    UIBarButtonItem *share = [[UIBarButtonItem alloc] initWithImage:[Icons shareIcon] style:UIBarButtonItemStylePlain target:self action:@selector(shareCurrent)];
    self.favoriteItem = [[UIBarButtonItem alloc] initWithImage:[Icons heartIcon] style:UIBarButtonItemStylePlain target:self action:@selector(favoriteCurrent)];
    UIBarButtonItem *info = [[UIBarButtonItem alloc] initWithImage:[Icons infoIcon] style:UIBarButtonItemStylePlain target:self action:@selector(showInfo)];
    UIBarButtonItem *del = [[UIBarButtonItem alloc] initWithImage:[Icons trashIcon] style:UIBarButtonItemStylePlain target:self action:@selector(deleteCurrent)];
    UIBarButtonItem *flex = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil];
    self.toolbarItems = @[flex, share, flex, self.favoriteItem, flex, info, flex, del, flex];

    [self updateChrome];
    [self preloadNeighbors];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.navigationController setNavigationBarHidden:NO animated:animated];
    self.navigationController.navigationBar.barStyle = UIBarStyleBlack;
    self.navigationController.navigationBar.translucent = YES;
    self.navigationController.navigationBar.tintColor = [UIColor whiteColor];
    [self.navigationController setToolbarHidden:NO animated:animated];
    self.navigationController.toolbar.barStyle = UIBarStyleBlack;
    self.navigationController.toolbar.translucent = YES;
    self.navigationController.toolbar.tintColor = [UIColor whiteColor];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return UIStatusBarStyleLightContent; }

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    UICollectionViewFlowLayout *layout = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    CGSize size = self.view.bounds.size;
    if (size.width > 0 && !CGSizeEqualToSize(layout.itemSize, size)) {
        layout.itemSize = size;
        [layout invalidateLayout];
    }
    if (!self.didInitialScroll && size.width > 0 && self.assets.count > 0) {
        self.didInitialScroll = YES;
        self.collectionView.contentOffset = CGPointMake(size.width * self.index, 0);
    }
}

- (NSDictionary *)assetAtIndex:(NSInteger)i {
    if (i < 0 || i >= (NSInteger)self.assets.count) return nil;
    return self.assets[i];
}

- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)updateChrome {
    NSDictionary *asset = [self assetAtIndex:self.index];
    NSString *raw = [asset[@"fileCreatedAt"] isKindOfClass:[NSString class]] ? asset[@"fileCreatedAt"] : nil;
    self.title = [self displayDate:raw];
    BOOL fav = [asset[@"isFavorite"] respondsToSelector:@selector(boolValue)] ? [asset[@"isFavorite"] boolValue] : NO;
    self.favoriteItem.image = fav ? [Icons heartFillIcon] : [Icons heartIcon];
}

- (NSString *)displayDate:(NSString *)raw {
    if (!raw) return @"Фото";
    static NSDateFormatter *in1; static NSDateFormatter *in2; static NSDateFormatter *out; static dispatch_once_t once;
    dispatch_once(&once, ^{
        in1 = [[NSDateFormatter alloc] init];
        in1.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        in1.dateFormat = @"yyyy-MM-dd'T'HH:mm:ss.SSSZ";
        in2 = [[NSDateFormatter alloc] init];
        in2.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        in2.dateFormat = @"yyyy-MM-dd'T'HH:mm:ssZ";
        out = [[NSDateFormatter alloc] init];
        out.locale = [NSLocale localeWithLocaleIdentifier:@"ru_RU"];
        out.dateFormat = @"d MMMM yyyy, HH:mm";
    });
    NSDate *d = [in1 dateFromString:raw] ?: [in2 dateFromString:raw];
    return d ? [out stringFromDate:d] : @"Фото";
}

- (void)preloadNeighbors {
    for (NSInteger i = self.index - 1; i <= self.index + 1; i++) {
        NSDictionary *asset = [self assetAtIndex:i];
        if (!asset) continue;
        NSString *aid = asset[@"id"];
        if ([[ImageLoader shared] cachedImageForAsset:aid size:@"preview"]) continue;
        [[ImageLoader shared] loadImageForAsset:aid size:@"preview" completion:^(UIImage *image, NSError *error) {}];
    }
}

- (void)scrollViewDidScroll:(UIScrollView *)scrollView {
    CGFloat w = self.view.bounds.size.width;
    if (w <= 0) return;
    NSInteger idx = (NSInteger)floor((scrollView.contentOffset.x + w / 2) / w);
    if (idx < 0) idx = 0;
    if (idx >= (NSInteger)self.assets.count) idx = (NSInteger)self.assets.count - 1;
    if (idx != self.index) {
        self.index = idx;
        [self updateChrome];
        [self preloadNeighbors];
    }
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section { return self.assets.count; }

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    ViewerCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"viewer" forIndexPath:indexPath];
    __weak typeof(self) weakSelf = self;
    cell.onPlay = ^(NSString *assetId) { [weakSelf playVideo:assetId]; };
    cell.onTap = ^{ [weakSelf toggleBars]; };
    cell.onSwipeUp = ^{ [weakSelf showInfo]; };
    cell.onZoomChanged = ^(BOOL zoomed) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self) self.collectionView.scrollEnabled = !zoomed;
    };
    if (indexPath.item < (NSInteger)self.assets.count) [cell configureWithAsset:self.assets[indexPath.item]];
    return cell;
}

- (void)toggleBars {
    self.barsHidden = !self.barsHidden;
    [self.navigationController setNavigationBarHidden:self.barsHidden animated:YES];
    [self.navigationController setToolbarHidden:self.barsHidden animated:YES];
}

- (void)playVideo:(NSString *)assetId {
    ImmichAPI *api = [ImmichAPI shared];
    NSString *urlString = [NSString stringWithFormat:@"%@/api/assets/%@/video/playback", api.server, assetId];
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    NSDictionary *headers = @{@"Authorization": [@"Bearer " stringByAppendingString:api.token ?: @""]};
    AVURLAsset *avAsset = [AVURLAsset URLAssetWithURL:url options:@{@"AVURLAssetHTTPHeaderFieldsKey": headers}];
    AVPlayer *player = [AVPlayer playerWithPlayerItem:[AVPlayerItem playerItemWithAsset:avAsset]];
    AVPlayerViewController *controller = [[AVPlayerViewController alloc] init];
    controller.player = player;
    [self presentViewController:controller animated:YES completion:^{ [player play]; }];
}

- (void)shareCurrent {
    NSDictionary *asset = [self assetAtIndex:self.index];
    if (!asset) return;
    UIImage *img = [self currentImageForAsset:asset];
    if (!img) return;
    UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[img] applicationActivities:nil];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (UIImage *)currentImageForAsset:(NSDictionary *)asset {
    UIImage *img = [[ImageLoader shared] cachedImageForAsset:asset[@"id"] size:@"preview"];
    if (img) return img;
    ViewerCell *cell = (ViewerCell *)[self.collectionView cellForItemAtIndexPath:[NSIndexPath indexPathForItem:self.index inSection:0]];
    return cell.imageView.image;
}

- (void)favoriteCurrent {
    NSDictionary *asset = [self assetAtIndex:self.index];
    if (!asset) return;
    BOOL fav = ![asset[@"isFavorite"] boolValue];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] setFavorite:fav assetId:asset[@"id"] completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || !ok) return;
        NSMutableDictionary *a = [asset mutableCopy];
        a[@"isFavorite"] = @(fav);
        if (self.index < (NSInteger)self.assets.count) self.assets[self.index] = a;
        [self updateChrome];
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
    }];
}

- (void)deleteCurrent {
    NSDictionary *asset = [self assetAtIndex:self.index];
    if (!asset) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Удалить из Immich?" message:@"Файл будет перемещён в корзину на сервере." preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Удалить" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [self performDelete:asset]; }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = self.view;
    a.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)performDelete:(NSDictionary *)asset {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] deleteAsset:asset[@"id"] completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        if (!ok) return;
        NSUInteger idx = [self.assets indexOfObject:asset];
        if (idx != NSNotFound) [self.assets removeObjectAtIndex:idx];
        [[NSNotificationCenter defaultCenter] postNotificationName:ImmichAssetsChangedNotification object:nil];
        if (self.assets.count == 0) { [self close]; return; }
        if (self.index >= (NSInteger)self.assets.count) self.index = (NSInteger)self.assets.count - 1;
        [self.collectionView reloadData];
        CGFloat w = self.view.bounds.size.width;
        [self.collectionView setContentOffset:CGPointMake(w * self.index, 0) animated:NO];
        [self updateChrome];
    }];
}

- (void)showInfo {
    NSDictionary *asset = [self assetAtIndex:self.index];
    if (!asset) return;
    PhotoInfoViewController *info = [[PhotoInfoViewController alloc] initWithStyle:UITableViewStyleGrouped];
    info.assetId = asset[@"id"];
    id fn = asset[@"originalFileName"];
    info.fallbackFileName = [fn isKindOfClass:[NSString class]] ? fn : nil;
    id isImage = asset[@"isImage"];
    info.isVideo = (isImage != nil && ![isImage boolValue]);
    info.previewImage = [self currentImageForAsset:asset];
    __weak typeof(self) weakSelf = self;
    info.onChanged = ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (self) [self updateChrome];
    };
    info.onDeleted = ^{
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        NSUInteger idx = [self.assets indexOfObject:asset];
        if (idx != NSNotFound) [self.assets removeObjectAtIndex:idx];
        if (self.assets.count == 0) { [self close]; return; }
        if (self.index >= (NSInteger)self.assets.count) self.index = (NSInteger)self.assets.count - 1;
        [self.collectionView reloadData];
        [self.collectionView setContentOffset:CGPointMake(self.view.bounds.size.width * self.index, 0) animated:NO];
        [self updateChrome];
    };
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:info];
    nav.modalPresentationStyle = UIModalPresentationPageSheet;
    [self presentViewController:nav animated:YES completion:nil];
}

@end
