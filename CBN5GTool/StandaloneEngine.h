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

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef void (^CBNProgressBlock)(NSInteger step, NSInteger total, NSString * _Nonnull title);

@interface StandaloneEngine : NSObject

+ (instancetype)sharedEngine;
+ (NSString *)appVersionShort;
+ (NSString *)appBuildString;
+ (NSString *)appVersionDisplay;

// 日志回调（后台线程触发，UI 层需自行切回主线程刷新）
- (void)setLogHandler:(nullable void (^)(NSString *message))handler;

// hotd0g 服务预热与载体（carrier）状态
- (void)warmHotdogServices;
- (BOOL)ensureSystemAccess;
- (BOOL)ensureSystemAccessOnce;
- (NSString *)accessStatusText;
- (BOOL)hotdogCarrierReady;
- (BOOL)setHotdogCarrierURL:(NSURL *)url;

// 核心操作（建议在非主线程执行）
- (NSDictionary *)statusWithSlot:(NSString *)slot;   // slot = @"1" 或 @"2"，纯只读（绝不提权）
- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot; // 用户主动点击时才提权授权后读取，带异常保护
- (BOOL)installForSlot:(NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreOriginalWithError:(NSError *_Nullable *_Nullable)error;
/// 机型与基带兼容性只读检测（不触发提权）：compatible, machine, boardHint, priVersion, priName, reason
- (NSDictionary *)deviceCompatibilityInfo;
/// 单卡隔离恢复：仅还原该卡槽的 4 条软链、本运营商 Overlay 与本运营商 PRI 素材，绝不动另一张卡配置
- (BOOL)restoreForSlot:(NSString *)slot carrierType:(nullable NSString *)type error:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreForSlot:(NSString *)slot carrierType:(nullable NSString *)type includeSharedOverlay:(BOOL)includeShared error:(NSError *_Nullable *_Nullable)error;
- (NSString *)carrierTypeForSlotAuto:(NSString *)slot;
- (NSString *)mccmncForSlot:(NSString *)slot;
- (NSString *)suggestedCBNSlot;
- (BOOL)hasOriginalBackup;



/// 运营商类型归一化：cbn / cmcc / unicom / cuniq / singtel / hkroam / telecom / unknown
- (NSString *)normalizeCarrierType:(nullable NSString *)type forSlot:(NSString *)slot;
- (NSString *)carrierTitleForType:(NSString *)type;
/// 运营商上下文：type, title, mccmnc, mccmncList, bundleName, bundlePath, bundleFound, simMCCMNC
- (NSDictionary *)carrierInfoForSlot:(NSString *)slot forcedType:(nullable NSString *)type;

- (NSDictionary *)statusWithSlot:(NSString *)slot carrierType:(nullable NSString *)type;
- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot carrierType:(nullable NSString *)type;
- (BOOL)installForSlot:(NSString *)slot carrierType:(nullable NSString *)type error:(NSError **)error;
- (BOOL)installForSlot:(NSString *)slot carrierType:(nullable NSString *)type forceFullMode:(BOOL)forceFull error:(NSError *_Nullable *_Nullable)error;
- (BOOL)installForSlot:(NSString *)slot carrierType:(nullable NSString *)type modeOverride:(nullable NSString *)modeOverride error:(NSError *_Nullable *_Nullable)error;
- (NSDictionary *)directoryLockStatus;
- (BOOL)setCarrierDirectoriesLocked:(BOOL)locked error:(NSError *_Nullable *_Nullable)error;
- (NSString *)priBundleDirNameForCarrierType:(NSString *)type;
- (NSString *)priRelPathForCarrierType:(NSString *)type;
- (NSString *)priAbsPathForCarrierType:(NSString *)type;
- (NSDictionary *)deepDiagnosticSnapshotGrant:(BOOL)grant;
- (nullable NSString *)lastDiagnosticSummaryText;

// 安全备份管理（Documents/SafeBackups，同时兼容既有 original_baseline / install_* / safe_manual_v1）
- (NSString *)safeBackupsRootDir;
- (NSDictionary *)backupCardSummary;
- (NSArray<NSDictionary *> *)listAllBackups;
- (nullable NSDictionary *)createManualBackupWithNote:(nullable NSString *)note error:(NSError *_Nullable *_Nullable)error;
- (NSDictionary *)verifyBackupAtPath:(NSString *)backupPath;
- (BOOL)restoreFromBackupPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreOfficialCleanFallbackForCarrierType:(NSString *)carrierType slot:(nullable NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (BOOL)deepResetCarrierForType:(NSString *)carrierType slot:(nullable NSString *)slot error:(NSError *_Nullable *_Nullable)error;
- (NSDictionary *)cleanupOldAutoBackupsKeepRecent:(NSUInteger)keepCount error:(NSError *_Nullable *_Nullable)error;
- (BOOL)deleteBackupAtPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (nullable NSURL *)exportBackupAtPath:(NSString *)backupPath error:(NSError *_Nullable *_Nullable)error;
- (nullable NSDictionary *)importBackupFromURL:(NSURL *)fileURL error:(NSError *_Nullable *_Nullable)error;

@property (nonatomic, copy, nullable) CBNProgressBlock progressHandler;
- (void)log:(NSString *)fmt, ... NS_FORMAT_FUNCTION(1, 2);
- (NSString *)carrierNameForSlot:(NSString *)slot;

@end

@interface StandaloneEngine (DiagnosticsAndUSB)
- (NSDictionary *)verifyBundledAssets;
- (void)startUsbPolling;
- (void)pauseUsbPolling;
- (void)resumeUsbPolling;
@end

NS_ASSUME_NONNULL_END
