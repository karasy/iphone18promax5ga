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

static UIColor *CBNBlue(void)      { return [UIColor systemBlueColor]; }
static UIColor *CBNBg(void)        { return [UIColor systemGroupedBackgroundColor]; }
static UIColor *CBNCardBg(void)    { return [UIColor secondarySystemGroupedBackgroundColor]; }
static UIColor *CBNInk(void)       { return [UIColor labelColor]; }
static UIColor *CBNSub(void)       { return [UIColor secondaryLabelColor]; }
static UIColor *CBNGreen(void)     { return [UIColor systemGreenColor]; }

static void SA_ApplySquircle(UIView *v, CGFloat radius) {
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = @"continuous";
}

static UIColor *SA_GlassBorderColor(UITraitCollection *tc) {
    BOOL dark = (tc && tc.userInterfaceStyle == UIUserInterfaceStyleDark);
    return dark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:1.0 alpha:0.78];
}

// 原生毛玻璃卡片：零新增框架、自适应深浅色、带高光细边与连续圆角
@interface SA_GlassCard : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius style:(UIBlurEffectStyle)style;
@end

@implementation SA_GlassCard {
    UIVisualEffectView *_blurView;
}
- (instancetype)initWithRadius:(CGFloat)radius style:(UIBlurEffectStyle)style {
    self = [super init];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        SA_ApplySquircle(self, radius);
        self.layer.borderWidth = 0.75;
        self.layer.borderColor = SA_GlassBorderColor(self.traitCollection).CGColor;

        _blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:style]];
        SA_ApplySquircle(_blurView, radius);
        _blurView.clipsToBounds = YES;
        _blurView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_blurView];
        [NSLayoutConstraint activateConstraints:@[
            [_blurView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_blurView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_blurView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_blurView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
    }
    return self;
}
- (UIView *)contentView { return _blurView.contentView; }
- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    self.layer.borderColor = SA_GlassBorderColor(self.traitCollection).CGColor;
}
@end

// 纯 UIKit 柔和渐变光晕玻璃底（零图片体积、零 CoreGraphics/QuartzCore 额外链接）
static void SA_InstallAmbientBackdrop(UIView *hostView) {
    UIView *bg = [[UIView alloc] init];
    bg.backgroundColor = [UIColor systemGroupedBackgroundColor];
    bg.userInteractionEnabled = NO;
    bg.clipsToBounds = YES;
    bg.translatesAutoresizingMaskIntoConstraints = NO;

    UIColor *c1 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return [[UIColor systemBlueColor] colorWithAlphaComponent:(dark ? 0.34 : 0.24)];
    }];
    UIColor *c2 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return [[UIColor systemIndigoColor] colorWithAlphaComponent:(dark ? 0.26 : 0.18)];
    }];
    UIColor *c3 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return [[UIColor systemTealColor] colorWithAlphaComponent:(dark ? 0.24 : 0.20)];
    }];

    UIView *orb1 = [[UIView alloc] init]; orb1.backgroundColor = c1; orb1.layer.cornerRadius = 170; orb1.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *orb2 = [[UIView alloc] init]; orb2.backgroundColor = c2; orb2.layer.cornerRadius = 155; orb2.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *orb3 = [[UIView alloc] init]; orb3.backgroundColor = c3; orb3.layer.cornerRadius = 185; orb3.translatesAutoresizingMaskIntoConstraints = NO;

    UIVisualEffectView *mist = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
    mist.translatesAutoresizingMaskIntoConstraints = NO;

    [bg addSubview:orb1];
    [bg addSubview:orb2];
    [bg addSubview:orb3];
    [bg addSubview:mist];

    [hostView insertSubview:bg atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [bg.topAnchor constraintEqualToAnchor:hostView.topAnchor],
        [bg.bottomAnchor constraintEqualToAnchor:hostView.bottomAnchor],
        [bg.leadingAnchor constraintEqualToAnchor:hostView.leadingAnchor],
        [bg.trailingAnchor constraintEqualToAnchor:hostView.trailingAnchor],

        [orb1.widthAnchor constraintEqualToConstant:340],
        [orb1.heightAnchor constraintEqualToConstant:340],
        [orb1.topAnchor constraintEqualToAnchor:bg.topAnchor constant:-60],
        [orb1.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor constant:-90],

        [orb2.widthAnchor constraintEqualToConstant:310],
        [orb2.heightAnchor constraintEqualToConstant:310],
        [orb2.topAnchor constraintEqualToAnchor:bg.topAnchor constant:90],
        [orb2.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor constant:110],

        [orb3.widthAnchor constraintEqualToConstant:370],
        [orb3.heightAnchor constraintEqualToConstant:370],
        [orb3.bottomAnchor constraintEqualToAnchor:bg.bottomAnchor constant:80],
        [orb3.centerXAnchor constraintEqualToAnchor:bg.centerXAnchor constant:-30],

        [mist.topAnchor constraintEqualToAnchor:bg.topAnchor],
        [mist.bottomAnchor constraintEqualToAnchor:bg.bottomAnchor],
        [mist.leadingAnchor constraintEqualToAnchor:bg.leadingAnchor],
        [mist.trailingAnchor constraintEqualToAnchor:bg.trailingAnchor]
    ]];
}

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
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:22.0 style:UIBlurEffectStyleSystemThinMaterial];
    card.translatesAutoresizingMaskIntoConstraints = NO;

    UIStackView *st = [[UIStackView alloc] init];
    st.axis = UILayoutConstraintAxisVertical;
    st.spacing = spacing;
    st.alignment = UIStackViewAlignmentFill;
    st.layoutMargins = insets;
    st.layoutMarginsRelativeArrangement = YES;
    st.translatesAutoresizingMaskIntoConstraints = NO;
    [card.contentView addSubview:st];
    [NSLayoutConstraint activateConstraints:@[
        [st.topAnchor constraintEqualToAnchor:card.contentView.topAnchor],
        [st.bottomAnchor constraintEqualToAnchor:card.contentView.bottomAnchor],
        [st.leadingAnchor constraintEqualToAnchor:card.contentView.leadingAnchor],
        [st.trailingAnchor constraintEqualToAnchor:card.contentView.trailingAnchor]
    ]];
    if (outStack) *outStack = st;
    return card;
}

