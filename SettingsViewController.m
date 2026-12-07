#import "SettingsViewController.h"
#import "ImmichAPI.h"
#import "Theme.h"
#import "SyncViewController.h"

@interface SettingsViewController ()
@property (nonatomic, strong) UISwitch *syncSwitch;
@property (nonatomic, strong) UISwitch *darkSwitch;
@end

@implementation SettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Настройки";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;

    self.syncSwitch = [[UISwitch alloc] init];
    self.syncSwitch.onTintColor = [Theme tint];
    self.syncSwitch.on = [[NSUserDefaults standardUserDefaults] boolForKey:@"immich.autosync"];
    [self.syncSwitch addTarget:self action:@selector(syncChanged) forControlEvents:UIControlEventValueChanged];

    self.darkSwitch = [[UISwitch alloc] init];
    self.darkSwitch.onTintColor = [Theme tint];
    [self.darkSwitch addTarget:self action:@selector(themeChanged) forControlEvents:UIControlEventValueChanged];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:ThemeChangedNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:ImmichLoggedInNotification object:nil];
}

- (void)dealloc { [[NSNotificationCenter defaultCenter] removeObserver:self]; }
- (void)reload { [self.tableView reloadData]; }
- (void)viewWillAppear:(BOOL)animated { [super viewWillAppear:animated]; [self applyTheme]; }
- (UIStatusBarStyle)preferredStatusBarStyle { return [Theme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault; }

- (void)syncChanged {
    [[NSUserDefaults standardUserDefaults] setBool:self.syncSwitch.on forKey:@"immich.autosync"];
    [[NSUserDefaults standardUserDefaults] synchronize];
}
- (void)themeChanged { [Theme setDark:self.darkSwitch.isOn]; }

- (void)applyTheme {
    self.view.backgroundColor = [Theme groupedBackground];
    self.tableView.backgroundColor = [Theme groupedBackground];
    self.tableView.separatorColor = [Theme separator];
    self.syncSwitch.on = [[NSUserDefaults standardUserDefaults] boolForKey:@"immich.autosync"];
    self.darkSwitch.on = [Theme isDark];
    [Theme applyToNavigationController:self.navigationController];
    [self.tableView reloadData];
    [self setNeedsStatusBarAppearanceUpdate];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 5; }
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 2;
    if (section == 1) return 2;
    return 1;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"Подключение";
    if (section == 1) return @"Синхронизация";
    if (section == 2) return @"Оформление";
    return nil;
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 1) return @"Автозагрузка заливает новые фото при открытии экрана синхронизации.";
    if (section == 4) return @"Immich для iOS 12 · сделано для iPhone 5s";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell;
    if (indexPath.section == 0) {
        cell = [tableView dequeueReusableCellWithIdentifier:@"info"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"info"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [Theme cellBackground];
        cell.textLabel.textColor = [Theme text];
        cell.detailTextLabel.textColor = [Theme secondaryText];
        if (indexPath.row == 0) { cell.textLabel.text = @"Сервер"; cell.detailTextLabel.text = [[ImmichAPI shared] server]; }
        else { cell.textLabel.text = @"Пользователь"; cell.detailTextLabel.text = [[ImmichAPI shared] email]; }
    } else if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            cell = [tableView dequeueReusableCellWithIdentifier:@"sync"];
            if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"sync"];
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.backgroundColor = [Theme cellBackground];
            cell.textLabel.text = @"Автозагрузка";
            cell.textLabel.textColor = [Theme text];
            self.syncSwitch.on = [[NSUserDefaults standardUserDefaults] boolForKey:@"immich.autosync"];
            cell.accessoryView = self.syncSwitch;
        } else {
            cell = [tableView dequeueReusableCellWithIdentifier:@"backup"];
            if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"backup"];
            cell.backgroundColor = [Theme cellBackground];
            cell.textLabel.text = @"Резервное копирование";
            cell.textLabel.textColor = [Theme text];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
    } else if (indexPath.section == 2) {
        cell = [tableView dequeueReusableCellWithIdentifier:@"theme"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"theme"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [Theme cellBackground];
        cell.textLabel.text = @"Тёмная тема";
        cell.textLabel.textColor = [Theme text];
        self.darkSwitch.on = [Theme isDark];
        cell.accessoryView = self.darkSwitch;
    } else if (indexPath.section == 3) {
        cell = [tableView dequeueReusableCellWithIdentifier:@"logout"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"logout"];
        cell.backgroundColor = [Theme cellBackground];
        cell.textLabel.text = @"Выйти";
        cell.textLabel.textColor = [UIColor redColor];
        cell.textLabel.textAlignment = NSTextAlignmentCenter;
    } else {
        cell = [tableView dequeueReusableCellWithIdentifier:@"version"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"version"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.backgroundColor = [Theme cellBackground];
        cell.textLabel.text = @"Версия";
        cell.textLabel.textColor = [Theme text];
        cell.detailTextLabel.textColor = [Theme secondaryText];
        NSString *v = [[[NSBundle mainBundle] infoDictionary] objectForKey:@"CFBundleShortVersionString"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@ (build 3)", v ?: @"1.0"];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1 && indexPath.row == 1) {
        [self.navigationController pushViewController:[[SyncViewController alloc] init] animated:YES];
    } else if (indexPath.section == 3) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Выйти из Immich?" message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        [a addAction:[UIAlertAction actionWithTitle:@"Выйти" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x){ [[ImmichAPI shared] logout]; }]];
        [a addAction:[UIAlertAction actionWithTitle:@"Отмена" style:UIAlertActionStyleCancel handler:nil]];
        a.popoverPresentationController.sourceView = tableView;
        a.popoverPresentationController.sourceRect = [tableView rectForRowAtIndexPath:indexPath];
        [self presentViewController:a animated:YES completion:nil];
    }
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section { [Theme styleTableHeaderFooterView:view]; }
- (void)tableView:(UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(NSInteger)section { [Theme styleTableHeaderFooterView:view]; }

@end
