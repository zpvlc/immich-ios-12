#import "PhotosViewController.h"
#import "ImmichAPI.h"
#import "ImageLoader.h"
#import "PhotoViewerViewController.h"
#import "Theme.h"

@interface AssetCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, strong) UILabel *videoBadge;
@property (nonatomic, copy) NSString *assetId;
@property (nonatomic, strong) NSURLSessionDataTask *task;
- (void)configureWithAsset:(NSDictionary *)asset;
@end

@implementation AssetCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [Theme isDark] ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
        self.clipsToBounds = YES;
        _thumbView = [[UIImageView alloc] initWithFrame:self.contentView.bounds];
        _thumbView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        _thumbView.clipsToBounds = YES;
        _thumbView.backgroundColor = [Theme isDark] ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
        [self.contentView addSubview:_thumbView];
        _videoBadge = [[UILabel alloc] initWithFrame:CGRectMake(5, frame.size.height - 21, 18, 16)];
        _videoBadge.autoresizingMask = UIViewAutoresizingFlexibleTopMargin;
        _videoBadge.text = @"▶";
        _videoBadge.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
        _videoBadge.textColor = [UIColor whiteColor];
        _videoBadge.textAlignment = NSTextAlignmentCenter;
        _videoBadge.backgroundColor = [UIColor colorWithWhite:0 alpha:0.45];
        _videoBadge.layer.cornerRadius = 3;
        _videoBadge.clipsToBounds = YES;
        _videoBadge.hidden = YES;
        [self.contentView addSubview:_videoBadge];
    }
    return self;
}
- (void)prepareForReuse {
    [super prepareForReuse];
    [self.task cancel]; self.task = nil;
    self.thumbView.image = nil;
    self.assetId = nil;
    self.videoBadge.hidden = YES;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    self.thumbView.frame = self.contentView.bounds;
    CGRect b = self.contentView.bounds;
    self.videoBadge.frame = CGRectMake(5, b.size.height - 21, 18, 16);
}
- (void)configureWithAsset:(NSDictionary *)asset {
    self.backgroundColor = [Theme isDark] ? [UIColor colorWithWhite:0.14 alpha:1] : [UIColor colorWithWhite:0.92 alpha:1];
    self.thumbView.backgroundColor = self.backgroundColor;
    NSString *aid = asset[@"id"];
    self.assetId = aid;
    id isImage = asset[@"isImage"];
    self.videoBadge.hidden = (isImage == nil || [isImage boolValue]);
    UIImage *cached = [[ImageLoader shared] cachedImageForAsset:aid size:@"thumbnail"];
    if (cached) { self.thumbView.image = cached; return; }
    self.thumbView.image = nil;
    __weak typeof(self) weakSelf = self;
    self.task = [[ImageLoader shared] loadImageForAsset:aid size:@"thumbnail" completion:^(UIImage *image, NSError *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self || ![self.assetId isEqualToString:aid]) return;
        if (image) self.thumbView.image = image;
    }];
}
@end

@interface SectionHeaderView : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@end
@implementation SectionHeaderView
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.backgroundColor = [Theme background];
        _label = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, frame.size.width - 32, 18)];
        _label.autoresizingMask = UIViewAutoresizingFlexibleWidth;
        _label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        _label.textColor = [Theme secondaryText];
        [self addSubview:_label];
    }
    return self;
}
@end

@interface PhotosViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) UILabel *emptyLabel;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) NSArray *buckets;
@property (nonatomic, strong) NSMutableDictionary *assetsByBucket;
@property (nonatomic, strong) NSMutableSet *loadingBuckets;
@property (nonatomic, assign) BOOL didShowError;
@property (nonatomic, assign) BOOL isLoadingBuckets;
@end

@implementation PhotosViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Фото";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.view.backgroundColor = [UIColor whiteColor];
    self.assetsByBucket = [NSMutableDictionary dictionary];
    self.loadingBuckets = [NSMutableSet set];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 2;
    layout.minimumLineSpacing = 2;
    layout.sectionInset = UIEdgeInsetsZero;
    layout.headerReferenceSize = CGSizeMake(0, 36);
    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.backgroundColor = [UIColor whiteColor];
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    [self.collectionView registerClass:[AssetCell class] forCellWithReuseIdentifier:@"asset"];
    [self.collectionView registerClass:[SectionHeaderView class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"header"];
    [self.view addSubview:self.collectionView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadBuckets) forControlEvents:UIControlEventValueChanged];
    [self.collectionView addSubview:self.refreshControl];

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectZero];
    self.emptyLabel.text = @"Пока нет фотографий";
    self.emptyLabel.textColor = [UIColor grayColor];
    self.emptyLabel.font = [UIFont systemFontOfSize:17];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.hidden = YES;
    [self.view addSubview:self.emptyLabel];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAll) name:ImmichLoggedInNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(clearAll) name:ImmichLoggedOutNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAll) name:@"ImmichUploadFinished" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadAll) name:ImmichAssetsChangedNotification object:nil];

    [self applyTheme];
    [self loadBuckets];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.emptyLabel.frame = CGRectMake(20, self.view.bounds.size.height / 2 - 20, self.view.bounds.size.width - 40, 24);
    self.spinner.center = CGPointMake(self.view.bounds.size.width / 2, self.view.bounds.size.height / 2);
    UICollectionViewFlowLayout *layout = (UICollectionViewFlowLayout *)self.collectionView.collectionViewLayout;
    CGFloat width = self.collectionView.bounds.size.width;
    CGFloat item = floor((width - 4) / 3.0);
    if (fabs(layout.itemSize.width - item) > 0.5) {
        layout.itemSize = CGSizeMake(item, item);
        [layout invalidateLayout];
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme background];
    self.collectionView.backgroundColor = [Theme background];
    self.emptyLabel.textColor = [Theme secondaryText];
    [Theme applyToNavigationController:self.navigationController];
    [self.collectionView reloadData];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)reloadAll { [self loadBuckets]; }
