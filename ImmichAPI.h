#import <Foundation/Foundation.h>

extern NSString * const ImmichLoggedInNotification;
extern NSString * const ImmichLoggedOutNotification;
extern NSString * const ImmichAssetsChangedNotification;

@interface ImmichAPI : NSObject
@property (nonatomic, copy) NSString *server;
@property (nonatomic, copy) NSString *token;
@property (nonatomic, copy) NSString *email;
@property (nonatomic, copy) NSString *userName;

+ (instancetype)shared;
- (BOOL)isLoggedIn;
- (void)logout;
- (void)loginWithServer:(NSString *)server
                  email:(NSString *)email
               password:(NSString *)password
             completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)fetchBucketsWithCompletion:(void (^)(NSArray *buckets, NSString *error))completion;
- (void)fetchBucket:(NSString *)timeBucket
         completion:(void (^)(NSArray *assets, NSString *error))completion;
- (NSURLSessionDataTask *)loadImageDataForAsset:(NSString *)assetId
                                            size:(NSString *)size
                                      completion:(void (^)(NSData *data, NSError *error))completion;
- (void)uploadAssetData:(NSData *)data
               filename:(NSString *)filename
              createdAt:(NSDate *)createdAt
             completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)fetchAssetDetails:(NSString *)assetId completion:(void (^)(NSDictionary *asset, NSString *error))completion;
- (void)deleteAsset:(NSString *)assetId completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)setFavorite:(BOOL)favorite assetId:(NSString *)assetId completion:(void (^)(BOOL ok, NSString *error))completion;
- (NSURLSessionDataTask *)loadOriginalDataForAsset:(NSString *)assetId completion:(void (^)(NSData *data, NSError *error))completion;
- (void)searchAssetsPage:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *items, NSString *error))completion;
- (void)fetchExploreWithCompletion:(void (^)(NSArray *sections, NSString *error))completion;
- (void)fetchPeopleWithCompletion:(void (^)(NSArray *people, NSString *error))completion;
- (void)searchMetadata:(NSDictionary *)body page:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *items, NSString *error))completion;
- (void)searchSmart:(NSString *)query page:(NSInteger)page size:(NSInteger)size completion:(void (^)(NSArray *items, NSString *error))completion;
- (void)fetchAlbumsWithCompletion:(void (^)(NSArray *albums, NSString *error))completion;
- (void)fetchFolderPathsWithCompletion:(void (^)(NSArray *paths, NSString *error))completion;
- (void)fetchFolderAssets:(NSString *)path completion:(void (^)(NSArray *items, NSString *error))completion;
- (NSURLSessionDataTask *)loadPersonThumbnail:(NSString *)personId completion:(void (^)(NSData *data, NSError *error))completion;
- (void)fetchAuthStatusWithCompletion:(void (^)(NSDictionary *status, NSString *error))completion;
- (void)unlockSessionWithPIN:(NSString *)pin completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)unlockSessionWithPassword:(NSString *)password completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)bulkUpdateAssets:(NSArray *)assetIds visibility:(NSString *)visibility completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)addAssets:(NSArray *)assetIds toAlbum:(NSString *)albumId completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)createAlbumWithName:(NSString *)name completion:(void (^)(NSString *albumId, NSString *error))completion;
- (void)renamePerson:(NSString *)personId name:(NSString *)name completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)restoreAssets:(NSArray *)assetIds completion:(void (^)(BOOL ok, NSString *error))completion;
- (void)emptyTrashWithCompletion:(void (^)(BOOL ok, NSString *error))completion;
- (void)deleteAssetsPermanently:(NSArray *)assetIds completion:(void (^)(BOOL ok, NSString *error))completion;
@end
