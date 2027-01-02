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

UIColor *CBNBlue(void)   { return [UIColor systemBlueColor]; }
UIColor *CBNBg(void)     { return [UIColor systemGroupedBackgroundColor]; }
UIColor *CBNCardBg(void) { return [UIColor secondarySystemGroupedBackgroundColor]; }
UIColor *CBNInk(void)    { return [UIColor labelColor]; }
UIColor *CBNSub(void)    { return [UIColor secondaryLabelColor]; }
UIColor *CBNGreen(void)  { return [UIColor systemGreenColor]; }

void SA_ApplySquircle(UIView *v, CGFloat radius) {
    v.layer.cornerRadius = radius;
    v.layer.cornerCurve = @"continuous";
}

BOOL SA_ReduceTransparency(void) {
    return UIAccessibilityIsReduceTransparencyEnabled();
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
    if (cls && !SA_ReduceTransparency()) {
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

static UIFontTextStyle SA_StyleForBaseSize(CGFloat size) {
    if (size >= 20.0) return UIFontTextStyleTitle3;
    if (size >= 17.0) return UIFontTextStyleHeadline;
    if (size >= 15.0) return UIFontTextStyleSubheadline;
    if (size >= 13.0) return UIFontTextStyleFootnote;
    if (size >= 11.5) return UIFontTextStyleCaption1;
    return UIFontTextStyleCaption2;
}

UIFont *SA_DynamicFont(UIFontTextStyle style, CGFloat baseSize, UIFontWeight weight) {
    UIFont *base = [UIFont systemFontOfSize:baseSize weight:weight];
    UIFontMetrics *metrics = [UIFontMetrics metricsForTextStyle:(style ?: SA_StyleForBaseSize(baseSize))];
    return [metrics scaledFontForFont:base];
}

UIFont *SA_MonoFont(CGFloat baseSize) {
    UIFont *base = [UIFont fontWithName:@"Menlo" size:baseSize] ?: [UIFont monospacedSystemFontOfSize:baseSize weight:UIFontWeightRegular];
    return [[UIFontMetrics metricsForTextStyle:UIFontTextStyleFootnote] scaledFontForFont:base];
}

void SA_HapticLight(void) {
    UIImpactFeedbackGenerator *g = [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight];
    [g impactOccurred];
}

void SA_HapticSelect(void) {
    UISelectionFeedbackGenerator *g = [[UISelectionFeedbackGenerator alloc] init];
    [g selectionChanged];
}

void SA_HapticNotify(UINotificationFeedbackType type) {
    UINotificationFeedbackGenerator *g = [[UINotificationFeedbackGenerator alloc] init];
    [g notificationOccurred:type];
}

CGFloat SA_HairlineHeight(void) {
    CGFloat sc = [UIScreen mainScreen].scale;
    return (sc > 0.0) ? (1.0 / sc) : 0.5;
}

UIView *SA_MakeHairlineSeparator(CGFloat leadingInset) {
    UIView *wrap = [[UIView alloc] init];
    wrap.translatesAutoresizingMaskIntoConstraints = NO;
    UIView *sep = [[UIView alloc] init];
    sep.backgroundColor = [UIColor separatorColor];
    sep.alpha = 0.55;
    sep.translatesAutoresizingMaskIntoConstraints = NO;
    [wrap addSubview:sep];
    [NSLayoutConstraint activateConstraints:@[
        [wrap.heightAnchor constraintEqualToConstant:SA_HairlineHeight()],
        [sep.topAnchor constraintEqualToAnchor:wrap.topAnchor],
        [sep.bottomAnchor constraintEqualToAnchor:wrap.bottomAnchor],
        [sep.leadingAnchor constraintEqualToAnchor:wrap.leadingAnchor constant:leadingInset],
        [sep.trailingAnchor constraintEqualToAnchor:wrap.trailingAnchor]
    ]];
    return wrap;
}

UIView *SA_MakeIconBadge(NSString *symName, UIColor *tint, CGFloat size, CGFloat radius) {
    UIView *iconBg = [[UIView alloc] init];
    iconBg.backgroundColor = [tint colorWithAlphaComponent:0.15];
    SA_ApplySquircle(iconBg, radius);
    iconBg.userInteractionEnabled = NO;
    iconBg.translatesAutoresizingMaskIntoConstraints = NO;

    CGFloat pt = MAX(12.0, round(size * 0.52));
    UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:pt weight:UIFontWeightSemibold];
    UIImageView *iv = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symName withConfiguration:ic]];
    iv.tintColor = tint;
    iv.contentMode = UIViewContentModeScaleAspectFit;
    iv.userInteractionEnabled = NO;
    iv.translatesAutoresizingMaskIntoConstraints = NO;
    [iconBg addSubview:iv];

    [NSLayoutConstraint activateConstraints:@[
        [iconBg.widthAnchor constraintEqualToConstant:size],
        [iconBg.heightAnchor constraintEqualToConstant:size],
        [iv.centerXAnchor constraintEqualToAnchor:iconBg.centerXAnchor],
        [iv.centerYAnchor constraintEqualToAnchor:iconBg.centerYAnchor]
    ]];
    [iconBg setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [iconBg setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    return iconBg;
}

UIView *SA_MakeBadgePill(NSString *text, UIColor *fg, UIColor *bg, UILabel **outLabel) {
    UIView *pill = [[UIView alloc] init];
    pill.backgroundColor = bg;
    pill.userInteractionEnabled = NO;
    SA_ApplyGlassCorners(pill, 11.0, YES);
    pill.translatesAutoresizingMaskIntoConstraints = NO;

    UILabel *lbl = [[UILabel alloc] init];
    lbl.text = text;
    lbl.font = SA_DynamicFont(UIFontTextStyleCaption2, 11.0, UIFontWeightSemibold);
    lbl.adjustsFontForContentSizeCategory = YES;
    lbl.textColor = fg;
    lbl.numberOfLines = 1;
    lbl.userInteractionEnabled = NO;
    lbl.translatesAutoresizingMaskIntoConstraints = NO;
    [pill addSubview:lbl];

    [NSLayoutConstraint activateConstraints:@[
        [lbl.topAnchor constraintEqualToAnchor:pill.topAnchor constant:3],
        [lbl.bottomAnchor constraintEqualToAnchor:pill.bottomAnchor constant:-3],
        [lbl.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:8],
        [lbl.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-8]
    ]];
    [pill setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    [pill setContentCompressionResistancePriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];
    if (outLabel) *outLabel = lbl;
    return pill;
}

static UIColor *SA_CardBorderColor(UITraitCollection *tc) {
    BOOL dark = (tc && tc.userInterfaceStyle == UIUserInterfaceStyleDark);
    return dark ? [UIColor colorWithWhite:1.0 alpha:0.08] : [UIColor colorWithWhite:0.0 alpha:0.05];
}

@implementation SA_GlassCard {
    UIVisualEffectView *_blurView;
    CGFloat _radius;
    BOOL _interactive;
    BOOL _isLiquid;
}

- (instancetype)initWithRadius:(CGFloat)radius interactive:(BOOL)interactive {
    self = [super init];
    if (self) {
        _radius = radius;
        _interactive = interactive;
        _isLiquid = SA_IsLiquidGlassAvailable();
        self.backgroundColor = [UIColor clearColor];

        BOOL reduce = SA_ReduceTransparency();
        UIVisualEffect *eff = reduce ? nil : (_isLiquid ? SA_MakeGlassEffect(interactive) : [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial]);
        _blurView = [[UIVisualEffectView alloc] initWithEffect:eff];
        _blurView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_blurView];
        [NSLayoutConstraint activateConstraints:@[
            [_blurView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_blurView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_blurView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_blurView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
        [self applyAppearanceForReduceTransparency:reduce];

        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(onReduceTransparencyChanged)
                                                     name:UIAccessibilityReduceTransparencyStatusDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)applyAppearanceForReduceTransparency:(BOOL)reduce {
    if (reduce) {
        _blurView.effect = nil;
        _blurView.contentView.backgroundColor = CBNCardBg();
        SA_ApplySquircle(_blurView, _radius);
        _blurView.clipsToBounds = YES;
        _blurView.layer.borderWidth = SA_HairlineHeight();
        _blurView.layer.borderColor = SA_CardBorderColor(self.traitCollection).CGColor;
    } else if (_isLiquid) {
        // iOS 26/27 原生 Liquid Glass：全量卡片均使用真 UIGlassEffect + UICornerConfiguration，不叠假白边与 clipsToBounds
        _blurView.effect = SA_MakeGlassEffect(_interactive);
        _blurView.contentView.backgroundColor = [UIColor clearColor];
        _blurView.clipsToBounds = NO;
        _blurView.layer.borderWidth = 0.0;
        SA_ApplyGlassCorners(_blurView, _radius, NO);
    } else {
        // iOS 15–25 回退真毛玻璃材质 + 细高光边
        _blurView.effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterial];
        _blurView.contentView.backgroundColor = [UIColor clearColor];
        SA_ApplySquircle(_blurView, _radius);
        _blurView.clipsToBounds = YES;
        _blurView.layer.borderWidth = SA_HairlineHeight();
        _blurView.layer.borderColor = SA_CardBorderColor(self.traitCollection).CGColor;
    }
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (UIView *)contentView {
    return _blurView.contentView;
}

- (void)onReduceTransparencyChanged {
    [self applyAppearanceForReduceTransparency:SA_ReduceTransparency()];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previousTraitCollection {
    [super traitCollectionDidChange:previousTraitCollection];
    if (SA_ReduceTransparency() || !_isLiquid) {
        _blurView.layer.borderColor = SA_CardBorderColor(self.traitCollection).CGColor;
    }
}

@end

@implementation SA_PressableRow {
    UIView *_highlightView;
    UIView *_containerView;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.isAccessibilityElement = YES;
        self.accessibilityTraits = UIAccessibilityTraitButton;

        _highlightView = [[UIView alloc] init];
        _highlightView.backgroundColor = [UIColor tertiarySystemFillColor];
        _highlightView.alpha = 0.0;
        _highlightView.userInteractionEnabled = NO;
        _highlightView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_highlightView];

        _containerView = [[UIView alloc] init];
        _containerView.backgroundColor = [UIColor clearColor];
        _containerView.userInteractionEnabled = NO;
        _containerView.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_containerView];

        [NSLayoutConstraint activateConstraints:@[
            [_highlightView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_highlightView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_highlightView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_highlightView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor],
            [_containerView.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_containerView.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_containerView.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_containerView.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
    }
    return self;
}

- (UIView *)contentView {
    return _containerView;
}

- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    BOOL reduceMotion = UIAccessibilityIsReduceMotionEnabled();
    void (^apply)(void) = ^{
        self->_highlightView.alpha = highlighted ? 1.0 : 0.0;
        if (self.usesSubtleScale && !reduceMotion) {
            self.transform = highlighted
                ? (CGAffineTransform){0.985, 0, 0, 0.985, 0, 0}
                : (CGAffineTransform){1, 0, 0, 1, 0, 0};
        }
    };
    if (reduceMotion) {
        apply();
    } else {
        [UIView animateWithDuration:0.12 delay:0 options:(UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction | UIViewAnimationOptionCurveEaseOut) animations:apply completion:nil];
    }
}

@end

@implementation SA_AmbientBackdropView {
    UIView *_orb1;
    UIView *_orb2;
    UIView *_orb3;
    UIVisualEffectView *_veil;
    BOOL _animating;
}

static UIView *SA_MakeOrb(CGFloat diameter, UIColor *lightCol, UIColor *darkCol) {
    UIView *v = [[UIView alloc] init];
    v.backgroundColor = [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *tc) {
        return (tc.userInterfaceStyle == UIUserInterfaceStyleDark) ? darkCol : lightCol;
    }];
    v.layer.cornerRadius = diameter * 0.5;
    v.userInteractionEnabled = NO;
    v.translatesAutoresizingMaskIntoConstraints = NO;
    [v.widthAnchor constraintEqualToConstant:diameter].active = YES;
    [v.heightAnchor constraintEqualToConstant:diameter].active = YES;
    return v;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        self.backgroundColor = CBNBg();
        self.userInteractionEnabled = NO;
        self.clipsToBounds = YES;

        // 柔和低饱和光晕底（让苹果原生 Liquid Glass 有色彩可折射，纯 UIView 零图片零 CoreGraphics）
        _orb1 = SA_MakeOrb(320.0,
                           [UIColor colorWithRed:0.12 green:0.53 blue:1.0 alpha:0.22],
                           [UIColor colorWithRed:0.08 green:0.42 blue:0.95 alpha:0.32]);
        _orb2 = SA_MakeOrb(280.0,
                           [UIColor colorWithRed:0.18 green:0.80 blue:0.88 alpha:0.19],
                           [UIColor colorWithRed:0.08 green:0.65 blue:0.78 alpha:0.24]);
        _orb3 = SA_MakeOrb(300.0,
                           [UIColor colorWithRed:0.46 green:0.42 blue:0.96 alpha:0.16],
                           [UIColor colorWithRed:0.38 green:0.30 blue:0.88 alpha:0.26]);
        [self addSubview:_orb1];
        [self addSubview:_orb2];
        [self addSubview:_orb3];

        _veil = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemUltraThinMaterial]];
        _veil.userInteractionEnabled = NO;
        _veil.translatesAutoresizingMaskIntoConstraints = NO;
        [self addSubview:_veil];

        [NSLayoutConstraint activateConstraints:@[
            [_orb1.topAnchor constraintEqualToAnchor:self.topAnchor constant:-60],
            [_orb1.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:-90],
            [_orb2.centerYAnchor constraintEqualToAnchor:self.centerYAnchor constant:-40],
            [_orb2.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:95],
            [_orb3.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:80],
            [_orb3.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:-40],
            [_veil.topAnchor constraintEqualToAnchor:self.topAnchor],
            [_veil.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
            [_veil.leadingAnchor constraintEqualToAnchor:self.leadingAnchor],
            [_veil.trailingAnchor constraintEqualToAnchor:self.trailingAnchor]
        ]];
        [self applyBackdropReduceTransparency];
        [[NSNotificationCenter defaultCenter] addObserver:self
                                                 selector:@selector(applyBackdropReduceTransparency)
                                                     name:UIAccessibilityReduceTransparencyStatusDidChangeNotification
                                                   object:nil];
    }
    return self;
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)applyBackdropReduceTransparency {
    BOOL reduce = SA_ReduceTransparency();
    _orb1.hidden = reduce;
    _orb2.hidden = reduce;
    _orb3.hidden = reduce;
    _veil.hidden = reduce;
    if (reduce) [self stopAmbientMotion];
}

- (void)startAmbientMotion {
    if (_animating || UIAccessibilityIsReduceMotionEnabled() || SA_ReduceTransparency()) return;
    _animating = YES;
    UIViewAnimationOptions opts = UIViewAnimationOptionRepeat | UIViewAnimationOptionAutoreverse | UIViewAnimationOptionCurveEaseInOut | UIViewAnimationOptionAllowUserInteraction;
    [UIView animateWithDuration:9.0 delay:0 options:opts animations:^{
        self->_orb1.transform = (CGAffineTransform){1, 0, 0, 1, 22, 18};
    } completion:nil];
    [UIView animateWithDuration:11.0 delay:0.6 options:opts animations:^{
        self->_orb2.transform = (CGAffineTransform){1, 0, 0, 1, -20, -16};
    } completion:nil];
    [UIView animateWithDuration:13.0 delay:1.2 options:opts animations:^{
        self->_orb3.transform = (CGAffineTransform){1, 0, 0, 1, 18, -22};
    } completion:nil];
}

- (void)stopAmbientMotion {
    if (!_animating) return;
    _animating = NO;
    [_orb1.layer removeAllAnimations];
    [_orb2.layer removeAllAnimations];
    [_orb3.layer removeAllAnimations];
    _orb1.transform = (CGAffineTransform){1, 0, 0, 1, 0, 0};
    _orb2.transform = (CGAffineTransform){1, 0, 0, 1, 0, 0};
    _orb3.transform = (CGAffineTransform){1, 0, 0, 1, 0, 0};
}

@end

SA_AmbientBackdropView *SA_MakeAmbientBackdropView(void) {
    return [[SA_AmbientBackdropView alloc] init];
}

SA_AmbientBackdropView *SA_InstallAmbientBackdrop(UIView *hostView) {
    hostView.backgroundColor = CBNBg();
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
    l.font = SA_DynamicFont(SA_StyleForBaseSize(size), size, weight);
    l.adjustsFontForContentSizeCategory = YES;
    l.textColor = color;
    l.numberOfLines = 0;
    l.translatesAutoresizingMaskIntoConstraints = NO;
    return l;
}

UIView *MKCard(UIStackView **outStack, CGFloat spacing, UIEdgeInsets insets) {
    SA_GlassCard *card = [[SA_GlassCard alloc] initWithRadius:22.0 interactive:NO];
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
    if (SA_IsLiquidGlassAvailable() && !SA_ReduceTransparency()) {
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
        UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:MAX(12.0, fontSize - 1) weight:UIFontWeightSemibold];
        cfg.image = [UIImage systemImageNamed:symName withConfiguration:ic];
    }
    UIFont *scaled = SA_DynamicFont(UIFontTextStyleSubheadline, fontSize, UIFontWeightSemibold);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = scaled;
        return out;
    };
    UIButton *b = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    return b;
}

