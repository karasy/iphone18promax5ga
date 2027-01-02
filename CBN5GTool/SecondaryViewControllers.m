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

#import "SecondaryViewControllers.h"
#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"
#import <objc/message.h>

#pragma mark - 原生半屏模式选择 Sheet

@implementation ModeSelectSheetController {
    NSString *_headerTitle;
    NSString *_badgeText;
    UIColor *_badgeColor;
    NSString *_summaryText;
    NSString *_warningText;
    NSArray<NSDictionary *> *_options;
    void (^_onSelect)(NSString *modeKey);
}

- (instancetype)initWithTitle:(NSString *)title
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  summaryText:(NSString *)summaryText
                  warningText:(nullable NSString *)warningText
                      options:(NSArray<NSDictionary *> *)options
                     onSelect:(void (^)(NSString *modeKey))onSelect {
    self = [super init];
    if (self) {
        _headerTitle = title ?: @"选择开启模式";
        _badgeText = badgeText ?: @"";
        _badgeColor = badgeColor ?: CBNBlue();
        _summaryText = summaryText ?: @"";
        _warningText = warningText;
        _options = options ?: @[];
        _onSelect = [onSelect copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    SA_InstallAmbientBackdrop(self.view);

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.backgroundColor = [UIColor clearColor];
    scroll.alwaysBounceVertical = YES;
    scroll.showsVerticalScrollIndicator = NO;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 12;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    UILabel *titleL = [[UILabel alloc] init];
    titleL.text = _headerTitle;
    titleL.font = SA_DynamicFont(UIFontTextStyleTitle3, 20.0, UIFontWeightBold);
    titleL.adjustsFontForContentSizeCategory = YES;
    titleL.textColor = CBNInk();
    titleL.numberOfLines = 0;
    [stack addArrangedSubview:titleL];

    if (_badgeText.length) {
        UIView *pill = SA_MakeBadgePill(_badgeText, _badgeColor, [_badgeColor colorWithAlphaComponent:0.14], NULL);
        UIStackView *pillRow = [[UIStackView alloc] initWithArrangedSubviews:@[pill, [UIView new]]];
        pillRow.axis = UILayoutConstraintAxisHorizontal;
        [stack addArrangedSubview:pillRow];
    }

    if (_warningText.length) {
        SA_GlassCard *warnCard = [[SA_GlassCard alloc] initWithRadius:14.0 interactive:NO];
        UILabel *wL = [[UILabel alloc] init];
        wL.text = _warningText;
        wL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightMedium);
        wL.adjustsFontForContentSizeCategory = YES;
        wL.textColor = [UIColor systemOrangeColor];
        wL.numberOfLines = 0;
        wL.translatesAutoresizingMaskIntoConstraints = NO;
        [warnCard.contentView addSubview:wL];
        warnCard.contentView.backgroundColor = [[UIColor systemOrangeColor] colorWithAlphaComponent:0.10];
        [NSLayoutConstraint activateConstraints:@[
            [wL.topAnchor constraintEqualToAnchor:warnCard.contentView.topAnchor constant:10],
            [wL.bottomAnchor constraintEqualToAnchor:warnCard.contentView.bottomAnchor constant:-10],
            [wL.leadingAnchor constraintEqualToAnchor:warnCard.contentView.leadingAnchor constant:12],
            [wL.trailingAnchor constraintEqualToAnchor:warnCard.contentView.trailingAnchor constant:-12]
        ]];
        [stack addArrangedSubview:warnCard];
    }

    if (_summaryText.length) {
        UILabel *sumL = [[UILabel alloc] init];
        sumL.text = _summaryText;
        sumL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
        sumL.adjustsFontForContentSizeCategory = YES;
        sumL.textColor = CBNSub();
        sumL.numberOfLines = 0;
        [stack addArrangedSubview:sumL];
    }

    UIStackView *optList = [[UIStackView alloc] init];
    optList.axis = UILayoutConstraintAxisVertical;
    optList.spacing = 10;
    for (NSUInteger i = 0; i < _options.count; i++) {
        NSDictionary *opt = _options[i];
        SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:18.0 interactive:YES];
        SA_PressableRow *btn = [[SA_PressableRow alloc] init];
        btn.tag = (NSInteger)i;
        btn.usesSubtleScale = YES;
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        [btn addTarget:self action:@selector(onOptionTapped:) forControlEvents:UIControlEventTouchUpInside];

        UIColor *accent = opt[@"accent"] ?: CBNBlue();
        NSString *sym = opt[@"icon"] ?: @"bolt.fill";
        UIView *iconBg = SA_MakeIconBadge(sym, accent, 32.0, 9.0);

        NSString *optTitle = opt[@"title"] ?: @"";
        NSString *optSub = opt[@"subtitle"] ?: @"";
        NSString *tagTxt = opt[@"tag"] ?: @"";
        UIColor *tagCol = opt[@"tagColor"] ?: accent;

        UILabel *tL = [[UILabel alloc] init];
        tL.text = optTitle;
        tL.font = SA_DynamicFont(UIFontTextStyleHeadline, 16.0, UIFontWeightSemibold);
        tL.adjustsFontForContentSizeCategory = YES;
        tL.textColor = [opt[@"destructive"] boolValue] ? [UIColor systemRedColor] : CBNInk();
        tL.numberOfLines = 0;
        [tL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[tL]];
        titleRow.axis = UILayoutConstraintAxisHorizontal;
        titleRow.alignment = UIStackViewAlignmentCenter;
        titleRow.spacing = 6;
        if (tagTxt.length) {
            UIView *tagPill = SA_MakeBadgePill(tagTxt, tagCol, [tagCol colorWithAlphaComponent:0.15], NULL);
            [titleRow addArrangedSubview:tagPill];
        }
        [titleRow addArrangedSubview:[UIView new]];

        UILabel *sL = [[UILabel alloc] init];
        sL.text = optSub;
        sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightRegular);
        sL.adjustsFontForContentSizeCategory = YES;
        sL.textColor = CBNSub();
        sL.numberOfLines = 0;

        UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, sL]];
        textSt.axis = UILayoutConstraintAxisVertical;
        textSt.spacing = 4;
        [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIFontWeightSemibold];
        UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
        arrow.tintColor = [UIColor tertiaryLabelColor];
        arrow.translatesAutoresizingMaskIntoConstraints = NO;
        [arrow.widthAnchor constraintEqualToConstant:11].active = YES;
        [arrow setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [arrow setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[iconBg, textSt, arrow]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 12;
        row.layoutMargins = UIEdgeInsetsMake(14, 14, 14, 14);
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
            [row.trailingAnchor constraintEqualToAnchor:btn.contentView.trailingAnchor],
            [btn.heightAnchor constraintGreaterThanOrEqualToConstant:60]
        ]];
        btn.accessibilityLabel = tagTxt.length
            ? [NSString stringWithFormat:@"%@，%@，%@", optTitle, tagTxt, optSub]
            : [NSString stringWithFormat:@"%@，%@", optTitle, optSub];
        [optList addArrangedSubview:card];
    }
    [stack addArrangedSubview:optList];

    UILabel *foot = [[UILabel alloc] init];
    foot.text = @"写入前自动保存备份；完成后请【手动关机等屏幕全黑约 10 秒再开机】生效。";
    foot.font = SA_DynamicFont(UIFontTextStyleCaption1, 12.0, UIFontWeightRegular);
    foot.adjustsFontForContentSizeCategory = YES;
    foot.textColor = [UIColor tertiaryLabelColor];
    foot.textAlignment = NSTextAlignmentCenter;
    foot.numberOfLines = 0;
    [stack addArrangedSubview:foot];

    UIButton *cancelBtn = MKSecondaryBtn(@"取消", nil, 16.0);
    [cancelBtn.heightAnchor constraintEqualToConstant:48].active = YES;
    [cancelBtn addTarget:self action:@selector(onCancelSheet) forControlEvents:UIControlEventTouchUpInside];
    [stack addArrangedSubview:cancelBtn];
}

- (void)onOptionTapped:(UIControl *)sender {
    NSInteger idx = sender.tag;
    if (idx < 0 || idx >= (NSInteger)_options.count) return;
    NSString *key = _options[idx][@"key"] ?: @"auto";
    void (^cb)(NSString *) = _onSelect;
    SA_HapticSelect();
    [self dismissViewControllerAnimated:YES completion:^{
        if (cb) cb(key);
    }];
}

- (void)onCancelSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

@end

#pragma mark - Tab 2「工具」页（5 张全量 Liquid Glass 分组卡 + 精简无废话 Footer）

@implementation ToolsViewController {
    StandaloneEngine *_eng;
    dispatch_queue_t _workQueue;
    SA_AmbientBackdropView *_backdrop;
    UIScrollView *_scrollView;
    UIStackView *_rootStack;
    BOOL _lockBusy;
    BOOL _assetCheckBusy;
    UISwitch *_dirLockSwitch;
    UILabel *_dirLockSubLabel;
    UISwitch *_wifiSwitch;
    UISwitch *_usbSwitch;
    UILabel *_backupSubLabel;
    UILabel *_backupBadgeLabel;
    UIView *_backupBadgeView;
    UILabel *_assetSubLabel;
    UIActivityIndicatorView *_assetSpinner;
    UIButton *_nrIconBtn;
    NSDictionary *_dirLockState;
    NSDictionary *_backupSummary;
    NSString *_lastAssetCheckSub;
    UIColor *_lastAssetCheckColor;
}

- (BOOL)isOperationBusy {
    return _lockBusy;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.navigationItem.title = @"工具";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    _eng = [StandaloneEngine sharedEngine];
    _workQueue = dispatch_queue_create("com.cbn5g.tools.work", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.title = @"工具";
    self.view.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    if (self.navigationController) {
        self.navigationController.navigationBar.prefersLargeTitles = YES;
        self.navigationController.navigationBar.tintColor = CBNBlue();
    }
    if (!SA_IsLiquidGlassAvailable()) {
        UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
        [stdNav configureWithDefaultBackground];
        UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
        [edgeNav configureWithTransparentBackground];
        self.navigationItem.standardAppearance = stdNav;
        self.navigationItem.compactAppearance = stdNav;
        self.navigationItem.scrollEdgeAppearance = edgeNav;
    }

    _lastAssetCheckSub = @"35 份素材 / 41 项校验 · 点即检测";
    _lastAssetCheckColor = CBNSub();
    [self buildToolsUI];
    [self syncAllStateAndReload];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [_backdrop startAmbientMotion];
    [self syncAllStateAndReload];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_backdrop stopAmbientMotion];
}