static UIButton *MKCfgBtn(NSString *title, NSString *symName, BOOL filled, UIColor *tint, UIColor *fg, CGFloat fontSize) {
    UIButtonConfiguration *cfg = filled
        ? [UIButtonConfiguration filledButtonConfiguration]
        : [UIButtonConfiguration tintedButtonConfiguration];
    cfg.title = title;
    cfg.baseBackgroundColor = tint;
    cfg.baseForegroundColor = fg;
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    cfg.imagePadding = 6.0;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(10, 14, 10, 14);
    if (symName.length) {
        UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:fontSize - 1 weight:UIFontWeightSemibold];
        cfg.image = [UIImage systemImageNamed:symName withConfiguration:ic];
    }
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:fontSize weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *b = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    return b;
}

static UIButton *MKBtn(NSString *title, UIColor *bg, UIColor *fg, CGFloat radius) {
    UIButtonConfiguration *cfg = [UIButtonConfiguration filledButtonConfiguration];
    cfg.title = title;
    cfg.baseBackgroundColor = bg;
    cfg.baseForegroundColor = fg;
    cfg.background.cornerRadius = radius;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(6, 10, 6, 10);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        return out;
    };
    UIButton *b = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    return b;
}

static UIView *MKRowCard(NSString *symName, UIColor *tint, NSString *title, NSString *subtitle, UILabel **subOut, id target, SEL action) {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:18.0 style:UIBlurEffectStyleSystemThinMaterial];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *cv = card.contentView;

    UIView *iconBg = [[UIView alloc] init];
    iconBg.backgroundColor = [tint colorWithAlphaComponent:0.16];
    SA_ApplySquircle(iconBg, 10.0);
    iconBg.userInteractionEnabled = NO;
    iconBg.translatesAutoresizingMaskIntoConstraints = NO;

    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIFontWeightSemibold];
    UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symName withConfiguration:ic]];
    iv.tintColor = tint;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    [iconBg addSubview:iv];

    UILabel *tL = MKLabel(title, 16, UIFontWeightSemibold, CBNInk());
    tL.userInteractionEnabled = NO;
    UILabel *sL = MKLabel(subtitle, 12, UIFontWeightRegular, CBNSub());
    sL.userInteractionEnabled = NO;

    UIImageSymbolConfiguration *chCfg = [UIImageSymbolConfiguration configurationWithPointSize:13 weight:UIFontWeightSemibold];
    UIImageView *arrow = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"chevron.right" withConfiguration:chCfg]];
    arrow.tintColor = [UIColor tertiaryLabelColor];
    arrow.contentMode = UIViewContentModeScaleAspectFit;
    arrow.userInteractionEnabled = NO;
    arrow.translatesAutoresizingMaskIntoConstraints = NO;

    for (UIView *v in @[iconBg, tL, sL, arrow]) [cv addSubview:v];
    [NSLayoutConstraint activateConstraints:@[
        [iconBg.leadingAnchor constraintEqualToAnchor:cv.leadingAnchor constant:16],
        [iconBg.centerYAnchor constraintEqualToAnchor:cv.centerYAnchor],
        [iconBg.widthAnchor constraintEqualToConstant:34],
        [iconBg.heightAnchor constraintEqualToConstant:34],
        [iv.centerXAnchor constraintEqualToAnchor:iconBg.centerXAnchor],
        [iv.centerYAnchor constraintEqualToAnchor:iconBg.centerYAnchor],
        [tL.topAnchor constraintEqualToAnchor:cv.topAnchor constant:13],
        [tL.leadingAnchor constraintEqualToAnchor:iconBg.trailingAnchor constant:12],
        [tL.trailingAnchor constraintLessThanOrEqualToAnchor:arrow.leadingAnchor constant:-10],
        [sL.topAnchor constraintEqualToAnchor:tL.bottomAnchor constant:2],
        [sL.leadingAnchor constraintEqualToAnchor:tL.leadingAnchor],
        [sL.trailingAnchor constraintLessThanOrEqualToAnchor:arrow.leadingAnchor constant:-10],
        [sL.bottomAnchor constraintEqualToAnchor:cv.bottomAnchor constant:-13],
        [arrow.centerYAnchor constraintEqualToAnchor:cv.centerYAnchor],
        [arrow.trailingAnchor constraintEqualToAnchor:cv.trailingAnchor constant:-16],
        [arrow.widthAnchor constraintEqualToConstant:12],
        [card.heightAnchor constraintGreaterThanOrEqualToConstant:64]
    ]];
    card.userInteractionEnabled = YES;
    [card addGestureRecognizer:[[UITapGestureRecognizer alloc] initWithTarget:target action:action]];
    card.accessibilityTraits = UIAccessibilityTraitButton;
    if (subOut) *subOut = sL;
    return card;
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
    self.view.backgroundColor = [UIColor systemBackgroundColor];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShare)];
    UITextView *tv = [[UITextView alloc] init];
    tv.editable = NO;
    tv.backgroundColor = [UIColor systemBackgroundColor];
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
            [attr appendAttributedString:[[NSAttributedString alloc] initWithString:[line stringByAppendingString:@"\n"] attributes:@{NSFontAttributeName: bodyF, NSForegroundColorAttributeName: CBNSub(), NSParagraphStyleAttributeName: ps}]];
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
    SA_InstallAmbientBackdrop(self.view);
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction target:self action:@selector(onShareCurrentLog)];
    _sources = @[
        @{@"title": @"执行日志（engine_log.txt，电脑拉取主文件）", @"file": @"engine_log.txt"},
        @{@"title": @"深度体检（deep_diag_latest.txt）", @"file": @"deep_diag_latest.txt"},
        @{@"title": @"本次启动轨迹（boot_trace.log）", @"file": @"boot_trace.log"},
        @{@"title": @"上次启动轨迹（boot_trace_prev.log）", @"file": @"boot_trace_prev.log"},
        @{@"title": @"异常记录（exception_last.txt）", @"file": @"exception_last.txt"}
    ];

    UIView *topWrap = [[UIView alloc] init];
    topWrap.backgroundColor = [UIColor clearColor];
    topWrap.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:topWrap];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"执行", @"体检", @"本次", @"上次", @"异常"]];
    _seg.selectedSegmentIndex = 0;
    [_seg addTarget:self action:@selector(onSegChanged) forControlEvents:UIControlEventValueChanged];
    _seg.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *usbTip = MKLabel(@"点右上角分享可导出 .txt；连接电脑并保持前台也可通过数据线读取。", 12, UIFontWeightRegular, CBNSub());
    _metaLabel = MKLabel(@"", 12, UIFontWeightMedium, CBNSub());
    _metaLabel.translatesAutoresizingMaskIntoConstraints = NO;

    UIButton *bRefresh = MKBtn(@"刷新", [UIColor secondarySystemFillColor], CBNBlue(), 19);
    [bRefresh.heightAnchor constraintEqualToConstant:38].active = YES;
    [bRefresh addTarget:self action:@selector(onRefreshBtn:) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCopy = MKBtn(@"复制", [UIColor secondarySystemFillColor], CBNBlue(), 19);
    [bCopy.heightAnchor constraintEqualToConstant:38].active = YES;
    [bCopy addTarget:self action:@selector(onCopy) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bDiag = MKBtn(@"体检", [UIColor secondarySystemFillColor], CBNBlue(), 19);
    [bDiag.heightAnchor constraintEqualToConstant:38].active = YES;
    [bDiag addTarget:self action:@selector(onRunDeepDiag) forControlEvents:UIControlEventTouchUpInside];

    UIButton *bCheck = MKBtn(@"自检", [UIColor secondarySystemFillColor], CBNBlue(), 19);
    [bCheck.heightAnchor constraintEqualToConstant:38].active = YES;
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
    logCard.backgroundColor = [UIColor colorWithRed:0.11 green:0.12 blue:0.15 alpha:0.92];
    SA_ApplySquircle(logCard, 18.0);
    logCard.layer.borderWidth = 0.75;
    logCard.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;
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
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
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
    CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
    @try {
        if ([_eng ensureSystemAccessOnce]) return YES;
        [_eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}
    for (int i = 0; i < 3; i++) {
        if (CFAbsoluteTimeGetCurrent() - start > 15.0) break;
        usleep(1000000);
        @try {
            if ([_eng ensureSystemAccessOnce]) return YES;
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
    self.navigationController.navigationBar.prefersLargeTitles = YES;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeAlways;
    self.navigationController.navigationBar.tintColor = CBNBlue();
    UINavigationBarAppearance *stdNav = [[UINavigationBarAppearance alloc] init];
    [stdNav configureWithDefaultBackground];
    UINavigationBarAppearance *edgeNav = [[UINavigationBarAppearance alloc] init];
    [edgeNav configureWithTransparentBackground];
    self.navigationItem.standardAppearance = stdNav;
    self.navigationItem.compactAppearance = stdNav;
    self.navigationItem.scrollEdgeAppearance = edgeNav;
    SA_InstallAmbientBackdrop(self.view);

    eng = [StandaloneEngine sharedEngine];

    workQueue = dispatch_queue_create("com.cbn5g.eng.work.v130", DISPATCH_QUEUE_SERIAL);

    UIImageSymbolConfiguration *logIc = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIFontWeightMedium];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"doc.text.magnifyingglass" withConfiguration:logIc] style:UIBarButtonItemStylePlain target:self action:@selector(onOpenLogs)];
    self.navigationItem.rightBarButtonItem.accessibilityLabel = @"日志";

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

    UIView *logsCard = MKRowCard(@"doc.text.magnifyingglass", [UIColor systemTealColor],
                                 @"运行日志 / 体检",
                                 @"分享日志、生成体检报告与素材自检",
                                 NULL, self, @selector(onOpenLogs));
    [_rootStack addArrangedSubview:logsCard];

    UILabel *ver = MKLabel(@"v1.4.3 (build 17) · 纯本地无联网 · 适配 iOS 15+\n开源免费 (GPL-3.0) · biglod · github.com/biglod/iphone18promax5ga", 12, UIFontWeightRegular, [UIColor tertiaryLabelColor]);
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

    // 按钮行：原生 UIButtonConfiguration（filled + tinted，自带按压动画与原生菊花）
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
    UIImageSymbolConfiguration *stIc = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIFontWeightSemibold];
    if (ready) {
        b.statusIcon.image = [UIImage systemImageNamed:@"checkmark.circle.fill" withConfiguration:stIc];
        b.statusIcon.tintColor = CBNGreen();
        b.statusLabel.text = @"已开启 5G/5GA";
        b.statusLabel.textColor = CBNGreen();
    } else if (!ovRead) {
        b.statusIcon.image = [UIImage systemImageNamed:@"arrow.clockwise" withConfiguration:stIc];
        b.statusIcon.tintColor = [UIColor systemOrangeColor];
        b.statusLabel.text = @"读取中（点此刷新）";
        b.statusLabel.textColor = [UIColor systemOrangeColor];
    } else {
        b.statusIcon.image = [UIImage systemImageNamed:@"circle" withConfiguration:stIc];
        b.statusIcon.tintColor = CBNSub();
        b.statusLabel.text = @"未开启";
        b.statusLabel.textColor = CBNSub();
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
    for (NSArray *p in pairs) {
        NSString *title = p[0], *val = p[1];
        UIAction *act = [UIAction actionWithTitle:title image:nil identifier:nil handler:^(__kindof UIAction * _) {
            ViewController *strong = ws;
            if (!strong) return;
            [strong setManualType:(val.length ? val : nil) forSlot:slot];
            dispatch_async(strong->workQueue, ^{
                ViewController *s2 = ws;
                if (!s2) return;
                NSDictionary *st = [s2->eng statusWithSystemGrantForSlot:slot carrierType:[s2 manualTypeForSlot:slot]];
                dispatch_async(dispatch_get_main_queue(), ^{
                    ViewController *s3 = ws;
                    if (s3) [s3 applyStatus:st toSlot:slot];
                });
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

#pragma mark - 开启 / 恢复 操作流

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
        [self showAlert:@"未识别运营商" msg:@"请先点卡片右上角「更改 ▾」指定移动 / 联通 / 电信 / 广电后再开启。"];
        return;
    }
    NSString *title = [eng carrierTitleForType:cType];
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"开启卡 %@（%@）5G/5GA？", slot, title]
        message:@"写入前自动备份原配置，不改动另一张卡。完成后请【手动关机再开机】生效。"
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
    UIAlertController *a = [UIAlertController alertControllerWithTitle:[NSString stringWithFormat:@"恢复卡 %@ 原生配置？", slot]
        message:[NSString stringWithFormat:@"只还原卡 %@（%@）的软链与配置，不回滚另一张卡。完成后请【手动关机再开机】。", slot, title ?: @""]
        preferredStyle:UIAlertControllerStyleAlert];
    __weak typeof(self) ws = self;
    [a addAction:[UIAlertAction actionWithTitle:@"恢复本卡" style:UIAlertActionStyleDestructive handler:^(UIAlertAction * _) {
        if (ws) [ws runRestoreSlot:slot type:cType];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"取消" style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:a animated:YES completion:nil];
}

// 轻量权限获取：最多重试 3 次、单次只调 ensureBaseGrants（不叠加双倍探测），总预算 15s 且支持随时取消
- (BOOL)ensureAccessAutoForSlot:(NSString *)slot {
    CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
    @try {
        if ([eng ensureSystemAccessOnce]) return YES;
        if (self.cancelAccessRequested) return NO;
        [eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}

    for (int i = 0; i < 3; i++) {
        if (self.cancelAccessRequested || (CFAbsoluteTimeGetCurrent() - start > 15.0)) break;
        for (int t = 0; t < 10; t++) {
            if (self.cancelAccessRequested) return NO;
            usleep(100000); // 100ms 切片，保证点「取消」立刻响应
        }
        if (self.cancelAccessRequested) return NO;
        __weak typeof(self) ws = self;
        float frac = 0.08f + 0.04f * (float)(i + 1);
        NSString *txt = [NSString stringWithFormat:@"申请系统权限 (%d/3)…", i + 1];
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (s && s->_isBusy && !s.inWritePhase) [s updateProgressOnMainForSlot:slot fraction:frac text:txt showCancel:YES];
        });
        @try {
            if ([eng ensureSystemAccessOnce]) {
                [eng log:@"✅ 自动获取系统读写权限成功（第 %d 次重试）", i + 1];
                return YES;
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}

- (void)runInstallSlot:(NSString *)slot type:(NSString *)cType {
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self setButtonSpinner:[self boxForSlot:slot].installBtn spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:@"准备申请系统权限…" showCancel:YES];

    __weak typeof(self) ws = self;
    eng.progressHandler = ^(NSInteger step, NSInteger total, NSString *title) {
        dispatch_async(dispatch_get_main_queue(), ^{
            ViewController *s = ws;
            if (!s || !s->_isBusy) return;
            float ratio = (total > 0) ? ((float)step / (float)total) : 0.0f;
            [s updateProgressOnMainForSlot:slot fraction:(0.20f + 0.80f * ratio) text:title showCancel:NO];
        });
    };

    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                BOOL cancelled = self.cancelAccessRequested;
                NSString *stTxt = [eng accessStatusText];
                [eng log:(cancelled ? @"已取消权限申请，未改动任何文件" : @"❌ 未取得系统读写权限（%@），未改动任何文件"), stTxt];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    if (cancelled) {
                        [ws showAlert:@"已取消" msg:@"已取消申请权限，未对手机做任何改动。"];
                    } else {
                        [ws showAlert:@"未取得读写权限" msg:[NSString stringWithFormat:@"手机配置未被改动。\n\n状态：%@\n\n建议：保持前台亮屏、退出后台同类工具，稍等 10 秒重试或重启一次手机；仍卡住请点「日志 → 本次」分享排查。", stTxt]];
                    }
                });
                return;
            }
            self.inWritePhase = YES;
            NSError *err = nil;
            BOOL ok = [eng installForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (ok) {
                    [ws showAlert:[NSString stringWithFormat:@"卡 %@ 写入成功", slot]
                              msg:@"配置已写入并锁定。\n\n请【手动关机】等全黑 10 秒后再开机，并在「语音与数据」选「启用 5G」或「自动 5G」，等待约 1 分钟。"];
                } else {
                    [ws showAlert:@"写入未完成"
                              msg:[NSString stringWithFormat:@"原因：%@\n\n如提示已恢复原状则配置未被改坏。可点右上角「日志」分享排查。", reason.length ? reason : @"未知原因"]];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runInstallSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"操作已中止" msg:[NSString stringWithFormat:@"捕获异常（未闪退）：%@", ex.reason ?: @"未知"]];
            });
        }
    });
}

