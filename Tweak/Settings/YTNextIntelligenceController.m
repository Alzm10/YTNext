#import "YTNextIntelligenceController.h"
#import "../Runtime/Localization.h"
#import "../UI/Notice.h"

static NSString *Timestamp(NSDictionary *cue) {
    NSUInteger seconds = (NSUInteger)[cue[@"start"] doubleValue];
    return [NSString stringWithFormat:@"%lu:%02lu", (unsigned long)(seconds / 60), (unsigned long)(seconds % 60)];
}

static NSString *FailureMessage(NSError *error) {
    switch (error.code) {
        case YTNextIntelligenceRateLimited: return @"The service is busy or rate limited. Wait before starting another request.";
        case YTNextIntelligenceBudgetReached: return @"The request limit for this app session has been reached.";
        case YTNextIntelligenceUnauthorized: return @"The API key is invalid or lacks Responses access.";
        case YTNextIntelligenceConsentRequired: return @"Review the excerpt and confirm before sending.";
        case YTNextIntelligenceTimeout: return @"The request timed out. It may have been billed.";
        case YTNextIntelligenceCancelled: return @"Request cancelled. It may have been billed if sent.";
        case YTNextIntelligenceInvalidResponse: return @"The model returned an incomplete result or invalid evidence.";
        case YTNextIntelligenceInvalidRequest: return @"Check the excerpt, question or API key.";
        default: return @"The model service is unavailable.";
    }
}

@interface YTNextIntelligencePreview : UIViewController
@property(nonatomic, copy) NSString *previewText;
@property(nonatomic, copy) dispatch_block_t confirm;
@end

@implementation YTNextIntelligencePreview
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"Request Preview");
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    UITextView *preview = [UITextView new];
    preview.translatesAutoresizingMaskIntoConstraints = NO;
    preview.editable = NO;
    preview.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    preview.adjustsFontForContentSizeCategory = YES;
    preview.text = self.previewText;
    preview.dataDetectorTypes = UIDataDetectorTypeNone;
    [self.view addSubview:preview];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [preview.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:12],
        [preview.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-12],
        [preview.topAnchor constraintEqualToAnchor:safe.topAnchor],
        [preview.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor],
    ]];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:YTKACELocalized(@"Continue")
        style:UIBarButtonItemStyleDone target:self action:@selector(continueRequest)];
}
- (void)continueRequest { if (self.confirm != nil) self.confirm(); }
@end

@interface YTNextIntelligenceController : UITableViewController
@property(nonatomic, copy) NSArray *cues;
@property(nonatomic) NSUInteger startIndex;
@property(nonatomic, strong, nullable) YTNextIntelligenceRequest *excerpt;
@property(nonatomic, strong) id<YTNextIntelligenceProvider> provider;
@property(nonatomic, copy) BOOL (^isCurrent)(void);
@property(nonatomic, copy) BOOL (^seek)(double);
@property(nonatomic, copy) void (^save)(NSString *, double);
@property(nonatomic, copy) void (^saveStudy)(NSArray *);
@property(nonatomic, strong, nullable) NSProgress *work;
@property(nonatomic, strong, nullable) YTNextIntelligenceRequest *request;
@property(nonatomic, strong, nullable) YTNextIntelligenceResponse *response;
@property(nonatomic, copy, nullable) NSString *status;
@end

@implementation YTNextIntelligenceController
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = YTKACELocalized(@"AI Intelligence");
    [self refreshExcerpt];
    [self updateRequestLimitMenu];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 56;
    [self.tableView registerClass:UITableViewCell.class forCellReuseIdentifier:@"intelligence"];
}

- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    if (self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) [self.work cancel];
}
- (void)dealloc { [_work cancel]; }

- (id<YTNextIntelligenceUsageBudget>)usageBudget {
    if (![self.provider conformsToProtocol:@protocol(YTNextIntelligenceUsageBudget)]) return nil;
    return (id<YTNextIntelligenceUsageBudget>)self.provider;
}

- (NSString *)remainingRequestsLabel {
    id<YTNextIntelligenceUsageBudget> budget = self.usageBudget;
    return [NSString localizedStringWithFormat:YTKACELocalized(@"Requests remaining this app session · %lu"),
        (unsigned long)budget.requestsRemaining];
}