- (void)buildToolsUI {
    _backdrop = SA_InstallAmbientBackdrop(self.view);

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
    [self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll];

    _rootStack = [[UIStackView alloc] init];
    _rootStack.axis = UILayoutConstraintAxisVertical;
    _rootStack.spacing = 18;
    _rootStack.translatesAutoresizingMaskIntoConstraints = NO;
    [_scrollView addSubview:_rootStack];
    [NSLayoutConstraint activateConstraints:@[
        [_rootStack.topAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.topAnchor constant:8],
        [_rootStack.bottomAnchor constraintEqualToAnchor:_scrollView.contentLayoutGuide.bottomAnchor constant:-32],
        [_rootStack.leadingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.leadingAnchor constant:16],
        [_rootStack.trailingAnchor constraintEqualToAnchor:_scrollView.frameLayoutGuide.trailingAnchor constant:-16]
    ]];

    // Group 0: 排查与诊断
    UIView *g0r0 = [self makeNavRow:@"book.closed.fill" color:[UIColor systemIndigoColor] title:@"问题指南" subtitle:@"常见故障排查 · 机型说明 · 搜索" subOut:NULL trailing:nil disclosure:YES action:@selector(onTapGuide)];
    UIView *g0r1 = [self makeNavRow:@"doc.text.magnifyingglass" color:[UIColor systemPurpleColor] title:@"运行日志与报告" subtitle:@"摘要 / 报告 / 执行 / 异常" subOut:NULL trailing:nil disclosure:YES action:@selector(onTapLogs)];
    _assetSpinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _assetSpinner.hidesWhenStopped = YES;
    UIView *g0r2 = [self makeNavRow:@"checkmark.shield.fill" color:CBNGreen() title:@"素材完整性自检" subtitle:_lastAssetCheckSub subOut:&_assetSubLabel trailing:_assetSpinner disclosure:YES action:@selector(onRunVerifyAssets)];
    [_rootStack addArrangedSubview:[self makeGlassGroup:@"排查与诊断" rows:@[g0r0, g0r1, g0r2]]];

    // Group 1: 备份与恢复
    UILabel *bBadgeL = nil;
    _backupBadgeView = SA_MakeBadgePill(@"0 份", CBNBlue(), [CBNBlue() colorWithAlphaComponent:0.12], &bBadgeL);
    _backupBadgeLabel = bBadgeL;
    _backupBadgeView.hidden = YES;
    UIView *g1r0 = [self makeNavRow:@"clock.arrow.circlepath" color:CBNBlue() title:@"安全备份与恢复" subtitle:@"支持直存文件与官方纯净底稿兜底" subOut:&_backupSubLabel trailing:_backupBadgeView disclosure:YES action:@selector(onTapBackups)];
    [_rootStack addArrangedSubview:[self makeGlassGroup:@"备份与恢复" rows:@[g1r0]]];

    // Group 2: 保护与日常开关
    UIView *g2r0 = [self makeSwitchRow:@"lock.shield.fill" color:CBNGreen() title:@"目录防回写锁" subtitle:@"待授权读取 · 换卡/改卡贴前关" subOut:&_dirLockSubLabel swOut:&_dirLockSwitch action:@selector(onToggleDirLock:)];
    UIView *g2r1 = [self makeSwitchRow:@"wifi" color:CBNBlue() title:@"连 Wi-Fi 保持 5G SA" subtitle:@"实验 · 重新点「开启 5G/5GA」后生效" subOut:NULL swOut:&_wifiSwitch action:@selector(onToggleWiFiSASetting:)];
    UIButtonConfiguration *popCfg = [UIButtonConfiguration plainButtonConfiguration];
    popCfg.title = [self currentNRIconLabel];
    popCfg.baseForegroundColor = CBNBlue();
    popCfg.image = [UIImage systemImageNamed:@"chevron.down" withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:10 weight:UIFontWeightBold]];
    popCfg.imagePlacement = NSDirectionalRectEdgeTrailing;
    popCfg.imagePadding = 4.0;
    popCfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 4);
    UIFont *pf = SA_DynamicFont(UIFontTextStyleSubheadline, 14.5, UIFontWeightSemibold);
    popCfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = pf;
        return out;
    };
    _nrIconBtn = [UIButton buttonWithConfiguration:popCfg primaryAction:nil];
    _nrIconBtn.showsMenuAsPrimaryAction = YES;
    _nrIconBtn.menu = [self buildNRIconMenu];
    UIView *g2r2 = [self makeNavRow:@"antenna.radiowaves.left.and.right" color:[UIColor systemIndigoColor] title:@"5G 状态栏图标" subtitle:@"全局偏好 · 重新写入后生效" subOut:NULL trailing:_nrIconBtn disclosure:NO action:@selector(onTapNRIcon)];
    [_rootStack addArrangedSubview:[self makeGlassGroup:@"保护与日常开关" rows:@[g2r0, g2r1, g2r2]]];

    // Group 3: 开发者调试
    UIView *g3r0 = [self makeSwitchRow:@"terminal" color:[UIColor systemOrangeColor] title:@"USB 调试通道（task.json）" subtitle:@"默认关 · 仅排障临时开启" subOut:NULL swOut:&_usbSwitch action:@selector(onToggleUsbSetting:)];
    [_rootStack addArrangedSubview:[self makeGlassGroup:@"开发者调试" rows:@[g3r0]]];

    // Group 4: 关于与支持
    UIView *g4r0 = [self makeNavRow:@"cup.and.saucer.fill" color:[UIColor systemOrangeColor] title:@"赞赏支持" subtitle:@"自愿请作者喝奶茶 · 支付宝 / 微信" subOut:NULL trailing:nil disclosure:YES action:@selector(onTapDonate)];
    NSString *verSub = [NSString stringWithFormat:@"v%@ (build %@) · GPL-3.0-or-later · biglod",
                        [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
    UIView *g4r1 = [self makeNavRow:@"info.circle.fill" color:CBNBlue() title:@"开源协议与版权声明" subtitle:verSub subOut:NULL trailing:nil disclosure:YES action:@selector(onTapLicense)];
    [_rootStack addArrangedSubview:[self makeGlassGroup:@"关于与支持" rows:@[g4r0, g4r1]]];
}

- (UIView *)makeGlassGroup:(NSString *)header rows:(NSArray<UIView *> *)rows {
    UIStackView *wrap = [[UIStackView alloc] init];
    wrap.axis = UILayoutConstraintAxisVertical;
    wrap.spacing = 7;

    if (header.length) {
        UILabel *hL = [[UILabel alloc] init];
        hL.text = header;
        hL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.0, UIFontWeightSemibold);
        hL.adjustsFontForContentSizeCategory = YES;
        hL.textColor = CBNSub();
        UIStackView *hPad = [[UIStackView alloc] initWithArrangedSubviews:@[hL]];
        hPad.layoutMargins = UIEdgeInsetsMake(0, 14, 0, 14);
        hPad.layoutMarginsRelativeArrangement = YES;
        [wrap addArrangedSubview:hPad];
    }

    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:24.0 interactive:YES];
    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 0;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    for (NSUInteger i = 0; i < rows.count; i++) {
        [st addArrangedSubview:rows[i]];
        if (i + 1 < rows.count) [st addArrangedSubview:SA_MakeHairlineSeparator(56.0)];
    }
    [card.contentView addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [st.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [st.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor]
    ]];
    [wrap addArrangedSubview:card];
    return wrap;
}