- (void)clearAll {
    self.buckets = @[];
    [self.assetsByBucket removeAllObjects];
    [self.loadingBuckets removeAllObjects];
    [self.collectionView reloadData];
    self.emptyLabel.hidden = NO;
}

- (void)loadBuckets {
    if (![[ImmichAPI shared] isLoggedIn]) return;
    if (self.isLoadingBuckets) { [self.refreshControl endRefreshing]; return; }
    self.isLoadingBuckets = YES;
    if (self.buckets.count == 0) { [self.spinner startAnimating]; self.emptyLabel.hidden = YES; }
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchBucketsWithCompletion:^(NSArray *buckets, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.isLoadingBuckets = NO;
        [self.spinner stopAnimating];
        [self.refreshControl endRefreshing];
        if (error) {
            if (!self.didShowError) {
                self.didShowError = YES;
                UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Не удалось загрузить" message:error preferredStyle:UIAlertControllerStyleAlert];
                [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){ self.didShowError = NO; }]];
                [self presentViewController:a animated:YES completion:nil];
            }
            self.emptyLabel.hidden = (self.buckets.count > 0);
            return;
        }
        self.buckets = buckets ?: @[];
        [self.assetsByBucket removeAllObjects];
        [self.loadingBuckets removeAllObjects];
        [self.collectionView reloadData];
        self.emptyLabel.hidden = (self.buckets.count > 0);
        if (self.buckets.count > 0) [self loadBucketAtIndex:0];
    }];
}

- (void)loadBucketAtIndex:(NSInteger)idx {
    if (idx < 0 || idx >= (NSInteger)self.buckets.count) return;
    NSDictionary *bucket = self.buckets[idx];
    NSString *key = bucket[@"timeBucket"];
    if (![key isKindOfClass:[NSString class]]) return;
    if (self.assetsByBucket[key] || [self.loadingBuckets containsObject:key]) return;
    [self.loadingBuckets addObject:key];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchBucket:key completion:^(NSArray *assets, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        [self.loadingBuckets removeObject:key];
        if (error) return;
        self.assetsByBucket[key] = assets ?: @[];
        if ([self.buckets containsObject:bucket]) {
            NSInteger section = [self.buckets indexOfObject:bucket];
            [self.collectionView reloadSections:[NSIndexSet indexSetWithIndex:section]];
        }
    }];
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView { return self.buckets.count; }

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (section >= (NSInteger)self.buckets.count) return 0;
    NSString *key = self.buckets[section][@"timeBucket"];
    NSArray *assets = self.assetsByBucket[key];
    return assets.count;
}

- (NSString *)monthTitleForBucket:(NSDictionary *)bucket {
    NSString *tb = bucket[@"timeBucket"];
    if (![tb isKindOfClass:[NSString class]] || tb.length < 10) return @"";
    NSString *day = [tb substringToIndex:10];
    static NSDateFormatter *in; static NSDateFormatter *out;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        in = [[NSDateFormatter alloc] init];
        in.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
        in.dateFormat = @"yyyy-MM-dd";
        in.timeZone = [NSTimeZone timeZoneWithAbbreviation:@"UTC"];
        out = [[NSDateFormatter alloc] init];
        out.locale = [NSLocale localeWithLocaleIdentifier:@"ru_RU"];
        out.dateFormat = @"LLLL yyyy";
    });
    NSDate *date = [in dateFromString:day];
    if (!date) return day;
    NSString *s = [out stringFromDate:date];
    if (s.length) s = [[s substringToIndex:1].uppercaseString stringByAppendingString:[s substringFromIndex:1]];
    return s;
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    if ([kind isEqualToString:UICollectionElementKindSectionHeader]) {
        SectionHeaderView *h = [collectionView dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"header" forIndexPath:indexPath];
        h.backgroundColor = [Theme background];
        h.label.textColor = [Theme secondaryText];
        h.label.text = [self monthTitleForBucket:self.buckets[indexPath.section]];
        return h;
    }
    return nil;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    AssetCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"asset" forIndexPath:indexPath];
    NSString *key = self.buckets[indexPath.section][@"timeBucket"];
    NSArray *assets = self.assetsByBucket[key];
    if (indexPath.item < (NSInteger)assets.count) [cell configureWithAsset:assets[indexPath.item]];
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView willDisplayCell:(UICollectionViewCell *)cell forItemAtIndexPath:(NSIndexPath *)indexPath {
    [self loadBucketAtIndex:indexPath.section];
    if (indexPath.section + 1 < (NSInteger)self.buckets.count) {
        // prefetch next bucket when near the end of the current one
        NSString *key = self.buckets[indexPath.section][@"timeBucket"];
        NSArray *assets = self.assetsByBucket[key];
        if (assets && indexPath.item >= (NSInteger)assets.count - 6) [self loadBucketAtIndex:indexPath.section + 1];
    }
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSString *key = self.buckets[indexPath.section][@"timeBucket"];
    NSArray *assets = self.assetsByBucket[key];
    if (!assets.count) return;
    PhotoViewerViewController *viewer = [[PhotoViewerViewController alloc] initWithAssets:assets index:indexPath.item];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:viewer];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    nav.modalTransitionStyle = UIModalTransitionStyleCoverVertical;
    [self presentViewController:nav animated:YES completion:nil];
}

@end