- (void)updateRequestLimitMenu {
    id<YTNextIntelligenceUsageBudget> budget = self.usageBudget;
    if (budget == nil) return;
    __weak YTNextIntelligenceController *weakSelf = self;
    NSMutableArray<UIAction *> *choices = [NSMutableArray array];
    for (NSNumber *value in @[@1, @3, @6, @12]) {
        NSUInteger limit = value.unsignedIntegerValue;
        NSString *choice = [NSNumberFormatter localizedStringFromNumber:value numberStyle:NSNumberFormatterDecimalStyle];
        UIAction *action = [UIAction actionWithTitle:choice image:nil identifier:nil handler:^(__unused UIAction *selected) {
            YTNextIntelligenceController *controller = weakSelf;
            if (![controller.usageBudget setSessionRequestLimit:limit]) return;
            [controller updateRequestLimitMenu];
            [controller.tableView reloadData];
        }];
        action.state = budget.requestLimit == limit ? UIMenuElementStateOn : UIMenuElementStateOff;
        [choices addObject:action];
    }
    NSString *title = YTKACELocalized(@"Session Request Limit");
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"gauge"]
        menu:[UIMenu menuWithTitle:title children:choices]];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = title;
    self.navigationItem.rightBarButtonItem.accessibilityValue = [self remainingRequestsLabel];
}

- (void)refreshExcerpt {
    self.excerpt = [YTNextIntelligenceRequest requestWithCues:self.cues startIndex:self.startIndex
        operation:YTNextIntelligenceSummary detail:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    (void)tableView;
    return 2;
}
- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) return self.response.sections.count;
    return self.work != nil ? 2 : self.excerpt.hasMore ? 3 : 2;
}
- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    (void)tableView;
    return section == 0 ? YTKACELocalized(@"Transcript Excerpt") : YTKACELocalized(@"AI-Generated Result");
}
- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    (void)tableView;
    if (section == 1) return nil;
    if (self.status != nil) return self.status;
    NSString *hint = YTKACELocalized(@"Choose a task for this excerpt. The offline Study tools remain available in the transcript.");
    return self.usageBudget != nil ? [NSString stringWithFormat:@"%@\n%@", hint, [self remainingRequestsLabel]] : hint;
}
- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)path {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"intelligence" forIndexPath:path];
    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.textProperties.numberOfLines = 0;
    content.secondaryTextProperties.numberOfLines = 0;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    if (path.section == 1) {
        NSDictionary *entry = self.response.sections[(NSUInteger)path.row];
        content.text = entry[@"text"];
        NSMutableArray *times = [NSMutableArray array];
        for (NSDictionary *cue in entry[@"sourceCues"]) [times addObject:Timestamp(cue)];
        content.secondaryText = [times componentsJoinedByString:@" · "];
    } else if (path.row == 0) {
        YTNextIntelligenceRequest *excerpt = self.excerpt;
        NSString *format = YTKACELocalized(@"Caption lines %lu–%lu of %lu");
        content.text = [NSString localizedStringWithFormat:format, (unsigned long)self.startIndex + 1,
            (unsigned long)excerpt.nextIndex, (unsigned long)self.cues.count];
        content.secondaryText = self.provider.endpoint.absoluteString;
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
    } else if (path.row == 1) {
        content.text = YTKACELocalized(self.work == nil ? @"Choose an AI Task"
            : self.work.isCancelled ? @"Cancelling…" : @"Cancel Request");
        if (self.work.isCancelled) {
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
    } else {
        content.text = YTKACELocalized(@"Next Excerpt");
    }
    cell.contentConfiguration = content;
    return cell;
}
- (NSIndexPath *)tableView:(UITableView *)tableView willSelectRowAtIndexPath:(NSIndexPath *)path {
    (void)tableView;
    if (path.section == 0 && (path.row == 0 || (path.row == 1 && self.work.isCancelled))) return nil;
    return path;
}
- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)path {
    [tableView deselectRowAtIndexPath:path animated:YES];
    if (path.section == 1) {
        [self openResult:self.response.sections[(NSUInteger)path.row]];
    } else if (path.row == 1) {
        if (self.work != nil) {
            [self.work cancel];
            self.status = YTKACELocalized(@"Cancelling…");
            [self.tableView reloadData];
        } else [self chooseOperation];
    } else if (path.row == 2) {
        NSUInteger next = self.excerpt.nextIndex;
        if (next <= self.startIndex || next >= self.cues.count) return;
        self.startIndex = next;
        [self refreshExcerpt];
        self.status = nil;
        self.response = nil;
        [self.tableView reloadData];
    }
}

