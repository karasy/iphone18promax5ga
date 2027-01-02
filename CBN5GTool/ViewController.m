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
#import "CBNLineStatus.h"
#import <CoreTelephony/CTTelephonyNetworkInfo.h>
#include <unistd.h>

#pragma mark - 单张 SIM 卡视图模型

@interface SimCardBox : NSObject
@property (nonatomic, strong) UIView *cardView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UIButton *changeBtn;
@property (nonatomic, strong) UIButton *plmnBtn;
@property (nonatomic, strong) UIImageView *statusIcon;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UILabel *subStatusLabel;
@property (nonatomic, strong) UIButton *installBtn;
@property (nonatomic, strong) UIButton *restoreBtn;
@property (nonatomic, strong) UIView *progressBox;
@property (nonatomic, strong) UIProgressView *progressView;
@property (nonatomic, strong) UILabel *progressLabel;
@property (nonatomic, strong) UIButton *cancelBtn;
@property (nonatomic, copy) NSString *changeMenuKey;
@property (nonatomic, copy) NSString *plmnMenuKey;
@end
@implementation SimCardBox
@end

#pragma mark - Tab 1「5GA」首页（6.1" 一屏完整装下双卡 + 醒目海报 + 赞赏/协议条）

@interface ViewController () <CTTelephonyNetworkInfoDelegate>
@property (atomic, assign) BOOL cancelAccessRequested;
@property (atomic, assign) BOOL inWritePhase;
@property (atomic, assign) BOOL lastGrantOK;
@property (atomic, assign) NSUInteger refreshGeneration;
@property (atomic, assign) BOOL refreshInFlight;
@property (atomic, assign) BOOL pendingRefresh;
@property (atomic, copy) NSString *manualType1;
@property (atomic, copy) NSString *manualType2;
@end

@implementation ViewController {
    StandaloneEngine *eng;
    dispatch_queue_t workQueue;
    SA_AmbientBackdropView *_backdrop;
    UIScrollView *_scrollView;
    UIRefreshControl *_refreshControl;
    UIStackView *_rootStack;
    SimCardBox *_box1;
    SimCardBox *_box2;
    BOOL _isBusy;
    NSString *_activeSlot;
    BOOL _autoWarmTried;
    BOOL _assetCheckDone;
    NSTimer *_statusTimer;
    CTTelephonyNetworkInfo *_networkInfo;
    SA_PressableRow *_devicePill;
    UIImageView *_deviceIconView;
    UILabel *_deviceModeLabel;
    UILabel *_radioPillLabel;
    NSDictionary *_lastCompat;
}

- (BOOL)isOperationBusy {
    return _isBusy;
}

- (void)syncMenusFromExternalPreferences {
    for (NSString *sl in @[@"1", @"2"]) {
        SimCardBox *bx = [self boxForSlot:sl];
        if (!bx) continue;
        bx.changeMenuKey = nil;
        bx.plmnMenuKey = nil;
        if (!bx.changeBtn.isHeld) {
            bx.changeBtn.menu = [self carrierMenuForSlot:sl];
            bx.changeMenuKey = [self menuKeyForSlot:sl];
        }
        if (!bx.plmnBtn.isHeld) {
            [self updatePLMNPillForBox:bx slot:sl];
        }
    }
}

- (void)viewDidLoad {
    [super viewDidLoad];
    CBNTraceLog(@"ViewController v%@ UI viewDidLoad enter", [StandaloneEngine appVersionDisplay]);
    self.navigationItem.title = @"5GA 助手";
    self.view.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    if (self.navigationController) {
        self.navigationController.navigationBar.prefersLargeTitles = YES;
        self.navigationController.navigationBar.tintColor = CBNBlue();
    }
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = stdNav;
    }

    eng = [StandaloneEngine sharedEngine];
    [eng startUsbPolling];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onUsbTaskDone) name:@"CBN5GSAUsbTaskDone" object:nil];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    UIBarButtonItem *refreshItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.clockwise"]
                                                                    style:UIBarButtonItemStylePlain
                                                                   target:self
                                                                   action:@selector(onTopRefreshTapped)];
    refreshItem.accessibilityLabel = @"刷新双卡状态";
    self.navigationItem.rightBarButtonItem = refreshItem;

    _networkInfo = [CTTelephonyNetworkInfo new];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onAppActive:)
        name:UIApplicationDidBecomeActiveNotification object:nil];

    [self buildHomeUI];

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
                    [sMain showAlert:@"检测到安装包异常"
                                 msg:(assetRes[@"summary"] ?: @"请从官方 GitHub Release 重新下载自签。")
                         actionTitle:@"查看排查"
                       actionHandler:^{ [ws jumpToToolsGuideTopic:@"signing"]; }];
                });
            }
        }
    });
    [self startStatusTimer];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_backdrop startAmbientMotion];
    _networkInfo.delegate = self;
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onRadioChange:)
        name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [self updateRadioLabel];
    [self syncMenusFromExternalPreferences];
    if (_lastCompat) [self applyCompatInfo:_lastCompat];
    [self startStatusTimer];
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self name:CTServiceRadioAccessTechnologyDidChangeNotification object:nil];
    [_statusTimer invalidate];
    _statusTimer = nil;
}

- (void)updateRadioLabel {
    if (!_radioPillLabel || !_networkInfo) return;
    NSDictionary *labels = @{CTRadioAccessTechnologyNR: @"5G NR",
                             CTRadioAccessTechnologyNRNSA: @"5G NSA",
                             CTRadioAccessTechnologyLTE: @"4G LTE"};
    NSString *before = _networkInfo.dataServiceIdentifier;
    NSDictionary *services = [_networkInfo.serviceCurrentRadioAccessTechnology copy];
    NSString *current = [before isEqual:_networkInfo.dataServiceIdentifier] ? before : nil;
    NSString *full = CBNLineStatus(services, current, labels) ?: @"未知";
    NSString *shortText = full;
    if ([full containsString:@"5G NR"]) shortText = @"5G NR";
    else if ([full containsString:@"5G NSA"]) shortText = @"5G NSA";
    else if ([full containsString:@"4G LTE"]) shortText = @"4G LTE";
    else if (full.length > 10) shortText = [full substringToIndex:10];
    _radioPillLabel.text = shortText;
    [self updateDevicePillAccessibilityWithRadio:full];
}

- (void)updateDevicePillAccessibilityWithRadio:(NSString *)radioFull {
    if (!_devicePill) return;
    NSString *dev = _deviceModeLabel.text ?: @"机型检测中";
    _devicePill.accessibilityLabel = [NSString stringWithFormat:@"%@，当前蜂窝制式：%@", dev, radioFull ?: @"未知"];
    _devicePill.accessibilityHint = @"点击直接切换首选模式或查看机型详情";
}

- (void)onRadioChange:(NSNotification *)note {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViewController *s = ws;
        if (s && s.view.window) [s updateRadioLabel];
    });
}

- (void)dataServiceIdentifierDidChange:(NSString *)identifier {
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_main_queue(), ^{
        ViewController *s = ws;
        if (s && s.view.window) [s updateRadioLabel];
    });
}

- (void)onAppActive:(NSNotification *)note {
    if (self.view.window) [self updateRadioLabel];
}

- (void)startStatusTimer {
    if (_statusTimer) { [_statusTimer invalidate]; _statusTimer = nil; }
    __weak typeof(self) ws = self;
    _statusTimer = [NSTimer scheduledTimerWithTimeInterval:3.0 repeats:YES block:^(NSTimer *t) {
        ViewController *s = ws;
        if (!s || s->_isBusy || s.refreshInFlight) return;
        if (s.view.window == nil) return;
        dispatch_async(s->workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
    }];
}

- (void)triggerManualRefresh {
    if (_isBusy) return;
    SA_HapticLight();
    self.lastGrantOK = NO;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        ViewController *s = ws;
        if (!s) return;
        BOOL okA = NO;
        @try { okA = [s->eng ensureSystemAccessOnce]; } @catch (__unused NSException *e) {}
        s.lastGrantOK = okA;
        [s refreshBothSlotsReadOnly];
    });
}

- (void)onTopRefreshTapped {
    if (_isBusy || self.refreshInFlight) return;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.statusLabel.text = @"正在刷新…";
        b.statusLabel.textColor = CBNBlue();
    }
    [self triggerManualRefresh];
}

- (void)onPullToRefresh:(UIRefreshControl *)sender {
    if (_isBusy) {
        [sender endRefreshing];
        return;
    }
    [self triggerManualRefresh];
}

