#import "ExploreViewController.h"
#import "ImmichAPI.h"
#import "ImmichAsset.h"
#import "ImageLoader.h"
#import "Theme.h"
#import "AssetGridViewController.h"
#import "PhotoViewerViewController.h"

@interface ExploreCell : UICollectionViewCell
@property (nonatomic, strong) UIImageView *thumbView;
@property (nonatomic, strong) UILabel *caption;
- (void)setCaptionHidden:(BOOL)hidden;
@end
@implementation ExploreCell
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.clipsToBounds = YES;
        _thumbView = [[UIImageView alloc] initWithFrame:CGRectZero];
        _thumbView.contentMode = UIViewContentModeScaleAspectFill;
        _thumbView.clipsToBounds = YES;
        _thumbView.layer.cornerRadius = 6;
        [self.contentView addSubview:_thumbView];
        _caption = [[UILabel alloc] initWithFrame:CGRectZero];
        _caption.font = [UIFont systemFontOfSize:11];
        _caption.textAlignment = NSTextAlignmentCenter;
        _caption.numberOfLines = 1;
        [self.contentView addSubview:_caption];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.contentView.bounds.size.width;
    CGFloat h = self.contentView.bounds.size.height;
    BOOL hasCaption = !self.caption.hidden;
    CGFloat cap = hasCaption ? 16 : 0;
    self.thumbView.frame = CGRectMake(0, 0, w, h - cap);
    self.caption.frame = CGRectMake(0, h - 16, w, 14);
}
- (void)setCaptionHidden:(BOOL)hidden { self.caption.hidden = hidden; [self setNeedsLayout]; }
@end

@interface ExploreSectionHeader : UICollectionReusableView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIButton *actionButton;
@property (nonatomic, copy) void (^onAction)(void);
@end
@implementation ExploreSectionHeader
- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        _label = [[UILabel alloc] initWithFrame:CGRectMake(16, 12, frame.size.width - 90, 20)];
        _label.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
        [self addSubview:_label];
        _actionButton = [UIButton buttonWithType:UIButtonTypeSystem];
        _actionButton.frame = CGRectMake(frame.size.width - 74, 12, 60, 20);
        _actionButton.titleLabel.font = [UIFont systemFontOfSize:15];
        [_actionButton setTitle:@"Все" forState:UIControlStateNormal];
        [_actionButton addTarget:self action:@selector(actionTapped) forControlEvents:UIControlEventTouchUpInside];
        _actionButton.hidden = YES;
        [self addSubview:_actionButton];
    }
    return self;
}
- (void)actionTapped { if (self.onAction) self.onAction(); }
@end

@interface ExploreViewController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout, UISearchResultsUpdating>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, strong) NSArray *people;
@property (nonatomic, strong) NSArray *places;
@property (nonatomic, strong) NSArray *recent;
@property (nonatomic, strong) NSArray *results;
@property (nonatomic, copy) NSString *activeQuery;
@property (nonatomic, strong) NSTimer *debounce;
@end

@implementation ExploreViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Поиск";
    self.view.backgroundColor = [Theme background];

    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.minimumInteritemSpacing = 6;
    layout.minimumLineSpacing = 10;
    layout.sectionInset = UIEdgeInsetsMake(0, 12, 16, 12);
    self.collectionView = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:layout];
    self.collectionView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    self.collectionView.alwaysBounceVertical = YES;
    [self.collectionView registerClass:[ExploreCell class] forCellWithReuseIdentifier:@"cell"];
    [self.collectionView registerClass:[ExploreSectionHeader class] forSupplementaryViewOfKind:UICollectionElementKindSectionHeader withReuseIdentifier:@"hdr"];
    [self.view addSubview:self.collectionView];

    self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    self.searchController.searchResultsUpdater = self;
    self.searchController.obscuresBackgroundDuringPresentation = NO;
    self.searchController.searchBar.placeholder = @"Поиск в Immich";
    if (@available(iOS 11.0, *)) self.navigationItem.searchController = self.searchController;
    self.definesPresentationContext = YES;

    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(handleLongPress:)];
    [self.collectionView addGestureRecognizer:lp];

    self.people = @[]; self.places = @[]; self.recent = @[]; self.results = @[];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [self applyTheme];
    [self loadContent];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; [[NSNotificationCenter defaultCenter] removeObserver:self name:UIKeyboardWillChangeFrameNotification object:nil]; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme background];
    self.collectionView.backgroundColor = [Theme background];
    [self.collectionView reloadData];
}

