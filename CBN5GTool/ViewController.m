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
#import "UIHelpers.h"
#import "SecondaryViewControllers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#include <unistd.h>

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UIImageView *statusIcon;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIButton *cancelBtn;
@end
@implementation SimCardBox
@end

#pragma mark - 主界面

@interface ViewController ()
@property (atomic, assign) BOOL cancelAccessRequested;
@property (atomic, assign) BOOL inWritePhase;
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    SA_AmbientBackdropView *_backdrop;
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
    CBNTraceLog(@"ViewController v%@ UI viewDidLoad enter", [StandaloneEngine appVersionDisplay]);
    self.title = @"5GA 助手";
    self.view.backgroundColor = [UIColor clearColor];
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.navigationController.navigationBar.tintColor = CBNBlue();
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
        [edgeNav configureWithTransparentBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = edgeNav;
    }
    _backdrop = SA_InstallAmbientBackdrop(self.view);

    eng = [StandaloneEngine sharedEngine];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"日志" style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];

    [self buildSimpleUI];

    __weak typeof(self) ws = self;
    [eng setLogHandler:^(NSString *msg) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || !s->_isBusy || !s.inWritePhase) return;
            SimCardBox *b = [s boxForSlot:s->_activeSlot];
            if (b && [msg hasPrefix:@"══"]) return;
            if (b && msg.length > 0 && msg.length <= 42) b.progressLabel.text = msg;
        });
    }];

    // 启动后台自动做一次轻量授权读取真实状态 + 单次内置素材完整性自检
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        [s refreshBothSlotsReadOnly];
        if (!s->_assetCheckDone) {
            s->_assetCheckDone = YES;
            NSDictionary *assetRes = [s->eng verifyBundledAssets];
            if (![assetRes[@"ok"] boolValue]) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain showAlert:@"检测到安装包异常" msg:(assetRes[@"summary"] ?: @"请从官方 GitHub Release 重新下载自签。")];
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

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [_backdrop startAmbientMotion];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_statusTimer invalidate];
    _statusTimer = nil;
    [_backdrop stopAmbientMotion];
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s->_refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
    }];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || _refreshInFlight) return;
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新状态…";
    b.statusLabel.textColor = CBNBlue();
    _lastGrantOK = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s->eng ensureSystemAccessOnce]; } @catch (__unused NSException *e) {}
        s->_lastGrantOK = okA;
        [s refreshBothSlotsReadOnly];
    });
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)buildSimpleUI {
    _scrollView = [[UIScrollView alloc] init];
    _scrollView.backgroundColor = [UIColor clearColor];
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
    // 背景光晕视图占用了 subviews[0]，显式绑定滚动视图以便 iOS 15–27 正确联动大标题收起与导航栏材质
    [self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll];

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

    UILabel *bkSub = nil;
    UIView *backupCard = MKRowCard(@"clock.arrow.circlepath", CBNBlue(),
                                   @"安全备份与恢复",
                                   @"手动备份 / 校验 / 兜底与强力重置",
                                   &bkSub, self, @selector(onOpenBackups));
    _backupSubLabel = bkSub;
    [_rootStack addArrangedSubview:backupCard];
    [self refreshBackupCardSummary];

    UIView *guideCard = MKRowCard(@"book.closed.fill", [UIColor systemIndigoColor],
                                  @"问题指南",
                                  @"掉 4G / 无 5GA / 无服务 / 通话排查",
                                  NULL, self, @selector(onOpenGuide));
    guideCard.accessibilityHint = @"点击查看常见问题与电话排查方法";
    [_rootStack addArrangedSubview:guideCard];

    NSString *verText = [NSString stringWithFormat:@"v%@ (build %@) · 纯本地无联网\n开源免费 (GPL-3.0) · biglod · github.com/biglod/iphone18promax5ga",
                         [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
    UILabel *ver = MKLabel(verText, 12, UIFontWeightRegular, [UIColor tertiaryLabelColor]);
    ver.textAlignment = NSTextAlignmentCenter;
    [_rootStack addArrangedSubview:ver];

    UIButton *bLic = [UIButton buttonWithType:UIButtonTypeSystem];
    UIButtonConfiguration *licCfg = [UIButtonConfiguration plainButtonConfiguration];
    licCfg.title = @"开源协议与版权声明";
    licCfg.baseForegroundColor = CBNBlue();
    licCfg.image = [UIImage systemImageNamed:@"checkmark.shield" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightMedium]];
    licCfg.imagePadding = 4.0;
    licCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        return out;
    };
    bLic.configuration = licCfg;
    bLic.translatesAutoresizingMaskIntoConstraints = NO;
    [bLic.heightAnchor constraintEqualToConstant:30].active = YES;
    [bLic addTarget:self action:@selector(onOpenLicense) forControlEvents:UIControlEventTouchUpInside];
    [_rootStack addArrangedSubview:bLic];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    UIStackView *st = nil;
    UIView *card = MKCard(&st, 12, UIEdgeInsetsMake(18, 18, 18, 18));
    box.cardView = card;

    // 顶行：SIM 徽标 + 运营商名 + 原生 UIMenu「更改」
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintEqualToConstant:32].active = YES;

    UIView *slotPill = [[UIView alloc] init];
    slotPill.backgroundColor = [CBNBlue() colorWithAlphaComponent:0.14];
    SA_ApplySquircle(slotPill, 13.0);
    slotPill.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *simIc = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIFontWeightSemibold];
    UIImageView *simIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"simcard.fill" withConfiguration:simIc]];
    simIV.tintColor = CBNBlue();
    simIV.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *slotNum = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 13, UIFontWeightSemibold, CBNBlue());
    [slotPill addSubview:simIV];
    [slotPill addSubview:slotNum];
    [NSLayoutConstraint activateConstraints:@[
        [simIV.leadingAnchor constraintEqualToAnchor:slotPill.leadingAnchor constant:8],
        [simIV.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotNum.leadingAnchor constraintEqualToAnchor:simIV.trailingAnchor constant:4],
        [slotNum.trailingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:-8],
        [slotNum.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotPill.heightAnchor constraintEqualToConstant:26]
    ]];

    UILabel *titleL = MKLabel(@"识别中…", 20, UIFontWeightBold, CBNInk());
    box.titleLabel = titleL;

    UIButtonConfiguration *chgCfg = [UIButtonConfiguration plainButtonConfiguration];
    chgCfg.title = @"更改";
    chgCfg.baseForegroundColor = CBNBlue();
    chgCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightBold]];
    chgCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    chgCfg.imagePadding = 3.0;
    chgCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 4);
    chgCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *chg = [UIButton buttonWithConfiguration:chgCfg primaryAction:nil];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    chg.showsMenuAsPrimaryAction = YES;
    chg.menu = [self carrierMenuForSlot:slot];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    box.changeBtn = chg;

    for (UIView *v in @[slotPill, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotPill.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotPill.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:10],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-6]
    ]];
    [st addArrangedSubview:headRow];

    // 状态行：SF Symbol 图标 + 文字（整行点击强制刷新）
    UIStackView *stRow = [[UIStackView alloc] init];
    stRow.axis = UILayoutConstraintAxisHorizontal;
    stRow.alignment = UIStackViewAlignmentCenter;
    stRow.spacing = 6;
    stRow.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stRow.userInteractionEnabled = YES;
    [stRow addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    stRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    UIImageView *stIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle" withConfiguration:stIc]];
    stIV.tintColor = CBNSub();
    stIV.contentMode = UIViewContentModeScaleAspectFit;
    stIV.translatesAutoresizingMaskIntoConstraints = NO;
    [stIV.widthAnchor constraintEqualToConstant:17].active = YES;
    [stIV.heightAnchor constraintEqualToConstant:17].active = YES;
    box.statusIcon = stIV;

    UILabel *stL = MKLabel(@"查询中…", 15, UIFontWeightSemibold, CBNSub());
    box.statusLabel = stL;
    [stRow addArrangedSubview:stIV];
    [stRow addArrangedSubview:stL];

    UIStackView *statusGroup = [[UIStackView alloc] initWithArrangedSubviews:@[stRow]];
    statusGroup.axis = UILayoutConstraintAxisVertical;
    statusGroup.spacing = 3;
    statusGroup.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *subL = MKLabel(@"", 12, UIFontWeightRegular, CBNSub());
    box.subStatusLabel = subL;
    [statusGroup addArrangedSubview:subL];
    [st addArrangedSubview:statusGroup];

    // 按钮行：iOS 26+ 原生 Liquid Glass 按钮，低版本回退 filled + tinted 胶囊
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFillEqually;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"开启 5G/5GA", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15);
    [bInst.heightAnchor constraintEqualToConstant:48].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKCfgBtn(@"恢复配置", @"arrow.counterclockwise", NO, CBNBlue(), CBNBlue(), 15);
    [bRest.heightAnchor constraintEqualToConstant:48].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏；权限等待阶段显示「取消」，开始写入后自动隐藏）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor tertiarySystemFillColor];
    SA_ApplySquircle(pv, 3.0);
    pv.clipsToBounds = YES;
    pv.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *pL = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    pL.numberOfLines = 1;
    pL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIButtonConfiguration *cCfg = [UIButtonConfiguration plainButtonConfiguration];
    cCfg.title = @"取消";
    cCfg.baseForegroundColor = CBNBlue();
    cCfg.contentInsets = NSDirectionalEdgeInsetsMake(0, 8, 0, 0);
    cCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *cBtn = [UIButton buttonWithConfiguration:cCfg primaryAction:nil];
    cBtn.hidden = YES;
    cBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [cBtn addTarget:self action:@selector(onCancelAccessTapped) forControlEvents:UIControlEventTouchUpInside];

    [pBox addSubview:pv];
    [pBox addSubview:pL];
    [pBox addSubview:cBtn];
    [NSLayoutConstraint activateConstraints:@[
        [pv.topAnchor constraintEqualToAnchor:pBox.topAnchor constant:2],
        [pv.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pv.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pv.heightAnchor constraintEqualToConstant:6],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:7],
        [pL.leadingAnchor constraintEqualToAnchor:pBox.leadingAnchor],
        [pL.bottomAnchor constraintEqualToAnchor:pBox.bottomAnchor],
        [cBtn.centerYAnchor constraintEqualToAnchor:pL.centerYAnchor],
        [cBtn.trailingAnchor constraintEqualToAnchor:pBox.trailingAnchor],
        [pL.trailingAnchor constraintLessThanOrEqualToAnchor:cBtn.leadingAnchor constant:-6]
    ]];
    [cBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.progressBox = pBox;
    box.progressView = pv;
    box.progressLabel = pL;
    box.cancelBtn = cBtn;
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
                if (![st1[@"ov_readable"] boolValue] && ![st2[@"ov_readable"] boolValue]) {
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

        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            s->_refreshInFlight = NO;
            if (s->_isBusy) return;
            if (st1) [s applyStatus:st1 toSlot:@"1"];
            if (st2) [s applyStatus:st2 toSlot:@"2"];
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

    BOOL ready = [st[@"ok"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];
    NSString *newStatusText = ready ? @"已开启 5G/5GA" : (!ovRead ? @"读取中（点此刷新）" : @"未开启");
    UIColor *newColor = ready ? CBNGreen() : (!ovRead ? [UIColor systemOrangeColor] : CBNSub());
    NSString *newIcon = ready ? @"checkmark.circle.fill" : (!ovRead ? @"arrow.clockwise" : @"circle");

    BOOL changed = ![b.titleLabel.text isEqualToString:title] || ![b.statusLabel.text isEqualToString:newStatusText];
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    void (^applyText)(void) = ^{
        b.titleLabel.text = title;
        b.statusIcon.image = [UIImage systemImageNamed:newIcon withConfiguration:stIc];
        b.statusIcon.tintColor = newColor;
        b.statusLabel.text = newStatusText;
        b.statusLabel.textColor = newColor;
    };
    if (changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView transitionWithView:b.cardView duration:0.20 options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction) animations:applyText completion:nil];
    } else {
        applyText();
    }

    b.changeBtn.menu = [self carrierMenuForSlot:slot];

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

- (UIMenu *)carrierMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    __weak typeof(self) ws = self;

    NSArray *pairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    NSMutableArray<UIAction *> *carrierActions = [NSMutableArray array];
    for (NSArray *pair in pairs) {
        NSString *title = pair[0], *val = pair[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:(val.length ? val : nil) forSlot:slot];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [carrierActions addObject:act];
    }

    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"unicom"],
            @[@"46001（常用）", @"46001", @"unicom"],
            @[@"46009", @"46009", @"unicom"],
            @[@"46006", @"46006", @"unicom"],
            @[@"46010", @"46010", @"unicom"]
        ]];
    } else if ([cType isEqualToString:@"cmcc"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（推荐）", @"auto", @"cmcc"],
            @[@"46000", @"46000", @"cmcc"],
            @[@"46002", @"46002", @"cmcc"],
            @[@"46004", @"46004", @"cmcc"],
            @[@"46007", @"46007", @"cmcc"],
            @[@"46008", @"46008", @"cmcc"]
        ]];
    } else if ([cType isEqualToString:@"telecom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（默认 mnc011）", @"auto", @"telecom"],
            @[@"46011", @"46011", @"telecom"],
            @[@"46003", @"46003", @"telecom"],
            @[@"46005", @"46005", @"telecom"]
        ]];
    } else if ([cType isEqualToString:@"cbn"]) {
        [entries addObject:@[@"46015（固定）", @"auto", @"cbn"]];
    } else {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @""],
            @[@"联通 46001", @"46001", @"unicom"],
            @[@"联通 46009", @"46009", @"unicom"],
            @[@"移动 46000", @"46000", @"cmcc"],
            @[@"移动 46002", @"46002", @"cmcc"],
            @[@"移动 46008", @"46008", @"cmcc"],
            @[@"电信 46011", @"46011", @"telecom"]
        ]];
    }
    NSMutableArray<UIAction *> *plmnActions = [NSMutableArray array];
    for (NSArray *e in entries) {
        NSString *baseTitle = e[0], *val = e[1], *ctRef = e[2];
        UIAction *act = [UIAction actionWithTitle:baseTitle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [[NSUserDefaults standardUserDefaults] setObject:val forKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]];
            NSString *mType = [s manualTypeForSlot:slot];
            NSString *curTypeNow = [s->eng normalizeCarrierType:mType forSlot:slot];
            if (![val isEqualToString:@"auto"] && ctRef.length > 0 && mType.length && ![curTypeNow isEqualToString:ctRef]) {
                [s setManualType:ctRef forSlot:slot];
            }
            [[NSUserDefaults standardUserDefaults] synchronize];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机重启。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并对齐 IMS 归属域。请点「开启 5G/5GA」写入并【手动关机再开机】测试。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }];
        act.state = [val isEqualToString:curPlmn] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [plmnActions addObject:act];
    }

    UIImage *plmnIcon = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
    NSString *plmnTitle = [NSString stringWithFormat:@"PLMN 归属域（%@）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    UIMenu *plmnMenu = [UIMenu menuWithTitle:plmnTitle image:plmnIcon identifier:nil options:0 children:plmnActions];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与归属域", slot] children:@[carrierGroup, plmnMenu]];
}

