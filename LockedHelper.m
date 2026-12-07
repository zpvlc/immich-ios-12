#import "LockedHelper.h"
#import "ImmichAPI.h"

@implementation LockedHelper

+ (void)ensureUnlockedFrom:(UIViewController *)vc completion:(void (^)(BOOL))completion {
    [[ImmichAPI shared] fetchAuthStatusWithCompletion:^(NSDictionary *status, NSString *error) {
        if ([status[@"isElevated"] boolValue]) { completion(YES); return; }
        BOOL hasPin = [status[@"pinCode"] boolValue];
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Личная папка"
                                                                  message:(hasPin ? @"Введите PIN-код" : @"Введите пароль от Immich")
                                                           preferredStyle:UIAlertControllerStyleAlert];
        [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.secureTextEntry = YES;
            tf.placeholder = hasPin ? @"PIN" : @"Пароль";
            if (hasPin) tf.keyboardType = UIKeyboardTypeNumberPad;
        }];
        [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:^(UIAlertAction *x){ completion(NO); }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Открыть" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x){
            NSString *value = a.textFields.firstObject.text ?: @"";
            void (^done)(BOOL, NSString *) = ^(BOOL ok, NSString *err) {
                if (ok) completion(YES);
                else {
                    UIAlertController *e = [UIAlertController alertControllerWithTitle:@"Не удалось" message:err preferredStyle:UIAlertControllerStyleAlert];
                    [e addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
                    [vc presentViewController:e animated:YES completion:nil];
                    completion(NO);
                }
            };
            if (hasPin) [[ImmichAPI shared] unlockSessionWithPIN:value completion:done];
            else [[ImmichAPI shared] unlockSessionWithPassword:value completion:done];
        }]];
        [vc presentViewController:a animated:YES completion:nil];
    }];
}

@end
