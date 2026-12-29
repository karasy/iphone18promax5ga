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
UIColor *CBNInk(void);
UIColor *CBNSub(void);
UIColor *CBNGreen(void);
UIColor *SA_GlassTableCellBg(void);

BOOL SA_IsLiquidGlassAvailable(void);
UIVisualEffect *SA_MakeGlassEffect(BOOL interactive);
void SA_ApplySquircle(UIView *v, CGFloat radius);
void SA_ApplyGlassCorners(UIView *v, CGFloat radius, BOOL capsule);

/// 原生液态玻璃 / 毛玻璃卡片（iOS 26+ 使用 UIGlassEffect + UICornerConfiguration，iOS 15–25 回退 SystemThinMaterial）
@interface SA_GlassCard : UIView
@property (nonatomic, strong, readonly) UIView *contentView;
- (instancetype)initWithRadius:(CGFloat)radius interactive:(BOOL)interactive;
@end

/// 纯 UIKit 柔和渐变光晕玻璃底，支持极轻量呼吸漂移（遵循系统「减弱动态效果」）
@interface SA_AmbientBackdropView : UIView
- (void)startAmbientMotion;
- (void)stopAmbientMotion;
@end

SA_AmbientBackdropView *SA_MakeAmbientBackdropView(void);
SA_AmbientBackdropView *SA_InstallAmbientBackdrop(UIView *hostView);

UILabel *MKLabel(NSString *text, CGFloat size, UIFontWeight weight, UIColor *color);
UIView *MKCard(UIStackView *_Nullable *_Nullable outStack, CGFloat spacing, UIEdgeInsets insets);
UIButton *MKCfgBtn(NSString *title, NSString *_Nullable symName, BOOL filled, UIColor *_Nullable tint, UIColor *fg, CGFloat fontSize);
UIView *MKRowCard(NSString *symName, UIColor *tint, NSString *title, NSString *subtitle, UILabel *_Nullable *_Nullable subOut, id target, SEL action);

/// 共享有界权限获取 helper（最多 maxRetries 次、100ms 取消切片）
BOOL SA_EnsureAccessWithCancel(StandaloneEngine *eng,
                               NSInteger maxRetries,
                               double budgetSeconds,
                               BOOL (^_Nullable isCancelled)(void),
                               void (^_Nullable onAttempt)(NSInteger attempt));

NS_ASSUME_NONNULL_END
