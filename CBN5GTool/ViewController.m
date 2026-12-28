/*
 * iphone18promax5ga (Operator 5GA Helper / 运营商5GA助手)
 * Copyright (C) 2026 biglod <biglod@163.com>
 * Official Repository: https://github.com/biglod/iphone18promax5ga
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * This file is part of Operator 5GA Helper, distributed under the GNU General
 * Public License v3.0 or later (see LICENSE and NOTICE.txt in the repository).
 * Third-party components in Vendor/WQAccess remain under their respective authors'
 * copyrights (see NOTICE.txt).
 *
 * Redistribution or modification (including commercial/bundled distribution)
 * must preserve all copyright/license notices and provide Corresponding Source
 * per GPL-3.0 Sections 4-6. Misrepresenting origin or removing legal notices
 * terminates the license per Section 8 and may violate applicable law.
 */

#import "ViewController.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"

#pragma mark - 视觉基础常量

static UIColor *CBNBlue(void)      { return [UIColor colorWithRed:0.04 green:0.43 blue:0.95 alpha:1.0]; }
static UIColor *CBNBg(void)        { return [UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1.0]; }
static UIColor *CBNInk(void)       { return [UIColor colorWithRed:0.10 green:0.12 blue:0.16 alpha:1.0]; }
static UIColor *CBNSub(void)       { return [UIColor colorWithRed:0.44 green:0.47 blue:0.52 alpha:1.0]; }
static UIColor *CBNGreen(void)     { return [UIColor colorWithRed:0.10 green:0.62 blue:0.30 alpha:1.0]; }

static UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

static UIView *MKCard(UIStackView **outStack, CGFloat spacing, UIEdgeInsets insets) {
    UIView *card = [[UIView alloc] init];
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 18.0;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [UIColor colorWithWhite:0.89 alpha:1.0].CGColor;
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = spacing;
    st.alignment = UIStackViewAlignmentFill;
    st.layoutMargins = insets;
    st.layoutMarginsRelativeArrangement = YES;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.topAnchor],
        [st.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [st.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.trailingAnchor]
    ]];
    if (outStack) *outStack = st;
    return card;
}

static UIButton *MKBtn(NSString *title, UIColor *bg, UIColor *fg, CGFloat radius) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:fg forState:UIControlStateNormal];
    [b setTitleColor:[fg colorWithAlphaComponent:0.45] forState:UIControlStateHighlighted];
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    b.backgroundColor = bg;
    b.layer.cornerRadius = radius;
    b.translatesAutoresizingMaskIntoConstraints = NO;
    return b;
}

#pragma mark - 文本详情页（问题指南）

@interface TextDetailViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText;
@end

@implementation TextDetailViewController {
    NSString *_contentText;
}
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText {
    self = [super init];
    if (self) { self.title = title; _contentText = reportText ?: @""; }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];
    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.textContainerInset = UIEdgeInsetsMake(18, 16, 28, 16);
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    UIFont *titleF = [UIFont systemFontOfSize:18 weight:UIFontWeightBold];
    UIFont *headF  = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    UIFont *bodyF  = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
    for (NSString *line in [_contentText componentsSeparatedByString:@"\n"]) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineSpacing = 4;
        if ([line hasPrefix:@"# "]) {
            ps.paragraphSpacingBefore = 6; ps.paragraphSpacing = 10;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line substringFromIndex:2] attributes:@{NSFontAttributeName: titleF, NSForegroundColorAttributeName: CBNBlue(), NSParagraphStyleAttributeName: ps}]];
        } else if ([line hasPrefix:@"## "]) {
            ps.paragraphSpacingBefore = 14; ps.paragraphSpacing = 6;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line substringFromIndex:3] attributes:@{NSFontAttributeName: headF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        } else {
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line stringByAppendingString:@"\n"] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: [UIColor colorWithRed:0.22 green:0.24 blue:0.29 alpha:1], NSParagraphStyleAttributeName: ps}]];
        }
    }
    tv.attributedText = attr;
}
- (void)onShare {
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[_contentText ?: @""] applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}
@end

#pragma mark - 日志页（支持电脑数据线拉取说明与明文体检）

@interface LogsViewController : UIViewController
@end
@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    NSString *_lastShownText;
    BOOL _busyDiag;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = CBNBg();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShareCurrentLog)];
    _sources = @[
        @{@"title": @"执行日志（engine_log.txt，电脑拉取主文件）", @"file": @"engine_log.txt"},
        @{@"title": @"深度体检（deep_diag_latest.txt）", @"file": @"deep_diag_latest.txt"},
        @{@"title": @"本次启动轨迹（boot_trace.log）", @"file": @"boot_trace.log"},
        @{@"title": @"上次启动轨迹（boot_trace_prev.log）", @"file": @"boot_trace_prev.log"},
        @{@"title": @"异常记录（exception_last.txt）", @"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = CBNBg();
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"执行", @"体检", @"本次", @"上次", @"异常"]];
    _seg.selectedSegmentIndex = 0;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *usbTip = MKLabel(@"点右上角分享可导出 .txt；连接电脑并保持前台也可通过数据线读取。", 12, UIFontWeightRegular, CBNSub());
    _metaLabel = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    _metaLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bRefresh = MKBtn(@"刷新", [UIColor whiteColor], CBNBlue(), 10);
    bRefresh.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    bRefresh.translatesAutoresizingMaskIntoConstraints = NO;
    [bRefresh.heightAnchor constraintEqualToConstant:36].active = YES;
    [bRefresh addTarget:self action:@selector(onRefreshBtn:) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCopy = MKBtn(@"复制", [UIColor whiteColor], CBNBlue(), 10);
    bCopy.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    bCopy.translatesAutoresizingMaskIntoConstraints = NO;
    [bCopy.heightAnchor constraintEqualToConstant:36].active = YES;
    [bCopy addTarget:self action:@selector(onCopy) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bDiag = MKBtn(@"体检", [UIColor whiteColor], CBNBlue(), 10);
    bDiag.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    bDiag.translatesAutoresizingMaskIntoConstraints = NO;
    [bDiag.heightAnchor constraintEqualToConstant:36].active = YES;
    [bDiag addTarget:self action:@selector(onRunDeepDiag) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCheck = MKBtn(@"自检", [UIColor whiteColor], CBNBlue(), 10);
    bCheck.titleLabel.font = [UIFont systemFontOfSize:13.5 weight:UIFontWeightSemibold];
    bCheck.translatesAutoresizingMaskIntoConstraints = NO;
    [bCheck.heightAnchor constraintEqualToConstant:36].active = YES;
    [bCheck addTarget:self action:@selector(onVerifyAssets) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[bRefresh, bCopy, bDiag, bCheck]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.distribution = UIStackViewDistributionFillEqually;
    row.spacing = 10;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[ _seg, usbTip, _metaLabel, row ]) [topWrap addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [topWrap.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [topWrap.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [topWrap.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [_seg.topAnchor constraintEqualToAnchor:topWrap.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [usbTip.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:10],
        [usbTip.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [usbTip.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [_metaLabel.topAnchor constraintEqualToAnchor:usbTip.bottomAnchor constant:8],
        [_metaLabel.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.topAnchor constraintEqualToAnchor:_metaLabel.bottomAnchor constant:8],
        [row.leadingAnchor constraintEqualToAnchor:topWrap.leadingAnchor constant:16],
        [row.trailingAnchor constraintEqualToAnchor:topWrap.trailingAnchor constant:-16],
        [row.bottomAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:-10]
    ]];

    UIView *logCard = [[UIView alloc] init];
    logCard.backgroundColor = [UIColor colorWithRed:0.11 green:0.12 blue:0.15 alpha:1];
    logCard.layer.cornerRadius = 12;
    logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logCard];

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.textColor = [UIColor colorWithRed:0.86 green:0.92 blue:0.88 alpha:1];
    _tv.font = [UIFont fontWithName:@"Menlo" size:11.5] ?: [UIFont systemFontOfSize:11.5];
    _tv.textContainerInset = UIEdgeInsetsMake(10, 8, 10, 8);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard addSubview:_tv];

    [NSLayoutConstraint activateConstraints:@[
        [logCard.topAnchor constraintEqualToAnchor:topWrap.bottomAnchor constant:4],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-8],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:12],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-12],
        [_tv.topAnchor constraintEqualToAnchor:logCard.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.trailingAnchor]
    ]];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadCurrentLog];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:1.5 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLog];
    }];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate]; _timer = nil;
}
- (void)dealloc { [_timer invalidate]; }
- (void)onSegChanged { _lastShownText = nil; [self reloadCurrentLog]; }
- (void)onRefreshBtn:(id)sender { [self reloadCurrentLog]; }
- (void)reloadCurrentLog {
    NSDictionary *src = _sources[_seg.selectedSegmentIndex];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
    NSString *txt = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil] ?: @"（暂无内容，执行一次操作或点「生成体检」后这里会有记录）";
    if (![txt isEqualToString:_lastShownText]) {
        BOOL bottom = (_tv.contentOffset.y + _tv.bounds.size.height >= _tv.contentSize.height - 80) || _lastShownText == nil;
        _lastShownText = txt;
        _tv.text = txt;
        if (bottom && _tv.contentSize.height > _tv.bounds.size.height) {
            [_tv setContentOffset:CGPointMake(0, _tv.contentSize.height - _tv.bounds.size.height) animated:NO];
        }
    }
    unsigned long long sz = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil].fileSize;
    _metaLabel.text = [NSString stringWithFormat:@"%@ · %llu KB", src[@"title"], sz / 1024];
}
- (void)onCopy {
    [UIPasteboard generalPasteboard].string = _tv.text ?: @"";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:@"日志已复制到剪贴板，可直接粘贴发送。" preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}