- (UIView *)makeNavRow:(NSString *)sym
                 color:(UIColor *)tint
                 title:(NSString *)title
              subtitle:(NSString *)subtitle
                subOut:(UILabel * __strong *)subOut
              trailing:(nullable UIView *)trailing
            disclosure:(BOOL)disclosure
                action:(SEL)action {
    SA_PressableRow *rowBtn = [[SA_PressableRow alloc] init];
    rowBtn.translatesAutoresizingMaskIntoConstraints = NO;
    [rowBtn addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];

    UIView *badge = SA_MakeIconBadge(sym, tint, 30.0, 8.0);
    UILabel *tL = [[UILabel alloc] init];
    tL.text = title;
    tL.font = SA_DynamicFont(UIFontTextStyleBody, 15.5, UIFontWeightMedium);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;

    UILabel *sL = [[UILabel alloc] init];
    sL.text = subtitle;
    sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 2;
    if (subOut) *subOut = sL;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    NSMutableArray<UIView *> *items = [NSMutableArray arrayWithObjects:badge, textSt, nil];
    if (trailing) {
        [trailing setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [trailing setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [items addObject:trailing];
    }
    if (disclosure) {
        UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:12.5 weight:UIFontWeightSemibold];
        UIImageView *chev = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
        chev.tintColor = [UIColor tertiaryLabelColor];
        chev.translatesAutoresizingMaskIntoConstraints = NO;
        [chev.widthAnchor constraintEqualToConstant:10].active = YES;
        [chev setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [chev setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
        [items addObject:chev];
    }

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:items];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(12, 14, 12, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [rowBtn.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:rowBtn.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:rowBtn.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:rowBtn.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:rowBtn.contentView.trailingAnchor],
        [rowBtn.heightAnchor constraintGreaterThanOrEqualToConstant:58]
    ]];
    rowBtn.accessibilityLabel = subtitle.length ? [NSString stringWithFormat:@"%@，%@", title, subtitle] : title;
    return rowBtn;
}

- (UIView *)makeSwitchRow:(NSString *)sym
                    color:(UIColor *)tint
                    title:(NSString *)title
                 subtitle:(NSString *)subtitle
                   subOut:(UILabel * __strong *)subOut
                    swOut:(UISwitch * __strong *)swOut
                   action:(SEL)action {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *badge = SA_MakeIconBadge(sym, tint, 30.0, 8.0);
    UILabel *tL = [[UILabel alloc] init];
    tL.text = title;
    tL.font = SA_DynamicFont(UIFontTextStyleBody, 15.5, UIFontWeightMedium);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;

    UILabel *sL = [[UILabel alloc] init];
    sL.text = subtitle;
    sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 2;
    if (subOut) *subOut = sL;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [textSt setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = tint;
    sw.accessibilityLabel = title;
    [sw addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    [sw setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [sw setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    if (swOut) *swOut = sw;

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[badge, textSt, sw]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(12, 14, 12, 14);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor],
        [wrap.heightAnchor constraintGreaterThanOrEqualToConstant:58]
    ]];
    return wrap;
}

- (void)syncAllStateAndReload {
    _backupSummary = [_eng backupCardSummary];
    _dirLockState = [_eng directoryLockStatus];

    NSUInteger totalCnt = [_backupSummary[@"total"] unsignedIntegerValue];
    NSUInteger manualCnt = [_backupSummary[@"manual"] unsignedIntegerValue];
    NSString *latestAt = [_backupSummary[@"latestAt"] isKindOfClass:[NSString class]] ? _backupSummary[@"latestAt"] : @"";
    _backupSubLabel.text = (totalCnt == 0)
        ? @"支持直存文件与官方纯净底稿兜底"
        : (latestAt.length
            ? [NSString stringWithFormat:@"手动 %lu · 最近 %@ · 支持兜底还原", (unsigned long)manualCnt, latestAt]
            : [NSString stringWithFormat:@"手动 %lu 份 · 支持校验与导出", (unsigned long)manualCnt]);
    _backupBadgeView.hidden = (totalCnt == 0);
    _backupBadgeLabel.text = [NSString stringWithFormat:@"%lu 份", (unsigned long)totalCnt];

    BOOL readable = [_dirLockState[@"readable"] boolValue];
    BOOL allLocked = [_dirLockState[@"allLocked"] boolValue];
    NSInteger lc = [_dirLockState[@"lockedCount"] integerValue];
    NSInteger tot = [_dirLockState[@"total"] integerValue];
    _dirLockSubLabel.text = !readable
        ? @"待授权读取 · 换卡/改卡贴前关"
        : (allLocked
            ? [NSString stringWithFormat:@"%ld/%ld 已锁 · 换卡/改卡贴前关", (long)lc, (long)tot]
            : [NSString stringWithFormat:@"%ld/%ld 已锁 · 已解锁可换卡/改卡贴", (long)lc, (long)tot]);
    [_dirLockSwitch setOn:allLocked animated:NO];
    _dirLockSwitch.enabled = !_lockBusy;

    [_wifiSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"] animated:NO];
    [_usbSwitch setOn:[NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"] animated:NO];

    if (_nrIconBtn) {
        UIButtonConfiguration *cfg = _nrIconBtn.configuration;
        cfg.title = [self currentNRIconLabel];
        _nrIconBtn.configuration = cfg;
        _nrIconBtn.menu = [self buildNRIconMenu];
        _nrIconBtn.accessibilityLabel = [NSString stringWithFormat:@"5G 状态栏图标，当前 %@", [self currentNRIconLabel]];
    }

    _assetSubLabel.text = _lastAssetCheckSub;
    _assetSubLabel.textColor = _lastAssetCheckColor;
    if (_assetCheckBusy) [_assetSpinner startAnimating];
    else [_assetSpinner stopAnimating];
}

- (void)openGuideTopic:(nullable NSString *)topicId {
    if (self.navigationController) {
        [self.navigationController popToRootViewControllerAnimated:NO];
        [self.navigationController pushViewController:[[GuideViewController alloc] initWithInitialTopicId:topicId] animated:YES];
    }
}

- (void)openLogs {
    if (self.navigationController) {
        [self.navigationController popToRootViewControllerAnimated:NO];
        [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
    }
}

- (void)onTapGuide {
    [self.navigationController pushViewController:[[GuideViewController alloc] initWithInitialTopicId:nil] animated:YES];
}

- (void)onTapLogs {
    [self.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
}

- (void)onTapBackups {
    BackupManagerViewController *vc = [[BackupManagerViewController alloc] init];
    __weak typeof(self) ws = self;
    vc.onBackupsChanged = ^{
        ToolsViewController *s = ws;
        if (s) [s syncAllStateAndReload];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)onTapNRIcon {
    [self presentNRIconPickerFromView:_nrIconBtn ?: self.view];
}

- (void)onTapDonate {
    [DonateViewController presentSheetFromViewController:self];
}

- (void)onTapLicense {
    [self.navigationController pushViewController:[ToolsViewController makeLicenseViewController] animated:YES];
}

+ (UIViewController *)makeLicenseViewController {
    NSString *notice = @"# 开源协议与版权声明\n\n"
        "本项目 iphone18promax5ga（运营商5GA助手）由 biglod 维护，唯一官方仓库：\n"
        "https://github.com/biglod/iphone18promax5ga\n"
        "联系邮箱：biglod@163.com\n\n"
        "## 许可证与反冒充声明\n"
        "• 本项目整体以 GNU GPL v3.0 或更高版本（GPL-3.0-or-later）开源发布，安装包内已随附 LICENSE、NOTICE.txt 与 STATEMENT.md。\n"
        "• 作者从未授权任何个人或商家以“原创”“独家破解”“官方合作”名义宣传、收费代刷或倒卖本工具。\n"
        "• 任何二次分发、修改、打包或商业分发（含随设备/服务附带交付安装包），须保留原版权声明、许可证文件与本界面声明，标注改动及日期，并按 GPL-3.0 第 6 条提供对应源代码；违约将按第 8 条自动终止授权。\n"
        "• 视频引用、演示或评测请显著标注项目名、作者 biglod 及仓库地址。\n\n"
        "## 第三方开源组件与社区贡献致谢\n"
        "1. hotd0g — Simon Münch (@lostfnm), GPL-3.0-or-later\n"
        "   https://github.com/lostfnm/hotd0g\n"
        "2. worse_query / WQ Files (WQAccess) — Taj C (@forcequitOS), GPL-3.0-or-later\n"
        "   https://github.com/forcequitOS/worse_query\n"
        "3. taotao5/CarrierSA（Fork 自 campsv/CarrierSwitch）, GPL-3.0-or-later\n"
        "   致谢港澳漫游 NonPublicNetwork.bundle 动态挂载、AllowSAOnWiFiAssociation、手动目录防回写锁开关与 5G 图标偏好思路\n"
        "4. @firstlightwcx (dawn) — PR #8 & Issue #9 / #10\n"
        "   状态核对、蜂窝制式分栏、_ID- 隐私脱敏、文件导出与离线复现反馈\n"
        "5. @chengbaojian6676-arch — PR #5 & BaoJian-Cheng\n"
        "   CUniq HK (45407) 与 Singtel 新加坡 (52501) 适配（原始资料源自 j6js/iOS-Carrier-Bundles）\n"
        "6. @edwardluo2025-wq — Issue #6\n"
        "   新加坡运营商适配需求与真机测试支持\n"
        "7. 配置适配思路参考自 CarrierLab 等社区开源项目。\n\n"
        "声明日期：2026年12月30日";
    return [[TextDetailViewController alloc] initWithTitle:@"开源协议与版权声明" reportText:notice];
}

- (NSString *)currentNRIconLabel {
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    if ([curIcon isEqualToString:@"NRPlus"]) return @"5G+";
    if ([curIcon isEqualToString:@"NRUC"]) return @"5G UC";
    if ([curIcon isEqualToString:@"NRUWB"]) return @"5G UW";
    return @"5GA";
}

- (UIMenu *)buildNRIconMenu {
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    NSArray *iconPairs = @[
        @[@"5GA（Singtel 默认 5G+）", @"NRCA"],
        @[@"5G+", @"NRPlus"],
        @[@"5G UC", @"NRUC"],
        @[@"5G UW", @"NRUWB"]
    ];
    __weak typeof(self) ws = self;
    NSMutableArray<UIAction *> *actions = [NSMutableArray array];
    for (NSArray *pair in iconPairs) {
        NSString *ititle = pair[0], *ival = pair[1];
        UIAction *act = [UIAction actionWithTitle:ititle image:nil identifier:nil handler:^(__kindof UIAction * _) {
            [ws applyNRIconPref:ival];
        }];
        act.state = [curIcon isEqualToString:ival] ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:act];
    }
    return [UIMenu menuWithTitle:@"5G 状态栏图标（全局）" children:actions];
}

- (void)applyNRIconPref:(NSString *)ival {
    [NSUserDefaults.standardUserDefaults setObject:ival forKey:@"nr_icon_pref"];
    [NSUserDefaults.standardUserDefaults synchronize];
    SA_HapticSelect();
    [self syncAllStateAndReload];
    if (self.onOptionsChanged) self.onOptionsChanged();
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onRunVerifyAssets {
    if (_assetCheckBusy) return;
    _assetCheckBusy = YES;
    _lastAssetCheckSub = @"正在校验 35 份素材 / 41 项哈希…";
    _lastAssetCheckColor = CBNBlue();
    [self syncAllStateAndReload];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        ToolsViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *res = [sBg->_eng verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            ToolsViewController *s = ws;
            if (!s) return;
            s->_assetCheckBusy = NO;
            BOOL ok = [res[@"ok"] boolValue];
            s->_lastAssetCheckSub = ok ? @"上次通过 · 35 份素材 / 41 项校验完整" : @"检测到异常 · 点此重新校验";
            s->_lastAssetCheckColor = ok ? CBNGreen() : [UIColor systemRedColor];
            [s syncAllStateAndReload];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            [s showAlert:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                     msg:(res[@"summary"] ?: @"无结果")];
        });
    });
}

- (void)presentNRIconPickerFromView:(UIView *)anchor {
    NSString *curIcon = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"] ?: @"NRCA";
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"5G 状态栏图标（全局）"
                                                                  message:@"同时作用于两张卡；重新点「开启 5G/5GA」并关机重启后生效。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *iconPairs = @[
        @[@"5GA（Singtel 默认 5G+）", @"NRCA"],
        @[@"5G+", @"NRPlus"],
        @[@"5G UC", @"NRUC"],
        @[@"5G UW", @"NRUWB"]
    ];
    __weak typeof(self) ws = self;
    for (NSArray *pair in iconPairs) {
        NSString *ititle = pair[0], *ival = pair[1];
        NSString *label = [curIcon isEqualToString:ival] ? [NSString stringWithFormat:@"✓ %@", ititle] : ititle;
        [sheet addAction:[UIAlertAction actionWithTitle:label style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws applyNRIconPref:ival];
        }]];
    }
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.sourceView = anchor ?: self.view;
    sheet.popoverPresentationController.sourceRect = anchor ? anchor.bounds : self.view.bounds;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)onToggleDirLock:(UISwitch *)sender {
    BOOL targetLocked = sender.isOn;
    if (_lockBusy || (self.isHomeBusy && self.isHomeBusy())) {
        [sender setOn:!targetLocked animated:YES];
        SA_HapticNotify(UINotificationFeedbackTypeWarning);
        if (self.isHomeBusy && self.isHomeBusy()) {
            [self showAlert:@"操作进行中" msg:@"首页正在写入或恢复配置，请等待完成后再切换目录锁。"];
        }
        return;
    }
    SA_HapticSelect();
    _lockBusy = YES;
    sender.enabled = NO;
    __weak typeof(self) ws = self;
    dispatch_async(_workQueue, ^{
        ToolsViewController *sBg = ws;
        if (!sBg) return;
        NSError *err = nil;
        BOOL ok = [sBg->_eng setCarrierDirectoriesLocked:targetLocked error:&err];
        NSDictionary *latest = [sBg->_eng directoryLockStatus];
        dispatch_async(dispatch_get_main_queue(), ^{
            ToolsViewController *s = ws;
            if (!s) return;
            s->_lockBusy = NO;
            s->_dirLockState = latest;
            [s syncAllStateAndReload];
            if (!ok) {
                SA_HapticNotify(UINotificationFeedbackTypeError);
                [s showAlert:(targetLocked ? @"锁定失败" : @"解锁失败") msg:(err.localizedDescription ?: @"未取得读写权限")];
            }
        });
    });
}

- (void)onToggleWiFiSASetting:(UISwitch *)sender {
    [NSUserDefaults.standardUserDefaults setBool:sender.isOn forKey:@"sa_on_wifi_enabled"];
    [NSUserDefaults.standardUserDefaults synchronize];
    SA_HapticSelect();
    if (self.onOptionsChanged) self.onOptionsChanged();
}

- (void)onToggleUsbSetting:(UISwitch *)sender {
    if (!sender.isOn) {
        [NSUserDefaults.standardUserDefaults setBool:NO forKey:@"usb_automation_enabled"];
        [NSUserDefaults.standardUserDefaults synchronize];
        [_eng pauseUsbPolling];
        SA_HapticSelect();
        return;
    }
    [sender setOn:NO animated:NO];
    __weak typeof(self) ws = self;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"开启 USB 调试通道？"
                                                              message:@"开启后，任何可访问「文件」或数据线共享目录（Documents）的工具向 task.json 写入指令时，本 App 在前台会自动执行诊断、开启或恢复等操作。\n\n仅建议调试时临时开启，用完请及时关闭。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"确认开启" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        ToolsViewController *s = ws;
        if (!s) return;
        [NSUserDefaults.standardUserDefaults setBool:YES forKey:@"usb_automation_enabled"];
        [NSUserDefaults.standardUserDefaults synchronize];
        [s->_usbSwitch setOn:YES animated:YES];
        SA_HapticSelect();
        [s->_eng startUsbPolling];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - 文本详情页（问题指南 / 开源协议与版权声明）

@implementation TextDetailViewController {
    NSString *_contentText;
    NSString *_actionTitle;
    void (^_actionHandler)(UIViewController *vc);
}

- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText {
    return [self initWithTitle:title reportText:reportText actionTitle:nil actionHandler:nil];
}

- (instancetype)initWithTitle:(NSString *)title
                   reportText:(NSString *)reportText
                  actionTitle:(nullable NSString *)actionTitle
                actionHandler:(nullable void (^)(UIViewController *vc))actionHandler {
    self = [super init];
    if (self) {
        self.title = title;
        _contentText = reportText ?: @"";
        _actionTitle = actionTitle;
        _actionHandler = [actionHandler copy];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.presentingViewController && self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseModal)];
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];

    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.alwaysBounceVertical = YES;
    tv.backgroundColor = CBNBg();
    tv.adjustsFontForContentSizeCategory = YES;
    tv.textContainerInset = UIEdgeInsetsMake(18, 18, (_actionTitle.length ? 96 : 32), 18);
    tv.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:tv];
    [NSLayoutConstraint activateConstraints:@[
        [tv.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [tv.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [tv.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [tv.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor]
    ]];
    [self setContentScrollView:tv forEdge:NSDirectionalRectEdgeAll];

    if (_actionTitle.length && _actionHandler) {
        // 底部独立材质托底栏 + 分割线，避免滚动正文穿透按钮视觉杂乱
        UIView *bar = [[UIView alloc] init];
        bar.translatesAutoresizingMaskIntoConstraints = NO;
        if (SA_ReduceTransparency()) {
            bar.backgroundColor = CBNBg();
        } else {
            bar.backgroundColor = [UIColor clearColor];
            UIVisualEffectView *bgFx = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterial]];
            bgFx.translatesAutoresizingMaskIntoConstraints = NO;
            [bar addSubview:bgFx];
            [NSLayoutConstraint activateConstraints:@[
                [bgFx.topAnchor constraintEqualToAnchor:bar.topAnchor],
                [bgFx.bottomAnchor constraintEqualToAnchor:bar.bottomAnchor],
                [bgFx.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor],
                [bgFx.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor]
            ]];
        }
        UIView *sep = SA_MakeHairlineSeparator(0);
        UIButton *actBtn = MKCfgBtn(_actionTitle, @"arrow.right.circle.fill", YES, CBNBlue(), [UIColor whiteColor], 16);
        [actBtn.heightAnchor constraintEqualToConstant:50].active = YES;
        [actBtn addTarget:self action:@selector(onBottomAction) forControlEvents:UIControlEventTouchUpInside];

        [bar addSubview:sep];
        [bar addSubview:actBtn];
        [self.view addSubview:bar];
        [NSLayoutConstraint activateConstraints:@[
            [bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
            [bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
            [bar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
            [sep.topAnchor constraintEqualToAnchor:bar.topAnchor],
            [sep.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor],
            [sep.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor],
            [actBtn.topAnchor constraintEqualToAnchor:bar.topAnchor constant:10],
            [actBtn.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor constant:20],
            [actBtn.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor constant:-20],
            [actBtn.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-10]
        ]];
    }

    NSMutableAttributedString *attr = [[NSMutableAttributedString alloc] init];
    UIFont *titleF = SA_DynamicFont(UIFontTextStyleTitle3, 19.0, UIFontWeightBold);
    UIFont *headF  = SA_DynamicFont(UIFontTextStyleHeadline, 16.0, UIFontWeightSemibold);
    UIFont *bodyF  = SA_DynamicFont(UIFontTextStyleBody, 15.0, UIFontWeightRegular);
    for (NSString *line in [_contentText componentsSeparatedByString:@"\n"]) {
        NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
        ps.lineSpacing = 5;
        if ([line hasPrefix:@"# "]) {
            ps.paragraphSpacing = 10;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:2]] attributes:@{NSFontAttributeName: titleF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        } else if ([line hasPrefix:@"## "]) {
            ps.paragraphSpacingBefore = 12;
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", [line substringFromIndex:3]] attributes:@{NSFontAttributeName: headF, NSForegroundColorAttributeName: CBNBlue(), NSParagraphStyleAttributeName: ps}]];
        } else {
            ps.paragraphSpacing = 4;
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n", line] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: CBNInk(), NSParagraphStyleAttributeName: ps}]];
        }
    }
    tv.attributedText = attr;
}

- (void)onCloseModal {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onShare {
    UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[_contentText] applicationActivities:nil];
    av.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:av animated:YES completion:nil];
}

- (void)onBottomAction {
    if (_actionHandler) _actionHandler(self);
}

@end

#pragma mark - 分类问题指南（搜索 + 统一语义图标 + 快捷操作按钮）

@implementation GuideViewController {
    NSString *_initialTopicId;
    BOOL _didAutoOpen;
    NSArray<NSDictionary *> *_sections;
    NSArray<NSDictionary *> *_filteredSections;
    UISearchController *_searchController;
}

- (instancetype)initWithInitialTopicId:(nullable NSString *)topicId {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        self.title = @"问题指南";
        _initialTopicId = topicId;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = CBNBg();
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = SA_MakeAmbientBackdropView();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 66;

    _searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
    _searchController.searchResultsUpdater = self;
    _searchController.obscuresBackgroundDuringPresentation = NO;
    _searchController.searchBar.placeholder = @"搜索症状、机型或操作（如 无服务 / 电话）";
    self.navigationItem.searchController = _searchController;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    self.definesPresentationContext = YES;

    NSDictionary *compat = [[StandaloneEngine sharedEngine] deviceCompatibilityInfo];
    NSString *curModelLine = [NSString stringWithFormat:@"当前设备：%@（%@）\n当前模式：%@",
                              compat[@"friendlyName"] ?: compat[@"machine"] ?: @"未知",
                              compat[@"machine"] ?: @"-",
                              compat[@"reason"] ?: @"-"];

    _sections = @[
        @{
            @"header": @"信号与通话故障",
            @"items": @[
                @{
                    @"id": @"no_5ga",
                    @"title": @"刷完没生效 / 掉 4G / 无 5GA",
                    @"sub": @"关机重启、蜂窝选项与基站覆盖",
                    @"icon": @"antenna.radiowaves.left.and.right",
                    @"color": CBNBlue(),
                    @"actionTitle": @"前往运行日志排查",
                    @"actionKind": @"logs",
                    @"body": @"# 刷完没生效 / 掉 4G / 无 5GA\n\n## 1. 必须手动关机再开机\n长按电源键 + 音量键滑动关机，等屏幕全黑约 10 秒再开机。只开关飞行模式不会重读 PRI。\n\n## 2. 检查蜂窝选项\n请从主屏幕手动打开「设置 → 蜂窝网络 → 对应 SIM → 蜂窝数据选项（语音与数据）」，选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。\n\n## 3. 分开看「配置状态」与「蜂窝制式」\n主页上方显示的是 iOS 系统实时报告的制式（4G LTE / 5G NSA / 5G NR），不代表物理卡槽序号；即使写入完成或显示 5G NR，是否显示 5GA 仍取决于当地基站是否开通 3CC / 5G-A（如 n41 / n79 多载波聚合）。"
                },
                @{
                    @"id": @"no_service",
                    @"title": @"某张卡突然「无服务」",
                    @"sub": @"开关号码、卡贴重启或恢复本卡",
                    @"icon": @"exclamationmark.triangle.fill",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往运行日志排查",
                    @"actionKind": @"logs",
                    @"body": @"# 某张卡突然「无服务」\n\n## 排查顺序\n• 第一步：请从主屏幕手动打开「设置 → 蜂窝网络 → 对应号码」，关闭再打开「启用此号码」。\n• 第二步：进入「SIM 卡应用程序（卡贴菜单）」点一次「重启 SIM 卡」，等待 10～20 秒。\n• 第三步：仍无服务，回本 App 主页点对应卡片「恢复」，关机等屏幕全黑约 10 秒再开机，等待 1～2 分钟注册网络。"
                },
                @{
                    @"id": @"no_call",
                    @"title": @"能上网但打不了电话",
                    @"sub": @"VoLTE / VoNR 与 PLMN 归属域",
                    @"icon": @"phone.down.fill",
                    @"color": [UIColor systemRedColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 能上网但打不了电话\n\n## 原因\n上网与通话走不同通道，通话需要注册 IMS 语音网，归属域与号码 PLMN 绑定。\n\n## 解决办法\n• 默认自动适配号码归属域（请先保持「自动」模式重新写入并关机等屏幕全黑约 10 秒再开机）。\n• 仍打不了：点卡片右上角「配置」→「PLMN 归属域」，选对应号段（联通 46001/46009，移动 46000/46002/46004/46007/46008，电信 46011/46003/46005），重刷并关机重启测试。\n• 同时确认号码已开通 VoLTE 高清通话业务。"
                },
                @{
                    @"id": @"dual_sim",
                    @"title": @"双卡通话另一卡无服务 / 30 秒掉网",
                    @"sub": @"DSDS 硬件机制与允许切换蜂窝数据",
                    @"icon": @"simcard.2.fill",
                    @"color": [UIColor systemTealColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 双卡通话异常说明\n\n## 1. DSDS 单通机制\niPhone 是双卡双待单通：一张卡通话占住射频时，另一张卡无信号或约 20～30 秒变无服务属正常硬件限制，挂断几秒后自动恢复。\n\n## 2. 必开选项\n设置 → 蜂窝网络 → 蜂窝数据 → 开启「允许切换蜂窝数据」，否则非数据卡通话时两边都会断网，也更容易弹出无法上网提示。\n\n## 3. VoNR 回退\n若电信 / 联通通话时仍断网或挂断后长期无服务，可在「语音与数据」里关闭「独立 5G 语音（VoNR）」回退 VoLTE（保留 5G/5GA 上网）。"
                }
            ]
        },
        @{
            @"header": @"签名、报错与卡贴",
            @"items": @[
                @{
                    @"id": @"signing",
                    @"title": @"签名到期 / 素材异常 / 哈希报错",
                    @"sub": @"重签不影响已生效配置，可一键自检",
                    @"icon": @"checkmark.shield.fill",
                    @"color": CBNGreen(),
                    @"actionTitle": @"一键运行 35 份素材 / 41 项校验",
                    @"actionKind": @"verify_assets",
                    @"body": @"# 签名到期 / 素材异常 / 哈希报错\n\n## 1. 签名到期会掉 5GA 吗？\n不会。配置已写入系统目录并锁定，App 7 天到期打不开也不影响 5G/5GA。需要重新写入或恢复时，用同一 Bundle ID 覆盖重签安装即可（原备份不丢）。\n\n## 2. 提示素材校验失败或哈希不一致\n通常是下载/转存/签名工具丢包或第三方二改包导致。请从官方 GitHub Release 重新下载未签名包并核对 SHA-256，换常用工具（爱思 / AltStore / SideStore / Sideloadly）自签覆盖。"
                },
                @{
                    @"id": @"sticker",
                    @"title": @"卡贴菜单改不动配置",
                    @"sub": @"防回写锁说明与解锁步骤",
                    @"icon": @"lock.fill",
                    @"color": [UIColor systemIndigoColor],
                    @"actionTitle": @"",
                    @"actionKind": @"",
                    @"body": @"# 卡贴菜单改不动配置\n\n## 原因\n开启 5G/5GA 后会给运营商目录加防回写锁（0555 + uchg），防止系统后台把 5GA 参数覆盖。\n\n## 操作顺序\n需要进卡贴菜单切换运营商或换卡（含 eSIM）时，先切到「工具」页关闭「目录防回写锁」开关（自动解锁为 0755，不会删除已写配置），操作完再重新开启即可；如需彻底回退，再回「5GA」页对那张卡点「恢复」。"
                }
            ]
        },
        @{
            @"header": @"机型、备份与日志",
            @"items": @[
                @{
                    @"id": @"models",
                    @"title": @"支持机型与推荐模式说明",
                    @"sub": @"全部机型可自选正常/兼容，仅做推荐与高危提示",
                    @"icon": @"iphone",
                    @"color": CBNBlue(),
                    @"actionTitle": @"前往运行日志生成摘要",
                    @"actionKind": @"logs",
                    @"body": [NSString stringWithFormat:@"# 支持机型与推荐模式说明\n\n%@\n\n现已开放全部机型在点「开启 5G/5GA」半屏面板内自选「正常模式」或「兼容模式」，系统只按硬件与基带特征给出推荐与风险提示：\n\n## 1. 推荐正常模式（X80 完整）\n• iPhone 17（18,3）、17 Pro（18,1）、17 Pro Max（18,2）、美版 iPhone 18 Pro Max（19,3，A3473）\n• 写入对应官方 PRI（大陆 6.2.162 / CUniq HK 0.1.161 / Singtel 6.2.161）及各版本官方 Overlay。若某张卡检测到非常规 PRI/板号，会自动改推兼容模式，仍可自选正常模式。\n\n## 2. 推荐兼容模式（老高通 / 非常规 PRI）\n• iPhone 14/14 Plus（14,7/14,8）、14 Pro/PM（15,2/15,3）、15/15 Plus（15,4/15,5）、15 Pro/PM（16,1/16,2）、16/Plus/Pro/PM（17,1..17,4）\n• 兼容模式保留原生 DerPri 与软链，仅开启 5G / SA / VoNR / NRCA；也可自选正常模式（同 v1.4.5）。\n\n## 3. 高危机型（推荐兼容模式，强行正常模式需二次确认）\n• iPhone 16e（17,5 C1）、iPhone Air（18,4 C1X）、iPhone 18 Pro（19,2 C2）、非美版 iPhone 18 Pro Max（19,7 C2）、iPhone 13 及更早与未核验机型。\n• 对非高通基带强行写入 X80 PRI 极可能导致无服务，请务必先留好备份。", curModelLine]
                },
                @{
                    @"id": @"backup",
                    @"title": @"备份失效 / 重装丢失 / 兜底还原",
                    @"sub": @"安全点机制、导出与官方纯净底稿",
                    @"icon": @"clock.arrow.circlepath",
                    @"color": [UIColor systemOrangeColor],
                    @"actionTitle": @"前往安全备份与恢复",
                    @"actionKind": @"backups",
                    @"body": @"# 备份失效 / 重装丢失 / 兜底还原\n\n## 1. 区分「卸载 App」与「删除 App」\niOS 的「卸载 App」会保留文稿与数据；「删除 App」或更换签名工具（Bundle ID 变更）会直接清空 Documents 里的所有本地备份。重要配置请先点选备份 →「导出到文件」，存到 iCloud 云盘或其他独立位置（备份含线路信息，请勿公开分享）。\n\n## 2. 恢复前自动留安全点\n无论主页「恢复」、备份页整包恢复还是兜底还原，都会先自动保存 pre_restore_* 安全点，选错可随时反悔。\n\n## 3. 官方纯净底稿（兜底）\n仅限 X80 完整模式机型：旧基线被废弃版本污染时可用「常规还原」，仍无效再用「强力重置」（有锁卡贴机慎用）。"
                },
                @{
                    @"id": @"logs",
                    @"title": @"怎么导出日志与一屏摘要",
                    @"sub": @"发微信 / 酷安不截断，一键导出完整包",
                    @"icon": @"doc.text.magnifyingglass",
                    @"color": [UIColor systemPurpleColor],
                    @"actionTitle": @"前往运行日志（摘要）",
                    @"actionKind": @"logs",
                    @"body": @"# 怎么导出日志与一屏摘要\n\n## 无需数据线（推荐）\n• 切到「工具」页 →「运行日志与报告」→ 点右上「⋯」菜单选「运行体检」，自动生成 15～22 行「摘要」（含机型、模式、双卡 PRI / SA / VoNR / CarrierDomain、锁状态与素材自检）。\n• 发微信 / 酷安直接点「复制」即可不截断。\n• 需要完整日志时，点右上角分享 →「导出完整诊断包（推荐）」。\n\n## 数据线 USB 调试通道（默认关闭）\n可在「工具」页的「开发者调试」中手动开启「USB 调试通道」（开启前需确认）。开启并保持 App 前台亮屏时，可通过「文件」或数据线读取日志及投递 task.json 指令。"
                }
            ]
        }
    ];
    _filteredSections = _sections;
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (_initialTopicId.length && !_didAutoOpen) {
        _didAutoOpen = YES;
        for (NSDictionary *sec in _sections) {
            for (NSDictionary *item in sec[@"items"]) {
                if ([item[@"id"] isEqualToString:_initialTopicId]) {
                    [self openTopic:item];
                    return;
                }
            }
        }
    }
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *q = [searchController.searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!q.length) {
        _filteredSections = _sections;
    } else {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *sec in _sections) {
            NSMutableArray *matched = [NSMutableArray array];
            for (NSDictionary *item in sec[@"items"]) {
                NSString *hay = [NSString stringWithFormat:@"%@ %@ %@", item[@"title"] ?: @"", item[@"sub"] ?: @"", item[@"body"] ?: @""];
                if ([hay rangeOfString:q options:NSCaseInsensitiveSearch].location != NSNotFound) {
                    [matched addObject:item];
                }
            }
            if (matched.count > 0) {
                [out addObject:@{@"header": sec[@"header"], @"items": matched}];
            }
        }
        _filteredSections = out;
    }
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return MAX((NSInteger)1, (NSInteger)_filteredSections.count);
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (_filteredSections.count == 0) return nil;
    return _filteredSections[section][@"header"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (_filteredSections.count == 0) return 1;
    return [(NSArray *)_filteredSections[section][@"items"] count];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_filteredSections.count == 0) {
        UITableViewCell *empty = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
        UIListContentConfiguration *ecfg = [UIListContentConfiguration cellConfiguration];
        ecfg.text = @"未找到匹配的问题，请换个关键词试试";
        ecfg.textProperties.font = SA_DynamicFont(UIFontTextStyleSubheadline, 14.0, UIFontWeightRegular);
        ecfg.textProperties.color = CBNSub();
        ecfg.textProperties.alignment = UIListContentTextAlignmentCenter;
        empty.contentConfiguration = ecfg;
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        return empty;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"GuideRowV2"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"GuideRowV2"];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    }
    for (UIView *sub in cell.contentView.subviews) [sub removeFromSuperview];

    NSDictionary *item = _filteredSections[indexPath.section][@"items"][indexPath.row];
    UIView *badge = SA_MakeIconBadge(item[@"icon"], item[@"color"], 28.0, 7.0);

    UILabel *tL = [[UILabel alloc] init];
    tL.text = item[@"title"];
    tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.0, UIFontWeightSemibold);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 0;

    UILabel *sL = [[UILabel alloc] init];
    sL.text = item[@"sub"];
    sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 2;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 2;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[badge, textSt]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(11, 14, 11, 8);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor]
    ]];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (_filteredSections.count == 0) return;
    [self openTopic:_filteredSections[indexPath.section][@"items"][indexPath.row]];
}

