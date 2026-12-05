#import "YTNextAudioStudio.h"
#import "YTNextAppearanceStudio.h"
#import "YTNextDataCenter.h"
#import "../Runtime/Localization.h"
#import <AVFoundation/AVFoundation.h>
#import <AVKit/AVKit.h>

@interface YTNextAudioStudio : UITableViewController
@property(nonatomic, weak) UITableViewCell *routeCell;
@property(nonatomic, copy) NSString *routeText;
@property(nonatomic, strong) AVRoutePickerView *picker;
@end

@implementation YTNextAudioStudio

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Audio Studio");
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"audio-studio"];
    self.picker = [AVRoutePickerView new];
    self.picker.accessibilityLabel = YTKACELocalized(@"Choose Output");
    self.picker.activeTintColor = self.view.tintColor;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    YTNextStyleStudioTable(self.tableView);
    [NSNotificationCenter.defaultCenter addObserver:self selector:@selector(routeChanged:)
        name:AVAudioSessionRouteChangeNotification object:nil];
    [self updateRouteLabel];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [NSNotificationCenter.defaultCenter removeObserver:self name:AVAudioSessionRouteChangeNotification object:nil];
}

- (void)routeChanged:(NSNotification *)notification {
    (void)notification;
    __weak YTNextAudioStudio *weakSelf = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        [weakSelf updateRouteLabel];
    });
}

- (void)updateRouteLabel {
    NSMutableOrderedSet<NSString *> *outputs = [NSMutableOrderedSet orderedSet];
    for (AVAudioSessionPortDescription *port in AVAudioSession.sharedInstance.currentRoute.outputs) {
        if (port.portName.length > 0) [outputs addObject:port.portName];
    }
    self.routeText = outputs.count > 0 ? [outputs.array componentsJoinedByString:@", "]
        : YTKACELocalized(@"No audio output reported");
    self.routeCell.contentConfiguration = YTNextStudioRow(@"Current Output", self.routeText, @"speaker.wave.2");
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return YTKACELocalized(section == 0 ? @"Audio Output" : @"Local Playback");
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? YTKACELocalized(@"Connect Bluetooth devices in Settings or Control Center. AirPlay destinations appear in the system picker.") : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"audio-studio" forIndexPath:path];
    cell.accessoryView = nil;
    cell.accessoryType = UITableViewCellAccessoryNone;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    if (path.section == 0 && path.row == 0) {
        self.routeCell = cell;
        cell.contentConfiguration = YTNextStudioRow(@"Current Output", self.routeText ?: @"", @"speaker.wave.2");
        return cell;
    }
    if (self.routeCell == cell) self.routeCell = nil;
    if (path.section == 0) {
        cell.contentConfiguration = YTNextStudioRow(@"Choose Output", @"", @"");
        self.picker.frame = CGRectMake(0, 0, 44, 44);
        cell.accessoryView = self.picker;
    } else {
        cell.contentConfiguration = YTNextStudioRow(@"Personal Library", @"Open saved audio and video.", @"books.vertical");
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 1) [self.navigationController pushViewController:YTNextMakePersonalLibrary() animated:YES];
}

@end

UIViewController *YTNextMakeAudioStudio(void) {
    return [[YTNextAudioStudio alloc] initWithStyle:UITableViewStyleInsetGrouped];
}