- (void)onShareCurrentLog {
    NSDictionary *src = _sources[_seg.selectedSegmentIndex];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
    NSArray *items = [NSFileManager.defaultManager fileExistsAtPath:path]
        ? @[[NSURL fileURLWithPath:path]]
        : @[_tv.text ?: @""];
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}
- (void)onRunDeepDiag {
    if (_busyDiag) return;
    _busyDiag = YES;
    _metaLabel.text = @"正在后台生成明文体检报告…";
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @try { [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES]; } @catch (__unused NSException *ex) {}
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_seg.selectedSegmentIndex = 1;
            s->_lastShownText = nil;
            [s reloadCurrentLog];
        });
    });
}
- (void)onVerifyAssets {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            BOOL ok = [res[@"ok"] boolValue];
            UIAlertController *a = [UIAlertController alertControllerWithTitle:(ok ? @"安装包完整" : @"安装包异常")
                                                                      message:(res[@"summary"] ?: @"无检测结果")
                                                               preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
            [s presentViewController:a animated:YES completion:nil];
        });
    });
}
@end

#pragma mark - 安全备份管理页

@interface BackupManagerViewController : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, copy, nullable) void (^onBackupsChanged)(void);
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
}

- (instancetype)init {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"安全备份与恢复";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    _eng = [StandaloneEngine sharedEngine];
    _manualBackups = @[];
    _autoBackups = @[];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 68;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithTitle:@"新建" style:UIBarButtonItemStyleDone target:self action:@selector(onCreateBackupTapped)];
    self.navigationItem.rightBarButtonItem = addBtn;

    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.hidesWhenStopped = YES;
    [self reloadBackups];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadBackups];
}

- (void)reloadBackups {
    NSArray<NSDictionary *> *all = [_eng listAllBackups] ?: @[];
    NSMutableArray *manual = [NSMutableArray array];
    NSMutableArray *autos = [NSMutableArray array];
    for (NSDictionary *bk in all) {
        if ([bk[@"kind"] isEqualToString:@"manual"]) [manual addObject:bk];
        else [autos addObject:bk];
    }
    _manualBackups = manual;
    _autoBackups = autos;
    [self.tableView reloadData];
    if (self.onBackupsChanged) self.onBackupsChanged();
}