- (void)openTopic:(NSDictionary *)item {
    NSString *actTitle = item[@"actionTitle"];
    NSString *actKind = item[@"actionKind"];
    void (^handler)(UIViewController *) = nil;
    if (actTitle.length && actKind.length) {
        handler = ^(UIViewController *vc) {
            if ([actKind isEqualToString:@"settings"]) {
                NSURL *u = [NSURL URLWithString:UIApplicationOpenSettingsURLString];
                if (u) [[UIApplication sharedApplication] openURL:u options:@{} completionHandler:nil];
            } else if ([actKind isEqualToString:@"verify_assets"]) {
                __weak UIViewController *wvc = vc;
                vc.view.userInteractionEnabled = NO;
                dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
                    NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
                    dispatch_async(dispatch_get_main_queue(), ^{
                        UIViewController *s = wvc;
                        if (!s) return;
                        s.view.userInteractionEnabled = YES;
                        BOOL ok = [res[@"ok"] boolValue];
                        SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
                        UIAlertController *a = [UIAlertController alertControllerWithTitle:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                                                                                  message:(res[@"summary"] ?: @"无结果")
                                                                           preferredStyle:UIAlertControllerStyleAlert];
                        [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
                        [s presentViewController:a animated:YES completion:nil];
                    });
                });
            } else if ([actKind isEqualToString:@"backups"]) {
                [vc.navigationController pushViewController:[[BackupManagerViewController alloc] init] animated:YES];
            } else if ([actKind isEqualToString:@"logs"]) {
                [vc.navigationController pushViewController:[[LogsViewController alloc] init] animated:YES];
            }
        };
    }
    TextDetailViewController *dvc = [[TextDetailViewController alloc] initWithTitle:item[@"title"]
                                                                         reportText:item[@"body"]
                                                                        actionTitle:(actTitle.length ? actTitle : nil)
                                                                      actionHandler:handler];
    [self.navigationController pushViewController:dvc animated:YES];
}

