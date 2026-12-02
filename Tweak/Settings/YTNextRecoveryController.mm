#import "YTNextRecoveryController.h"
#import "../Runtime/Localization.h"
#import "../Runtime/StartupRecovery.h"

@interface YTNextRecoveryController : UITableViewController
@end

@implementation YTNextRecoveryController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Launch Recovery");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 52.0;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return 3;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    static NSString *const identifier = @"YTNextRecoveryRow";
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:identifier];
    if (cell == nil) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                    reuseIdentifier:identifier];
    }
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (indexPath.row == 0) {
        content.text = YTKACELocalized(YTNextStartupSafeMode()
            ? @"Safe Mode Is Active" : @"Normal Launch");
        content.secondaryText = YTKACELocalized(@"Safe mode skips optional features to help you open settings.");
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (indexPath.row == 1) {
        content.text = YTKACELocalized(YTNextNextLaunchSafeMode()
            ? @"Use Normal Mode Next Launch" : @"Use Safe Mode Next Launch");
        content.secondaryText = YTKACELocalized(@"Close and reopen the app for the change to take effect.");
    } else {
        content.text = YTKACELocalized(@"Share Launch Report");
    }
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row == 1) {
        if (YTNextSetNextLaunchSafeMode(!YTNextNextLaunchSafeMode())) {
            [tableView reloadRowsAtIndexPaths:@[indexPath] withRowAnimation:UITableViewRowAnimationNone];
        } else {
            UIAlertController *alert = [UIAlertController
                alertControllerWithTitle:YTKACELocalized(@"Could Not Save Launch Setting")
                message:nil preferredStyle:UIAlertControllerStyleAlert];
            [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"OK")
                style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:alert animated:YES completion:nil];
        }
    } else if (indexPath.row == 2) {
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[YTNextStartupReport()] applicationActivities:nil];
        share.popoverPresentationController.sourceView = tableView;
        share.popoverPresentationController.sourceRect = [tableView rectForRowAtIndexPath:indexPath];
        [self presentViewController:share animated:YES completion:nil];
    }
}

- (void)closeRecovery {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

UIViewController *YTNextMakeRecoveryController(BOOL standalone) {
    YTNextRecoveryController *controller = [[YTNextRecoveryController alloc]
        initWithStyle:UITableViewStyleInsetGrouped];
    if (standalone) {
        controller.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:controller action:@selector(closeRecovery)];
    }
    return controller;
}