- (void)setBusyState:(BOOL)busy title:(NSString *)title {
    _busy = busy;
    self.navigationItem.rightBarButtonItem.enabled = !busy;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
    } else {
        self.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
    }
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)ensureAccessForBackupOp {
    @try {
        if ([_eng ensureSystemAccess]) return YES;
        [_eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}
    for (int i = 0; i < 6; i++) {
        usleep(1500000);
        @try {
            if ([_eng ensureSystemAccess]) return YES;
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

- (NSString *)formatBytes:(unsigned long long)bytes {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
}

- (void)onCreateBackupTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"创建安全备份"
                                                              message:@"将完整保存双卡全部软链、Overlay 所有配置及四家 PRI/签名素材，并自动做 SHA-256 校验。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"备份备注（例如：重刷前正常5GA状态）";
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        NSString *note = a.textFields.firstObject.text ?: @"";
        [ws runCreateBackupWithNote:note];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runCreateBackupWithNote:(NSString *)note {
    [self setBusyState:YES title:@"正在备份…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessForBackupOp];
        NSDictionary *created = nil;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"暂时未获取系统目录读取权限，请保持屏幕常亮后重试。"}];
        } else {
            @try { created = [engRef createManualBackupWithNote:note error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"备份异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (created) {
                [s showSimpleAlert:@"安全备份成功 ✅"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在 Documents/SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:@"备份未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onImportBackupTapped {
    if (_busy) return;
    @try {
        UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initWithDocumentTypes:@[@"public.json", @"public.data"] inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        [self presentViewController:picker animated:YES completion:nil];
    } @catch (NSException *ex) {
        [self showSimpleAlert:@"无法打开文件选择器" msg:(ex.reason ?: @"请在「文件」App 或爱思/数据线中管理 .cbnbackup.json。")];
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    [self setBusyState:YES title:@"正在导入…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        NSError *err = nil;
        NSDictionary *imp = nil;
        @try { imp = [engRef importBackupFromURL:url error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导入异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (imp) {
                [s showSimpleAlert:@"导入成功 ✅"
                               msg:[NSString stringWithFormat:@"已校验并导入：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个",
                                    imp[@"title"] ?: @"", imp[@"linkCount"] ?: @0, imp[@"overlayCount"] ?: @0, imp[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:@"导入未完成" msg:(err.localizedDescription ?: @"文件格式或校验未通过。")];
            }
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"快捷操作";
    if (section == 1) return [NSString stringWithFormat:@"手动安全备份（%lu）", (unsigned long)_manualBackups.count];
    return [NSString stringWithFormat:@"自动快照与原始基线（%lu）", (unsigned long)_autoBackups.count];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    if (section == 2) return @"每次恢复或兜底前自动保存安全点；原始基线受保护不可删除，兼容旧版手动备份。";
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 4;
    if (section == 1) return MAX((NSInteger)1, (NSInteger)_manualBackups.count);
    return MAX((NSInteger)1, (NSInteger)_autoBackups.count);
}

- (NSDictionary *)backupForIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1 && _manualBackups.count > 0) return _manualBackups[indexPath.row];
    if (indexPath.section == 2 && _autoBackups.count > 0) return _autoBackups[indexPath.row];
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ActionCell"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ActionCell"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        cell.textLabel.textColor = CBNBlue();
        cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
        cell.detailTextLabel.textColor = CBNSub();
        cell.detailTextLabel.numberOfLines = 0;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"立即创建安全备份";
            cell.detailTextLabel.text = @"保存双卡软链、全部 Overlay 与四家 PRI（SHA-256 校验）";
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"导入外部备份";
            cell.detailTextLabel.text = @"导入 .cbnbackup.json 备份包";
        } else if (indexPath.row == 2) {
            cell.textLabel.text = @"官方纯净底稿（兜底）";
            cell.detailTextLabel.text = @"常规还原或强力重置（不依赖旧备份）";
        } else {
            cell.textLabel.text = @"清理旧自动快照";
            cell.detailTextLabel.text = @"保留原始基线、全部手动备份与最近 3 份自动快照";
        }
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"BackupCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"BackupCell"];
    if (!bk) {
        cell.textLabel.text = (indexPath.section == 1) ? @"暂无手动安全备份" : @"暂无自动快照或原始基线";
        cell.textLabel.textColor = CBNSub();
        cell.textLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightRegular];
        cell.detailTextLabel.text = @"";
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *badge = @"";
    if ([kind isEqualToString:@"baseline"]) badge = @"[基线] ";
    else if ([kind isEqualToString:@"pre_restore"]) badge = @"[恢复前] ";
    else if ([kind isEqualToString:@"auto"]) badge = @"[自动] ";
    cell.textLabel.text = [badge stringByAppendingString:(bk[@"title"] ?: bk[@"id"] ?: @"备份")];
    cell.textLabel.textColor = CBNInk();
    cell.textLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];

    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    NSMutableString *detail = [NSMutableString stringWithFormat:@"%@ · %@\n软链 %@ · Overlay %@ · 素材 %@",
        bk[@"createdAt"] ?: @"", szStr, bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    NSString *appVer = [bk[@"appVersion"] isKindOfClass:[NSString class]] ? bk[@"appVersion"] : @"";
    if (appVer.length) [detail appendFormat:@" · v%@", appVer];
    if ([bk[@"isLegacyBaseline"] boolValue]) [detail appendString:@" · 旧版基线(可能已被旧版改动)"];
    if (![bk[@"hasDirMeta"] boolValue]) [detail appendString:@" · 旧版兼容"];
    if (![bk[@"canDelete"] boolValue]) [detail appendString:@" · 受保护"];
    cell.detailTextLabel.text = detail;
    cell.detailTextLabel.textColor = CBNSub();
    cell.detailTextLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];
    cell.detailTextLabel.numberOfLines = 0;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_busy) return;
    if (indexPath.section == 0) {
        UITableViewCell *anchor = [tableView cellForRowAtIndexPath:indexPath];
        if (indexPath.row == 0) [self onCreateBackupTapped];
        else if (indexPath.row == 1) [self onImportBackupTapped];
        else if (indexPath.row == 2) [self onOfficialFallbackTapped:anchor];
        else [self onCleanupAutoBackupsTapped];
        return;
    }
    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) return;
    NSString *path = bk[@"path"];
    NSString *title = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];

    NSString *msg = [NSString stringWithFormat:@"目录：%@\n时间：%@\n大小：%@\n软链 %@ · Overlay %@ · 素材 %@",
        bk[@"id"] ?: @"", bk[@"createdAt"] ?: @"", [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]],
        bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    [sheet addAction:[UIAlertAction actionWithTitle:@"完整性校验" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runVerifyBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从该备份恢复" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmRestoreBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出备份文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runExportBackupAtPath:path anchorView:cell];
    }]];
    if ([bk[@"canDelete"] boolValue]) {
        [sheet addAction:[UIAlertAction actionWithTitle:@"删除此备份" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            [ws confirmDeleteBackupAtPath:path title:title];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = cell ?: self.view;
    sheet.popoverPresentationController.sourceRect = cell ? cell.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)runVerifyBackupAtPath:(NSString *)path title:(NSString *)title {
    [self setBusyState:YES title:@"校验中…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *ver = [sBg->_eng verifyBackupAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s showSimpleAlert:title msg:(ver[@"summary"] ?: @"无校验结果")];
        });
    });
}

- (void)confirmRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"从「%@」完整恢复？", title]
                                                              message:@"恢复前会自动校验 SHA-256，并先保存当前状态为 pre_restore_* 安全点（选错也能随时还原）。\n\n恢复完成后需【手动关机再开机】生效。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认恢复" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runRestoreBackupAtPath:path title:title];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runRestoreBackupAtPath:(NSString *)path title:(NSString *)title {
    [self setBusyState:YES title:@"正在恢复…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessForBackupOp];
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try { ok = [engRef restoreFromBackupPath:path error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"恢复异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (ok) {
                [s showSimpleAlert:@"恢复完成 ✅"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:@"恢复未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path anchorView:(UIView *)anchor {
    [self setBusyState:YES title:@"打包导出…"];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        NSURL *outURL = nil;
        @try { outURL = [sBg->_eng exportBackupAtPath:path error:&err]; }
        @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"导出异常"}]; }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            if (outURL) {
                UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[outURL] applicationActivities:nil];
                av.popoverPresentationController.sourceView = anchor ?: s.view;
                av.popoverPresentationController.sourceRect = anchor ? anchor.bounds : s.view.bounds;
                [s presentViewController:av animated:YES completion:nil];
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    if (_busy) return;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"官方纯净底稿（兜底）"
                                                                  message:@"旧版基线被 1.3.4～1.3.9 或其他工具污染时使用。不依赖历史备份，写回官方 74.0.2 原生参数。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    for (NSString *sl in @[@"1", @"2"]) {
        NSString *ct = [_eng normalizeCarrierType:nil forSlot:sl];
        if (![@[@"cbn", @"cmcc", @"unicom", @"telecom"] containsObject:ct]) continue;
        NSString *cTitle = [_eng carrierTitleForType:ct];
        NSString *itemTitle = [NSString stringWithFormat:@"卡 %@ · %@", sl, cTitle];
        [sheet addAction:[UIAlertAction actionWithTitle:itemTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:sl title:itemTitle anchorView:anchor];
        }]];
    }
    NSArray *manualItems = @[
        @[@"中国移动（全部匹配）", @"cmcc"],
        @[@"中国联通（全部匹配）", @"unicom"],
        @[@"中国电信（全部匹配）", @"telecom"],
        @[@"中国广电（全部匹配）", @"cbn"]
    ];
    for (NSArray *pair in manualItems) {
        NSString *label = pair[0], *ct = pair[1];
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:nil title:label anchorView:anchor];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor ?: self.view;
    sheet.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)chooseFallbackModeForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title anchorView:(UIView *)anchor {
    UIAlertController *mode = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"选择重置方式 · %@", title]
                                                                 message:@"建议先用「常规还原」；仅在重启后仍无效时再用「强力重置」。"
                                                          preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    [mode addAction:[UIAlertAction actionWithTitle:@"常规还原（推荐，保留卡贴软链）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:NO];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"强力重置（清除自建目录与死软链）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws confirmOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:YES];
    }]];
    [mode addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    mode.popoverPresentationController.sourceView = anchor ?: self.view;
    mode.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:mode animated:YES completion:nil];
}