- (void)loadPeople {
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchPeopleWithCompletion:^(NSArray *people, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (self) { self.people = people ?: @[]; [self.collectionView reloadData]; }
    }];
}

- (void)loadContent {
    [self loadPeople];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] fetchExploreWithCompletion:^(NSArray *sections, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        for (NSDictionary *sec in sections) {
            NSString *field = sec[@"fieldName"];
            NSArray *items = sec[@"items"];
            if ([field isEqualToString:@"exifInfo.city"]) self.places = items ?: @[];
            else if ([field isEqualToString:@"createdAt"]) self.recent = items ?: @[];
        }
        [self.collectionView reloadData];
    }];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *q = searchController.searchBar.text;
    [self.debounce invalidate];
    if (!q.length) { self.activeQuery = nil; self.results = @[]; [self.collectionView reloadData]; return; }
    self.debounce = [NSTimer scheduledTimerWithTimeInterval:0.4 repeats:NO block:^(NSTimer *t) { [self performSearch:q]; }];
}

- (void)performSearch:(NSString *)q {
    self.activeQuery = q;
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] searchSmart:q page:1 size:100 completion:^(NSArray *items, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *a in items) { NSMutableDictionary *n = NormalizeAsset(a); if (n) [out addObject:n]; }
        self.results = out;
        [self.collectionView reloadData];
    }];
}

- (BOOL)isSearching { return self.activeQuery.length > 0; }

- (void)handleLongPress:(UILongPressGestureRecognizer *)g {
    if (g.state != UIGestureRecognizerStateBegan || self.isSearching) return;
    CGPoint p = [g locationInView:self.collectionView];
    NSIndexPath *ip = [self.collectionView indexPathForItemAtPoint:p];
    if (!ip || ip.section != 0 || ip.item >= (NSInteger)self.people.count) return;
    [self promptRenamePerson:self.people[ip.item]];
}