- (void)chooseOperation {
    UIAlertController *menu = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Choose an AI Task")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    __weak YTNextIntelligenceController *weakSelf = self;
    [self.provider.capabilities enumerateIndexesUsingBlock:^(NSUInteger index, __unused BOOL *stop) {
        YTNextIntelligenceOperation operation = (YTNextIntelligenceOperation)index;
        [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(YTNextIntelligenceOperationName(operation))
            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
                [weakSelf prepareOperation:operation];
            }]];
    }];
    [menu addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:menu animated:YES completion:nil];
}

- (void)prepareOperation:(YTNextIntelligenceOperation)operation {
    if (operation != YTNextIntelligenceQuestion && operation != YTNextIntelligenceTranslation) {
        [self showPreviewForOperation:operation detail:nil];
        return;
    }
    NSString *title = operation == YTNextIntelligenceQuestion ? @"Question about this excerpt" : @"Target language";
    UIAlertController *prompt = [UIAlertController alertControllerWithTitle:YTKACELocalized(title) message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    [prompt addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = YTKACELocalized(title);
        field.accessibilityLabel = field.placeholder;
    }];
    __weak UIAlertController *weakPrompt = prompt;
    __weak YTNextIntelligenceController *weakSelf = self;
    [prompt addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Review Request") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            [weakSelf showPreviewForOperation:operation detail:weakPrompt.textFields.firstObject.text];
        }]];
    [prompt addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:prompt animated:YES completion:nil];
}

- (void)showPreviewForOperation:(YTNextIntelligenceOperation)operation detail:(NSString *)detail {
    if (!self.isCurrent()) { YTKACEShowNotice(YTKACELocalized(@"The current video has changed.")); return; }
    id<YTNextIntelligenceUsageBudget> budget = self.usageBudget;
    if (budget != nil && budget.requestsRemaining == 0) {
        YTKACEShowNotice(YTKACELocalized(FailureMessage(YTNextIntelligenceError(YTNextIntelligenceBudgetReached))));
        return;
    }
    YTNextIntelligenceRequest *request = [YTNextIntelligenceRequest requestWithCues:self.cues startIndex:self.startIndex
        operation:operation detail:detail];
    if (request == nil) { YTKACEShowNotice(YTKACELocalized(@"Check the excerpt, question or API key.")); return; }
    YTNextIntelligencePreview *preview = [YTNextIntelligencePreview new];
    NSString *disclosure = YTKACELocalized(@"Only the excerpt and task below are sent, with fixed grounding instructions. OpenAI applies its data policy and may bill your API project.");
    NSString *usage = budget != nil ? [NSString localizedStringWithFormat:
        YTKACELocalized(@"%@. The app allows up to %lu output tokens per request."),
        [self remainingRequestsLabel], (unsigned long)budget.responseTokenLimit] : @"";
    preview.previewText = [NSString stringWithFormat:@"%@\n%@\n\n%@\n%@\n\n%@", self.provider.endpoint.absoluteString,
        self.provider.model, disclosure, usage, request.preview];
    __weak YTNextIntelligenceController *weakSelf = self;
    __weak YTNextIntelligencePreview *weakPreview = preview;
    preview.confirm = ^{ [weakSelf confirmRequest:request from:weakPreview]; };
    [self.navigationController pushViewController:preview animated:YES];
}

- (void)confirmRequest:(YTNextIntelligenceRequest *)request from:(UIViewController *)preview {
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Send to OpenAI")
        message:YTKACELocalized(@"Use your own restricted API key. It is used for this request and is never saved. Only send caption text you are authorized to share.")
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.secureTextEntry = YES;
        field.placeholder = YTKACELocalized(@"API key");
        field.accessibilityLabel = field.placeholder;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.spellCheckingType = UITextSpellCheckingTypeNo;
    }];
    __weak UIAlertController *weakAlert = alert;
    __weak YTNextIntelligenceController *weakSelf = self;
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Send Once") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            UITextField *field = weakAlert.textFields.firstObject;
            NSString *secret = [field.text copy] ?: @"";
            field.text = nil;
            [weakSelf startRequest:request secret:secret];
        }]];
    [alert addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel
        handler:^(__unused UIAlertAction *action) { weakAlert.textFields.firstObject.text = nil; }]];
    [preview presentViewController:alert animated:YES completion:nil];
}