- (void)confirmOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    NSString *head = deep ? [NSString stringWithFormat:@"强力重置「%@」？", title] : [NSString stringWithFormat:@"常规还原「%@」？", title];
    NSString *msg = deep
        ? @"执行前会自动保存安全点。将先写回官方 74.0.2 参数、解锁目录，再清除本工具自建的 PRI 目录与失效/自建 prefs 软链。\n\n美版有锁卡贴机慎用（若卡贴失效需进卡贴菜单重刷）。完成后需【手动关机再开机】。"
        : @"执行前会自动保存安全点（可随时反悔）。还原后将写回官方 74.0.2 参数、归位被误指到自建目录的软链并解锁目录（保留卡贴原有其它软链）。\n\n完成后需【手动关机再开机】生效。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:head message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:(deep ? @"确认强力重置" : @"确认还原") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:deep];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    [self setBusyState:YES title:(deep ? @"强力重置中…" : @"官方兜底恢复中…")];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessForBackupOp];
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try {
                ok = deep
                    ? [engRef deepResetCarrierForType:cType slot:slot error:&err]
                    : [engRef restoreOfficialCleanFallbackForCarrierType:cType slot:slot error:&err];
            } @catch (NSException *ex) {
                err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"兜底恢复异常"}];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil];
            [s reloadBackups];
            if (ok) {
                NSString *okTitle = deep ? @"强力重置完成 ✅" : @"官方兜底恢复完成 ✅";
                NSString *okMsg = deep
                    ? [NSString stringWithFormat:@"已完成「%@」强力重置并保存安全点。\n\n请【手动关机再开机】，让系统重建配置后再决定是否重开 5G/5GA。", title]
                    : [NSString stringWithFormat:@"已将「%@」还原为官方 74.0.2 原生参数并解锁目录（已保存安全点）。\n\n请【手动关机再开机】生效；如需重开 5G/5GA，重启后再点「开启 5G/5GA」。", title];
                [s showSimpleAlert:okTitle msg:okMsg];
            } else {
                [s showSimpleAlert:(deep ? @"强力重置未完成" : @"官方兜底恢复未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onCleanupAutoBackupsTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"清理旧自动快照？"
                                                              message:@"将删除较早的自动快照（install_* / pre_restore_*），始终保留原始基线、全部手动备份和最近 3 份自动快照。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即清理" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s0 = ws;
        if (!s0) return;
        [s0 setBusyState:YES title:@"清理中…"];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BackupManagerViewController *sBg = ws;
            if (!sBg) return;
            NSError *err = nil;
            NSDictionary *res = [sBg->_eng cleanupOldAutoBackupsKeepRecent:3 error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                BackupManagerViewController *s = ws;
                if (!s) return;
                [s setBusyState:NO title:nil];
                [s reloadBackups];
                if ([res[@"ok"] boolValue]) {
                    NSUInteger rm = [res[@"removed"] unsignedIntegerValue];
                    unsigned long long freed = [res[@"freedBytes"] unsignedLongLongValue];
                    NSString *msg = (rm == 0)
                        ? @"当前自动快照不超过 3 份，无需清理。"
                        : [NSString stringWithFormat:@"已清理 %lu 份旧自动快照，释放 %@。", (unsigned long)rm, [s formatBytes:freed]];
                    [s showSimpleAlert:@"清理完成" msg:msg];
                } else {
                    [s showSimpleAlert:@"清理未完成" msg:(err.localizedDescription ?: @"请稍后重试")];
                }
            });
        });
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)confirmDeleteBackupAtPath:(NSString *)path title:(NSString *)title {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"删除此备份？"
                                                              message:[NSString stringWithFormat:@"删除「%@」后不可撤销（不影响手机当前已生效的配置）。", title]
                                                       preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"删除" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        BackupManagerViewController *s = ws;
        if (!s) return;
        NSError *err = nil;
        BOOL ok = [s->_eng deleteBackupAtPath:path error:&err];
        [s reloadBackups];
        if (!ok) [s showSimpleAlert:@"删除失败" msg:(err.localizedDescription ?: @"未知错误")];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@end
@implementation SimCardBox
@end

#pragma mark - 主界面

@interface ViewController ()
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    UIScrollView *_scrollView;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    NSString *_manualType1;   // nil = 自动识别
    NSString *_manualType2;
    BOOL _isBusy;
    NSString *_activeSlot;
    BOOL _refreshInFlight;
    BOOL _autoWarmTried;
    BOOL _lastGrantOK;
    BOOL _assetCheckDone;
    NSTimer *_statusTimer;
    UILabel *_backupSubLabel;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v1.4.3 (build 17) UI viewDidLoad enter");
    self.title = @"5GA 助手";
    self.view.backgroundColor = CBNBg();
    self.view.overrideUserInterfaceStyle = UIUserInterfaceStyleLight;
    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationController.navigationBar.tintColor = CBNBlue();

    eng = [StandaloneEngine sharedEngine];
    [eng startUsbPolling];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone) name:@"CBN5GSAUsbTaskDone" object:nil];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"日志" style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];

    [self buildSimpleUI];

    __weak typeof(self) ws = self;
    [eng setLogHandler:^(NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || !s->_isBusy) return;
            SimCardBox *b = [s boxForSlot:s->_activeSlot];
            if (b) b.progressLabel.text = msg.length > 46 ? [[msg substringToIndex:46] stringByAppendingString:@"…"] : msg;
        });
    }];

    // 启动后台自动做一次轻量授权读取真实状态 + 单次内置素材完整性自检
    dispatch_async(workQueue, ^{
        [self refreshBothSlotsReadOnly];
        if (!self->_assetCheckDone) {
            self->_assetCheckDone = YES;
            NSDictionary *assetRes = [self->eng verifyBundledAssets];
            if (![assetRes[@"ok"] boolValue]) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *s = ws;
                    if (!s) return;
                    [s showAlert:@"检测到安装包异常" msg:(assetRes[@"summary"] ?: @"请从官方 GitHub Release 重新下载自签。")];
                });
            }
        }
    });
    [self startStatusTimer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refreshBackupCardSummary];
    [self startStatusTimer];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_statusTimer invalidate];
    _statusTimer = nil;
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s->_refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [s refreshBothSlotsReadOnly]; });
    }];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || _refreshInFlight) return;
    NSString *tapSlot = (gr.view.tag == 11) ? @"2" : @"1";
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"… 正在获取权限并读取真实状态…";
    b.statusLabel.textColor = CBNBlue();
    _lastGrantOK = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s ensureAccessAutoForSlot:tapSlot]; } @catch (__unused NSException *e) {}
        s->_lastGrantOK = okA;
        [s refreshBothSlotsReadOnly];
    });
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onUsbTaskDone {
    if (_isBusy) return;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)buildSimpleUI {
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];
    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];

    _rootStack = [[UIStackView alloc] init];
    _rootStack.axis = UILayoutConstraintAxisVertical;
    _rootStack.spacing = 14;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:14],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-24],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    // 安全备份与恢复（整卡可点击）
    UIView *backupCard = [[UIView alloc] init];
    backupCard.backgroundColor = [UIColor whiteColor];
    backupCard.layer.cornerRadius = 18.0;
    backupCard.layer.borderWidth = 0.5;
    backupCard.layer.borderColor = [UIColor colorWithWhite:0.89 alpha:1].CGColor;
    backupCard.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *bkTitle = MKLabel(@"安全备份与恢复", 17, UIFontWeightSemibold, CBNInk());
    bkTitle.userInteractionEnabled = NO;
    UILabel *bkArrow = MKLabel(@"›", 26, UIFontWeightRegular, CBNSub());
    bkArrow.userInteractionEnabled = NO;
    _backupSubLabel = MKLabel(@"手动备份 / 校验 / 导入导出 / 整机恢复", 12, UIFontWeightRegular, CBNSub());
    _backupSubLabel.userInteractionEnabled = NO;

    [backupCard addSubview:bkTitle];
    [backupCard addSubview:bkArrow];
    [backupCard addSubview:_backupSubLabel];
    [NSLayoutConstraint activateConstraints:@[
        [bkTitle.topAnchor constraintEqualToAnchor:backupCard.topAnchor constant:14],
        [bkTitle.leadingAnchor constraintEqualToAnchor:backupCard.leadingAnchor constant:18],
        [bkTitle.trailingAnchor constraintLessThanOrEqualToAnchor:bkArrow.leadingAnchor constant:-8],
        [bkArrow.centerYAnchor constraintEqualToAnchor:backupCard.centerYAnchor],
        [bkArrow.trailingAnchor constraintEqualToAnchor:backupCard.trailingAnchor constant:-18],
        [_backupSubLabel.topAnchor constraintEqualToAnchor:bkTitle.bottomAnchor constant:4],
        [_backupSubLabel.leadingAnchor constraintEqualToAnchor:bkTitle.leadingAnchor],
        [_backupSubLabel.trailingAnchor constraintLessThanOrEqualToAnchor:bkArrow.leadingAnchor],
        [_backupSubLabel.bottomAnchor constraintEqualToAnchor:backupCard.bottomAnchor constant:-14],
        [backupCard.heightAnchor constraintGreaterThanOrEqualToConstant:72]
    ]];
    backupCard.userInteractionEnabled = YES;
    [backupCard addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onOpenBackups)]];
    backupCard.accessibilityTraits = UIAccessibilityTraitButton;
    [_rootStack addArrangedSubview:backupCard];
    [self refreshBackupCardSummary];

    // 问题指南（独立醒目入口卡）
    UIView *guideCard = [[UIView alloc] init];
    guideCard.backgroundColor = [UIColor whiteColor];
    guideCard.layer.cornerRadius = 18.0;
    guideCard.layer.borderWidth = 0.5;
    guideCard.layer.borderColor = [UIColor colorWithWhite:0.89 alpha:1].CGColor;
    guideCard.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *guideTitle = MKLabel(@"问题指南", 17, UIFontWeightSemibold, CBNInk());
    guideTitle.userInteractionEnabled = NO;

    UILabel *gArrow = MKLabel(@"›", 26, UIFontWeightRegular, CBNSub());
    gArrow.userInteractionEnabled = NO;
    UILabel *gSub = MKLabel(@"掉 4G / 无 5GA / 无服务 / 通话排查 / 日志", 12, UIFontWeightRegular, CBNSub());
    gSub.userInteractionEnabled = NO;

    [guideCard addSubview:guideTitle];
    [guideCard addSubview:gArrow];
    [guideCard addSubview:gSub];
    [NSLayoutConstraint activateConstraints:@[
        [guideTitle.topAnchor constraintEqualToAnchor:guideCard.topAnchor constant:14],
        [guideTitle.leadingAnchor constraintEqualToAnchor:guideCard.leadingAnchor constant:18],
        [guideTitle.trailingAnchor constraintLessThanOrEqualToAnchor:gArrow.leadingAnchor constant:-8],
        [gArrow.centerYAnchor constraintEqualToAnchor:guideCard.centerYAnchor],
        [gArrow.trailingAnchor constraintEqualToAnchor:guideCard.trailingAnchor constant:-18],
        [gSub.topAnchor constraintEqualToAnchor:guideTitle.bottomAnchor constant:4],
        [gSub.leadingAnchor constraintEqualToAnchor:guideTitle.leadingAnchor],
        [gSub.trailingAnchor constraintLessThanOrEqualToAnchor:gArrow.leadingAnchor],
        [gSub.bottomAnchor constraintEqualToAnchor:guideCard.bottomAnchor constant:-14],
        [guideCard.heightAnchor constraintGreaterThanOrEqualToConstant:72]
    ]];
    guideCard.userInteractionEnabled = YES;
    [guideCard addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onOpenGuide)]];
    guideCard.accessibilityTraits = UIAccessibilityTraitButton;
    guideCard.accessibilityHint = @"点击查看常见问题与电话排查方法";
    [_rootStack addArrangedSubview:guideCard];

    UIButton *bLogs = MKBtn(@"运行日志 / 体检", [UIColor whiteColor], CBNSub(), 14);
    bLogs.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightMedium];
    bLogs.layer.borderWidth = 0.5;
    bLogs.layer.borderColor = [UIColor colorWithWhite:0.88 alpha:1].CGColor;
    [bLogs.heightAnchor constraintEqualToConstant:44].active = YES;
    [bLogs addTarget:self action:@selector(onOpenLogs) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLogs];

    UILabel *ver = MKLabel(@"v1.4.3 (build 17) · 动态版本兼容 · 兜底与强力重置\n开源免费 (GPL-3.0) · 作者 biglod · github.com/biglod/iphone18promax5ga", 12, UIFontWeightRegular, [UIColor colorWithWhite:0.55 alpha:1]);
    ver.textAlignment = NSTextAlignmentCenter;
    [_rootStack addArrangedSubview:ver];

    UIButton *bLic = [UIButton buttonWithType:UIButtonTypeSystem];
    [bLic setTitle:@"开源协议与版权声明" forState:UIControlStateNormal];
    [bLic setTitleColor:CBNBlue() forState:UIControlStateNormal];
    bLic.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
    bLic.translatesAutoresizingMaskIntoConstraints = NO;
    [bLic.heightAnchor constraintEqualToConstant:28].active = YES;
    [bLic addTarget:self action:@selector(onOpenLicense) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLic];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 10, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：卡 X 标签 + 运营商名 + 更改
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UILabel *slotBadge = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 14, UIFontWeightSemibold, CBNBlue());
    slotBadge.backgroundColor = [UIColor colorWithRed:0.91 green:0.95 blue:1.0 alpha:1];
    slotBadge.textAlignment = NSTextAlignmentCenter;
    slotBadge.layer.cornerRadius = 7;
    slotBadge.clipsToBounds = YES;
    slotBadge.translatesAutoresizingMaskIntoConstraints = NO;
    [slotBadge.widthAnchor constraintEqualToConstant:46].active = YES;
    [slotBadge.heightAnchor constraintEqualToConstant:26].active = YES;

    UILabel *titleL = MKLabel(@"识别中…", 20, UIFontWeightBold, CBNInk());
    box.titleLabel = titleL;

    UIButton *chg = [UIButton buttonWithType:UIButtonTypeSystem];
    [chg setTitle:@"更改" forState:UIControlStateNormal];
    chg.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightMedium];
    [chg setTitleColor:CBNSub() forState:UIControlStateNormal];
    chg.contentEdgeInsets = UIEdgeInsetsMake(6, 12, 6, 4);
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    [chg addTarget:self action:@selector(onChangeCarrier:) forControlEvents:UIControlEventTouchUpInside];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    box.changeBtn = chg;

    for (UIView *v in @[slotBadge, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotBadge.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotBadge.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotBadge.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-8]
    ]];
    [st addArrangedSubview:headRow];

    UILabel *stL = MKLabel(@"配置状态：查询中…", 15, UIFontWeightSemibold, CBNSub());
    stL.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stL.userInteractionEnabled = YES;
    [stL addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    box.statusLabel = stL;
    [st addArrangedSubview:stL];

    UILabel *subL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    box.subStatusLabel = subL;
    [st addArrangedSubview:subL];

    // 按钮行：开启 5G/5GA + 恢复配置
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKBtn(@"开启 5G/5GA", CBNBlue(), [UIColor whiteColor], 12);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKBtn(@"恢复配置", [UIColor colorWithRed:0.94 green:0.95 blue:0.97 alpha:1], CBNInk(), 12);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏，操作时显示）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor colorWithRed:0.90 green:0.92 blue:0.95 alpha:1];
    pv.translatesAutoresizingMaskIntoConstraints = NO;
    UILabel *pL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    [pBox addSubview:pv];
    [pBox addSubview:pL];
    [NSLayoutConstraint activateConstraints:@[
        [pv.topAnchor constraintEqualToAnchor:pBox.topAnchor],
        [pv.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pv.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:6],
        [pL.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pL.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.bottomAnchor constraintEqualToAnchor:pBox.bottomAnchor]
    ]];
    box.progressBox = pBox;
    box.progressView = pv;
    box.progressLabel = pL;
    [st addArrangedSubview:pBox];

    return box;
}

