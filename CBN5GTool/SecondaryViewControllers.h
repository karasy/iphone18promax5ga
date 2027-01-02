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

NS_ASSUME_NONNULL_BEGIN

/// 原生半屏模式选择 Sheet（替代超长透明 UIAlertController）
@interface ModeSelectSheetController : UIViewController
- (instancetype)initWithTitle:(NSString *)title
                    badgeText:(NSString *)badgeText
                   badgeColor:(UIColor *)badgeColor
                  summaryText:(NSString *)summaryText
                  warningText:(nullable NSString *)warningText
                      options:(NSArray<NSDictionary *> *)options
                     onSelect:(void (^)(NSString *modeKey))onSelect;
@end

/// Tab 2「工具」页（收拢排障工具、备份与恢复、保护与日常开关、开发者调试、关于与支持）
@interface ToolsViewController : UIViewController
@property (nonatomic, readonly) BOOL isOperationBusy;
@property (nonatomic, copy, nullable) BOOL (^isHomeBusy)(void);
@property (nonatomic, copy, nullable) void (^onOptionsChanged)(void);
- (void)openGuideTopic:(nullable NSString *)topicId;
- (void)openLogs;
+ (UIViewController *)makeLicenseViewController;
@end

@interface TextDetailViewController : UIViewController
- (instancetype)initWithTitle:(NSString *)title reportText:(NSString *)reportText;
- (instancetype)initWithTitle:(NSString *)title
                   reportText:(NSString *)reportText
                  actionTitle:(nullable NSString *)actionTitle
                actionHandler:(nullable void (^)(UIViewController *vc))actionHandler;
@end

@interface GuideViewController : UITableViewController <UISearchResultsUpdating>
- (instancetype)initWithInitialTopicId:(nullable NSString *)topicId;
@end

@interface DonateViewController : UIViewController
+ (void)presentSheetFromViewController:(UIViewController *)vc;
@end

@interface LogsViewController : UIViewController
@end

@interface BackupManagerViewController : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, copy, nullable) void (^onBackupsChanged)(void);
@end

NS_ASSUME_NONNULL_END