- (void)promptRenamePerson:(NSDictionary *)person {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Имя человека" message:nil preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) { tf.text = [person[@"name"] isKindOfClass:[NSString class]] ? person[@"name"] : @""; tf.placeholder = @"Имя"; }];
    [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
    __weak typeof(self) weakSelf = self;
    [a addAction:[UIAlertAction actionWithTitle:@"Сохранить" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSString *name = a.textFields.firstObject.text ?: @"";
        [[ImmichAPI shared] renamePerson:person[@"id"] name:name completion:^(BOOL ok, NSString *error) {
            __strong typeof(weakSelf) self = weakSelf;
            if (!self) return;
            if (ok) [self loadPeople];
            else {
                UIAlertController *e = [UIAlertController alertControllerWithTitle:@"Не удалось" message:error preferredStyle:UIAlertControllerStyleAlert];
                [e addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                [self presentViewController:e animated:YES completion:nil];
            }
        }];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)showAllRecent {
    AssetGridViewController *grid = [[AssetGridViewController alloc] initWithTitle:@"Недавно добавленные"];
    grid.searchBody = @{@"orderBy": @{@"field": @"fileCreatedAt", @"direction": @"desc"}};
    [self.navigationController pushViewController:grid animated:YES];
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView { return self.isSearching ? 1 : 3; }

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (self.isSearching) return self.results.count;
    if (section == 0) return self.people.count;
    if (section == 1) return self.places.count;
    return self.recent.count;
}

- (NSString *)titleForSection:(NSInteger)section {
    if (self.isSearching) return @"Результаты";
    if (section == 0) return @"Люди";
    if (section == 1) return @"Места";
    return @"Недавно добавленные";
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat w = collectionView.bounds.size.width;
    CGFloat item = floor((w - 24 - 12) / 3.0);
    BOOL caption = !self.isSearching && indexPath.section < 2;
    return CGSizeMake(item, item + (caption ? 16 : 0));
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout referenceSizeForHeaderInSection:(NSInteger)section {
    return CGSizeMake(collectionView.bounds.size.width, 44);
}

- (UICollectionReusableView *)collectionView:(UICollectionView *)collectionView viewForSupplementaryElementOfKind:(NSString *)kind atIndexPath:(NSIndexPath *)indexPath {
    ExploreSectionHeader *h = [collectionView dequeueReusableSupplementaryViewOfKind:kind withReuseIdentifier:@"hdr" forIndexPath:indexPath];
    h.label.text = [self titleForSection:indexPath.section];
    h.label.textColor = [Theme text];
    h.actionButton.tintColor = [Theme tint];
    BOOL showAll = !self.isSearching && indexPath.section == 2 && self.recent.count > 0;
    h.actionButton.hidden = !showAll;
    h.onAction = nil;
    if (showAll) {
        __weak typeof(self) weakSelf = self;
        h.onAction = ^{ [weakSelf showAllRecent]; };
    }
    return h;
}

- (id)itemAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isSearching) return indexPath.item < (NSInteger)self.results.count ? self.results[indexPath.item] : nil;
    if (indexPath.section == 0) return indexPath.item < (NSInteger)self.people.count ? self.people[indexPath.item] : nil;
    if (indexPath.section == 1) return indexPath.item < (NSInteger)self.places.count ? self.places[indexPath.item] : nil;
    return indexPath.item < (NSInteger)self.recent.count ? self.recent[indexPath.item] : nil;
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    ExploreCell *cell = [collectionView dequeueReusableCellWithReuseIdentifier:@"cell" forIndexPath:indexPath];
    cell.thumbView.image = nil;
    id item = [self itemAtIndexPath:indexPath];
    BOOL caption = !self.isSearching && indexPath.section < 2;
    [cell setCaptionHidden:!caption];
    cell.caption.textColor = [Theme secondaryText];
    if (self.isSearching || indexPath.section == 2) {
        NSDictionary *asset = (indexPath.section == 2 && !self.isSearching) ? item[@"data"] : item;
        NSString *aid = asset[@"id"];
        cell.thumbView.image = [[ImageLoader shared] cachedImageForAsset:aid size:@"thumbnail"];
        [[ImageLoader shared] loadImageForAsset:aid size:@"thumbnail" completion:^(UIImage *image, NSError *error) { if (image) cell.thumbView.image = image; }];
    } else if (indexPath.section == 0) {
        NSDictionary *p = item;
        NSString *name = [p[@"name"] isKindOfClass:[NSString class]] && [p[@"name"] length] ? p[@"name"] : @"Без имени";
        cell.caption.text = name;
        [[ImageLoader shared] loadPersonThumbnail:p[@"id"] completion:^(UIImage *image) { if (image) cell.thumbView.image = image; }];
    } else {
        NSDictionary *pl = item;
        cell.caption.text = [pl[@"value"] isKindOfClass:[NSString class]] ? pl[@"value"] : @"";
        NSDictionary *data = pl[@"data"];
        NSString *aid = [data isKindOfClass:[NSDictionary class]] ? data[@"id"] : nil;
        cell.thumbView.image = [[ImageLoader shared] cachedImageForAsset:aid size:@"thumbnail"];
        [[ImageLoader shared] loadImageForAsset:aid size:@"thumbnail" completion:^(UIImage *image, NSError *error) { if (image) cell.thumbView.image = image; }];
    }
    return cell;
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    id item = [self itemAtIndexPath:indexPath];
    if (!item) return;
    if (self.isSearching || indexPath.section == 2) {
        NSMutableArray *list = self.isSearching ? self.results : self.recent;
        if (self.isSearching) {
            PhotoViewerViewController *viewer = [[PhotoViewerViewController alloc] initWithAssets:list index:indexPath.item];
            [self presentViewController:[[UINavigationController alloc] initWithRootViewController:viewer] animated:YES completion:nil];
        } else {
            NSMutableArray *assets = [NSMutableArray array];
            for (NSDictionary *it in self.recent) { NSMutableDictionary *n = NormalizeAsset(it[@"data"]); if (n) [assets addObject:n]; }
            PhotoViewerViewController *viewer = [[PhotoViewerViewController alloc] initWithAssets:assets index:indexPath.item];
            [self presentViewController:[[UINavigationController alloc] initWithRootViewController:viewer] animated:YES completion:nil];
        }
        return;
    }
    if (indexPath.section == 0) {
        NSDictionary *p = item;
        AssetGridViewController *grid = [[AssetGridViewController alloc] initWithTitle:([p[@"name"] length] ? p[@"name"] : @"Человек")];
        grid.searchBody = @{@"personIds": @[p[@"id"]]};
        [self.navigationController pushViewController:grid animated:YES];
    } else {
        NSDictionary *pl = item;
        AssetGridViewController *grid = [[AssetGridViewController alloc] initWithTitle:pl[@"value"] ?: @"Место"];
        grid.searchBody = @{@"city": pl[@"value"] ?: @""};
        [self.navigationController pushViewController:grid animated:YES];
    }
}

@end