#pragma mark - 状态刷新与运营商选择

- (SimCardBox *)boxForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _box1 : _box2; }
- (NSString *)manualTypeForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _manualType1 : _manualType2; }
- (void)setManualType:(NSString *)t forSlot:(NSString *)s {
    if ([s isEqualToString:@"1"]) _manualType1 = t; else _manualType2 = t;
}

- (void)refreshBothSlotsReadOnly {
    if (_refreshInFlight) return;
    _refreshInFlight = YES;
    @try {
        // 已成功授权且读取正常时复用进程级授权，避免每 3 秒重复调用 ensureSystemAccess
        BOOL accessOK = _lastGrantOK;
        if (!accessOK) {
            @try { accessOK = [eng ensureSystemAccess]; } @catch (__unused NSException *e) { accessOK = NO; }
            if (!accessOK && !_autoWarmTried) {
                _autoWarmTried = YES;
                @try {
                    [eng warmHotdogServices];
                    usleep(1000000);
                    accessOK = [eng ensureSystemAccess];
                } @catch (__unused NSException *e) {}
            }
        }

        NSDictionary *st1 = nil, *st2 = nil;
        @try {
            if (accessOK) {
                st1 = [eng statusWithSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSlot:@"2" carrierType:_manualType2];
                if ((![st1[@"ov_readable"] boolValue] && ![st2[@"ov_readable"] boolValue])) {
                    accessOK = [eng ensureSystemAccess];
                    if (accessOK) {
                        st1 = [eng statusWithSystemGrantForSlot:@"1" carrierType:_manualType1];
                        st2 = [eng statusWithSystemGrantForSlot:@"2" carrierType:_manualType2];
                    }
                }
            } else {
                st1 = [eng statusWithSlot:@"1" carrierType:_manualType1];
                st2 = [eng statusWithSlot:@"2" carrierType:_manualType2];
            }
        } @catch (__unused NSException *e) {}
        _lastGrantOK = accessOK;

        dispatch_async(dispatch_get_main_queue(), ^{
            self->_refreshInFlight = NO;
            if (self->_isBusy) return;
            if (st1) [self applyStatus:st1 toSlot:@"1"];
            if (st2) [self applyStatus:st2 toSlot:@"2"];
        });
    } @catch (__unused NSException *ex) {
        _refreshInFlight = NO;
    }
}