UIButton *MKSecondaryBtn(NSString *title, NSString *symName, CGFloat fontSize) {
    UIButtonConfiguration *cfg = nil;
    if (SA_IsLiquidGlassAvailable() && !SA_ReduceTransparency()) {
        SEL sel = NSSelectorFromString(@"glassButtonConfiguration");
        if ([UIButtonConfiguration respondsToSelector:sel]) {
            cfg = ((id (*)(id, SEL))objc_msgSend)([UIButtonConfiguration class], sel);
        }
    }
    BOOL usingGlassCfg = (cfg != nil);
    if (!cfg) {
        cfg = [UIButtonConfiguration grayButtonConfiguration];
        cfg.baseBackgroundColor = [UIColor tertiarySystemFillColor];
    }
    cfg.title = title;
    if (!usingGlassCfg) cfg.baseBackgroundColor = [UIColor tertiarySystemFillColor];
    cfg.baseForegroundColor = CBNInk();
    cfg.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    cfg.imagePadding = 5.0;
    cfg.contentInsets = NSDirectionalEdgeInsetsMake(8, 10, 8, 10);
    if (symName.length) {
        UIImageSymbolConfiguration *ic = [UIImageSymbolConfiguration configurationWithPointSize:MAX(12.0, fontSize - 1) weight:UIFontWeightSemibold];
        cfg.image = [UIImage systemImageNamed:symName withConfiguration:ic];
    }
    UIFont *scaled = SA_DynamicFont(UIFontTextStyleSubheadline, fontSize, UIFontWeightSemibold);
    cfg.titleTextAttributesTransformer = ^NSDictionary<NSAttributedStringKey, id> *(NSDictionary<NSAttributedStringKey, id> *incoming) {
        NSMutableDictionary *out = [incoming mutableCopy] ?: [NSMutableDictionary dictionary];
        out[NSFontAttributeName] = scaled;
        return out;
    };
    UIButton *b = [UIButton buttonWithConfiguration:cfg primaryAction:nil];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    return b;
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