@end

#pragma mark - 赞赏页（支付宝 / 微信收款码切换）

@implementation DonateViewController {
    UISegmentedControl *_paySeg;
    UIImageView *_qrView;
    UIButton *_saveBtn;
}

+ (void)presentSheetFromViewController:(UIViewController *)vc {
    if (!vc) return;
    DonateViewController *donate = [[DonateViewController alloc] init];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:donate];
    nav.navigationBar.tintColor = CBNBlue();
    UISheetPresentationController *sheet = nav.sheetPresentationController;
    if (sheet) {
        sheet.detents = @[[UISheetPresentationControllerDetent largeDetent]];
        sheet.prefersGrabberVisible = YES;
        sheet.preferredCornerRadius = 28.0;
    }
    [vc presentViewController:nav animated:YES completion:nil];
}

- (UIImage *)currentQRImage {
    NSString *res = (_paySeg.selectedSegmentIndex == 1) ? @"donate_wechat" : @"donate_qr";
    NSString *p = [[NSBundle mainBundle] pathForResource:res ofType:@"jpg"];
    return p ? [UIImage imageWithContentsOfFile:p] : nil;
}

- (NSString *)currentSaveTitle:(BOOL)hasImage {
    if (!hasImage) return @"未找到收款码图片";
    return (_paySeg.selectedSegmentIndex == 1) ? @"保存微信收款码到相册" : @"保存支付宝收款码到相册";
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"赞赏支持";
    self.view.backgroundColor = CBNBg();
    SA_InstallAmbientBackdrop(self.view);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    if (self.presentingViewController) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose target:self action:@selector(onCloseSheet)];
    }

    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.backgroundColor = [UIColor clearColor];
    scroll.alwaysBounceVertical = YES;
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];

    UILabel *tip = MKLabel(@"自愿赞赏，请作者喝杯奶茶（不影响任何功能）", 13, UIFontWeightMedium, CBNSub());
    tip.textAlignment = NSTextAlignmentCenter;

    _paySeg = [[UISegmentedControl alloc] initWithItems:@[@"支付宝", @"微信"]];
    _paySeg.selectedSegmentIndex = 0;
    [_paySeg addTarget:self action:@selector(onPayChannelChanged) forControlEvents:UIControlEventValueChanged];
    _paySeg.translatesAutoresizingMaskIntoConstraints = NO;

    UIImage *img = [self currentQRImage];
    // 同心圆角：外框 24 - padding 10 = 内框 14
    SA_GlassCard *qrGlass = [[SA_GlassCard alloc] initWithRadius:24.0 interactive:NO];
    qrGlass.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *qrWrap = [[UIView alloc] init];
    qrWrap.backgroundColor = [UIColor whiteColor]; // 深色模式下保持纯白确保扫码成功
    SA_ApplySquircle(qrWrap, 14.0);
    qrWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [qrGlass.contentView addSubview:qrWrap];

    _qrView = [[UIImageView alloc] initWithImage:img];
    _qrView.contentMode = UIViewContentModeScaleAspectFit;
    _qrView.clipsToBounds = YES;
    _qrView.translatesAutoresizingMaskIntoConstraints = NO;
    [qrWrap addSubview:_qrView];

    NSLayoutConstraint *sqH = [qrWrap.heightAnchor constraintEqualToAnchor:qrWrap.widthAnchor];
    sqH.priority = UILayoutPriorityDefaultHigh;
    NSLayoutConstraint *maxH = [qrWrap.heightAnchor constraintLessThanOrEqualToConstant:320.0];
    maxH.priority = UILayoutPriorityRequired;

    [NSLayoutConstraint activateConstraints:@[
        [qrWrap.topAnchor constraintEqualToAnchor:qrGlass.contentView.topAnchor constant:10],
        [qrWrap.bottomAnchor constraintEqualToAnchor:qrGlass.contentView.bottomAnchor constant:-10],
        [qrWrap.leadingAnchor constraintEqualToAnchor:qrGlass.contentView.leadingAnchor constant:10],
        [qrWrap.trailingAnchor constraintEqualToAnchor:qrGlass.contentView.trailingAnchor constant:-10],
        sqH,
        maxH,
        [_qrView.topAnchor constraintEqualToAnchor:qrWrap.topAnchor constant:10],
        [_qrView.bottomAnchor constraintEqualToAnchor:qrWrap.bottomAnchor constant:-10],
        [_qrView.leadingAnchor constraintEqualToAnchor:qrWrap.leadingAnchor constant:10],
        [_qrView.trailingAnchor constraintEqualToAnchor:qrWrap.trailingAnchor constant:-10]
    ]];

    _saveBtn = MKCfgBtn([self currentSaveTitle:(img != nil)], @"square.and.arrow.down", YES, CBNBlue(), [UIColor whiteColor], 16);
    [_saveBtn.heightAnchor constraintEqualToConstant:48].active = YES;
    [_saveBtn addTarget:self action:@selector(onSave:) forControlEvents:UIControlEventTouchUpInside];

    UILabel *hint = MKLabel(@"也可直接截屏保存", 12, UIFontWeightRegular, [UIColor tertiaryLabelColor]);
    hint.textAlignment = NSTextAlignmentCenter;

    UIStackView *st = [[UIStackView alloc] initWithArrangedSubviews:@[tip, _paySeg, qrGlass, _saveBtn, hint]];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = 12;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [scroll.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [st.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:16],
        [st.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-24],
        [st.leadingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.leadingAnchor constant:20],
        [st.trailingAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.trailingAnchor constant:-20]
    ]];
    [self setContentScrollView:scroll forEdge:NSDirectionalRectEdgeAll];
}

- (void)onCloseSheet {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)onPayChannelChanged {
    SA_HapticSelect();
    UIImage *img = [self currentQRImage];
    [UIView transitionWithView:_qrView duration:0.18 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
        self->_qrView.image = img;
    } completion:nil];
    UIColor *accent = (_paySeg.selectedSegmentIndex == 1) ? [UIColor systemGreenColor] : CBNBlue();
    UIButtonConfiguration *cfg = _saveBtn.configuration;
    cfg.title = [self currentSaveTitle:(img != nil)];
    cfg.baseBackgroundColor = accent;
    _saveBtn.configuration = cfg;
}

- (void)onSave:(UIButton *)sender {
    UIImage *img = [self currentQRImage];
    if (!img) return;
    _saveBtn.enabled = NO;
    UIImageWriteToSavedPhotosAlbum(img, self, @selector(imgSaved:didFinishSavingWithError:contextInfo:), NULL);
}

- (void)imgSaved:(UIImage *)image didFinishSavingWithError:(NSError *)error contextInfo:(void *)contextInfo {
    _saveBtn.enabled = YES;
    SA_HapticNotify(error ? UINotificationFeedbackTypeError : UINotificationFeedbackTypeSuccess);
    UIAlertController *a = [UIAlertController alertControllerWithTitle:(error ? @"保存未成功" : @"已保存到相册") message:(error ? error.localizedDescription : @"可在相册中查看收款码。") preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

@end

#pragma mark - 日志页（2 层精简顶栏 + 后台尾读 256 KB + 轻量语义高亮）

static NSAttributedString *SA_HighlightLogText(NSString *raw) {
    UIFont *font = SA_MonoFont(11.5);
    UIColor *defCol = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithRed:0.88 green:0.93 blue:0.89 alpha:1.0]
                    : [UIColor colorWithRed:0.12 green:0.14 blue:0.18 alpha:1.0];
    }];
    UIColor *okCol = [UIColor systemGreenColor];
    UIColor *warnCol = [UIColor systemOrangeColor];
    UIColor *errCol = [UIColor systemRedColor];
    UIColor *headCol = [UIColor systemBlueColor];

    NSMutableAttributedString *out = [[NSMutableAttributedString alloc] init];
    NSDictionary *defAttrs = @{NSFontAttributeName: font, NSForegroundColorAttributeName: defCol};
    NSArray<NSString *> *lines = [raw componentsSeparatedByString:@"\n"];
    for (NSUInteger i = 0; i < lines.count; i++) {
        NSString *line = lines[i];
        NSString *withNL = (i + 1 < lines.count) ? [line stringByAppendingString:@"\n"] : line;
        UIColor *c = nil;
        if ([line containsString:@"❌"] || [line containsString:@"[CRASH"] || [line containsString:@"[UNCAUGHT"]) {
            c = errCol;
        } else if ([line containsString:@"⚠️"]) {
            c = warnCol;
        } else if ([line containsString:@"✅"]) {
            c = okCol;
        } else if ([line hasPrefix:@"══"] || [line hasPrefix:@"──"] || [line hasPrefix:@"====="]) {
            c = headCol;
        }
        NSDictionary *attrs = c ? @{NSFontAttributeName: font, NSForegroundColorAttributeName: c} : defAttrs;
        [out appendAttributedString:[[NSAttributedString alloc] initWithString:withNL attributes:attrs]];
    }
    return out;
}