- (void)applyStatus:(NSDictionary *)st toSlot:(NSString *)slot {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b || ![st isKindOfClass:[NSDictionary class]]) return;
    NSString *cType = st[@"carrier_type"] ?: @"unknown";
    NSString *title = [eng carrierTitleForType:cType];
    if ([cType isEqualToString:@"unknown"]) title = @"未识别";
    b.titleLabel.text = title;

    BOOL ready = [st[@"ok"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];
    if (ready) {
        b.statusLabel.text = @"● 已开启 5G/5GA";
        b.statusLabel.textColor = CBNGreen();
    } else if (!ovRead) {
        b.statusLabel.text = @"… 读取中（点此刷新）";
        b.statusLabel.textColor = [UIColor colorWithRed:0.85 green:0.50 blue:0.06 alpha:1.0];
    } else {
        b.statusLabel.text = @"○ 未开启";
        b.statusLabel.textColor = CBNSub();
    }

    NSString *ovVer = [st[@"ov_version"] isKindOfClass:[NSString class]] ? st[@"ov_version"] : @"";
    NSString *simMc = st[@"sim_mccmnc"] ?: @"";
    NSMutableString *sub = [NSMutableString string];
    if (ready) {
        if (ovVer.length) [sub appendString:ovVer];
        if (st[@"sa_switch_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"sa_switch_on"] boolValue] ? @"独立5G" : @"⚠️ 独立5G隐藏")];
        }
        if (st[@"vonr_on"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"vonr_on"] boolValue] ? @"VoNR" : @"VoNR隐藏")];
        }
        if (st[@"dir_locked"] != nil) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:([st[@"dir_locked"] boolValue] ? @"已锁" : @"⚠️ 未锁")];
        }
    } else {
        if (simMc.length) [sub appendFormat:@"识别码 %@", simMc];
        if (ovVer.length) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:ovVer];
        }
        if (!simMc.length && ovRead) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendString:@"未读到 SIM 码可点「更改」"];
        }
    }
    NSString *plmnPref = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    if (plmnPref.length == 5) {
        NSInteger v = plmnPref.integerValue;
        if (v >= 46000 && v <= 46020 && [plmnPref hasPrefix:@"46"]) {
            if (sub.length) [sub appendString:@" · "];
            [sub appendFormat:@"PLMN %@", plmnPref];
        }
    }
    b.subStatusLabel.text = sub;
    b.subStatusLabel.hidden = (sub.length == 0);
}