- (void)onTapStatusLabel:(UITapGestureRecognizer *)gr {
    if (_isBusy || self.refreshInFlight) return;
    SimCardBox *b = (gr.view.tag == 11) ? _box2 : _box1;
    b.statusLabel.text = @"正在刷新…";
    b.statusLabel.textColor = CBNBlue();
    [self triggerManualRefresh];
}

- (void)dealloc {
    _networkInfo.delegate = nil;
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)onUsbTaskDone {
    if (_isBusy) return;
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{ [ws refreshBothSlotsReadOnly]; });
}

#pragma mark - 首页布局（精确算高：6.1" 844/852pt 一屏全见）

- (void)buildHomeUI {
    // 轻量柔和光晕底（仅装在 Tab 1 与 Tab 2 根页，让全量 Liquid Glass 有光可折）
    _backdrop = SA_InstallAmbientBackdrop(self.view);

    _scrollView = [[UIScrollView alloc] init];
    _scrollView.backgroundColor = [UIColor clearColor];
    _scrollView.alwaysBounceVertical = YES;
    _scrollView.showsVerticalScrollIndicator = NO;
    _scrollView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:_scrollView];

    _refreshControl = [[UIRefreshControl alloc] init];
    [_refreshControl addTarget:self action:@selector(onPullToRefresh:) forControlEvents:UIControlEventValueChanged];
    _scrollView.refreshControl = _refreshControl;

    [NSLayoutConstraint activateConstraints:@[
        [_scrollView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [_scrollView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [_scrollView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [_scrollView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll];

    _rootStack = [[UIStackView alloc] init];
    _rootStack.axis = UILayoutConstraintAxisVertical;
    _rootStack.spacing = 14;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:10],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-28],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    // 精确按用户指定顺序：顶部可选模式胶囊 → 卡 1 → 卡 2 → 独立「请作者喝奶茶」赞赏条 → 赞助商原图海报 → 底部独立署名与协议
    [_rootStack addArrangedSubview:[self buildDeviceModePill]];
    [self applyCompatInfo:[eng deviceCompatibilityInfo]];
    [self updateRadioLabel];

    _box1 = [self buildOneCardView:@"1"];
    _box2 = [self buildOneCardView:@"2"];
    [_rootStack addArrangedSubview:_box1.cardView];
    [_rootStack addArrangedSubview:_box2.cardView];

    [_rootStack addArrangedSubview:[self buildDonatePill]];

    UIView *sponsorCard = [self buildSponsorPosterCard];
    if (sponsorCard) [_rootStack addArrangedSubview:sponsorCard];

    [_rootStack addArrangedSubview:[self buildFooterAttribution]];
}

- (SimCardBox *)buildOneCardView:(NSString *)slot {
    SimCardBox *box = [SimCardBox new];
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:24.0 interactive:YES];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    box.cardView = card;

    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 8;
    st.alignment = UIStackViewAlignmentFill;
    st.layoutMargins = UIEdgeInsetsMake(16, 16, 16, 16);
    st.layoutMarginsRelativeArrangement = YES;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [st.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [st.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor]
    ]];

    // 行 1：卡徽标 + 运营商大标题 + 右上「更改 ⌄」
    UIView *headRow = [[UIView alloc] init];
    headRow.translatesAutoresizingMaskIntoConstraints = NO;
    [headRow.heightAnchor constraintGreaterThanOrEqualToConstant:28].active = YES;

    UIView *slotPill = [[UIView alloc] init];
    slotPill.backgroundColor = [CBNBlue() colorWithAlphaComponent:0.13];
    SA_ApplyGlassCorners(slotPill, 12.0, YES);
    slotPill.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *simIc = [UIImageSymbolConfiguration configurationWithPointSize:10.5 weight:UIFontWeightSemibold];
    UIImageView *simIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"simcard.fill" withConfiguration:simIc]];
    simIV.tintColor = CBNBlue();
    simIV.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *slotNum = MKLabel([NSString stringWithFormat:@"卡 %@", slot], 12.0, UIFontWeightSemibold, CBNBlue());
    slotNum.numberOfLines = 1;
    [slotPill addSubview:simIV];
    [slotPill addSubview:slotNum];
    [NSLayoutConstraint activateConstraints:@[
        [simIV.leadingAnchor constraintEqualToAnchor:slotPill.leadingAnchor constant:7],
        [simIV.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotNum.leadingAnchor constraintEqualToAnchor:simIV.trailingAnchor constant:3],
        [slotNum.trailingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:-7],
        [slotNum.centerYAnchor constraintEqualToAnchor:slotPill.centerYAnchor],
        [slotPill.heightAnchor constraintGreaterThanOrEqualToConstant:24]
    ]];

    UILabel *titleL = [[UILabel alloc] init];
    titleL.text = @"识别中…";
    titleL.font = SA_DynamicFont(UIFontTextStyleHeadline, 18.5, UIFontWeightBold);
    titleL.adjustsFontForContentSizeCategory = YES;
    titleL.textColor = CBNInk();
    titleL.numberOfLines = 1;
    titleL.translatesAutoresizingMaskIntoConstraints = NO;
    box.titleLabel = titleL;

    UIButtonConfiguration *chgCfg = [UIButtonConfiguration plainButtonConfiguration];
    chgCfg.title = @"更改";
    chgCfg.baseForegroundColor = CBNBlue();
    chgCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:9.5 weight:UIFontWeightBold]];
    chgCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    chgCfg.imagePadding = 3.0;
    chgCfg.contentInsets = NSDirectionalEdgeInsetsMake(4, 8, 4, 2);
    UIFont *chgFont = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightSemibold);
    chgCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = chgFont;
        return out;
    };
    UIButton *chg = [UIButton buttonWithConfiguration:chgCfg primaryAction:nil];
    chg.tag = [slot isEqualToString:@"1"] ? 101 : 102;
    chg.showsMenuAsPrimaryAction = YES;
    chg.menu = [self carrierMenuForSlot:slot];
    chg.translatesAutoresizingMaskIntoConstraints = NO;
    chg.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ 更改运营商", slot];
    box.changeBtn = chg;
    box.changeMenuKey = [self menuKeyForSlot:slot];

    for (UIView *v in @[slotPill, titleL, chg]) [headRow addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [slotPill.leadingAnchor constraintEqualToAnchor:headRow.leadingAnchor],
        [slotPill.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.leadingAnchor constraintEqualToAnchor:slotPill.trailingAnchor constant:9],
        [titleL.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [chg.trailingAnchor constraintEqualToAnchor:headRow.trailingAnchor],
        [chg.centerYAnchor constraintEqualToAnchor:headRow.centerYAnchor],
        [titleL.trailingAnchor constraintLessThanOrEqualToAnchor:chg.leadingAnchor constant:-6]
    ]];
    [st addArrangedSubview:headRow];

    // 行 2：状态图标/文案 + 右侧轻量「PLMN 自动 ⌄」
    UIStackView *stLeft = [[UIStackView alloc] init];
    stLeft.axis = UILayoutConstraintAxisHorizontal;
    stLeft.alignment = UIStackViewAlignmentCenter;
    stLeft.spacing = 5;
    stLeft.tag = [slot isEqualToString:@"2"] ? 11 : 12;
    stLeft.userInteractionEnabled = YES;
    stLeft.isAccessibilityElement = YES;
    stLeft.accessibilityTraits = UIAccessibilityTraitButton;
    stLeft.accessibilityHint = @"点击刷新本卡状态";
    [stLeft addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(onTapStatusLabel:)]];
    [stLeft setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [stLeft setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:13.5 weight:UIFontWeightSemibold];
    UIImageView *stIV = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"circle" withConfiguration:stIc]];
    stIV.tintColor = CBNSub();
    stIV.contentMode = UIViewContentModeScaleAspectFit;
    stIV.translatesAutoresizingMaskIntoConstraints = NO;
    [stIV.widthAnchor constraintEqualToConstant:16].active = YES;
    [stIV.heightAnchor constraintEqualToConstant:16].active = YES;
    [stIV setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.statusIcon = stIV;

    UILabel *stL = [[UILabel alloc] init];
    stL.text = @"查询中…";
    stL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightSemibold);
    stL.adjustsFontForContentSizeCategory = YES;
    stL.textColor = CBNSub();
    stL.numberOfLines = 1;
    stL.adjustsFontSizeToFitWidth = YES;
    stL.minimumScaleFactor = 0.85;
    box.statusLabel = stL;
    [stLeft addArrangedSubview:stIV];
    [stLeft addArrangedSubview:stL];

    UIButton *plmnBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    plmnBtn.showsMenuAsPrimaryAction = YES;
    plmnBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [plmnBtn setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [plmnBtn setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    box.plmnBtn = plmnBtn;
    [self updatePLMNPillForBox:box slot:slot];

    UIStackView *stRow = [[UIStackView alloc] initWithArrangedSubviews:@[stLeft, plmnBtn]];
    stRow.axis = UILayoutConstraintAxisHorizontal;
    stRow.alignment = UIStackViewAlignmentCenter;
    stRow.spacing = 6;
    [stRow.heightAnchor constraintGreaterThanOrEqualToConstant:20].active = YES;
    [st addArrangedSubview:stRow];
    [st setCustomSpacing:1 afterView:stRow];

    // 行 3：紧凑副行 1 行（初始占位空格防首次加载跳动）
    UILabel *subL = [[UILabel alloc] init];
    subL.text = @" ";
    subL.font = SA_DynamicFont(UIFontTextStyleCaption1, 11.5, UIFontWeightRegular);
    subL.adjustsFontForContentSizeCategory = YES;
    subL.textColor = CBNSub();
    subL.numberOfLines = 1;
    subL.adjustsFontSizeToFitWidth = YES;
    subL.minimumScaleFactor = 0.85;
    [subL.heightAnchor constraintGreaterThanOrEqualToConstant:15].active = YES;
    box.subStatusLabel = subL;
    [st addArrangedSubview:subL];
    [st setCustomSpacing:12 afterView:subL];

    // 行 4：主按钮「开启 5G/5GA」（62% 宽）+ 次按钮「恢复」（38% 宽），原生 Liquid Glass 胶囊高 46pt
    UIStackView *btnRow = [[UIStackView alloc] init];
    btnRow.axis = UILayoutConstraintAxisHorizontal;
    btnRow.spacing = 10;
    btnRow.distribution = UIStackViewDistributionFill;
    btnRow.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bInst = MKCfgBtn(@"开启 5G/5GA", @"bolt.fill", YES, CBNBlue(), [UIColor whiteColor], 15.0);
    [bInst.heightAnchor constraintEqualToConstant:46].active = YES;
    bInst.tag = [slot isEqualToString:@"1"] ? 201 : 202;
    [bInst addTarget:self action:@selector(onInstallTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.installBtn = bInst;

    UIButton *bRest = MKSecondaryBtn(@"恢复", @"arrow.counterclockwise", 15.0);
    [bRest.heightAnchor constraintEqualToConstant:46].active = YES;
    bRest.tag = [slot isEqualToString:@"1"] ? 301 : 302;
    [bRest addTarget:self action:@selector(onRestoreTapped:) forControlEvents:UIControlEventTouchUpInside];
    box.restoreBtn = bRest;

    [btnRow addArrangedSubview:bInst];
    [btnRow addArrangedSubview:bRest];
    NSLayoutConstraint *ratio = [bInst.widthAnchor constraintEqualToAnchor:btnRow.widthAnchor multiplier:0.62 constant:-4.5];
    ratio.priority = UILayoutPriorityDefaultHigh;
    ratio.active = YES;
    [st addArrangedSubview:btnRow];

    // 进度区域（默认隐藏；仅在写入/恢复期间展开）
    UIView *pBox = [[UIView alloc] init];
    pBox.hidden = YES;
    pBox.translatesAutoresizingMaskIntoConstraints = NO;
    UIProgressView *pv = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    pv.progressTintColor = CBNBlue();
    pv.trackTintColor = [UIColor tertiarySystemFillColor];
    SA_ApplySquircle(pv, 3.0);
    pv.clipsToBounds = YES;
    pv.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *pL = MKLabel(@"", 12.0, UIFontWeightMedium, CBNSub());
    pL.numberOfLines = 1;
    pL.lineBreakMode = NSLineBreakByTruncatingTail;

    UIButtonConfiguration *cCfg = [UIButtonConfiguration plainButtonConfiguration];
    cCfg.title = @"取消";
    cCfg.baseForegroundColor = CBNBlue();
    cCfg.contentInsets = NSDirectionalEdgeInsetsMake(3, 8, 3, 0);
    UIFont *cFont = SA_DynamicFont(UIFontTextStyleFootnote, 12.0, UIFontWeightSemibold);
    cCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = cFont;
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
        [pv.heightAnchor constraintEqualToConstant:5],
        [pL.topAnchor constraintEqualToAnchor:pv.bottomAnchor constant:6],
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

#pragma mark - 顶部可选模式与实时制式胶囊（真 Liquid Glass，点击切换首选模式）

- (NSString *)preferredInstallMode {
    NSString *m = [NSUserDefaults.standardUserDefaults stringForKey:@"preferred_install_mode"];
    if ([m isEqualToString:@"full"] || [m isEqualToString:@"compat"]) return m;
    return @"auto";
}

- (UIView *)buildDeviceModePill {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:YES];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    SA_PressableRow *pill = [[SA_PressableRow alloc] init];
    pill.translatesAutoresizingMaskIntoConstraints = NO;
    [pill addTarget:self action:@selector(onTapDevicePill) forControlEvents:UIControlEventTouchUpInside];
    _devicePill = pill;

    UIImageView *iv = [[UIImageView alloc] init];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    [iv.widthAnchor constraintEqualToConstant:16].active = YES;
    [iv.heightAnchor constraintEqualToConstant:16].active = YES;
    [iv setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [iv setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    _deviceIconView = iv;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = @"正在检测机型…";
    lbl.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightSemibold);
    lbl.adjustsFontForContentSizeCategory = YES;
    lbl.textColor = CBNInk();
    lbl.numberOfLines = 1;
    lbl.lineBreakMode = NSLineBreakByTruncatingTail;
    [lbl setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    _deviceModeLabel = lbl;

    UILabel *radioLbl = nil;
    UIView *radioPill = SA_MakeBadgePill(@"…", CBNBlue(), [CBNBlue() colorWithAlphaComponent:0.13], &radioLbl);
    _radioPillLabel = radioLbl;

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:10.0 weight:UIFontWeightBold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.down" withConfiguration:chCfg]];
    arrow.tintColor = CBNBlue();
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:11].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iv, lbl, radioPill, arrow]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 6;
    row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 13);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    [pill.contentView addSubview:row];
    [card.contentView addSubview:pill];
    [NSLayoutConstraint activateConstraints:@[
        [pill.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [pill.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [pill.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [pill.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
        [row.topAnchor constraintEqualToAnchor:pill.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:pill.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:pill.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:pill.contentView.trailingAnchor],
        [pill.heightAnchor constraintGreaterThanOrEqualToConstant:44]
    ]];
    return card;
}

- (void)applyCompatInfo:(NSDictionary *)compat {
    if (![compat isKindOfClass:[NSDictionary class]] || !_deviceModeLabel) return;
    _lastCompat = compat;
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    NSString *name = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知机型";
    NSString *pref = [self preferredInstallMode];
    BOOL isHighRisk = [risk isEqualToString:@"high_risk"];
    BOOL isCaution = [risk isEqualToString:@"caution"];

    NSString *sym = @"exclamationmark.octagon.fill";
    UIColor *col = [UIColor systemRedColor];
    NSString *badge = @"高危 · 推荐兼容";
    if ([pref isEqualToString:@"full"]) {
        sym = isHighRisk ? @"exclamationmark.octagon.fill" : @"bolt.fill";
        col = isHighRisk ? [UIColor systemRedColor] : CBNBlue();
        badge = isHighRisk ? @"高危 · 已选正常" : @"已选正常模式";
    } else if ([pref isEqualToString:@"compat"]) {
        sym = @"shield.lefthalf.filled";
        col = isCaution ? [UIColor systemOrangeColor] : [UIColor systemTealColor];
        badge = @"已选兼容模式";
    } else if ([risk isEqualToString:@"none"]) {
        sym = @"checkmark.seal.fill";
        col = CBNGreen();
        badge = @"正常模式（推荐）";
    } else if (isCaution) {
        sym = @"exclamationmark.triangle.fill";
        col = [UIColor systemOrangeColor];
        badge = @"兼容模式（推荐）";
    }
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:13.5 weight:UIFontWeightSemibold];
    _deviceIconView.image = [UIImage systemImageNamed:sym withConfiguration:ic];
    _deviceIconView.tintColor = col;
    _deviceModeLabel.text = [NSString stringWithFormat:@"%@ · %@", name, badge];
    _deviceModeLabel.textColor = (isHighRisk && ![pref isEqualToString:@"compat"]) ? [UIColor systemRedColor] : CBNInk();
    [self updateDevicePillAccessibilityWithRadio:_radioPillLabel.text];
}

- (void)onTapDevicePill {
    if (_isBusy) return;
    NSDictionary *c = _lastCompat ?: [eng deviceCompatibilityInfo];
    NSString *name = c[@"friendlyName"] ?: @"未知";
    NSString *machine = c[@"machine"] ?: @"-";
    NSString *board = [c[@"boardHint"] length] ? c[@"boardHint"] : @"待授权读取";
    NSString *priV = [c[@"priVersion"] length] ? c[@"priVersion"] : @"默认/未声明";
    NSString *priN = [c[@"priName"] isKindOfClass:[NSString class]] ? [(NSString *)c[@"priName"] lastPathComponent] : @"";
    NSString *priLine = priN.length ? [NSString stringWithFormat:@"%@（%@）", priV, priN] : priV;
    NSString *risk = c[@"riskLevel"] ?: @"high_risk";
    NSString *recMode = c[@"recommendedMode"] ?: @"compat";
    BOOL isHighRisk = [risk isEqualToString:@"high_risk"];
    BOOL recFull = [recMode isEqualToString:@"full"];
    NSString *pref = [self preferredInstallMode];

    NSString *badgeText = isHighRisk ? @"高危机型 · 推荐兼容" : (recFull ? @"X80 支持 · 推荐正常" : @"推荐兼容模式");
    UIColor *badgeColor = isHighRisk ? [UIColor systemRedColor] : (recFull ? CBNGreen() : [UIColor systemOrangeColor]);
    NSString *summary = [NSString stringWithFormat:@"设备：%@（%@）· 板号：%@ · PRI：%@\n%@", name, machine, board, priLine, c[@"reason"] ?: @""];

    NSArray *options = @[
        @{
            @"key": @"auto",
            @"title": @"自动推荐（按机型）",
            @"subtitle": [NSString stringWithFormat:@"当前设备默认推荐「%@」，切换后记住偏好。", recFull ? @"正常模式" : @"兼容模式"],
            @"tag": [pref isEqualToString:@"auto"] ? @"当前" : @"默认",
            @"tagColor": [pref isEqualToString:@"auto"] ? CBNBlue() : CBNGreen(),
            @"accent": CBNGreen(),
            @"icon": @"sparkles"
        },
        @{
            @"key": @"full",
            @"title": @"正常模式",
            @"subtitle": isHighRisk
                ? @"强行写入高通 X80 官方 Overlay 与 PRI；非高通基带极可能导致无服务。"
                : @"写入官方 Overlay 与匹配 PRI，完整启用 5G/5GA、独立 5G 与 VoNR。",
            @"tag": [pref isEqualToString:@"full"] ? @"当前" : (isHighRisk ? @"高危" : (recFull ? @"推荐" : @"自选")),
            @"tagColor": [pref isEqualToString:@"full"] ? CBNBlue() : (isHighRisk ? [UIColor systemRedColor] : (recFull ? CBNGreen() : [UIColor systemOrangeColor])),
            @"accent": isHighRisk ? [UIColor systemRedColor] : CBNBlue(),
            @"icon": isHighRisk ? @"exclamationmark.triangle.fill" : @"bolt.fill",
            @"destructive": @(isHighRisk)
        },
        @{
            @"key": @"compat",
            @"title": @"兼容模式",
            @"subtitle": @"保留本机原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。",
            @"tag": [pref isEqualToString:@"compat"] ? @"当前" : (!recFull ? @"推荐" : @"保守"),
            @"tagColor": [pref isEqualToString:@"compat"] ? CBNBlue() : (!recFull ? CBNGreen() : CBNSub()),
            @"accent": [UIColor systemTealColor],
            @"icon": @"shield.lefthalf.filled"
        }
    ];

    __weak typeof(self) ws = self;
    ModeSelectSheetController *sheetVC = [[ModeSelectSheetController alloc] initWithTitle:@"选择默认运行模式"
                                                                                badgeText:badgeText
                                                                               badgeColor:badgeColor
                                                                              summaryText:summary
                                                                              warningText:(isHighRisk ? @"提示：C1 / C1X / C2 与 ≤iPhone 13 机型切正常模式有较高无服务风险。" : nil)
                                                                                  options:options
                                                                                 onSelect:^(NSString *modeKey) {
        ViewController *s = ws;
        if (!s) return;
        if (isHighRisk && [modeKey isEqualToString:@"full"]) {
            UIAlertController *cf = [UIAlertController alertControllerWithTitle:@"将默认模式设为「正常模式（高危）」？"
                message:[NSString stringWithFormat:@"当前设备为「%@」（%@），强行写入高通 X80 PRI 极可能导致无服务。\n\n确认切换默认首选模式？每次点「开启」时仍会弹窗让你核对。", name, machine]
                preferredStyle:UIAlertControllerStyleAlert];
            [cf addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [cf addAction:[UIAlertAction actionWithTitle:@"确认设为正常模式" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _2) {
                ViewController *s2 = ws;
                if (!s2) return;
                [NSUserDefaults.standardUserDefaults setObject:@"full" forKey:@"preferred_install_mode"];
                [s2 applyCompatInfo:c];
            }]];
            [s presentViewController:cf animated:YES completion:nil];
            return;
        }
        [NSUserDefaults.standardUserDefaults setObject:modeKey forKey:@"preferred_install_mode"];
        [s applyCompatInfo:c];
    }];
    [self presentModeSheet:sheetVC];
}

#pragma mark - 独立赞赏入口条（放在赞助商海报正上方，1 步弹半屏收款码）

- (UIView *)buildDonatePill {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:20.0 interactive:YES];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [card.heightAnchor constraintGreaterThanOrEqualToConstant:52].active = YES;

    SA_PressableRow *btn = [[SA_PressableRow alloc] init];
    btn.translatesAutoresizingMaskIntoConstraints = NO;
    btn.accessibilityLabel = @"请作者喝奶茶，赞赏支持";
    btn.accessibilityHint = @"弹出支付宝和微信收款码";
    [btn addTarget:self action:@selector(onOpenDonate) forControlEvents:UIControlEventTouchUpInside];

    UIView *iconBg = SA_MakeIconBadge(@"cup.and.saucer.fill", [UIColor systemOrangeColor], 30.0, 8.0);

    UILabel *tL = [[UILabel alloc] init];
    tL.text = @"请作者喝奶茶 · 赞赏";
    tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.0, UIFontWeightSemibold);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;

    UILabel *rL = [[UILabel alloc] init];
    rL.text = @"支付宝 / 微信";
    rL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    rL.adjustsFontForContentSizeCategory = YES;
    rL.textColor = CBNSub();
    rL.numberOfLines = 1;
    [rL setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:11.5 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    [arrow.widthAnchor constraintEqualToConstant:10].active = YES;
    [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconBg, tL, rL, arrow]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 10;
    row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;

    [btn.contentView addSubview:row];
    [card.contentView addSubview:btn];
    [NSLayoutConstraint activateConstraints:@[
        [btn.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [btn.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [btn.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [btn.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],
        [row.topAnchor constraintEqualToAnchor:btn.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:btn.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:btn.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:btn.contentView.trailingAnchor]
    ]];
    return card;
}

#pragma mark - 赞助商海报（原图零裁切 + 真 Liquid Glass 边框 18 / pad 5 -> 13）

- (UIView *)buildSponsorPosterCard {
    NSString *p = [[NSBundle mainBundle] pathForResource:@"sponsor_banner" ofType:@"jpg"];
    UIImage *img = p ? [UIImage imageWithContentsOfFile:p] : nil;
    if (!img) return nil;

    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:24.0 interactive:YES];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    SA_PressableRow *tap = [[SA_PressableRow alloc] init];
    tap.translatesAutoresizingMaskIntoConstraints = NO;
    tap.accessibilityTraits = UIAccessibilityTraitLink;
    tap.accessibilityLabel = @"第三方赞助商：小钢科技 GSM";
    [tap addTarget:self action:@selector(onOpenSponsor) forControlEvents:UIControlEventTouchUpInside];
    UIView *cv = tap.contentView;

    UIView *imgWrap = [[UIView alloc] init];
    // 同心圆角：外卡 24 - padding 6 = 内图 18
    SA_ApplySquircle(imgWrap, 18.0);
    imgWrap.clipsToBounds = YES;
    imgWrap.backgroundColor = [UIColor secondarySystemFillColor];
    imgWrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageView *imgV = [[UIImageView alloc] initWithImage:img];
    // 严格完整展示原版赞助商海报，不裁切任何边缘文字
    imgV.contentMode = UIViewContentModeScaleAspectFit;
    imgV.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:imgV];

    UIView *dim = [[UIView alloc] init];
    dim.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return (tc.userInterfaceStyle == UIUserInterfaceStyleDark)
            ? [UIColor colorWithWhite:0.0 alpha:0.08]
            : [UIColor clearColor];
    }];
    dim.translatesAutoresizingMaskIntoConstraints = NO;
    [imgWrap addSubview:dim];

    UIView *badge = SA_MakeBadgePill(@"赞助 · 第三方", [UIColor whiteColor], [UIColor colorWithWhite:0.0 alpha:0.50], NULL);

    [cv addSubview:imgWrap];
    [imgWrap addSubview:badge];
    [card.contentView addSubview:tap];

    CGFloat ratio = (img.size.width > 0.0) ? (img.size.height / img.size.width) : (2.0 / 3.0);
    [NSLayoutConstraint activateConstraints:@[
        [tap.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [tap.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [tap.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [tap.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor],

        [imgWrap.topAnchor constraintEqualToAnchor:cv.topAnchor constant:6],
        [imgWrap.bottomAnchor constraintEqualToAnchor:cv.bottomAnchor constant:-6],
        [imgWrap.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:6],
        [imgWrap.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-6],
        [imgWrap.heightAnchor constraintEqualToAnchor:imgWrap.widthAnchor multiplier:ratio],

        [imgV.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [imgV.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [imgV.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [imgV.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [dim.topAnchor constraintEqualToAnchor:imgWrap.topAnchor],
        [dim.bottomAnchor constraintEqualToAnchor:imgWrap.bottomAnchor],
        [dim.leadingAnchor constraintEqualToAnchor:imgWrap.leadingAnchor],
        [dim.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor],

        [badge.topAnchor constraintEqualToAnchor:imgWrap.topAnchor constant:7],
        [badge.trailingAnchor constraintEqualToAnchor:imgWrap.trailingAnchor constant:-7]
    ]];
    return card;
}

#pragma mark - 底部独立署名与开源协议区（与赞赏彻底分离）

- (UIView *)buildFooterAttribution {
    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.alignment = UIStackViewAlignmentCenter;
    st.spacing = 1;
    st.layoutMargins = UIEdgeInsetsMake(6, 8, 6, 8);
    st.layoutMarginsRelativeArrangement = YES;

    NSString *verText = [NSString stringWithFormat:@"v%@ (build %@) · 纯本地无联网\n开源免费 (GPL-3.0) · biglod · github.com/biglod/iphone18promax5ga",
                         [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
    UILabel *verL = [[UILabel alloc] init];
    verL.text = verText;
    verL.font = SA_DynamicFont(UIFontTextStyleCaption2, 10.5, UIFontWeightRegular);
    verL.adjustsFontForContentSizeCategory = YES;
    verL.textColor = [UIColor tertiaryLabelColor];
    verL.textAlignment = NSTextAlignmentCenter;
    verL.numberOfLines = 2;
    [st addArrangedSubview:verL];

    UIButtonConfiguration *bCfg = [UIButtonConfiguration plainButtonConfiguration];
    bCfg.title = @"开源协议与版权声明";
    bCfg.baseForegroundColor = CBNBlue();
    bCfg.image = [UIImage systemImageNamed:@"checkmark.shield" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11.0 weight:UIFontWeightSemibold]];
    bCfg.imagePadding = 4.0;
    bCfg.contentInsets = NSDirectionalEdgeInsetsMake(4, 12, 4, 12);
    UIFont *bf = SA_DynamicFont(UIFontTextStyleCaption1, 11.5, UIFontWeightMedium);
    bCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = bf;
        return out;
    };
    UIButton *bLic = [UIButton buttonWithConfiguration:bCfg primaryAction:nil];
    [bLic.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [bLic addTarget:self action:@selector(onOpenLicense) forControlEvents:UIControlEventTouchUpInside];
    [st addArrangedSubview:bLic];
    return st;
}

#pragma mark - 状态刷新与运营商选择

- (SimCardBox *)boxForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _box1 : _box2; }
- (NSString *)manualTypeForSlot:(NSString *)s { return [s isEqualToString:@"1"] ? _manualType1 : _manualType2; }
- (void)setManualType:(NSString *)t forSlot:(NSString *)s {
    if ([s isEqualToString:@"1"]) _manualType1 = t; else _manualType2 = t;
}

- (void)refreshBothSlotsReadOnly {
    if (self.refreshInFlight) {
        self.pendingRefresh = YES;
        return;
    }
    self.refreshInFlight = YES;
    @try {
        BOOL accessOK = self.lastGrantOK;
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

        NSString *m1 = self.manualType1;
        NSString *m2 = self.manualType2;
        NSUInteger gen = self.refreshGeneration + 1;
        self.refreshGeneration = gen;
        NSDictionary *st1 = nil, *st2 = nil;
        @try {
            if (accessOK) {
                st1 = [eng statusWithSlot:@"1" carrierType:m1];
                st2 = [eng statusWithSlot:@"2" carrierType:m2];
                if (![st1[@"ov_readable"] boolValue] && ![st2[@"ov_readable"] boolValue]) {
                    accessOK = [eng ensureSystemAccess];
                    if (accessOK) {
                        st1 = [eng statusWithSystemGrantForSlot:@"1" carrierType:m1];
                        st2 = [eng statusWithSystemGrantForSlot:@"2" carrierType:m2];
                    }
                }
            } else {
                st1 = [eng statusWithSlot:@"1" carrierType:m1];
                st2 = [eng statusWithSlot:@"2" carrierType:m2];
            }
        } @catch (__unused NSException *e) {}
        self.lastGrantOK = accessOK;

        NSDictionary *compatNow = [eng deviceCompatibilityInfo];
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s) return;
            s.refreshInFlight = NO;
            if (s->_refreshControl.isRefreshing) [s->_refreshControl endRefreshing];
            BOOL replay = s.pendingRefresh;
            s.pendingRefresh = NO;
            if (!s->_isBusy && gen == s.refreshGeneration) {
                [s updateRadioLabel];
                if (compatNow) [s applyCompatInfo:compatNow];
                if (st1) [s applyStatus:st1 toSlot:@"1"];
                if (st2) [s applyStatus:st2 toSlot:@"2"];
            }
            if (replay && !s->_isBusy) {
                dispatch_async(s->workQueue, ^{
                    ViewController *s2 = ws;
                    if (s2) [s2 refreshBothSlotsReadOnly];
                });
            }
        });
    } @catch (__unused NSException *ex) {
        self.refreshInFlight = NO;
        self.pendingRefresh = NO;
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s && s->_refreshControl.isRefreshing) [s->_refreshControl endRefreshing];
        });
    }
}

- (void)applyStatus:(NSDictionary *)st toSlot:(NSString *)slot {
    SimCardBox *b = [self boxForSlot:slot];
    if (!b || ![st isKindOfClass:[NSDictionary class]]) return;

    NSString *cType = st[@"carrier_type"] ?: @"unknown";
    NSString *title = [eng carrierTitleForType:cType];
    if ([cType isEqualToString:@"unknown"]) title = @"未识别";

    BOOL ready = [st[@"ok"] boolValue];
    BOOL legacyReady = [st[@"legacy_compat"] boolValue];
    BOOL roamReady = [st[@"roam_sa"] boolValue];
    BOOL linkConflict = [st[@"link_conflict"] boolValue];
    BOOL linkSplitReady = [st[@"link_split_ready"] boolValue];
    NSString *linkNote = [st[@"link_note"] isKindOfClass:[NSString class]] ? st[@"link_note"] : @"";
    BOOL priVerMissing = [st[@"pri_version_missing"] boolValue];
    BOOL ovRead = [st[@"ov_readable"] boolValue];

    NSString *newStatusText = ready
        ? (roamReady ? @"漫游 5G SA 已开启" : (legacyReady ? @"兼容模式已开启" : @"已开启 5G/5GA"))
        : (linkConflict ? @"主/副软链不一致" : (priVerMissing ? @"检测到配置（PRI 未声明）" : (!ovRead ? @"待授权读取" : @"未开启")));
    UIColor *newColor = ready ? CBNGreen() : ((linkConflict || priVerMissing || !ovRead) ? [UIColor systemOrangeColor] : CBNSub());
    NSString *newIcon = ready ? @"checkmark.circle.fill" : (linkConflict ? @"exclamationmark.triangle.fill" : (priVerMissing ? @"exclamationmark.circle" : (!ovRead ? @"arrow.clockwise" : @"circle")));

    BOOL changed = ![b.titleLabel.text isEqualToString:title] || ![b.statusLabel.text isEqualToString:newStatusText];
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:13.5 weight:UIFontWeightSemibold];
    void (^applyText)(void) = ^{
        b.titleLabel.text = title;
        b.statusIcon.image = [UIImage systemImageNamed:newIcon withConfiguration:stIc];
        b.statusIcon.tintColor = newColor;
        b.statusLabel.text = newStatusText;
        b.statusLabel.textColor = newColor;
        UIView *stContainer = b.statusLabel.superview;
        stContainer.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ %@，%@", slot, title, newStatusText];
    };
    if (changed && !UIAccessibilityIsReduceMotionEnabled()) {
        [UIView transitionWithView:b.cardView duration:0.20 options:(UIViewAnimationOptionTransitionCrossDissolve | UIViewAnimationOptionAllowUserInteraction) animations:applyText completion:nil];
    } else {
        applyText();
    }

    NSString *newChangeKey = [self menuKeyForSlot:slot];
    if (!b.changeBtn.isHeld && ![newChangeKey isEqualToString:b.changeMenuKey]) {
        b.changeBtn.menu = [self carrierMenuForSlot:slot];
        b.changeMenuKey = newChangeKey;
    }
    NSString *newPlmnKey = [self plmnKeyForSlot:slot];
    if (!b.plmnBtn.isHeld && ![newPlmnKey isEqualToString:b.plmnMenuKey]) {
        [self updatePLMNPillForBox:b slot:slot];
    }

    NSString *ovVer = [st[@"ov_version"] isKindOfClass:[NSString class]] ? st[@"ov_version"] : @"";
    NSString *simMc = st[@"sim_mccmnc"] ?: @"";
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    if (ready) {
        if (legacyReady) [parts addObject:@"原生 PRI"];
        else if (ovVer.length) [parts addObject:ovVer];
        if (st[@"sa_switch_on"] != nil) {
            [parts addObject:([st[@"sa_switch_on"] boolValue] ? @"独立5G" : @"⚠️ 独立5G隐藏")];
        }
        if (st[@"vonr_on"] != nil) {
            [parts addObject:([st[@"vonr_on"] boolValue] ? @"VoNR" : @"VoNR隐藏")];
        }
        if (linkSplitReady) {
            [parts addObject:(linkNote.length ? linkNote : @"主副文件不同")];
        }
    } else {
        if (linkConflict) {
            [parts addObject:(linkNote.length ? linkNote : @"主副配置差异")];
            [parts addObject:@"点「开启」同步"];
        } else {
            if (priVerMissing) {
                NSString *expPri = [st[@"expected_pri_version"] isKindOfClass:[NSString class]] ? st[@"expected_pri_version"] : @"";
                if (expPri.length) [parts addObject:[NSString stringWithFormat:@"预期 %@", expPri]];
            }
            if (simMc.length) [parts addObject:[NSString stringWithFormat:@"识别码 %@", simMc]];
            if (ovVer.length) [parts addObject:ovVer];
            if (!simMc.length && ovRead) [parts addObject:@"可点右上「更改」手动选择"];
            if (!ovRead) [parts addObject:@"下拉或点右上刷新重试"];
        }
    }
    NSString *sub = [parts componentsJoinedByString:@" · "];
    NSString *shown = sub.length ? sub : @" ";
    if (![b.subStatusLabel.text isEqualToString:shown]) b.subStatusLabel.text = shown;
    b.subStatusLabel.hidden = NO;
}

- (NSString *)plmnKeyForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    return [NSString stringWithFormat:@"%@|%@|%@", manualNow, cType, curPlmn];
}

- (NSString *)menuKeyForSlot:(NSString *)slot {
    return [self plmnKeyForSlot:slot];
}

- (void)updatePLMNPillForBox:(SimCardBox *)box slot:(NSString *)slot {
    if (!box || !box.plmnBtn) return;
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    BOOL isAuto = ![curPlmn length] || [curPlmn isEqualToString:@"auto"];
    UIColor *fg = isAuto ? CBNSub() : CBNBlue();
    UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
    cfg.title = [NSString stringWithFormat:@"PLMN %@", isAuto ? @"自动" : curPlmn];
    cfg.baseForegroundColor = fg;
    cfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:8 weight:UIFontWeightBold]];
    cfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    cfg.imagePadding = 2.5;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 8, 6, 2);
    UIFont *pf = SA_DynamicFont(UIFontTextStyleCaption1, 11.5, UIFontWeightMedium);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = pf;
        return out;
    };
    box.plmnBtn.configuration = cfg;
    box.plmnBtn.menu = [self plmnMenuForSlot:slot];
    box.plmnMenuKey = [self plmnKeyForSlot:slot];
    box.plmnBtn.accessibilityLabel = [NSString stringWithFormat:@"卡 %@ PLMN 归属域，当前%@", slot, isAuto ? @"自动" : curPlmn];
}

