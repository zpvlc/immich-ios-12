#import "PhotoPickerViewController.h"
#import "Theme.h"

@interface PickerCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, strong) UILabel *checkView;
@property (nonatomic, copy) NSString *localIdentifier;
@end

@implementation PickerCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = YES;
        self.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1];
        _thumbView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        _thumbView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        _thumbView.clipsToBounds = YES;
        [self.contentView addSubview:_thumbView];

        _checkView = [[UILabel alloc] initWithFrame:CGRectMake(frame.size.width - 26, frame.size.height - 26, 22, 22)];
        _checkView.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin | UIViewAutoresizingFlexibleTopMargin;
        _checkView.text = @"✓";
        _checkView.textAlignment = NSTextAlignmentCenter;
        _checkView.font = [UIFont boldSystemFontOfSize:13];
        _checkView.textColor = [UIColor whiteColor];
        _checkView.backgroundColor = [Theme tint];
        _checkView.layer.cornerRadius = 11;
        _checkView.clipsToBounds = YES;
        _checkView.layer.borderWidth = 1.5;
        _checkView.layer.borderColor = [UIColor whiteColor].CGColor;
        _checkView.hidden = YES;
        [self.contentView addSubview:_checkView];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.thumbView.frame = self.contentView.bounds;
    CGRect b = self.contentView.bounds;
    self.checkView.frame = CGRectMake(b.size.width - 26, b.size.height - 26, 22, 22);
}
@end

@interface PhotoPickerViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) PHFetchResult<PHAsset *> *assets;
@property (nonatomic, strong) PHCachingImageManager *imageManager;
@property (nonatomic, strong) NSMutableArray<PHAsset *> *selected;
@property (nonatomic, strong) NSMutableSet<NSString *> *selectedIds;
@property (nonatomic, strong) UILabel *emptyLabel;
@end

@implementation PhotoPickerViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Выбрать фото";
    self.view.backgroundColor = [Theme background];
    self.selected = [NSMutableArray array];
    self.selectedIds = [NSMutableSet set];
    self.imageManager = [[PHCachingImageManager alloc] init];

    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel target:self action:@selector(cancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(done)];
    self.navigationItem.rightBarButtonItem.enabled = NO;

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 1;
    layout.minimumLineSpacing = 1;
    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.backgroundColor = [Theme background];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:[PickerCell class] forCellWithReuseIdentifier:@"picker"];
    [self.view addSubview:self.collectionView];

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.emptyLabel.text = @"Нет доступа к Фото";
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.textColor = [Theme secondaryText];
    self.emptyLabel.hidden = YES;
    [self.view addSubview:self.emptyLabel];

    [self requestPermission];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.emptyLabel.frame = CGRectMake(20, self.view.bounds.size.height / 2 - 12, self.view.bounds.size.width - 40, 24);
    UICollectionViewFlowLayout *layout = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    CGFloat item = floor((self.collectionView.bounds.size.width - 3) / 4.0);
    if (fabs(layout.itemSize.width - item) > 0.5) {
        layout.itemSize = CGSizeMake(item, item);
        [layout invalidateLayout];
    }
}

- (void)requestPermission {
    PHAuthorizationStatus status = [PHPhotoLibrary authorizationStatus];
    if (status == PHAuthorizationStatusAuthorized) { [self loadAssets]; return; }
    if (status == PHAuthorizationStatusDenied || status == PHAuthorizationStatusRestricted) { self.emptyLabel.hidden = NO; return; }
    __weak typeof(self) weakSelf = self;
    [PHPhotoLibrary requestAuthorization:^(PHAuthorizationStatus newStatus) {
        dispatch_async(dispatch_get_main_queue(), ^{
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            if (newStatus == PHAuthorizationStatusAuthorized) [self loadAssets];
            else self.emptyLabel.hidden = NO;
        });
    }];
}

- (void)loadAssets {
    PHFetchOptions *options = [[PHFetchOptions alloc] init];
    options.sortDescriptors = @[[NSSortDescriptor sortDescriptorWithKey:@"creationDate" ascending:NO]];
    self.assets = [PHAsset fetchAssetsWithOptions:options];
    [self.collectionView reloadData];
    self.emptyLabel.hidden = (self.assets.count > 0);
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.assets.count;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    PickerCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"picker" forIndexPath:indexPath];
    PHAsset *asset = self.assets[indexPath.item];
    cell.localIdentifier = asset.localIdentifier;
    cell.backgroundColor = [UIColor colorWithWhite:0.9 alpha:1];
    BOOL selected = [self.selectedIds containsObject:asset.localIdentifier];
    cell.checkView.hidden = !selected;
    cell.thumbView.image = nil;
    CGSize target = CGSizeMake(160, 160);
    PHImageRequestOptions *opts = [[PHImageRequestOptions alloc] init];
    opts.deliveryMode = PHImageRequestOptionsDeliveryModeOpportunistic;
    opts.resizeMode = PHImageRequestOptionsResizeModeFast;
    opts.networkAccessAllowed = YES;
    __weak typeof(cell) weakCell = cell;
    [self.imageManager requestImageForAsset:asset targetSize:target contentMode:PHImageContentModeAspectFill options:opts resultHandler:^(UIImage *result, NSDictionary *info) {
        if ([weakCell.localIdentifier isEqualToString:asset.localIdentifier]) weakCell.thumbView.image = result;
    }];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    PHAsset *asset = self.assets[indexPath.item];
    if ([self.selectedIds containsObject:asset.localIdentifier]) {
        [self.selectedIds removeObject:asset.localIdentifier];
        for (PHAsset *a in [self.selected copy]) {
            if ([a.localIdentifier isEqualToString:asset.localIdentifier]) { [self.selected removeObject:a]; break; }
        }
    } else {
        [self.selectedIds addObject:asset.localIdentifier];
        [self.selected addObject:asset];
    }
    [collectionView reloadItemsAtIndexPaths:@[indexPath]];
    self.navigationItem.rightBarButtonItem.enabled = self.selected.count > 0;
    self.title = self.selected.count ? [NSString stringWithFormat:@"Выбрано: %lu", (unsigned long)self.selected.count] : @"Выбрать фото";
}

- (void)cancel { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)done {
    if ([self.delegate respondsToSelector:@selector(photoPicker:didSelectAssets:)]) {
        [self.delegate photoPicker:self didSelectAssets:[self.selected copy]];
    }
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end