- (void)onChangeCarrier:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 101) ? @"1" : @"2";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商选择", slot] message:@"默认自动识别 SIM 卡，仅在识别不准时手动指定" preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    NSArray *pairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    for (NSArray *p in pairs) {
        NSString *title = p[0], *val = p[1];
        [a addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            ViewController *strong = ws;
            if (!strong) return;
            [strong setManualType:(val.length ? val : nil) forSlot:slot];
            dispatch_async(strong->workQueue, ^{
                ViewController *s2 = ws;
                if (!s2) return;
                @try { [s2->eng ensureSystemAccess]; } @catch (__unused NSException *e) {}
                NSDictionary *st = [s2->eng statusWithSystemGrantForSlot:slot carrierType:[s2 manualTypeForSlot:slot]];
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (ws) [ws applyStatus:st toSlot:slot];
                });
            });
        }]];
    }
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    NSString *plmnBtnTitle = [NSString stringWithFormat:@"PLMN 归属域：%@", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    [a addAction:[UIAlertAction actionWithTitle:plmnBtnTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        ViewController *s = ws;
        if (!s) return;
        [s onChoosePLMNForSlot:slot anchorView:sender];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = sender;
    a.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onChoosePLMNForSlot:(NSString *)slot anchorView:(UIView *)anchor {
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"PLMN 归属域"
                                                              message:@"默认“自动”由系统按 SIM 卡真实 IMSI 匹配。若开启后能上网但打不了电话，可切换 PLMN 写入后重启测试。"
                                                       preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    // Build entries: @[title, plmnValue, carrierType]
    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObject:@[@"自动（跟随 SIM 归属域）", @"auto", @"unicom"]];
        [entries addObject:@[@"46001（联通常用归属）", @"46001", @"unicom"]];
        [entries addObject:@[@"46009（09 号段/部分卡）", @"46009", @"unicom"]];
        [entries addObject:@[@"46006", @"46006", @"unicom"]];
        [entries addObject:@[@"46010", @"46010", @"unicom"]];
    } else if ([cType isEqualToString:@"cmcc"]) {
        [entries addObject:@[@"自动（跟随 SIM 归属域，推荐）", @"auto", @"cmcc"]];
        [entries addObject:@[@"46000", @"46000", @"cmcc"]];
        [entries addObject:@[@"46002", @"46002", @"cmcc"]];
        [entries addObject:@[@"46004", @"46004", @"cmcc"]];
        [entries addObject:@[@"46007", @"46007", @"cmcc"]];
        [entries addObject:@[@"46008", @"46008", @"cmcc"]];
    } else if ([cType isEqualToString:@"telecom"]) {
        [entries addObject:@[@"自动（官方默认 mnc011）", @"auto", @"telecom"]];
        [entries addObject:@[@"46011", @"46011", @"telecom"]];
        [entries addObject:@[@"46003", @"46003", @"telecom"]];
        [entries addObject:@[@"46005", @"46005", @"telecom"]];
    } else if ([cType isEqualToString:@"cbn"]) {
        [entries addObject:@[@"46015（广电固定 PLMN，无需切换）", @"auto", @"cbn"]];
    } else {
        [entries addObject:@[@"自动（跟随 SIM 默认）", @"auto", @""]];
        [entries addObject:@[@"联通 46001", @"46001", @"unicom"]];
        [entries addObject:@[@"联通 46009", @"46009", @"unicom"]];
        [entries addObject:@[@"移动 46000", @"46000", @"cmcc"]];
        [entries addObject:@[@"移动 46002", @"46002", @"cmcc"]];
        [entries addObject:@[@"移动 46008", @"46008", @"cmcc"]];
        [entries addObject:@[@"电信 46011", @"46011", @"telecom"]];
    }

    for (NSArray *e in entries) {
        NSString *val = e[1];
        NSString *baseTitle = e[0];
        NSString *display = [val isEqualToString:curPlmn] ? [NSString stringWithFormat:@"%@  ✓", baseTitle] : baseTitle;
        [a addAction:[UIAlertAction actionWithTitle:display style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]];
            // 若选了具体 PLMN 且当前手动指定了另一家运营商，联动把运营商改到对应家（自动识别时不动 manualType，因该码本身会被 auto 识别）
            NSString *mType = [s manualTypeForSlot:slot];
            NSString *curTypeNow = [s->eng normalizeCarrierType:mType forSlot:slot];
            if (![val isEqualToString:@"auto"] && [(NSString *)e[2] length] > 0 && [mType length] && ![curTypeNow isEqualToString:e[2]]) {
                [s setManualType:e[2] forSlot:slot];
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (!s2) return;
                [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机重启。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并自动对齐 IMS 归属域。请点击「开启 5G/5GA」重新写入，写入完成后【手动关机再开机】测试打电话。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.sourceView = anchor ?: self.view;
    a.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 开启 / 恢复 操作流

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        b.installBtn.alpha = busy ? 0.5 : 1.0;
        b.restoreBtn.alpha = busy ? 0.5 : 1.0;
        if (!busy) b.progressBox.hidden = YES;
    }
}

- (void)updateProgressOnMainForSlot:(NSString *)slot step:(NSInteger)step total:(NSInteger)total text:(NSString *)text {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b) return;
    b.progressBox.hidden = NO;
    if (total > 0) [b.progressView setProgress:((float)step / (float)total) animated:YES];
    if (text.length) b.progressLabel.text = text;
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别该卡运营商" msg:@"SIM 卡暂未上报运营商信息。请点卡片右上角的「更改」手动选择中国移动 / 联通 / 电信 / 广电后再开启。"];
        return;
    }
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA？", slot, title]
        message:@"将写入该运营商官方 5G/5GA 参数并自动备份原配置（不改动另一张卡的配置）。\n\n完成后需要【手动关机再开机】生效。"
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"立即开启" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        if (ws) [ws runInstallSlot:slot type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 的原生配置？", slot]
        message:[NSString stringWithFormat:@"将把卡 %@（%@）的软链与运营商配置还原到本工具修改前的备份状态，不会回滚另一张卡的配置内容。\n\n恢复后需要【手动关机再开机】生效。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runRestoreSlot:slot type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

// 纯自动授权（温和串行重试，不使用 UIDocumentPicker 文件夹选择器，杜绝因文件选择器扩展导致的退桌面）
- (BOOL)ensureAccessAutoForSlot:(NSString *)slot {
    @try {
        if ([eng ensureSystemAccess]) return YES;
        [eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}
    for (int i = 0; i < 6; i++) {
        usleep(1500000); // 1.5s
        __weak typeof(self) ws = self;
        NSString *txt = [NSString stringWithFormat:@"正在自动获取写入权限 (%d/6)…", i + 1];
        dispatch_async(dispatch_get_main_queue(), ^{ [ws updateProgressOnMainForSlot:slot step:i total:6 text:txt]; });
        @try {
            if ([eng ensureSystemAccess]) {
                [eng log:@"✅ 自动获取系统写入权限成功"];
                return YES;
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

- (void)runInstallSlot:(NSString *)slot type:(NSString *)cType {
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self updateProgressOnMainForSlot:slot step:0 total:5 text:@"正在准备系统权限…"];

    __weak typeof(self) ws = self;
    eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s && s->_isBusy) [s updateProgressOnMainForSlot:slot step:step total:total text:title];
        });
    };

    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                [eng log:@"❌ 自动获取系统写入权限未通过，未改动任何文件"];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    [ws showAlert:@"暂时未获得写入权限" msg:@"系统写入授权暂未通过（未改动任何文件）。\n\n请保持屏幕常亮，退出后台占用卡贴通道的 App，稍等 10 秒后重试。若多次失败，点右上角「日志」分享日志排查。"];
                });
                return;
            }
            NSError *err = nil;
            BOOL ok = [eng installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                if (ok) {
                    [ws showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功 ✅", slot]
                              msg:@"5G/5GA 官方配置已写入并锁定。\n\n下一步：请【手动关机再开机】（长按电源键+音量键滑动关机，等屏幕全黑 10 秒后再按电源键开机）。开机后等待约 1 分钟看信号栏。\n\n若只有 5G 没出 5GA，可查看「问题指南」。"];
                } else {
                    [ws showAlert:@"写入未完成"
                              msg:[NSString stringWithFormat:@"具体原因：%@\n\n如显示已自动恢复原状，则手机配置未被改坏。可点右上角「日志」→ 分享按钮导出日志排查。", reason.length ? reason : @"未知原因"]];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runInstallSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"操作已安全中止" msg:[NSString stringWithFormat:@"捕获异常（未造成闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)runRestoreSlot:(NSString *)slot type:(NSString *)cType {
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self updateProgressOnMainForSlot:slot step:0 total:3 text:@"正在准备恢复权限…"];

    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    [ws showAlert:@"恢复未执行" msg:@"暂时未获得系统目录写入权限，未做任何改动。请稍等片刻再试。"];
                });
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws updateProgressOnMainForSlot:slot step:2 total:3 text:@"正在还原本卡配置…"];
            });
            NSError *err = nil;
            BOOL ok = [eng restoreForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                if (ok) {
                    [ws showAlert:@"本卡已恢复原生配置 ✅"
                              msg:[NSString stringWithFormat:@"卡 %@ 的软链与运营商配置已还原，另一张卡的配置内容未改动。\n\n请【手动关机再开机】使其生效。", slot]];
                } else {
                    [ws showAlert:@"恢复未完成" msg:(reason.length ? reason : @"未找到本卡对应的写入前备份，或权限未就绪。")];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runRestoreSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"恢复已安全中止" msg:(ex.reason ?: @"未知异常")];
            });
        }
    });
}

- (void)finishBusyAndRefresh {
    eng.progressHandler = nil;
    [self setBusyUI:NO];
    [self refreshBackupCardSummary];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        if (ws) [ws refreshBothSlotsReadOnly];
    });
}

- (void)refreshBackupCardSummary {
    if (!_backupSubLabel) return;
    NSDictionary *sum = [eng backupCardSummary];
    NSUInteger totalCnt = [sum[@"total"] unsignedIntegerValue];
    if (totalCnt == 0) {
        _backupSubLabel.text = @"点此创建备份，或使用官方纯净底稿兜底还原";
        return;
    }
    NSUInteger manualCnt = [sum[@"manual"] unsignedIntegerValue];
    NSString *latestAt = [sum[@"latestAt"] isKindOfClass:[NSString class]] ? sum[@"latestAt"] : @"";
    if (latestAt.length) {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）· 最近 %@",
            (unsigned long)totalCnt, (unsigned long)manualCnt, latestAt];
    } else {
        _backupSubLabel.text = [NSString stringWithFormat:@"共 %lu 份备份（手动 %lu）",
            (unsigned long)totalCnt, (unsigned long)manualCnt];
    }
}