- (UIMenu *)plmnMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    NSString *cType = [eng normalizeCarrierType:(manualNow.length ? manualNow : nil) forSlot:slot];
    NSString *curPlmn = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", slot]] ?: @"auto";
    __weak typeof(self) ws = self;

    NSMutableArray *entries = [NSMutableArray array];
    if ([cType isEqualToString:@"unicom"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"unicom"],
            @[@"46001（常用）", @"46001", @"unicom"],
            @[@"46009", @"46009", @"unicom"],
            @[@"46006", @"46006", @"unicom"],
            @[@"46010", @"46010", @"unicom"]
        ]];
    } else if ([cType isEqualToString:@"cuniq"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"cuniq"],
            @[@"45407（CUniq HK）", @"45407", @"cuniq"]
        ]];
    } else if ([cType isEqualToString:@"singtel"]) {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @"singtel"],
            @[@"52501（Singtel）", @"52501", @"singtel"]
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
    } else if ([cType isEqualToString:@"hkroam"]) {
        [entries addObject:@[@"自动（保留原卡归属域）", @"auto", @"hkroam"]];
    } else {
        [entries addObjectsFromArray:@[
            @[@"自动（跟随 SIM）", @"auto", @""],
            @[@"联通 46001", @"46001", @"unicom"],
            @[@"联通 46009", @"46009", @"unicom"],
            @[@"CUniq HK 45407", @"45407", @"cuniq"],
            @[@"Singtel 52501", @"52501", @"singtel"],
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
            SA_HapticSelect();
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            [s updatePLMNPillForBox:curBox slot:slot];
            curBox.changeBtn.menu = [s carrierMenuForSlot:slot];
            curBox.changeMenuKey = [s menuKeyForSlot:slot];
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
            NSString *tipMsg = [val isEqualToString:@"auto"]
                ? @"已恢复为「自动」归属域。若需要生效，请点「开启 5G/5GA」写入并关机等屏幕全黑约 10 秒再开机。"
                : [NSString stringWithFormat:@"已保存 PLMN %@ 并对齐 IMS 归属域。请点「开启 5G/5GA」写入并【手动关机等屏幕全黑约 10 秒再开机】测试。", val];
            [s showAlert:@"PLMN 设置已保存" msg:tipMsg];
        }];
        act.state = [val isEqualToString:curPlmn] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [plmnActions addObject:act];
    }
    UIImage *plmnIcon = [UIImage systemImageNamed:@"antenna.radiowaves.left.and.right"];
    NSString *plmnTitle = [NSString stringWithFormat:@"PLMN 归属域（%@）", [curPlmn isEqualToString:@"auto"] ? @"自动" : curPlmn];
    return [UIMenu menuWithTitle:plmnTitle image:plmnIcon identifier:nil options:0 children:plmnActions];
}