static NSString *SA_ReadFileTailUTF8(NSString *path, unsigned long long maxBytes, unsigned long long *outSize, NSDate **outMTime, BOOL *outTruncated) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSDictionary *attrs = [fm attributesOfItemAtPath:path error:nil];
    if (!attrs) {
        if (outSize) *outSize = 0;
        if (outMTime) *outMTime = nil;
        if (outTruncated) *outTruncated = NO;
        return nil;
    }
    unsigned long long fSize = attrs.fileSize;
    if (outSize) *outSize = fSize;
    if (outMTime) *outMTime = attrs.fileModificationDate;
    if (fSize == 0) {
        if (outTruncated) *outTruncated = NO;
        return @"";
    }
    BOOL trunc = (fSize > maxBytes);
    if (outTruncated) *outTruncated = trunc;
    if (!trunc) {
        return [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:nil];
    }
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return nil;
    [fh seekToFileOffset:(fSize - maxBytes)];
    NSData *tail = [fh readDataToEndOfFile];
    [fh closeFile];
    if (!tail.length) return @"";
    NSUInteger start = 0;
    const uint8_t *bytes = tail.bytes;
    while (start < tail.length && start < 4 && (bytes[start] & 0xC0) == 0x80) start++;
    NSData *clean = (start > 0) ? [tail subdataWithRange:NSMakeRange(start, tail.length - start)] : tail;
    NSString *s = [[NSString alloc] initWithData:clean encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:clean encoding:NSISOLatin1StringEncoding];
    return s;
}

@implementation LogsViewController {
    UITextView *_tv;
    UISegmentedControl *_seg;
    UILabel *_metaLabel;
    NSTimer *_timer;
    NSArray<NSDictionary *> *_sources;
    dispatch_queue_t _ioQueue;
    NSString *_lastLoadedKey;
    BOOL _busyDiag;
    BOOL _loading;
    BOOL _pendingReload;
    BOOL _pendingForce;
    BOOL _switchedTab;
    UIButton *_moreBtn;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"运行日志";
    self.view.backgroundColor = CBNBg();
    SA_InstallAmbientBackdrop(self.view);
    _ioQueue = dispatch_queue_create("com.cbn5g.logs.io", DISPATCH_QUEUE_SERIAL);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShareCurrentLog)];
    _sources = @[
        @{@"file": @"diag_summary_latest.txt"},
        @{@"file": @"deep_diag_latest.txt"},
        @{@"file": @"engine_log.txt"},
        @{@"file": @"boot_trace.log"},
        @{@"file": @"exception_last.txt"}
    ];

    // 精简为 2 层顶栏：第 1 层 5 段切换；第 2 层 元信息 + 刷新/更多菜单（USB 开关已迁入「工具」页）
    _seg = [[UISegmentedControl alloc] initWithItems:@[@"摘要", @"报告", @"执行", @"启动", @"异常"]];
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    BOOL hasSummary = docs && [NSFileManager.defaultManager fileExistsAtPath:[docs stringByAppendingPathComponent:@"diag_summary_latest.txt"]];
    _seg.selectedSegmentIndex = hasSummary ? 0 : 2;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    _metaLabel = MKLabel(@"", 12.5, UIFontWeightMedium, CBNSub());
    _metaLabel.numberOfLines = 1;
    _metaLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    [_metaLabel setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];
    [_metaLabel setContentHuggingPriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIButton *bRefresh = [self makeCompactIconBtn:@"arrow.clockwise" a11y:@"刷新日志" action:@selector(onRefreshBtn:)];

    UIButton *bMore = [self makeCompactIconBtn:@"ellipsis.circle" a11y:@"更多日志操作" action:nil];
    bMore.showsMenuAsPrimaryAction = YES;
    bMore.menu = [self buildLogsActionMenu];
    _moreBtn = bMore;

    UIStackView *metaRow = [[UIStackView alloc] initWithArrangedSubviews:@[_metaLabel, bRefresh, bMore]];
    metaRow.axis = UILayoutConstraintAxisHorizontal;
    metaRow.alignment = UIStackViewAlignmentCenter;
    metaRow.spacing = 4;
    metaRow.translatesAutoresizingMaskIntoConstraints = NO;

    [self.view addSubview:_seg];
    [self.view addSubview:metaRow];

    SA_GlassCard *logCard = [[SA_GlassCard alloc] initWithRadius:20.0 interactive:NO];
    logCard.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:logCard];

    _tv = [[UITextView alloc] init];
    _tv.editable = NO;
    _tv.alwaysBounceVertical = YES;
    _tv.backgroundColor = [UIColor clearColor];
    _tv.adjustsFontForContentSizeCategory = YES;
    _tv.textContainerInset = UIEdgeInsetsMake(14, 12, 16, 12);
    _tv.translatesAutoresizingMaskIntoConstraints = NO;
    [logCard.contentView addSubview:_tv];

    [NSLayoutConstraint activateConstraints:@[
        [_seg.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:10],
        [_seg.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [_seg.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [metaRow.topAnchor constraintEqualToAnchor:_seg.bottomAnchor constant:6],
        [metaRow.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [metaRow.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-10],

        [logCard.topAnchor constraintEqualToAnchor:metaRow.bottomAnchor constant:4],
        [logCard.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor constant:-10],
        [logCard.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [logCard.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],

        [_tv.topAnchor constraintEqualToAnchor:logCard.contentView.topAnchor],
        [_tv.bottomAnchor constraintEqualToAnchor:logCard.contentView.bottomAnchor],
        [_tv.leadingAnchor constraintEqualToAnchor:logCard.contentView.leadingAnchor],
        [_tv.trailingAnchor constraintEqualToAnchor:logCard.contentView.trailingAnchor]
    ]];
}

- (UIButton *)makeCompactIconBtn:(NSString *)sym a11y:(NSString *)label action:(nullable SEL)action {
    UIButtonConfiguration *cfg = [UIButtonConfiguration plainButtonConfiguration];
    cfg.image = [UIImage systemImageNamed:sym withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIFontWeightSemibold]];
    cfg.baseForegroundColor = CBNBlue();
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(8, 8, 8, 8);
    UIButton *b = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    b.accessibilityLabel = label;
    [b.widthAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [b.heightAnchor constraintGreaterThanOrEqualToConstant:44].active = YES;
    [b setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [b setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    if (action) [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (UIMenu *)buildLogsActionMenu {
    __weak typeof(self) ws = self;
    UIAction *copyAct = [UIAction actionWithTitle:@"复制当前内容"
                                            image:[UIImage systemImageNamed:@"doc.on.doc"]
                                       identifier:nil
                                          handler:^(__kindof UIAction * _) { [ws onCopy]; }];
    UIAction *diagAct = [UIAction actionWithTitle:@"运行体检（生成摘要）"
                                            image:[UIImage systemImageNamed:@"waveform.path.ecg"]
                                       identifier:nil
                                          handler:^(__kindof UIAction * _) { [ws onRunDeepDiag]; }];
    UIAction *chkAct = [UIAction actionWithTitle:@"素材自检（35 份 / 41 项）"
                                           image:[UIImage systemImageNamed:@"checkmark.shield"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onVerifyAssets]; }];
    UIAction *expAct = [UIAction actionWithTitle:@"导出诊断信息…"
                                           image:[UIImage systemImageNamed:@"square.and.arrow.up"]
                                      identifier:nil
                                         handler:^(__kindof UIAction * _) { [ws onShareCurrentLog]; }];
    return [UIMenu menuWithTitle:@"" children:@[copyAct, diagAct, chkAct, expAct]];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadCurrentLogForce:YES];
    [_timer invalidate];
    __weak typeof(self) ws = self;
    _timer = [NSTimer scheduledTimerWithTimeInterval:2.0 repeats:YES block:^(NSTimer * _) {
        LogsViewController *s = ws;
        if (!s || s->_busyDiag) return;
        [s reloadCurrentLogForce:NO];
    }];
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [_timer invalidate];
    _timer = nil;
}

- (void)dealloc { [_timer invalidate]; }

- (void)onSegChanged {
    SA_HapticSelect();
    _switchedTab = YES;
    _lastLoadedKey = nil;
    [self reloadCurrentLogForce:YES];
}

- (void)onRefreshBtn:(id)sender {
    SA_HapticLight();
    [self reloadCurrentLogForce:YES];
}

- (void)reloadCurrentLogForce:(BOOL)force {
    if (_loading) {
        _pendingReload = YES;
        if (force) _pendingForce = YES;
        return;
    }
    NSInteger idx = _seg.selectedSegmentIndex;
    if (idx < 0 || idx >= (NSInteger)_sources.count) return;
    NSString *fileName = _sources[idx][@"file"];
    NSString *lastKey = force ? nil : _lastLoadedKey;
    _loading = YES;

    __weak typeof(self) ws = self;
    dispatch_async(_ioQueue, ^{
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:fileName];
        NSDictionary *attrs = [[NSFileManager defaultManager] attributesOfItemAtPath:path error:nil];
        unsigned long long sz = attrs ? attrs.fileSize : 0;
        double mtime = attrs.fileModificationDate ? attrs.fileModificationDate.timeIntervalSince1970 : 0.0;
        NSString *curKey = [NSString stringWithFormat:@"%@|%llu|%.3f", fileName, sz, mtime];

        if (lastKey && [lastKey isEqualToString:curKey]) {
            dispatch_async(dispatch_get_main_queue(), ^{
                LogsViewController *s = ws;
                if (!s) return;
                s->_loading = NO;
                BOOL runPending = s->_pendingReload;
                BOOL pf = s->_pendingForce;
                s->_pendingReload = NO;
                s->_pendingForce = NO;
                if (runPending) [s reloadCurrentLogForce:pf];
            });
            return;
        }

        BOOL trunc = NO;
        NSString *raw = SA_ReadFileTailUTF8(path, 256 * 1024, &sz, NULL, &trunc);
        if (!raw.length) {
            raw = (idx == 0)
                ? @"（暂无一屏摘要，点右上「⋯ → 运行体检」即可自动生成，发微信 / 酷安不截断）"
                : @"（暂无内容，执行一次操作或点「⋯ → 运行体检」后这里会有记录）";
        } else if (trunc) {
            raw = [@"（文件较大，仅预览末尾 256 KB；点右上角分享可导出完整文件）\n\n" stringByAppendingString:raw];
        }
        NSAttributedString *attr = SA_HighlightLogText(raw);
        NSString *timeTag = @"";
        if (attrs && attrs.fileModificationDate) {
            static NSDateFormatter *mdf = nil;
            static dispatch_once_t once;
            dispatch_once(&once, ^{ mdf = [[NSDateFormatter alloc] init]; mdf.dateFormat = @"MM-dd HH:mm"; });
            timeTag = [NSString stringWithFormat:@" · %@", [mdf stringFromDate:attrs.fileModificationDate]];
        }
        NSString *meta = (sz >= 1024)
            ? [NSString stringWithFormat:@"%.1f KB%@ · %@", (double)sz / 1024.0, timeTag, fileName]
            : [NSString stringWithFormat:@"%llu B%@ · %@", sz, timeTag, fileName];

        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_loading = NO;
            BOOL runPending = s->_pendingReload;
            BOOL pf = s->_pendingForce;
            s->_pendingReload = NO;
            s->_pendingForce = NO;
            if (s->_seg.selectedSegmentIndex == idx) {
                BOOL scrollTop = s->_switchedTab;
                BOOL wasEmpty = (s->_lastLoadedKey == nil);
                BOOL tailTab = (idx == 2 || idx == 3);
                BOOL atBottom = !scrollTop && tailTab && ((s->_tv.contentOffset.y + s->_tv.bounds.size.height >= s->_tv.contentSize.height - 80) || wasEmpty);
                s->_switchedTab = NO;
                s->_lastLoadedKey = curKey;
                s->_metaLabel.text = meta;
                s->_tv.attributedText = attr;
                if (scrollTop) {
                    [s->_tv setContentOffset:CGPointMake(0, 0) animated:NO];
                } else if (atBottom && s->_tv.contentSize.height > s->_tv.bounds.size.height) {
                    [s->_tv setContentOffset:CGPointMake(0, s->_tv.contentSize.height - s->_tv.bounds.size.height) animated:NO];
                }
            }
            if (runPending) [s reloadCurrentLogForce:pf];
        });
    });
}

- (void)onCopy {
    NSString *txt = _tv.text ?: @"";
    [UIPasteboard generalPasteboard].string = txt;
    SA_HapticNotify(UINotificationFeedbackTypeSuccess);
    BOOL isSum = (_seg.selectedSegmentIndex == 0);
    NSString *tip = isSum
        ? [NSString stringWithFormat:@"已复制一屏摘要（%lu 字），可直接发微信 / 酷安不截断。", (unsigned long)txt.length]
        : [NSString stringWithFormat:@"已复制当前内容（%lu 字）。若发微信/酷安被截断，请切到「摘要」复制或点右上角分享。", (unsigned long)txt.length];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"已复制" message:tip preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)onShareCurrentLog {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"导出诊断信息"
                                                                  message:@"发群/反馈推荐优先发「摘要」或导出完整诊断包。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    [sheet addAction:[UIAlertAction actionWithTitle:@"分享当前页文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        LogsViewController *s = ws;
        if (!s) return;
        NSDictionary *src = s->_sources[s->_seg.selectedSegmentIndex];
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        NSString *path = [docs stringByAppendingPathComponent:src[@"file"]];
        NSArray *items = [NSFileManager.defaultManager fileExistsAtPath:path]
            ? @[[NSURL fileURLWithPath:path]]
            : @[s->_tv.text ?: @""];
        UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:items applicationActivities:nil];
        av.popoverPresentationController.barButtonItem = s.navigationItem.rightBarButtonItem;
        [s presentViewController:av animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出完整诊断包（推荐）" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        LogsViewController *s = ws;
        if (!s) return;
        NSString *bundlePath = CBNExportDiagnostics();
        if (!bundlePath.length) return;
        UIActivityViewController *av = [[UIActivityViewController alloc] initWithActivityItems:@[[NSURL fileURLWithPath:bundlePath]] applicationActivities:nil];
        av.popoverPresentationController.barButtonItem = s.navigationItem.rightBarButtonItem;
        [s presentViewController:av animated:YES completion:nil];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    sheet.popoverPresentationController.barButtonItem = self.navigationItem.rightBarButtonItem;
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)onRunDeepDiag {
    if (_busyDiag) return;
    _busyDiag = YES;
    _moreBtn.enabled = NO;
    _metaLabel.text = @"正在后台生成一屏摘要与体检报告…";
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        @try { [[StandaloneEngine sharedEngine] deepDiagnosticSnapshotGrant:YES]; } @catch (__unused NSException *ex) {}
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_moreBtn.enabled = YES;
            s->_switchedTab = YES;
            s->_seg.selectedSegmentIndex = 0;
            s->_lastLoadedKey = nil;
            SA_HapticNotify(UINotificationFeedbackTypeSuccess);
            [s reloadCurrentLogForce:YES];
        });
    });
}