- (void)runRestoreSlot:(NSString *)slot type:(NSString *)cType {
    self.cancelAccessRequested = NO;
    self.inWritePhase = NO;
    [self setBusyUI:YES];
    _activeSlot = slot;
    [self setButtonSpinner:[self boxForSlot:slot].restoreBtn spinning:YES];
    [self updateProgressOnMainForSlot:slot fraction:0.05f text:@"准备申请恢复权限…" showCancel:YES];

    __weak typeof(self) ws = self;
    dispatch_async(workQueue, ^{
        @try {
            BOOL accessOK = [self ensureAccessAutoForSlot:slot];
            if (!accessOK) {
                BOOL cancelled = self.cancelAccessRequested;
                NSString *stTxt = [eng accessStatusText];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [ws finishBusyAndRefresh];
                    if (cancelled) {
                        [ws showAlert:@"已取消" msg:@"已取消申请权限，未对手机做任何改动。"];
                    } else {
                        [ws showAlert:@"恢复未执行" msg:[NSString stringWithFormat:@"未取得读写权限（%@），手机配置未改动。请稍等重试或重启手机。", stTxt]];
                    }
                });
                return;
            }
            self.inWritePhase = YES;
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws updateProgressOnMainForSlot:slot fraction:0.40f text:@"正在校验并还原本卡配置…" showCancel:NO];
            });
            NSError *err = nil;
            BOOL ok = [eng restoreForSlot:slot carrierType:cType error:&err];
            NSString *reason = err.localizedDescription ?: @"";
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                UINotificationFeedbackGenerator *fb = [[UINotificationFeedbackGenerator alloc] init];
                [fb notificationOccurred:(ok ? UINotificationFeedbackTypeSuccess : UINotificationFeedbackTypeError)];
                if (ok) {
                    [ws showAlert:@"本卡已恢复原生配置"
                              msg:[NSString stringWithFormat:@"卡 %@ 已还原，另一张卡配置未改动。\n\n请【手动关机再开机】生效。", slot]];
                } else {
                    [ws showAlert:@"恢复未完成" msg:(reason.length ? reason : @"未找到本卡备份，或权限未就绪。")];
                }
            });
        } @catch (NSException *ex) {
            CBNTraceLog(@"runRestoreSlot exception: %@", ex.reason);
            dispatch_async(dispatch_get_main_queue(), ^{
                [ws finishBusyAndRefresh];
                [ws showAlert:@"恢复已中止" msg:(ex.reason ?: @"未知异常")];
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