- (UIMenu *)carrierMenuForSlot:(NSString *)slot {
    NSString *manualNow = [self manualTypeForSlot:slot] ?: @"";
    __weak typeof(self) ws = self;

    NSArray *mainlandPairs = @[
        @[@"自动识别", @""],
        @[@"中国移动", @"cmcc"],
        @[@"中国联通", @"unicom"],
        @[@"中国电信", @"telecom"],
        @[@"中国广电", @"cbn"]
    ];
    NSMutableArray<UIAction *> *carrierActions = [NSMutableArray array];
    for (NSArray *pair in mainlandPairs) {
        NSString *title = pair[0], *val = pair[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:(val.length ? val : nil) forSlot:slot];
            SA_HapticSelect();
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [carrierActions addObject:act];
    }

    NSArray *hkPairs = @[
        @[@"CUniq HK（45407）", @"cuniq", @"贡献：PR #5 · chengbaojian6676-arch"],
        @[@"港澳漫游 5G SA（CMHK / CTM）", @"hkroam", @"方案致谢：taotao5/CarrierSA"],
        @[@"Singtel 新加坡（52501）", @"singtel", @"贡献：chengbaojian6676-arch · 测试：edwardluo2025-wq"]
    ];
    NSMutableArray<UIAction *> *hkActions = [NSMutableArray array];
    for (NSArray *pair in hkPairs) {
        NSString *title = pair[0], *val = pair[1], *credit = pair[2];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *s = ws;
            if (!s) return;
            [s setManualType:val forSlot:slot];
            SA_HapticSelect();
            SimCardBox *curBox = [s boxForSlot:slot];
            curBox.changeMenuKey = nil;
            curBox.plmnMenuKey = nil;
            dispatch_async(s->workQueue, ^{
                ViewController *s2 = ws;
                if (s2) [s2 refreshBothSlotsReadOnly];
            });
        }];
        act.subtitle = credit;
        act.state = [manualNow isEqualToString:val] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [hkActions addObject:act];
    }
    UIMenu *hkGroup = [UIMenu menuWithTitle:@"港澳及海外运营商" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:hkActions];
    UIMenu *plmnMenu = [self plmnMenuForSlot:slot];
    UIMenu *carrierGroup = [UIMenu menuWithTitle:@"" image:nil identifier:nil options:UIMenuOptionsDisplayInline children:carrierActions];
    return [UIMenu menuWithTitle:[NSString stringWithFormat:@"卡 %@ 运营商与归属域", slot] children:@[carrierGroup, hkGroup, plmnMenu]];
}

