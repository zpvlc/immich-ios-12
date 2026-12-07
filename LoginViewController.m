#import "LoginViewController.h"
#import "ImmichAPI.h"
#import "Theme.h"

@interface FieldCell : UITableViewCell
@property (nonatomic, strong) UILabel *captionLabel;
@property (nonatomic, strong) UITextField *textField;
@end

@implementation FieldCell
- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _captionLabel = [[UILabel alloc] init];
        _captionLabel.font = [UIFont systemFontOfSize:17];
        _captionLabel.textColor = [UIColor blackColor];
        [self.contentView addSubview:_captionLabel];
        _textField = [[UITextField alloc] init];
        _textField.font = [UIFont systemFontOfSize:17];
        _textField.clearButtonMode = UITextFieldViewModeWhileEditing;
        [self.contentView addSubview:_textField];
    }
    return self;
}
- (void)layoutSubviews {
    [super layoutSubviews];
    CGRect b = self.contentView.bounds;
    CGFloat pad = 16;
    _captionLabel.frame = CGRectMake(pad, 0, 92, b.size.height);
    _textField.frame = CGRectMake(pad + 96, 0, b.size.width - pad - 96 - 8, b.size.height);
}
- (void)applyTheme {
    self.backgroundColor = [Theme cellBackground];
    self.captionLabel.textColor = [Theme text];
    self.textField.textColor = [Theme text];
    self.textField.keyboardAppearance = [Theme isDark] ? UIKeyboardAppearanceDark : UIKeyboardAppearanceDefault;
    NSString *ph = self.textField.placeholder ?: @"";
    self.textField.attributedPlaceholder = [[NSAttributedString alloc] initWithString:ph attributes:@{NSForegroundColorAttributeName: [Theme secondaryText]}];
}
@end

@interface LoginViewController () <UITableViewDataSource, UITableViewDelegate, UITextFieldDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UITextField *serverField;
@property (nonatomic, strong) UITextField *emailField;
@property (nonatomic, strong) UITextField *passwordField;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, assign) BOOL signingIn;
@end

@implementation LoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Immich";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.view.backgroundColor = [UIColor groupTableViewBackgroundColor];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;
    [self.view addSubview:self.tableView];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:self.spinner];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(dismissKeyboard)];
    tap.cancelsTouchesInView = NO;
    [self.view addGestureRecognizer:tap];
}

- (void)dismissKeyboard { [self.view endEditing:YES]; }
- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self applyTheme];
    [self.tableView deselectRowAtIndexPath:[self.tableView indexPathForSelectedRow] animated:YES];
}

- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.tableView.backgroundColor = [Theme groupedBackground];
    self.tableView.separatorColor = [Theme separator];
    [Theme applyToNavigationController:self.navigationController];
    [self setNeedsStatusBarAppearanceUpdate];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 1;
    if (section == 1) return 2;
    return 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"Сервер";
    if (section == 1) return @"Учётная запись";
    return nil;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 0) return @"Например: http://192.168.1.57:2283";
    if (section == 2) return @"Вход выполняется напрямую в ваш Immich. Пароль никуда не отправляется, кроме вашего сервера.";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 2) {
        static NSString *bid = @"button";
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:bid];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:bid];
            cell.textLabel.textAlignment = NSTextAlignmentCenter;
            cell.textLabel.font = [UIFont boldSystemFontOfSize:17];
        }
        cell.backgroundColor = [Theme cellBackground];
        cell.textLabel.text = self.signingIn ? @"Вход…" : @"Войти";
        cell.textLabel.textColor = self.signingIn ? [Theme secondaryText] : [Theme tint];
        cell.selectionStyle = self.signingIn ? UITableViewCellSelectionStyleNone : UITableViewCellSelectionStyleDefault;
        return cell;
    }
    static NSString *fid = @"field";
    FieldCell *cell = [tableView dequeueReusableCellWithIdentifier:fid];
    if (!cell) cell = [[FieldCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:fid];
    if (indexPath.section == 0) {
        cell.captionLabel.text = @"Адрес";
        cell.textField.placeholder = @"http://192.168.1.57:2283";
        cell.textField.text = self.serverField.text.length ? self.serverField.text : ([[ImmichAPI shared] server].length ? [[ImmichAPI shared] server] : @"http://192.168.1.57:2283");
        cell.textField.keyboardType = UIKeyboardTypeURL;
        cell.textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        cell.textField.autocorrectionType = UITextAutocorrectionTypeNo;
        cell.textField.secureTextEntry = NO;
        cell.textField.returnKeyType = UIReturnKeyNext;
        cell.textField.delegate = self;
        self.serverField = cell.textField;
    } else if (indexPath.row == 0) {
        cell.captionLabel.text = @"E-mail";
        cell.textField.placeholder = @"you@example.com";
        cell.textField.text = self.emailField.text.length ? self.emailField.text : ([[ImmichAPI shared] email] ?: @"");
        cell.textField.keyboardType = UIKeyboardTypeEmailAddress;
        cell.textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        cell.textField.autocorrectionType = UITextAutocorrectionTypeNo;
        cell.textField.secureTextEntry = NO;
        cell.textField.returnKeyType = UIReturnKeyNext;
        cell.textField.delegate = self;
        self.emailField = cell.textField;
    } else {
        cell.captionLabel.text = @"Пароль";
        cell.textField.placeholder = @"Пароль";
        cell.textField.text = self.passwordField.text ?: @"";
        cell.textField.keyboardType = UIKeyboardTypeDefault;
        cell.textField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        cell.textField.autocorrectionType = UITextAutocorrectionTypeNo;
        cell.textField.secureTextEntry = YES;
        cell.textField.returnKeyType = UIReturnKeyGo;
        cell.textField.delegate = self;
        self.passwordField = cell.textField;
    }
    [cell applyTheme];
    return cell;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if (textField == self.serverField) [self.emailField becomeFirstResponder];
    else if (textField == self.emailField) [self.passwordField becomeFirstResponder];
    else [self signIn];
    return YES;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 2) [self signIn];
}

- (void)signIn {
    if (self.signingIn) return;
    [self.view endEditing:YES];
    NSString *server = self.serverField.text ?: @"";
    NSString *email = [self.emailField.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]] ?: @"";
    NSString *password = self.passwordField.text ?: @"";
    if (server.length == 0 || email.length == 0 || password.length == 0) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Заполните все поля" message:@"Нужны адрес сервера, e-mail и пароль." preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
        return;
    }
    self.signingIn = YES;
    [self.spinner startAnimating];
    [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
    __weak typeof(self) weakSelf = self;
    [[ImmichAPI shared] loginWithServer:server email:email password:password completion:^(BOOL ok, NSString *error) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        self.signingIn = NO;
        [self.spinner stopAnimating];
        [self.tableView reloadSections:[NSIndexSet indexSetWithIndex:2] withRowAnimation:UITableViewRowAnimationNone];
        if (ok) {
            [[NSNotificationCenter defaultCenter] postNotificationName:ImmichLoggedInNotification object:nil];
        } else {
            UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Не удалось войти" message:error preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:a animated:YES completion:nil];
        }
    }];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    [Theme styleTableHeaderFooterView:view];
}
- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section {
    [Theme styleTableHeaderFooterView:view];
}

@end