- (void)onVerifyAssets {
    if (_busyDiag) return;
    _busyDiag = YES;
    _moreBtn.enabled = NO;
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *res = [[StandaloneEngine sharedEngine] verifyBundledAssets];
        dispatch_async(dispatch_get_main_queue(), ^{
            LogsViewController *s = ws;
            if (!s) return;
            s->_busyDiag = NO;
            s->_moreBtn.enabled = YES;
            BOOL ok = [res[@"ok"] boolValue];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            UIAlertController *a = [UIAlertController alertControllerWithTitle:(ok ? @"内置素材完整（35 份 / 41 项）" : @"检测到素材异常")
                                                                      message:(res[@"summary"] ?: @"无结果")
                                                               preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
            [s presentViewController:a animated:YES completion:nil];
        });
    });
}

@end

#pragma mark - 安全备份管理页（原生 InsetGrouped + 语义角标 + 左滑导出/删除）

@interface BackupManagerViewController ()
@property (atomic, assign) BOOL cancelRequested;
@end

@implementation BackupManagerViewController {
    StandaloneEngine *_eng;
    NSArray<NSDictionary *> *_manualBackups;
    NSArray<NSDictionary *> *_autoBackups;
    __weak UIDocumentPickerViewController *_exportPicker;
    NSURL *_exportTempURL;
    BOOL _busy;
    UIActivityIndicatorView *_spinner;
}

- (void)dealloc {
    if (_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:_exportTempURL error:NULL];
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
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.backgroundView = SA_MakeAmbientBackdropView();
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    _eng = [StandaloneEngine sharedEngine];
    _manualBackups = @[];
    _autoBackups = @[];
    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 66;

    UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
    addBtn.accessibilityLabel = @"新建安全备份";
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

- (void)setBusyState:(BOOL)busy title:(NSString *)title cancellable:(BOOL)cancellable {
    _busy = busy;
    if (!busy) self.cancelRequested = NO;
    self.navigationItem.hidesBackButton = busy;
    self.navigationController.interactivePopGestureRecognizer.enabled = !busy;
    self.tableView.userInteractionEnabled = !busy;
    if (busy) {
        self.title = title ?: @"处理中…";
        [_spinner startAnimating];
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithCustomView:_spinner];
        if (cancellable) {
            self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"取消" style:UIBarButtonItemStylePlain target:self action:@selector(onCancelBusyTapped)];
        } else {
            UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
            addBtn.enabled = NO;
            self.navigationItem.rightBarButtonItem = addBtn;
        }
    } else {
        self.title = @"安全备份与恢复";
        [_spinner stopAnimating];
        self.navigationItem.leftBarButtonItem = nil;
        UIBarButtonItem *addBtn = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd target:self action:@selector(onCreateBackupTapped)];
        addBtn.accessibilityLabel = @"新建安全备份";
        self.navigationItem.rightBarButtonItem = addBtn;
    }
}

- (void)onCancelBusyTapped {
    self.cancelRequested = YES;
    self.navigationItem.rightBarButtonItem.enabled = NO;
    self.title = @"正在取消…";
}

- (void)showSimpleAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

- (BOOL)ensureAccessWithUI:(StandaloneEngine *)engRef {
    __weak typeof(self) ws = self;
    return SA_EnsureAccessWithCancel(engRef, 3, 15.0, ^BOOL{
        BackupManagerViewController *s = ws;
        return !s || s.cancelRequested;
    }, ^(NSInteger attempt) {
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (s && s->_busy && !s.cancelRequested) {
                s.title = [NSString stringWithFormat:@"申请权限 (%ld/3)…", (long)attempt];
            }
        });
    });
}

- (NSString *)formatBytes:(unsigned long long)bytes {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024) return [NSString stringWithFormat:@"%.1f KB", (double)bytes / 1024.0];
    return [NSString stringWithFormat:@"%.2f MB", (double)bytes / (1024.0 * 1024.0)];
}