#pragma mark - 开启 / 恢复 操作流（统一走 weakSelf + 共享权限等待）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        if (!busy) {
            UIButtonConfiguration *icfg = b.installBtn.configuration;
            if (icfg.showsActivityIndicator) { icfg.showsActivityIndicator = NO; b.installBtn.configuration = icfg; }
            UIButtonConfiguration *rcfg = b.restoreBtn.configuration;
            if (rcfg.showsActivityIndicator) { rcfg.showsActivityIndicator = NO; b.restoreBtn.configuration = rcfg; }
            b.cancelBtn.hidden = YES;
            b.progressBox.hidden = YES;
        }
    }
}

- (void)onCancelAccessTapped {
    self.cancelAccessRequested = YES;
    SimCardBox *b = [self boxForSlot:_activeSlot];
    if (b) {
        b.cancelBtn.enabled = NO;
        b.progressLabel.text = @"正在取消…";
    }
}

- (void)setButtonSpinner:(UIButton *)btn spinning:(BOOL)spinning {
    UIButtonConfiguration *cfg = btn.configuration;
    if (!cfg) return;
    cfg.showsActivityIndicator = spinning;
    btn.configuration = cfg;
}

- (void)updateProgressOnMainForSlot:(NSString *)slot fraction:(float)fraction text:(NSString *)text showCancel:(BOOL)showCancel {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b) return;
    b.progressBox.hidden = NO;
    b.cancelBtn.hidden = !showCancel;
    b.cancelBtn.enabled = showCancel && !self.cancelAccessRequested;
    float clamped = fmaxf(0.0f, fminf(1.0f, fraction));
    [b.progressView setProgress:clamped animated:YES];
    if (text.length) b.progressLabel.text = text;
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「更改」指定移动 / 联通 / 电信 / 广电后再开启。"];
        return;
    }
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA？", slot, title]
        message:@"写入前自动备份原配置，不改动另一张卡。完成后请【手动关机再开机】生效。"
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"立即开启" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:NO type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 原生配置？", slot]
        message:[NSString stringWithFormat:@"只还原卡 %@（%@）的软链与配置，不回滚另一张卡。完成后请【手动关机再开机】。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:YES type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runSlotOperation:(NSString *)slot isRestore:(BOOL)isRestore type:(NSString *)cType {
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    SimCardBox *activeBox = [self boxForSlot:slot];
    [self setButtonSpinner:(isRestore ? activeBox.restoreBtn : activeBox.installBtn) spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:(isRestore ? @"准备申请恢复权限…" : @"准备申请系统权限…") showCancel:YES];

    __weak typeof(self) ws = self;
    if (!isRestore) {
        eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *s = ws;
                if (!s || !s->_isBusy) return;
                float ratio = (total > 0) ? ((float)step / (float)total) : 0.0f;
                [s updateProgressOnMainForSlot:slot fraction:(0.20f + 0.80f * ratio) text:title showCancel:NO];
            });
        };
    }

    dispatch_async(workQueue, ^{
        ViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->eng;
        @try {
            BOOL accessOK = SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
                ViewController *sChk = ws;
                return !sChk || sChk.cancelAccessRequested;
            }, ^(NSInteger attempt) {
                float frac = 0.08f + 0.04f * (float)attempt;
                NSString *txt = [NSString stringWithFormat:@"申请系统权限 (%ld/3)…", (long)attempt];
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy && !sMain.inWritePhase) {
                        [sMain updateProgressOnMainForSlot:slot fraction:frac text:txt showCancel:YES];
                    }
                });
            });

            if (!accessOK) {
                BOOL cancelled = sBg.cancelAccessRequested;
                NSString *stTxt = [engRef accessStatusText];
                if (!isRestore) {
                    [engRef log:(cancelled ? @"已取消权限申请，未改动任何文件" : @"❌ 未取得系统读写权限（%@），未改动任何文件"), stTxt];
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (!sMain) return;
                    [sMain finishBusyAndRefresh];
                    if (cancelled) {
                        [sMain showAlert:@"已取消" msg:@"已取消申请权限，未对手机做任何改动。"];
                    } else if (isRestore) {
                        [sMain showAlert:@"恢复未执行" msg:[NSString stringWithFormat:@"未取得读写权限（%@），手机配置未改动。请稍等重试或重启手机。", stTxt]];
                    } else {
                        [sMain showAlert:@"未取得读写权限" msg:[NSString stringWithFormat:@"手机配置未被改动。\n\n状态：%@\n\n建议：保持前台亮屏、退出后台同类工具，稍等 10 秒重试或重启一次手机；仍卡住请点「日志 → 本次」分享排查。", stTxt]];
                    }
                });
                return;
            }

            sBg.inWritePhase = YES;
            if (isRestore) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *sMain = ws;
                    if (sMain && sMain->_isBusy) {
                        [sMain updateProgressOnMainForSlot:slot fraction:0.40f text:@"正在校验并还原本卡配置…" showCancel:NO];
                    }
                });
            }

            NSError *err = nil;
            BOOL ok = isRestore
                ? [engRef restoreForSlot:slot carrierType:cType error:&err]
                : [engRef installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";

            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (isRestore) {
                    if (ok) {
                        [sMain showAlert:@"本卡已恢复原生配置"
                                     msg:[NSString stringWithFormat:@"卡 %@ 已还原，另一张卡配置未改动。\n\n请【手动关机再开机】生效。", slot]];
                    } else {
                        [sMain showAlert:@"恢复未完成" msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")];
                    }
                } else if (ok) {
                    [sMain showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                                 msg:@"配置已写入并锁定。\n\n请【手动关机】等全黑 10 秒后再开机，并在「语音与数据」选「启用 5G」或「自动 5G」，等待约 1 分钟。"];
                } else {
                    [sMain showAlert:@"写入未完成"
                                 msg:[NSString stringWithFormat:@"原因：%@\n\n如提示已恢复原状则配置未被改坏。可点右上角「日志」分享排查。", reason.length ? reason : @"未知原因"]];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runSlotOperation(%d) exception: %@", isRestore, ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                [sMain showAlert:(isRestore ? @"恢复已中止" : @"操作已中止") msg:[NSString stringWithFormat:@"捕获异常（未闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)finishBusyAndRefresh {
    eng.progressHandler = nil;
    self.inWritePhase = NO;
    self.cancelAccessRequested = NO;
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

#pragma mark - 问题指南 / 日志 / 协议声明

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
        "• 无需数据线（推荐）：点右上角「日志」，选「执行」或「体检」（点下方「体检」按钮可先生成最新报告），再点右上角分享按钮直接发送 .txt 文件；点「自检」可核对 27 项内置素材完整性。\n"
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
        "3. 配置适配思路参考自 CarrierLab 等社区开源项目。\n\n"
        "声明日期：2026年12月28日";
    [self.navigationController pushViewController:[[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice] animated:YES];
}

@end
