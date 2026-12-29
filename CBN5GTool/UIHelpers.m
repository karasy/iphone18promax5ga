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

#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import <objc/message.h>
#include <unistd.h>

UIColor *CBNBlue(void)  { return [UIColor systemBlueColor]; }
UIColor *CBNBg(void)    { return [UIColor systemGroupedBackgroundColor]; }
UIColor *CBNInk(void)   { return [UIColor labelColor]; }
UIColor *CBNSub(void)   { return [UIColor secondaryLabelColor]; }
UIColor *CBNGreen(void) { return [UIColor systemGreenColor]; }

void SA_ApplySquircle(UIView *v, CGFloat radius) {
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = @"continuous";
}

// 运行时探测 iOS 26+ 原生 Liquid Glass API（零版本宏依赖，兼容 iOS 15–25 与老 SDK）
BOOL SA_IsLiquidGlassAvailable(void) {
    static BOOL cached = NO;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = (NSClassFromString(@"UIGlassEffect") != nil);
    });
    return cached;
}

UIVisualEffect *SA_MakeGlassEffect(BOOL interactive) {
    Class cls = NSClassFromString(@"UIGlassEffect");
    if (cls) {
        SEL sel = NSSelectorFromString(@"effectWithStyle:");
        if ([cls respondsToSelector:sel]) {
            id eff = ((id (*)(id, SEL, NSInteger))objc_msgSend)(cls, sel, 0); // UIGlassEffectStyleRegular
            if (eff) {
                SEL setInt = NSSelectorFromString(@"setInteractive:");
                if (interactive && [eff respondsToSelector:setInt]) {
                    ((void (*)(id, SEL, BOOL))objc_msgSend)(eff, setInt, YES);
                }
                return (UIVisualEffect *)eff;
            }
        }
    }
    return [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
}

void SA_ApplyGlassCorners(UIView *v, CGFloat radius, BOOL capsule) {
    Class cfgCls = NSClassFromString(@"UICornerConfiguration");
    SEL setCfg = NSSelectorFromString(@"setCornerConfiguration:");
    if (cfgCls && [v respondsToSelector:setCfg]) {
        id cfg = nil;
        if (capsule) {
            SEL capSel = NSSelectorFromString(@"capsuleConfiguration");
            if ([cfgCls respondsToSelector:capSel]) {
                cfg = ((id (*)(id, SEL))objc_msgSend)(cfgCls, capSel);
            }
        } else {
            Class radCls = NSClassFromString(@"UICornerRadius");
            SEL fixSel = NSSelectorFromString(@"fixedRadius:");
            SEL uniSel = NSSelectorFromString(@"configurationWithUniformRadius:");
            if (radCls && [radCls respondsToSelector:fixSel] && [cfgCls respondsToSelector:uniSel]) {
                id rad = ((id (*)(id, SEL, CGFloat))objc_msgSend)(radCls, fixSel, radius);
                if (rad) cfg = ((id (*)(id, SEL, id))objc_msgSend)(cfgCls, uniSel, rad);
            }
        }
        if (cfg) {
            ((void (*)(id, SEL, id))objc_msgSend)(v, setCfg, cfg);
            return;
        }
    }
    SA_ApplySquircle(v, radius);
}

static UIColor *SA_GlassBorderColor(UITraitCollection *tc) {
    BOOL dark = (tc && tc.userInterfaceStyle == UIUserInterfaceStyleDark);
    return dark ? [UIColor colorWithWhite:1.0 alpha:0.16] : [UIColor colorWithWhite:1.0 alpha:0.78];
}

UIColor *SA_GlassTableCellBg(void) {
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
        return dark ? [UIColor colorWithWhite:1.0 alpha:0.11] : [UIColor colorWithWhite:1.0 alpha:0.66];
    }];
}

@implementation SA_GlassCard {
    UIVisualEffectView *_blurView;
    BOOL _usesLiquidGlass;
}

