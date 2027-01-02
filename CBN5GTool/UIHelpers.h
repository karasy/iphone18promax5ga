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

#import <UIKit/UIKit.h>

@class StandaloneEngine;

NS_ASSUME_NONNULL_BEGIN

UIColor *CBNBlue(void);
UIColor *CBNBg(void);
UIColor *CBNCardBg(void);
UIColor *CBNInk(void);
UIColor *CBNSub(void);
UIColor *CBNGreen(void);

BOOL SA_IsLiquidGlassAvailable(void);
BOOL SA_ReduceTransparency(void);
UIVisualEffect *SA_MakeGlassEffect(BOOL interactive);
void SA_ApplySquircle(UIView *v, CGFloat radius);
void SA_ApplyGlassCorners(UIView *v, CGFloat radius, BOOL capsule);

/// 动态字体与等宽字体辅助（自动随系统文字大小缩放）
UIFont *SA_DynamicFont(UIFontTextStyle style, CGFloat baseSize, UIFontWeight weight);
UIFont *SA_MonoFont(CGFloat baseSize);

/// 轻量触觉反馈辅助
void SA_HapticLight(void);
void SA_HapticSelect(void);
void SA_HapticNotify(UINotificationFeedbackType type);

/// 共享视觉令牌构建器
CGFloat SA_HairlineHeight(void);
UIView *SA_MakeHairlineSeparator(CGFloat leadingInset);
UIView *SA_MakeIconBadge(NSString *symName, UIColor *tint, CGFloat size, CGFloat radius);
UIView *SA_MakeBadgePill(NSString *text, UIColor *fg, UIColor *bg, UILabel *_Nullable *_Nullable outLabel);

/// 原生高可读卡片（尊重「降低透明度」；仅 interactive 且 iOS 26+ 未降低透明度时启用真 UIGlassEffect）
@interface SA_GlassCard : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius interactive:(BOOL)interactive;
@end

/// 带 0.12s 按压高亮反馈与无障碍语义的原生点击行容器
@interface SA_PressableRow : UIControl
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) BOOL usesSubtleScale;
@end

/// 轻量冷静系统分组背景（已移除全屏常驻 blur 与无限动画，大幅降低 GPU/内存占用）
@interface SA_AmbientBackdropView : UIView
- (void)startAmbientMotion;
- (void)stopAmbientMotion;
@end

SA_AmbientBackdropView *SA_MakeAmbientBackdropView(void);
SA_AmbientBackdropView *SA_InstallAmbientBackdrop(UIView *hostView);

UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color);
UIView *MKCard(UIStackView *_Nullable *_Nullable outStack, CGFloat spacing, UIEdgeInsets insets);
UIButton *MKCfgBtn(NSString *title, NSString *_Nullable symName, BOOL filled, UIColor *_Nullable tint, UIColor *fg, CGFloat fontSize);
UIButton *MKSecondaryBtn(NSString *title, NSString *_Nullable symName, CGFloat fontSize);

/// 共享有界权限获取 helper（最多 maxRetries 次、100ms 取消切片）
BOOL SA_EnsureAccessWithCancel(StandaloneEngine *eng,
                               NSInteger maxRetries,
                               double budgetSeconds,
                               BOOL (^_Nullable isCancelled)(void),
                               void (^_Nullable onAttempt)(NSInteger attempt));

NS_ASSUME_NONNULL_END
