#import "YTNextSubtitleStudio.h"
#import "YTNextAppearanceStudio.h"
#import "../UI/Notice.h"
#import "../Product/YTNextLocalSubtitleStyle.h"
#import "../Runtime/Localization.h"
#import "../Runtime/Preferences.h"

void YTNextApplyLocalSubtitleStyle(UILabel *label, NSDictionary<NSString *, NSNumber *> *style) {
    CGFloat sizes[] = {16, 19, 25};
    CGFloat opacity[] = {0.50, 0.72, 1.0};
    CGFloat size = sizes[style[@"size"].unsignedIntegerValue];
    UIFont *font = [UIFont systemFontOfSize:size weight:UIFontWeightSemibold];
    NSUInteger design = style[@"font"].unsignedIntegerValue;
    if (design == 1) {
        UIFontDescriptor *descriptor = [font.fontDescriptor fontDescriptorWithDesign:UIFontDescriptorSystemDesignSerif];
        if (descriptor != nil) font = [UIFont fontWithDescriptor:descriptor size:size];
    } else if (design == 2) {
        font = [UIFont monospacedSystemFontOfSize:size weight:UIFontWeightSemibold];
    }
    NSArray<UIColor *> *colors = @[UIColor.whiteColor, [UIColor colorWithRed:1 green:0.91 blue:0.47 alpha:1],
        [UIColor colorWithRed:0.67 green:0.94 blue:1 alpha:1]];
    label.textColor = colors[style[@"color"].unsignedIntegerValue];
    label.backgroundColor = [UIColor colorWithWhite:0 alpha:opacity[style[@"background"].unsignedIntegerValue]];
    label.font = [[UIFontMetrics metricsForTextStyle:UIFontTextStyleBody] scaledFontForFont:font maximumPointSize:40];
    label.adjustsFontForContentSizeCategory = YES;
}

@interface YTNextSubtitleStudio : UITableViewController
@property(nonatomic, copy) NSDictionary<NSString *, NSNumber *> *style;
@property(nonatomic, strong) UILabel *preview;
@property(nonatomic, copy) BOOL (^saveProfileStyle)(NSDictionary *);
@end

@implementation YTNextSubtitleStudio

- (NSArray<NSArray<NSString *> *> *)options {
    return @[@[@"size", @"Subtitle Size", @"Small", @"Standard", @"Large"],
        @[@"font", @"Subtitle Font", @"System", @"Serif", @"Monospaced"],
        @[@"color", @"Subtitle Text Color", @"White", @"Soft Yellow", @"Soft Cyan"],
        @[@"background", @"Subtitle Background", @"Dim", @"Standard", @"Solid"],
        @[@"position", @"Subtitle Position", @"Bottom", @"Top"]];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(self.saveProfileStyle != nil ? @"Profile Subtitles" : @"Subtitle Studio");
    if (self.style == nil) self.style = YTNextLocalSubtitleStyle(YTKACEPreferenceObject(YTNextLocalSubtitleStyleKey));
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"subtitle-studio"];
    self.preview = [UILabel new];
    self.preview.text = YTKACELocalized(@"A preview of your local subtitles.");
    self.preview.textAlignment = NSTextAlignmentCenter;
    self.preview.numberOfLines = 0;
    self.preview.translatesAutoresizingMaskIntoConstraints = NO;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:YTKACELocalized(@"Reset")
        style:UIBarButtonItemStylePlain target:self action:@selector(resetStyle)];
    [self refreshPreview];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    YTNextStyleStudioTable(self.tableView);
}

- (void)refreshPreview {
    YTNextApplyLocalSubtitleStyle(self.preview, self.style);
    [self.tableView reloadData];
}

- (void)resetStyle {
    [self saveSubtitleStyle:nil];
}

- (void)saveSubtitleStyle:(NSDictionary *)style {
    if (self.saveProfileStyle != nil && !self.saveProfileStyle(style)) {
        YTKACEShowNotice(YTKACELocalized(@"Could Not Save Profile"));
        return;
    }
    if (self.saveProfileStyle == nil) YTKACESetPreferenceObject(YTNextLocalSubtitleStyleKey, style);
    self.style = YTNextLocalSubtitleStyle(style ?: (self.saveProfileStyle != nil ?
        YTKACEPreferenceObject(YTNextLocalSubtitleStyleKey) : nil));
    [self refreshPreview];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? 1 : (NSInteger)self.options.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? YTKACELocalized(@"Applies to subtitles loaded from a file beside a local video.") : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    if (path.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        cell.contentView.backgroundColor = [UIColor colorWithWhite:0.3 alpha:1];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        [self.preview removeFromSuperview];
        [cell.contentView addSubview:self.preview];
        UILayoutGuide *margins = cell.contentView.layoutMarginsGuide;
        NSLayoutConstraint *position = self.style[@"position"].boolValue
            ? [self.preview.topAnchor constraintEqualToAnchor:margins.topAnchor]
            : [self.preview.bottomAnchor constraintEqualToAnchor:margins.bottomAnchor];
        [NSLayoutConstraint activateConstraints:@[
            position,
            [cell.contentView.heightAnchor constraintGreaterThanOrEqualToConstant:100],
            [self.preview.leadingAnchor constraintEqualToAnchor:margins.leadingAnchor],
            [self.preview.trailingAnchor constraintEqualToAnchor:margins.trailingAnchor],
            [self.preview.topAnchor constraintGreaterThanOrEqualToAnchor:margins.topAnchor],
            [self.preview.bottomAnchor constraintLessThanOrEqualToAnchor:margins.bottomAnchor],
        ]];
        return cell;
    }
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"subtitle-studio" forIndexPath:path];
    NSArray<NSString *> *row = self.options[(NSUInteger)path.row];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = YTKACELocalized(row[1]);
    content.secondaryText = YTKACELocalized(row[2 + self.style[row[0]].unsignedIntegerValue]);
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.contentConfiguration = content;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 0) return;
    NSArray<NSString *> *row = self.options[(NSUInteger)path.row];
    UIAlertController *choices = [UIAlertController alertControllerWithTitle:YTKACELocalized(row[1])
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextSubtitleStudio *weakSelf = self;
    for (NSUInteger index = 2; index < row.count; index++) {
        [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(row[index]) style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                YTNextSubtitleStudio *page = weakSelf;
                if (page == nil || [page.style[row[0]] isEqual:@(index - 2)]) return;
                NSMutableDictionary *next = [page.style mutableCopy];
                next[row[0]] = @(index - 2);
                [page saveSubtitleStyle:YTNextLocalSubtitleStyle(next)];
            }]];
    }
    [choices addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:choices animated:YES completion:nil];
}

@end

UIViewController *YTNextMakeSubtitleStudio(void) {
    return [[YTNextSubtitleStudio alloc] initWithStyle:UITableViewStyleInsetGrouped];
}

UIViewController *YTNextMakeProfileSubtitleStudio(NSDictionary *style, BOOL (^save)(NSDictionary *)) {
    YTNextSubtitleStudio *studio = [[YTNextSubtitleStudio alloc] initWithStyle:UITableViewStyleInsetGrouped];
    studio.style = YTNextLocalSubtitleStyle(style ?: YTKACEPreferenceObject(YTNextLocalSubtitleStyleKey));
    studio.saveProfileStyle = save;
    return studio;
}