- (instancetype)initWithRadius:(CGFloat)radius interactive:(BOOL)interactive {
    self = [super init];
    if (self) {
        _usesLiquidGlass = SA_IsLiquidGlassAvailable();
        self.backgroundColor = [UIColor clearColor];

        _blurView = [[UIVisualEffectView alloc] initWithEffect:SA_MakeGlassEffect(interactive)];
        _blurView.translatesAutoresizingMaskIntoConstraints = NO;
        if (_usesLiquidGlass) {
            // 真 UIGlassEffect 自带光学折射高光边，不叠加假白边与 clipsToBounds
            SA_ApplyGlassCorners(_blurView, radius, NO);
        } else {
            SA_ApplySquircle(self, radius);
            self.layer.borderWidth = 0.75;
            self.layer.borderColor = SA_GlassBorderColor(self.traitCollection).CGColor;
            SA_ApplySquircle(_blurView, radius);
            _blurView.clipsToBounds = YES;
        }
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
    if (!_usesLiquidGlass) {
        self.layer.borderColor = SA_GlassBorderColor(self.traitCollection).CGColor;
    }
}

@end

@implementation SA_AmbientBackdropView {
    UIView *_orb1;
    UIView *_orb2;
    UIView *_orb3;
    BOOL _animating;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.backgroundColor = [UIColor systemGroupedBackgroundColor];
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;

        UIColor *c1 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
            return [[UIColor systemBlueColor] colorWithAlphaComponent:(dark ? 0.38 : 0.30)];
        }];
        UIColor *c2 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
            return [[UIColor systemIndigoColor] colorWithAlphaComponent:(dark ? 0.30 : 0.22)];
        }];
        UIColor *c3 = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
            BOOL dark = (tc.userInterfaceStyle == UIUserInterfaceStyleDark);
            return [[UIColor systemTealColor] colorWithAlphaComponent:(dark ? 0.28 : 0.24)];
        }];

        _orb1 = [[UIView alloc] init]; _orb1.backgroundColor = c1; _orb1.layer.cornerRadius = 175; _orb1.translatesAutoresizingMaskIntoConstraints = NO;
        _orb2 = [[UIView alloc] init]; _orb2.backgroundColor = c2; _orb2.layer.cornerRadius = 160; _orb2.translatesAutoresizingMaskIntoConstraints = NO;
        _orb3 = [[UIView alloc] init]; _orb3.backgroundColor = c3; _orb3.layer.cornerRadius = 190; _orb3.translatesAutoresizingMaskIntoConstraints = NO;

        UIVisualEffectView *mist = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
        mist.translatesAutoresizingMaskIntoConstraints = NO;

        [self addSubview:_orb1];
        [self addSubview:_orb2];
        [self addSubview:_orb3];
        [self addSubview:mist];

        [NSLayoutConstraint activateConstraints:@[
            [_orb1.widthAnchor constraintEqualToConstant:350],
            [_orb1.heightAnchor constraintEqualToConstant:350],
            [_orb1.topAnchor constraintEqualToAnchor:self.topAnchor constant:-65],
            [_orb1.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:-95],

            [_orb2.widthAnchor constraintEqualToConstant:320],
            [_orb2.heightAnchor constraintEqualToConstant:320],
            [_orb2.topAnchor constraintEqualToAnchor:self.topAnchor constant:85],
            [_orb2.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:105],

            [_orb3.widthAnchor constraintEqualToConstant:380],
            [_orb3.heightAnchor constraintEqualToConstant:380],
            [_orb3.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:80],
            [_orb3.centerXAnchor constraintEqualToAnchor:self.centerXAnchor constant:-30],

            [mist.topAnchor constraintEqualToAnchor:self.topAnchor],
            [mist.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [mist.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [mist.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
    }
    return self;
}

- (void)startAmbientMotion {
    if (_animating || UIAccessibilityIsReduceMotionEnabled()) return;
    _animating = YES;
    UIViewAnimationOptions opts = UIViewAnimationOptionRepeat | UIViewAnimationOptionAutoreverse | UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction;
    // 用字面量构造 CGAffineTransform，避免额外链接 CoreGraphics 框架
    [UIView animateWithDuration:9.5 delay:0 options:opts animations:^{
        self->_orb1.transform = (CGAffineTransform){1, 0, 0, 1, 28, 22};
    } completion:nil];
    [UIView animateWithDuration:11.5 delay:0.6 options:opts animations:^{
        self->_orb2.transform = (CGAffineTransform){1, 0, 0, 1, -26, 30};
    } completion:nil];
    [UIView animateWithDuration:13.0 delay:1.2 options:opts animations:^{
        self->_orb3.transform = (CGAffineTransform){1, 0, 0, 1, 22, -24};
    } completion:nil];
}

- (void)stopAmbientMotion {
    if (!_animating) return;
    _animating = NO;
    CGAffineTransform ident = {1, 0, 0, 1, 0, 0};
    for (UIView *orb in @[_orb1, _orb2, _orb3]) {
        [orb.layer removeAllAnimations];
        orb.transform = ident;
    }
}

@end

SA_AmbientBackdropView *SA_MakeAmbientBackdropView(void) {
    return [[SA_AmbientBackdropView alloc] init];
}

SA_AmbientBackdropView *SA_InstallAmbientBackdrop(UIView *hostView) {
    SA_AmbientBackdropView *bg = SA_MakeAmbientBackdropView();
    bg.translatesAutoresizingMaskIntoConstraints = NO;
    [hostView insertSubview:bg atIndex:0];
    [NSLayoutConstraint activateConstraints:@[
        [bg.topAnchor constraintEqualToAnchor:hostView.topAnchor],
        [bg.bottomAnchor constraintEqualToAnchor:hostView.bottomAnchor],
        [bg.leadingAnchor constraintEqualToAnchor:hostView.leadingAnchor],
        [bg.trailingAnchor constraintEqualToAnchor:hostView.trailingAnchor]
    ]];
    return bg;
}

UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color) {
    UILabel *l = [[UILabel alloc] init];
    l.text = text;
    l.font = [UIFont systemFontOfSize:size weight:weight];
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

UIView *MKCard(UIStackView **outStack, CGFloat spacing, UIEdgeInsets insets) {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:24.0 interactive:NO];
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

UIButton *MKCfgBtn(NSString *title, NSString *symName, BOOL filled, UIColor *tint, UIColor *fg, CGFloat fontSize) {
    UIButtonConfiguration *cfg = nil;
    if (SA_IsLiquidGlassAvailable()) {
        SEL sel = NSSelectorFromString(filled ? @"prominentGlassButtonConfiguration" : @"glassButtonConfiguration");
        if ([UIButtonConfiguration respondsToSelector:sel]) {
            cfg = ((id (*)(id, SEL))objc_msgSend)([UIButtonConfiguration class], sel);
        }
    }
    BOOL usingGlassCfg = (cfg != nil);
    if (!cfg) {
        cfg = filled
            ? [UIButtonConfiguration filledButtonConfiguration]
            : [UIButtonConfiguration tintedButtonConfiguration];
    }
    cfg.title = title;
    if (!usingGlassCfg || filled) {
        cfg.baseBackgroundColor = tint;
    }
    cfg.baseForegroundColor = fg;
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    cfg.imagePadding = 6.0;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(8, 12, 8, 12);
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

UIView *MKRowCard(NSString *symName, UIColor *tint, NSString *title, NSString *subtitle, UILabel **subOut, id target, SEL action) {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:20.0 interactive:YES];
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
    sL.numberOfLines = 1;
    sL.lineBreakMode = NSLineBreakByTruncatingTail;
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

BOOL SA_EnsureAccessWithCancel(StandaloneEngine *eng,
                               NSInteger maxRetries,
                               double budgetSeconds,
                               BOOL (^isCancelled)(void),
                               void (^onAttempt)(NSInteger attempt)) {
    if (!eng) return NO;
    CFAbsoluteTime start = CFAbsoluteTimeGetCurrent();
    @try {
        if ([eng ensureSystemAccessOnce]) return YES;
        if (isCancelled && isCancelled()) return NO;
        [eng warmHotdogServices];
    } @catch (__unused NSException *ex) {}

    for (NSInteger i = 0; i < maxRetries; i++) {
        if ((isCancelled && isCancelled()) || (CFAbsoluteTimeGetCurrent() - start > budgetSeconds)) break;
        for (int t = 0; t < 10; t++) {
            if (isCancelled && isCancelled()) return NO;
            usleep(100000);
        }
        if (isCancelled && isCancelled()) return NO;
        if (onAttempt) onAttempt(i + 1);
        @try {
            if ([eng ensureSystemAccessOnce]) {
                [eng log:@"✅ 自动获取系统读写权限成功（第 %ld 次重试）", (long)(i + 1)];
                return YES;
            }
        } @catch (__unused NSException *ex) {}
    }
    return NO;
}