- (void)onCreateBackupTapped {
    if (_busy) return;
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"创建安全备份"
                                                              message:@"将完整保存双卡全部软链、Overlay 所有配置及六家 PRI/签名素材，并自动做 SHA-256 校验。"
                                                       preferredStyle:UIAlertControllerStyleAlert];
    [a addTextFieldWithConfigurationHandler:^(UITextField *tf) {
        tf.placeholder = @"备份备注（例如：重刷前正常5GA状态）";
        tf.clearButtonMode = UITextFieldViewModeWhileEditing;
    }];
    __weak typeof(self) ws = self;
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:@"立即备份" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        UIAlertController *sa = wa;
        NSString *note = sa.textFields.firstObject.text ?: @"";
        [ws runCreateBackupWithNote:note];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runCreateBackupWithNote:(NSString *)note {
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在备份…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        NSDictionary *created = nil;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作。" : @"暂时未获取系统目录读取权限，请保持屏幕常亮后重试。"}];
        } else {
            @try { created = [engRef createManualBackupWithNote:note error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"备份异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            SA_HapticNotify(created ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (created) {
                [s showSimpleAlert:@"安全备份成功 ✅"
                               msg:[NSString stringWithFormat:@"备注：%@\n软链：%@ 条 · Overlay：%@ 个 · 素材：%@ 个\n已通过 SHA-256 完整性校验，保存在「文件」App → 我的 iPhone → 5GA 助手 → SafeBackups。",
                                    created[@"title"] ?: @"手动备份", created[@"linkCount"] ?: @0, created[@"overlayCount"] ?: @0, created[@"extraFileCount"] ?: @0]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"备份未完成") msg:(err.localizedDescription ?: @"未知错误")];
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

- (void)finishExport {
    if (_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:_exportTempURL error:NULL];
    _exportTempURL = nil;
    _exportPicker = nil;
}

- (void)documentPickerWasCancelled:(UIDocumentPickerViewController *)controller {
    if (controller == _exportPicker) [self finishExport];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    if (controller == _exportPicker) {
        [self finishExport];
        return;
    }
    NSURL *url = urls.firstObject;
    if (!url) return;
    [self setBusyState:YES title:@"正在导入…" cancellable:NO];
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
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            SA_HapticNotify(imp ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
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
    if (section == 2) return @"左滑备份可快速导出或删除；恢复或兜底前自动保存安全点，重装/换签名工具会清空本地备份。";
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
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"BackupRowV2"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"BackupRowV2"];
    for (UIView *sub in cell.contentView.subviews) [sub removeFromSuperview];

    if (indexPath.section == 0) {
        NSArray *titles = @[@"立即创建安全备份", @"导入外部备份", @"官方纯净底稿（兜底）", @"清理旧自动快照"];
        NSArray *subs = @[
            @"保存双卡软链、Overlay 与六家 PRI（SHA-256）",
            @"导入 .cbnbackup.json 备份包",
            @"常规还原或强力重置（不依赖旧备份）",
            @"保留原始基线、全部手动备份与最近 3 份自动快照"
        ];
        NSArray *syms = @[@"plus", @"square.and.arrow.down", @"arrow.triangle.2.circlepath", @"trash"];
        NSArray *colors = @[CBNBlue(), [UIColor systemIndigoColor], [UIColor systemOrangeColor], CBNSub()];
        NSArray *titleColors = @[CBNBlue(), CBNInk(), [UIColor systemOrangeColor], CBNInk()];

        UIView *badge = SA_MakeIconBadge(syms[indexPath.row], colors[indexPath.row], 28.0, 7.0);
        UILabel *tL = [[UILabel alloc] init];
        tL.text = titles[indexPath.row];
        tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.5, UIFontWeightSemibold);
        tL.adjustsFontForContentSizeCategory = YES;
        tL.textColor = titleColors[indexPath.row];
        tL.numberOfLines = 1;

        UILabel *sL = [[UILabel alloc] init];
        sL.text = subs[indexPath.row];
        sL.font = SA_DynamicFont(UIFontTextStyleFootnote, 12.5, UIFontWeightRegular);
        sL.adjustsFontForContentSizeCategory = YES;
        sL.textColor = CBNSub();
        sL.numberOfLines = 2;

        UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[tL, sL]];
        textSt.axis = UILayoutConstraintAxisVertical;
        textSt.spacing = 2;
        [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

        UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[badge, textSt]];
        row.axis = UILayoutConstraintAxisHorizontal;
        row.alignment = UIStackViewAlignmentCenter;
        row.spacing = 12;
        row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 8);
        row.layoutMarginsRelativeArrangement = YES;
        row.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:row];
        [NSLayoutConstraint activateConstraints:@[
            [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
            [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor],
            [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
            [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor]
        ]];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
        return cell;
    }

    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) {
        UILabel *emptyL = [[UILabel alloc] init];
        emptyL.text = (indexPath.section == 1) ? @"暂无手动备份，点右上角「+」创建" : @"暂无自动快照或原始基线";
        emptyL.font = SA_DynamicFont(UIFontTextStyleFootnote, 13.5, UIFontWeightRegular);
        emptyL.adjustsFontForContentSizeCategory = YES;
        emptyL.textColor = CBNSub();
        emptyL.textAlignment = NSTextAlignmentCenter;
        emptyL.numberOfLines = 0;
        emptyL.translatesAutoresizingMaskIntoConstraints = NO;
        [cell.contentView addSubview:emptyL];
        [NSLayoutConstraint activateConstraints:@[
            [emptyL.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor constant:16],
            [emptyL.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor constant:-16],
            [emptyL.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor constant:16],
            [emptyL.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor constant:-16]
        ]];
        cell.accessoryType = UITableViewCellAccessoryNone;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }

    NSString *kind = bk[@"kind"] ?: @"auto";
    NSString *symName = @"clock";
    UIColor *symColor = CBNSub();
    NSString *kindTag = @"自动";
    if ([kind isEqualToString:@"baseline"]) {
        symName = @"shield.lefthalf.filled";
        symColor = CBNGreen();
        kindTag = @"基线";
    } else if ([kind isEqualToString:@"manual"]) {
        symName = @"bookmark.fill";
        symColor = CBNBlue();
        kindTag = @"手动";
    } else if ([kind isEqualToString:@"pre_restore"]) {
        symName = @"clock.arrow.circlepath";
        symColor = [UIColor systemOrangeColor];
        kindTag = @"安全点";
    }

    UIView *badge = SA_MakeIconBadge(symName, symColor, 28.0, 7.0);

    UILabel *tL = [[UILabel alloc] init];
    tL.text = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    tL.font = SA_DynamicFont(UIFontTextStyleSubheadline, 15.0, UIFontWeightSemibold);
    tL.adjustsFontForContentSizeCategory = YES;
    tL.textColor = CBNInk();
    tL.numberOfLines = 1;
    tL.lineBreakMode = NSLineBreakByTruncatingTail;
    [tL setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    UIView *tagPill = SA_MakeBadgePill(kindTag, symColor, [symColor colorWithAlphaComponent:0.14], NULL);
    UIStackView *titleRow = [[UIStackView alloc] initWithArrangedSubviews:@[tL, tagPill]];
    titleRow.axis = UILayoutConstraintAxisHorizontal;
    titleRow.alignment = UIStackViewAlignmentCenter;
    titleRow.spacing = 6;

    NSString *szStr = [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]];
    NSMutableString *line1 = [NSMutableString stringWithFormat:@"%@ · %@ · 软链 %@ / OV %@ / 素材 %@",
        bk[@"createdAt"] ?: @"", szStr, bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0];
    if (![bk[@"canDelete"] boolValue]) [line1 appendString:@" · 受保护"];

    UILabel *sL = [[UILabel alloc] init];
    sL.text = line1;
    sL.font = SA_DynamicFont(UIFontTextStyleCaption1, 12.0, UIFontWeightRegular);
    sL.adjustsFontForContentSizeCategory = YES;
    sL.textColor = CBNSub();
    sL.numberOfLines = 2;

    UIStackView *textSt = [[UIStackView alloc] initWithArrangedSubviews:@[titleRow, sL]];
    textSt.axis = UILayoutConstraintAxisVertical;
    textSt.spacing = 3;
    [textSt setContentCompressionResistancePriority:UILayoutPriorityDefaultLow forAxis:UILayoutConstraintAxisHorizontal];

    if ([bk[@"isDirtyBaseline"] boolValue]) {
        UILabel *warnL = [[UILabel alloc] init];
        warnL.text = @"⚠️ 基线可能已被旧版改动，勿直接依赖";
        warnL.font = SA_DynamicFont(UIFontTextStyleCaption1, 11.5, UIFontWeightMedium);
        warnL.adjustsFontForContentSizeCategory = YES;
        warnL.textColor = [UIColor systemOrangeColor];
        warnL.numberOfLines = 1;
        [textSt addArrangedSubview:warnL];
    }

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[badge, textSt]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 12;
    row.layoutMargins = UIEdgeInsetsMake(10, 14, 10, 8);
    row.layoutMarginsRelativeArrangement = YES;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [cell.contentView addSubview:row];
    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:cell.contentView.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:cell.contentView.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:cell.contentView.leadingAnchor],
        [row.trailingAnchor constraintEqualToAnchor:cell.contentView.trailingAnchor]
    ]];

    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    return cell;
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (_busy || indexPath.section == 0) return nil;
    NSDictionary *bk = [self backupForIndexPath:indexPath];
    if (!bk) return nil;
    NSString *path = bk[@"path"];
    NSString *title = bk[@"title"] ?: bk[@"id"] ?: @"备份";
    UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
    __weak typeof(self) ws = self;

    NSMutableArray<UIContextualAction *> *actions = [NSMutableArray array];
    if ([bk[@"canDelete"] boolValue]) {
        UIContextualAction *del = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                                          title:@"删除"
                                                                        handler:^(UIContextualAction * _, UIView * _v, void (^done)(BOOL)) {
            [ws confirmDeleteBackupAtPath:path title:title];
            done(YES);
        }];
        [actions addObject:del];
    }
    UIContextualAction *exp = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleNormal
                                                                      title:@"导出"
                                                                    handler:^(UIContextualAction * _, UIView * _v, void (^done)(BOOL)) {
        [ws runExportBackupAtPath:path anchorView:cell];
        done(YES);
    }];
    exp.backgroundColor = CBNBlue();
    [actions addObject:exp];
    return [UISwipeActionsConfiguration configurationWithActions:actions];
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

    NSString *verStr = [bk[@"appVersion"] isKindOfClass:[NSString class]] ? bk[@"appVersion"] : @"";
    NSString *hwStr = [bk[@"hwMachine"] isKindOfClass:[NSString class]] ? bk[@"hwMachine"] : @"";
    NSString *metaExtra = (verStr.length || hwStr.length)
        ? [NSString stringWithFormat:@"\n版本：%@ · 机型：%@", verStr.length ? verStr : @"-", hwStr.length ? hwStr : @"-"]
        : @"";
    NSString *msg = [NSString stringWithFormat:@"目录：%@\n时间：%@\n大小：%@\n软链 %@ · Overlay %@ · 素材 %@%@",
        bk[@"id"] ?: @"", bk[@"createdAt"] ?: @"", [self formatBytes:[bk[@"totalBytes"] unsignedLongLongValue]],
        bk[@"linkCount"] ?: @0, bk[@"overlayCount"] ?: @0, bk[@"extraFileCount"] ?: @0, metaExtra];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;

    [sheet addAction:[UIAlertAction actionWithTitle:@"完整性校验" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws runVerifyBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"从该备份恢复" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
        [ws confirmRestoreBackupAtPath:path title:title];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:@"导出到文件" style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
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
    [self setBusyState:YES title:@"校验中…" cancellable:NO];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        NSDictionary *ver = [sBg->_eng verifyBackupAtPath:path];
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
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
    self.cancelRequested = NO;
    [self setBusyState:YES title:@"正在恢复…" cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消恢复，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
        } else {
            @try { ok = [engRef restoreFromBackupPath:path error:&err]; }
            @catch (NSException *ex) { err = [NSError errorWithDomain:@"SAGA" code:1099 userInfo:@{NSLocalizedDescriptionKey: ex.reason ?: @"恢复异常"}]; }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            BackupManagerViewController *s = ws;
            if (!s) return;
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (ok) {
                [s showSimpleAlert:@"恢复完成 ✅"
                               msg:[NSString stringWithFormat:@"已还原备份「%@」，恢复前状态已自动保存为 pre_restore_* 安全点。\n\n请【手动关机再开机】使配置生效。", title]];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : @"恢复未完成") msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)runExportBackupAtPath:(NSString *)path anchorView:(UIView *)anchor {
    [self setBusyState:YES title:@"打包导出…" cancellable:NO];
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
            [s setBusyState:NO title:nil cancellable:NO];
            if (outURL) {
                if (s->_exportTempURL) [NSFileManager.defaultManager removeItemAtURL:s->_exportTempURL error:NULL];
                UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc] initForExportingURLs:@[outURL] asCopy:YES];
                s->_exportTempURL = outURL;
                s->_exportPicker = picker;
                picker.delegate = s;
                picker.popoverPresentationController.sourceView = anchor ?: s.view;
                picker.popoverPresentationController.sourceRect = anchor ? anchor.bounds : s.view.bounds;
                [s presentViewController:picker animated:YES completion:nil];
            } else {
                [s showSimpleAlert:@"导出未完成" msg:(err.localizedDescription ?: @"未知错误")];
            }
        });
    });
}

- (void)onOfficialFallbackTapped:(UIView *)anchor {
    if (_busy) return;
    NSDictionary *compat = [_eng deviceCompatibilityInfo];
    if (![compat[@"canUseOfficialFallback"] boolValue]) {
        [self showSimpleAlert:@"当前机型不支持官方兜底"
                          msg:[NSString stringWithFormat:@"%@\n\n兜底底稿为 X80 / iPhone 17 / 74.0.2 参数，不适用于非 X80 机型。如需还原请直接点主页「恢复」或从下方备份列表还原最早快照。", compat[@"reason"] ?: @"非 X80 机型"]];
        return;
    }
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:@"官方纯净底稿（兜底）"
                                                                  message:@"旧版基线被 1.3.4～1.3.9 或其他工具污染时使用。不依赖历史备份，写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）。"
                                                           preferredStyle:UIAlertControllerStyleActionSheet];
    __weak typeof(self) ws = self;
    for (NSString *sl in @[@"1", @"2"]) {
        NSString *ct = [_eng normalizeCarrierType:nil forSlot:sl];
        if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:ct]) continue;
        NSString *cTitle = [_eng carrierTitleForType:ct];
        NSString *itemTitle = [NSString stringWithFormat:@"卡 %@ · %@", sl, cTitle];
        [sheet addAction:[UIAlertAction actionWithTitle:itemTitle style:UIAlertActionStyleDefault handler:^(UIAlertAction * _) {
            [ws chooseFallbackModeForCarrierType:ct slot:sl title:itemTitle anchorView:anchor];
        }]];
    }
    NSArray *manualItems = @[
        @[@"中国移动（全部匹配）", @"cmcc"],
        @[@"中国联通（全部匹配）", @"unicom"],
        @[@"CUniq HK（全部匹配）", @"cuniq"],
        @[@"Singtel 新加坡（全部匹配）", @"singtel"],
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
        ? @"执行前会自动保存安全点。将先写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、解锁目录，再清除本工具自建的 PRI 目录与失效/自建 prefs 软链。\n\n美版有锁卡贴机慎用（若卡贴失效需进卡贴菜单重刷）。完成后需【手动关机等屏幕全黑约 10 秒再开机】。"
        : @"执行前会自动保存安全点（可随时反悔）。还原后将写回对应官方原生参数（大陆 / CUniq 74.0.2 · Singtel 74.0）、归位被误指到自建目录的软链并解锁目录（保留卡贴原有其它软链）。\n\n完成后需【手动关机等屏幕全黑约 10 秒再开机】生效。";
    UIAlertController *a = [UIAlertController alertControllerWithTitle:head message:msg preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [a addAction:[UIAlertAction actionWithTitle:(deep ? @"确认强力重置" : @"确认还原") style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        [ws runOfficialFallbackForCarrierType:cType slot:slot title:title deepReset:deep];
    }]];
    [self presentViewController:a animated:YES completion:nil];
}

- (void)runOfficialFallbackForCarrierType:(NSString *)cType slot:(nullable NSString *)slot title:(NSString *)title deepReset:(BOOL)deep {
    self.cancelRequested = NO;
    [self setBusyState:YES title:(deep ? @"强力重置中…" : @"官方兜底恢复中…") cancellable:YES];
    __weak typeof(self) ws = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BackupManagerViewController *sBg = ws;
        if (!sBg) return;
        StandaloneEngine *engRef = sBg->_eng;
        BOOL okA = [sBg ensureAccessWithUI:engRef];
        BOOL cancelled = sBg.cancelRequested;
        BOOL ok = NO;
        NSError *err = nil;
        if (!okA) {
            err = [NSError errorWithDomain:@"SAGA" code:1001 userInfo:@{NSLocalizedDescriptionKey: cancelled ? @"已取消操作，未做任何改动。" : @"暂时未获取系统目录写入权限，未做任何改动。"}];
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
            [s setBusyState:NO title:nil cancellable:NO];
            [s reloadBackups];
            SA_HapticNotify(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError);
            if (ok) {
                NSString *okTitle = deep ? @"强力重置完成 ✅" : @"官方兜底恢复完成 ✅";
                NSString *okMsg = deep
                    ? [NSString stringWithFormat:@"已完成「%@」强力重置并保存安全点。\n\n请【手动关机等屏幕全黑约 10 秒再开机】，让系统重建配置后再决定是否重开 5G/5GA。", title]
                    : [NSString stringWithFormat:@"已将「%@」还原为对应官方原生参数并解锁目录（已保存安全点）。\n\n请【手动关机等屏幕全黑约 10 秒再开机】生效；如需重开 5G/5GA，重启后再点「开启 5G/5GA」。", title];
                [s showSimpleAlert:okTitle msg:okMsg];
            } else {
                [s showSimpleAlert:(cancelled ? @"已取消" : (deep ? @"强力重置未完成" : @"官方兜底恢复未完成")) msg:(err.localizedDescription ?: @"未知错误")];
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
        [s0 setBusyState:YES title:@"清理中…" cancellable:NO];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BackupManagerViewController *sBg = ws;
            if (!sBg) return;
            NSError *err = nil;
            NSDictionary *res = [sBg->_eng cleanupOldAutoBackupsKeepRecent:3 error:&err];
            dispatch_async(dispatch_get_main_queue(), ^{
                BackupManagerViewController *s = ws;
                if (!s) return;
                [s setBusyState:NO title:nil cancellable:NO];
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