- (void)onOpenBackups {
    if (_isBusy) return;
    BackupManagerViewController *vc = [[BackupManagerViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onBackupsChanged = ^{
        [ws refreshBackupCardSummary];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

#pragma mark - 问题指南 / 日志

- (void)onOpenLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)onOpenGuide {
    NSString *g = @"# 问题指南\n\n"
        "## 1. 点「开启 5G/5GA」后必做的一步\n"
        "写入完成后必须【手动关机再开机】：长按电源键+音量键，滑动关机；等屏幕完全变黑约 10 秒后，再按电源键开机。\n"
        "只开关飞行模式或重启 SIM 卡不会重读运营商 PRI，往往不生效或很快掉回 4G。\n\n"
        "## 2. 开机后信号栏怎么设置？\n"
        "打开「设置 → 蜂窝网络 → 点对应的那张卡 → 蜂窝数据选项（语音与数据）」，选择「启用 5G」或「自动 5G」。\n"
        "开机后请给手机 1～2 分钟完成网络注册，再看右上角图标。\n\n"
        "## 3. 有 5G 但没有 5GA，或者显示 5G 后掉回 4G？\n"
        "• 5GA（5G-Advanced）需要当地基站开通对应运营商的 5GA 频段（例如移动 n41 / n79 多载波聚合）且信号条件良好。如果所在地只有普通 5G 覆盖，显示 5G 属于正常现象。\n"
        "• 如果开启了却持续掉回 4G：先确认做过完整关机重启；然后在「语音与数据」里切换一次「启用 5G」。\n\n"
        "## 4. 某张卡突然「无服务」怎么办？\n"
        "• 第一步：设置 → 蜂窝网络 → 点那张卡 → 关闭再打开「启用此号码」。\n"
        "• 第二步：设置 → 蜂窝网络 → SIM 卡应用程序（卡贴菜单）→ 点一次「重启 SIM 卡」，等待 10～20 秒。\n"
        "• 仍不行：回来点对应卡片的「恢复配置」，关机重启还原官方配置。\n\n"
        "## 5. 能上网但打不了电话（VoLTE / VoNR）怎么办？\n"
        "• 原理：上网和打电话是两套通道。打电话需要先注册到运营商的 IMS 语音核心网，IMS 归属域与 PLMN（如联通 46001/46009、移动 46000/46002/46008）绑定。若写入的 IMS 归属域与你 SIM 卡真实归属不一致，就会出现能上网但打不了电话。\n"
        "• 解决办法：新版「自动」模式已对齐官方原生配置，移除了移动（mnc000）和联通（mnc001）的硬编码 CarrierDomain，请先更新后点「开启 5G/5GA」重新写入并关机重启。若仍打不了，点本卡右上角「更改」→「PLMN 归属域」手动切换具体 PLMN（如联通 46001/46009，移动 46000/46002/46004/46007/46008），写入后【关机重启】测试通话。\n"
        "• 也请确认：该号码本身已开通 VoLTE 高清通话业务，卡贴解锁处于正常状态。\n\n"
        "## 6. 四家方案、开关与备份恢复说明\n"
        "• 移动 / 联通 / 电信 / 广电：四家均已打开「独立 5G（SA）」和「独立 5G 语音（VoNR）」开关并保留 5GA（NRCA）标识；广电已补齐完整 IMSConfig 参数。\n"
        "• 自动兼容多版本 Overlay：除预设 73.0 / 74.0 / 74.0.2 外，还会自动识别当前软链与目录中存在的同运营商版本号（如后续系统升级的新版本）一并同步写入，卡片副行直接显示当前生效版本与锁状态。\n"
        "• 安全备份与恢复：支持备注快照、SHA-256 校验、导出/导入 .cbnbackup.json 与清理旧自动快照（保留基线、全部手动和最近 3 份自动）。若旧基线被 1.3.4～1.3.9 等废弃版本污染，可使用「官方纯净底稿（兜底）」的「常规还原」；仍无效时再用「强力重置」（会清除自建目录与死软链，有锁卡贴机慎用）。\n"
        "• 卡片「恢复配置」只还原当前这一张卡的软链与配置，不回滚另一张卡的配置内容。\n\n"
        "## 7. 双卡打电话时另一张卡无服务 / 30 秒变无服务 / 提示无法上网？\n"
        "• iPhone 是双卡双待单通（DSDS），并非双通：一张卡通话占住射频时，另一张卡没信号或约 20～30 秒后变「无服务」属正常硬件机制，挂断后几秒内会自动恢复。\n"
        "• 请务必开启「设置 → 蜂窝网络 → 蜂窝数据 → 允许切换蜂窝数据」，否则非数据卡通话时两边都会断网，起呼瞬间也更容易弹出「无法上网」提示。\n"
        "• 若电信/联通通话时无法上网，或挂断后另一张卡长期无服务：可在对应卡「语音与数据」里关闭「独立 5G 语音（VoNR）」开关回退 VoLTE 测试（仍保留 5G/5GA 上网）。\n\n"
        "## 8. 卡贴菜单改不动配置？\n"
        "开启后会开启目录防回写锁（防止系统 OTA 把 5GA 刷掉）。如果要用卡贴菜单切运营商或重新解锁，先在本 App 对那张卡点「恢复配置」，再进卡贴菜单操作。\n\n"
        "## 9. 签名到期了，5GA 会失效吗？\n"
        "不会。配置已经写进手机系统运营商目录，App 过期打不开也不影响 5G/5GA。只有想重新写入或恢复时，才需要用新签名重新安装（同包名覆盖安装，原备份不丢）。\n\n"
        "## 10. 怎么把日志或体检报告发给作者排查？\n"
        "• 无需数据线（推荐）：点右上角「日志」，选「执行」或「体检」（点底部「体检」可先生成最新报告），再点右上角分享按钮直接发送 .txt 文件；点「自检」可核对 27 项内置素材完整性。\n"
        "• 数据线 USB 通道：连接电脑并保持本 App 在前台亮屏，可直接读取 engine_log.txt 与 deep_diag_latest.txt。";
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"问题指南" reportText:g] animated:YES];
}

- (void)onOpenLicense {
    NSString *notice = @"# 开源协议与版权声明\n\n"
        "本项目 iphone18promax5ga（运营商5GA助手）由 biglod 维护，唯一官方仓库：\n"
        "https://github.com/biglod/iphone18promax5ga\n"
        "联系邮箱：biglod@163.com\n\n"
        "## 许可证与反冒充声明\n"
        "• 本项目整体以 GNU GPL v3.0 或更高版本（GPL-3.0-or-later）开源发布，安装包内已随附 LICENSE、NOTICE.txt 与 STATEMENT.md。\n"
        "• 作者从未授权任何个人或商家以“原创”“独家破解”“官方合作”名义宣传、收费代刷或倒卖本工具。\n"
        "• 任何二次分发、修改、打包或商业分发（含随设备/服务附带交付安装包），须保留原版权声明、许可证文件与本界面声明，标注改动及日期，并按 GPL-3.0 第 6 条提供对应源代码；违约将按第 8 条自动终止授权。\n"
        "• 视频引用、演示或评测请显著标注项目名、作者 biglod 及仓库地址。\n\n"
        "## 第三方开源组件致谢\n"
        "1. hotd0g — Simon Münch (@lostfnm), GPL-3.0-or-later\n"
        "   https://github.com/lostfnm/hotd0g\n"
        "2. worse_query / WQ Files (WQAccess) — Taj C (@forcequitOS), GPL-3.0-or-later\n"
        "   https://github.com/forcequitOS/worse_query\n"
        "3. 配置适配思路参考自 CarrierLab、LockIPCC 等社区开源项目。\n\n"
        "声明日期：2026年12月28日";
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice] animated:YES];
}

@end