- (void)startRequest:(YTNextIntelligenceRequest *)request secret:(NSString *)secret {
    if (self.work != nil) return;
    if (!self.isCurrent()) {
        YTKACEShowNotice(YTKACELocalized(@"The current video has changed."));
        return;
    }
    self.request = request;
    self.response = nil;
    self.status = YTKACELocalized(@"Generating with OpenAI…");
    YTNextTranscriptConsent *consent = [self.provider confirmRequest:request];
    __weak YTNextIntelligenceController *weakSelf = self;
    self.work = [self.provider runRequest:request consent:consent credential:secret
        completion:^(YTNextIntelligenceResponse *response, NSError *error) {
            YTNextIntelligenceController *page = weakSelf;
            if (page == nil || page.request != request) return;
            page.work = nil;
            if (!page.isCurrent()) {
                page.status = YTKACELocalized(@"The current video has changed.");
            } else if (error != nil) {
                page.status = YTKACELocalized(FailureMessage(error));
            } else {
                page.response = response;
                page.status = response.answerable ? YTKACELocalized(@"Check the quoted captions before relying on an AI result.")
                    : YTKACELocalized(@"This excerpt does not contain enough evidence.");
            }
            [page updateRequestLimitMenu];
            [page.tableView reloadData];
            if (page.viewIfLoaded.window != nil && page.navigationController.topViewController == page &&
                page.presentedViewController == nil && UIAccessibilityIsVoiceOverRunning()) {
                UIAccessibilityPostNotification(UIAccessibilityAnnouncementNotification, page.status);
            }
        }];
    [self updateRequestLimitMenu];
    [self.navigationController popViewControllerAnimated:YES];
    [self.tableView reloadData];
}

- (void)openResult:(NSDictionary *)entry {
    NSArray *sources = entry[@"sourceCues"];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:YTKACELocalized(@"Caption Evidence")
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    NSMutableArray *quotes = [NSMutableArray array];
    __weak YTNextIntelligenceController *weakSelf = self;
    for (NSDictionary *cue in sources) {
        NSString *time = Timestamp(cue);
        [quotes addObject:[NSString stringWithFormat:@"%@  %@", time, cue[@"text"]]];
        [sheet addAction:[UIAlertAction actionWithTitle:time style:UIAlertActionStyleDefault
            handler:^(__unused UIAlertAction *action) {
                YTNextIntelligenceController *page = weakSelf;
                if (page != nil && (!page.isCurrent() || !page.seek([cue[@"start"] doubleValue]))) {
                    YTKACEShowNotice(YTKACELocalized(@"Transcript timestamp is unavailable for the current video"));
                }
            }]];
    }
    sheet.message = [quotes componentsJoinedByString:@"\n\n"];
    [sheet addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save AI Result to Library")
        style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            YTNextIntelligenceController *page = weakSelf;
            NSDictionary *first = sources.firstObject;
            if (page == nil || !page.isCurrent() || first == nil) return;
            NSString *text = [NSString stringWithFormat:@"%@\n%@", YTKACELocalized(@"AI-Generated Result"), entry[@"text"]];
            NSMutableArray *rows = [NSMutableArray arrayWithObject:@{@"text": text, @"start": first[@"start"]}];
            [rows addObjectsFromArray:sources];
            page.saveStudy(rows);
        }]];
    [sheet addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Save AI Result as Note") style:UIAlertActionStyleDefault
        handler:^(__unused UIAlertAction *action) {
            YTNextIntelligenceController *page = weakSelf;
            if (page != nil && page.isCurrent() && sources.count > 0) {
                NSString *note = [NSString stringWithFormat:@"%@\n%@", YTKACELocalized(@"AI-Generated Result"), entry[@"text"]];
                page.save(note, [sources.firstObject[@"start"] doubleValue]);
            }
        }]];
    [sheet addAction:[UIAlertAction actionWithTitle:YTKACELocalized(@"Cancel") style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}
@end

UIViewController *YTNextMakeIntelligenceController(NSArray *cues, NSUInteger startIndex,
    id<YTNextIntelligenceProvider> provider, BOOL (^isCurrent)(void), BOOL (^seek)(double), void (^save)(NSString *, double),
    void (^saveStudy)(NSArray *)) {
    YTNextIntelligenceController *page = [[YTNextIntelligenceController alloc] initWithStyle:UITableViewStyleInsetGrouped];
    page.cues = cues;
    page.startIndex = startIndex;
    page.provider = provider;
    page.isCurrent = isCurrent;
    page.seek = seek;
    page.save = save;
    page.saveStudy = saveStudy;
    return page;
}