#pragma mark - 开启 / 恢复 操作流（半屏模式选择 Sheet + 弱引用安全）

- (void)setBusyUI:(BOOL)busy {
    _isBusy = busy;
    self.navigationItem.rightBarButtonItem.enabled = !busy;
    for (SimCardBox *b in @[_box1, _box2]) {
        b.installBtn.enabled = !busy;
        b.restoreBtn.enabled = !busy;
        b.changeBtn.enabled = !busy;
        b.plmnBtn.enabled = !busy;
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

- (void)presentModeSheet:(ModeSelectSheetController *)sheetVC {
    UISheetPresentationController *sheet = sheetVC.sheetPresentationController;
    if (sheet) {
        sheet.detents = @[
            [UISheetPresentationControllerDetent mediumDetent],
            [UISheetPresentationControllerDetent largeDetent]
        ];
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28.0;
    }
    [self presentViewController:sheetVC animated:YES completion:nil];
}

- (void)onInstallTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSDictionary *compat = [eng deviceCompatibilityInfo];
    NSString *slot = (sender.tag == 201) ? @"1" : @"2";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    if ([cType isEqualToString:@"unknown"]) {
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「更改」，选择对应运营商（移动 / 联通 / 电信 / 广电 / CUniq HK / Singtel）或「港澳漫游 5G SA」后再开启。"];
        return;
    }
    NSString *otherSlot = [slot isEqualToString:@"1"] ? @"2" : @"1";
    NSString *otherType = [eng normalizeCarrierType:[self manualTypeForSlot:otherSlot] forSlot:otherSlot];
    BOOL sameCarrier = (![cType isEqualToString:@"unknown"] && [cType isEqualToString:otherType]);
    NSString *pref1 = [NSUserDefaults.standardUserDefaults stringForKey:[@"plmn_pref_" stringByAppendingString:slot]];
    NSString *pref2 = [NSUserDefaults.standardUserDefaults stringForKey:[@"plmn_pref_" stringByAppendingString:otherSlot]];
    NSString *prefWarn = CBNPreferenceConflict(cType, otherType, pref1, pref2);

    NSString *title = [eng carrierTitleForType:cType];
    NSString *recMode = compat[@"recommendedMode"] ?: @"compat";
    NSString *prefMode = [self preferredInstallMode];
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    BOOL isHighRisk = [risk isEqualToString:@"high_risk"];
    BOOL isCaution = [risk isEqualToString:@"caution"];
    BOOL recFull = [recMode isEqualToString:@"full"];
    BOOL preferFullFirst = [prefMode isEqualToString:@"full"] || ([prefMode isEqualToString:@"auto"] && recFull);
    BOOL isRoam = [cType isEqualToString:@"hkroam"];
    NSString *friendly = compat[@"friendlyName"] ?: compat[@"machine"] ?: @"当前设备";
    NSString *machine = compat[@"machine"] ?: @"未知";
    NSString *reason = compat[@"reason"] ?: @"";

    NSMutableArray<NSString *> *warns = [NSMutableArray array];
    if (prefWarn.length) [warns addObject:[NSString stringWithFormat:@"⚠️ %@", prefWarn]];
    if (sameCarrier) [warns addObject:@"提示：两张卡同属该运营商，更改可能同时影响两条线路。"];
    NSString *warnText = warns.count ? [warns componentsJoinedByString:@"\n"] : nil;

    NSString *badgeText = isHighRisk ? @"高危机型 · 推荐兼容模式" : (isCaution ? @"推荐兼容模式" : @"推荐正常模式");
    UIColor *badgeColor = isHighRisk ? [UIColor systemRedColor] : (isCaution ? [UIColor systemOrangeColor] : CBNGreen());
    NSString *sheetTitle = isRoam
        ? [NSString stringWithFormat:@"卡 %@ · 港澳漫游 5G SA", slot]
        : [NSString stringWithFormat:@"开启卡 %@（%@）", slot, title];

    NSMutableArray<NSDictionary *> *options = [NSMutableArray array];
    if (isRoam) {
        [options addObject:@{
            @"key": @"auto",
            @"title": (isHighRisk ? @"仍要尝试开启港澳漫游" : @"立即开启港澳漫游 5G SA"),
            @"subtitle": @"保留原卡 Overlay（VoLTE/IMS/APN 不变），挂载 NonPublicNetwork.bundle 高通 PRI 并开启 SA on Wi-Fi。",
            @"tag": (isHighRisk ? @"高危" : @"推荐"),
            @"tagColor": (isHighRisk ? [UIColor systemRedColor] : CBNGreen()),
            @"accent": (isHighRisk ? [UIColor systemRedColor] : CBNBlue()),
            @"icon": @"globe.asia.australia.fill",
            @"destructive": @(isHighRisk)
        }];
    } else {
        NSDictionary *fullOpt = @{
            @"key": @"full",
            @"title": @"正常模式开启",
            @"subtitle": isHighRisk
                ? @"强行写入高通 X80 官方 Overlay 与 PRI；对 C1/C1X/C2 等基带极可能导致无服务。"
                : (recFull
                    ? @"写入官方 Overlay 与匹配 PRI，完整启用 5G/5GA、独立 5G 与 VoNR。"
                    : @"写入官方 Overlay 与 PRI（同 v1.4.5），部分机型速率更高，少数情况可能掉信号。"),
            @"tag": [prefMode isEqualToString:@"full"] ? @"已选" : (isHighRisk ? @"高危" : (recFull ? @"推荐" : @"自选")),
            @"tagColor": [prefMode isEqualToString:@"full"] ? CBNBlue() : (isHighRisk ? [UIColor systemRedColor] : (recFull ? CBNGreen() : [UIColor systemOrangeColor])),
            @"accent": isHighRisk ? [UIColor systemRedColor] : (recFull ? CBNBlue() : [UIColor systemOrangeColor]),
            @"icon": isHighRisk ? @"exclamationmark.triangle.fill" : (recFull ? @"bolt.fill" : @"bolt.badge.a.fill"),
            @"destructive": @(isHighRisk || !recFull)
        };
        NSDictionary *compatOpt = @{
            @"key": @"compat",
            @"title": @"兼容模式开启",
            @"subtitle": @"保留本机原生 PRI 与软链不动，仅开启 5G / SA / VoNR / NRCA 开关。",
            @"tag": [prefMode isEqualToString:@"compat"] ? @"已选" : (!recFull ? @"推荐" : @"保守"),
            @"tagColor": [prefMode isEqualToString:@"compat"] ? CBNBlue() : (!recFull ? CBNGreen() : CBNSub()),
            @"accent": (recFull ? [UIColor systemTealColor] : CBNBlue()),
            @"icon": @"shield.lefthalf.filled"
        };
        if (preferFullFirst) {
            [options addObject:fullOpt];
            [options addObject:compatOpt];
        } else {
            [options addObject:compatOpt];
            [options addObject:fullOpt];
        }
    }

    __weak typeof(self) ws = self;
    ModeSelectSheetController *sheetVC = [[ModeSelectSheetController alloc] initWithTitle:sheetTitle
                                                                                badgeText:badgeText
                                                                               badgeColor:badgeColor
                                                                              summaryText:reason
                                                                              warningText:warnText
                                                                                  options:options
                                                                                 onSelect:^(NSString *modeKey) {
        ViewController *s = ws;
        if (!s) return;
        // 高危机型选择正常模式时，严格保留红字二次确认弹窗
        if (isHighRisk && !isRoam && [modeKey isEqualToString:@"full"]) {
            UIAlertController *cf = [UIAlertController alertControllerWithTitle:@"确认强行写入正常模式？"
                message:[NSString stringWithFormat:@"当前设备为「%@」（%@），强行写入高通 X80 PRI 与官方 Overlay 极可能导致无服务或掉基带。\n\n写入前会自动备份；若异常请立即点「恢复」并手动关机等 10 秒再开机。", friendly, machine]
                preferredStyle:UIAlertControllerStyleAlert];
            [cf addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
            [cf addAction:[UIAlertAction actionWithTitle:@"确认强行写入" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _2) {
                if (ws) [ws runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:@"full"];
            }]];
            [s presentViewController:cf animated:YES completion:nil];
            return;
        }
        [s runSlotOperation:slot isRestore:NO type:cType includeShared:NO modeOverride:modeKey];
    }];
    [self presentModeSheet:sheetVC];
}

- (void)onRestoreTapped:(UIButton *)sender {
    if (_isBusy) return;
    NSString *slot = (sender.tag == 301) ? @"1" : @"2";
    NSString *otherSlot = [slot isEqualToString:@"1"] ? @"2" : @"1";
    NSString *cType = [eng normalizeCarrierType:[self manualTypeForSlot:slot] forSlot:slot];
    NSString *otherType = [eng normalizeCarrierType:[self manualTypeForSlot:otherSlot] forSlot:otherSlot];
    NSString *title = [eng carrierTitleForType:cType];
    BOOL sameCarrier = [@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"] containsObject:cType] && [cType isEqualToString:otherType];
    __weak typeof(self) ws = self;
    if (sameCarrier) {
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@（%@）", slot, title ?: @""]
            message:[NSString stringWithFormat:@"两张卡均使用「%@」，恢复可能影响另一条线路，请选择范围（恢复前自动保存安全点）。", title ?: @""]
            preferredStyle:UIAlertControllerStyleActionSheet];
        [sheet addAction:[UIAlertAction actionWithTitle:@"连同双卡共享配置一起恢复（推荐）" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:YES modeOverride:@"auto"];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"仅还原当前卡软链" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO modeOverride:@"auto"];
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
        sheet.popoverPresentationController.sourceView = sender;
        sheet.popoverPresentationController.sourceRect = sender.bounds;
        [self presentViewController:sheet animated:YES completion:nil];
        return;
    }
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 原生配置？", slot]
        message:[NSString stringWithFormat:@"只还原卡 %@（%@）的软链与配置，不回滚另一张卡（恢复前自动保存安全点）。完成后请【手动关机再开机】。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runSlotOperation:slot isRestore:YES type:cType includeShared:NO modeOverride:@"auto"];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runSlotOperation:(NSString *)slot isRestore:(BOOL)isRestore type:(NSString *)cType includeShared:(BOOL)includeShared modeOverride:(NSString *)modeOverride {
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
                        [sMain showAlert:@"未取得读写权限"
                                     msg:[NSString stringWithFormat:@"手机配置未被改动。\n\n状态：%@\n\n建议：保持前台亮屏、退出后台同类工具，稍等 10 秒重试或重启一次手机；仍卡住请点「查看日志摘要」排查。", stTxt]
                             actionTitle:@"查看日志摘要"
                           actionHandler:^{ [ws onOpenLogs]; }];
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
                ? [engRef restoreForSlot:slot carrierType:cType includeSharedOverlay:includeShared error:&err]
                : [engRef installForSlot:slot carrierType:cType modeOverride:modeOverride error:&err];
            NSString *reason = err.localizedDescription ?: @"";

            dispatch_async(dispatch_get_main_queue(), ^{
                ViewController *sMain = ws;
                if (!sMain) return;
                [sMain finishBusyAndRefresh];
                SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
                if (isRestore) {
                    if (ok) {
                        [sMain showAlert:(includeShared ? @"本卡与共享配置已恢复" : @"本卡已恢复原生配置")
                                     msg:[NSString stringWithFormat:@"卡 %@ 已还原，并已自动保存 pre_restore_* 安全点。\n\n请【手动关机等屏幕全黑约 10 秒再开机】生效，等待 1～2 分钟注册网络。", slot]];
                    } else {
                        [sMain showAlert:@"恢复未完成"
                                     msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")
                             actionTitle:@"查看日志摘要"
                           actionHandler:^{ [ws onOpenLogs]; }];
                    }
                } else if (ok) {
                    [sMain showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                                 msg:@"配置已写入并锁定。\n\n请【手动关机等屏幕全黑约 10 秒再开机】，并在「语音与数据」选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。"];
                } else {
                    [sMain showAlert:@"写入未完成"
                                 msg:[NSString stringWithFormat:@"原因：%@\n\n如提示已恢复原状则配置未被改坏。可点「查看日志摘要」分享排查。", reason.length ? reason : @"未知原因"]
                         actionTitle:@"查看日志摘要"
                       actionHandler:^{ [ws onOpenLogs]; }];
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
    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        if (ws) [ws refreshBothSlotsReadOnly];
    });
}

#pragma mark - 跳转与弹窗

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    [self showAlert:title msg:msg actionTitle:nil actionHandler:nil];
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg actionTitle:(nullable NSString *)actTitle actionHandler:(nullable void (^)(void))handler {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    if (actTitle.length && handler) {
        [a addAction:[UIAlertAction actionWithTitle:actTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            handler();
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onOpenSponsor {
    NSURL *url = [NSURL URLWithString:@"https://www.xgkjgsm.com"];
    if (!url) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"前往第三方赞助商官网"
                                                              message:@"将在 Safari 中打开 xgkjgsm.com。\n\n本广告为第三方赞助展示，与本开源工具无隶属关系；交易与服务风险请自行判断。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"打开 Safari" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onOpenDonate {
    [DonateViewController presentSheetFromViewController:self];
}

- (void)onOpenLicense {
    UIViewController *licVC = [ToolsViewController makeLicenseViewController];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:licVC];
    nav.navigationBar.tintColor = CBNBlue();
    UISheetPresentationController *sheet = nav.sheetPresentationController;
    if (sheet) {
        sheet.detents = @[[UISheetPresentationControllerDetent largeDetent]];
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28.0;
    }
    [self presentViewController:nav animated:YES completion:nil];
}

- (ToolsViewController *)findToolsController {
    UITabBarController *tbc = self.tabBarController;
    if (tbc && tbc.viewControllers.count > 1 && [tbc.viewControllers[1] isKindOfClass:[UINavigationController class]]) {
        UINavigationController *toolsNav = (UINavigationController *)tbc.viewControllers[1];
        UIViewController *root = toolsNav.viewControllers.firstObject;
        if ([root isKindOfClass:[ToolsViewController class]]) return (ToolsViewController *)root;
    }
    return nil;
}

- (void)onOpenLogs {
    ToolsViewController *toolsVC = [self findToolsController];
    if (toolsVC && self.tabBarController) {
        self.tabBarController.selectedIndex = 1;
        [toolsVC openLogs];
        return;
    }
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)jumpToToolsGuideTopic:(nullable NSString *)topicId {
    ToolsViewController *toolsVC = [self findToolsController];
    if (toolsVC && self.tabBarController) {
        self.tabBarController.selectedIndex = 1;
        [toolsVC openGuideTopic:topicId];
        return;
    }
    [self.navigationController pushViewController:[[GuideViewController alloc] initWithInitialTopicId:topicId] animated:YES];
}

@end
