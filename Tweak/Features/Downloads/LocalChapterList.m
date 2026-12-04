#import "LocalChapterList.h"
#import "../../Runtime/Localization.h"
#import "../../UI/Notice.h"

@interface YTNextLocalChapterList : UITableViewController
@property(nonatomic, copy) NSArray<NSDictionary<NSString *, id> *> *chapters;
@property(nonatomic, copy) BOOL (^selectChapter)(NSTimeInterval);
@property(nonatomic, strong) NSDateComponentsFormatter *chapterTimeFormatter;
@end

@implementation YTNextLocalChapterList

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Chapters");
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    NSDateComponentsFormatter *duration = [NSDateComponentsFormatter new];
    duration.allowedUnits = NSCalendarUnitHour | NSCalendarUnitMinute | NSCalendarUnitSecond;
    duration.unitsStyle = NSDateComponentsFormatterUnitsStylePositional;
    duration.zeroFormattingBehavior = NSDateComponentsFormatterZeroFormattingBehaviorPad;
    self.chapterTimeFormatter = duration;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"chapter"];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone target:self action:@selector(close)];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    (void)section;
    return (NSInteger)self.chapters.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"chapter" forIndexPath:path];
    NSDictionary *chapter = self.chapters[(NSUInteger)path.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    NSString *name = chapter[@"title"];
    content.text = name.length != 0 ? name : [NSString localizedStringWithFormat:
        YTKACELocalized(@"Chapter %lu"), (unsigned long)path.row + 1];
    NSTimeInterval seconds = [chapter[@"time"] doubleValue];
    content.secondaryText = [self.chapterTimeFormatter stringFromTimeInterval:seconds];
    content.textProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (self.selectChapter([self.chapters[(NSUInteger)path.row][@"time"] doubleValue])) {
        [self close];
    } else {
        YTKACEShowNotice(YTKACELocalized(@"This chapter is no longer available."));
    }
}

@end

UIViewController *YTNextMakeLocalChapterList(NSArray<NSDictionary<NSString *, id> *> *chapters,
    BOOL (^selectChapter)(NSTimeInterval)) {
    YTNextLocalChapterList *page = [[YTNextLocalChapterList alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.chapters = chapters;
    page.selectChapter = selectChapter;
    return [[UINavigationController alloc] initWithRootViewController:page];
}
