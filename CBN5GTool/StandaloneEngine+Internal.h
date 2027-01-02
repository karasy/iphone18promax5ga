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

#import "StandaloneEngine.h"

NS_ASSUME_NONNULL_BEGIN

@interface StandaloneEngine ()
@property (atomic, assign) BOOL usbTaskRunning;
@property (atomic, assign) BOOL usbPaused;
@property (atomic, copy, nullable) NSString *lastUsbTaskId;
@property (nonatomic, strong, nullable) dispatch_queue_t usbQueue;
@property (nonatomic, strong, nullable) NSTimer *usbTimer;
@property (nonatomic, copy, nullable) void (^logHandler)(NSString *message);
@property (nonatomic, strong) NSLock *opLock;
@property (nonatomic, strong) NSMutableArray<NSString *> *runtimeCreatedFiles;
@property (nonatomic, strong) NSMutableArray<NSString *> *runtimeCreatedDirs;
- (NSArray<NSDictionary *> *)bundledAssetsSpecForCarrierType:(NSString *)type;
- (NSDictionary *)officialBaseDictForCarrierType:(NSString *)type;
- (BOOL)restoreLastSnapshotWithError:(NSError *_Nullable *_Nullable)error;
- (BOOL)restoreFromSnapshotDirUnlocked:(NSString *)baseDir error:(NSError *_Nullable *_Nullable)error;
- (BOOL)installOtherCarrierForSlot:(NSString *)s carrierType:(NSString *)cType error:(NSError *_Nullable *_Nullable)error;
- (void)writeCreatedFiles:(NSArray *)cf dirs:(NSArray *)cd toSnapshotDir:(NSString *)dir mergeWithBaseline:(BOOL)merge;
- (NSDictionary *)deviceCompatibilityWithGrant:(BOOL)grant;
- (void)recordLastOperationSummary:(NSString *)op slot:(nullable NSString *)slot carrierType:(nullable NSString *)cType ok:(BOOL)ok detail:(nullable NSString *)detail;
@end

@interface StandaloneEngine (DiagnosticsAndUSBInternal)
- (void)pollUsbTaskTick;
@end

NSData *_Nullable SA_LoadAndVerifyBundledAsset(NSString *filename, NSString *expectedSHA, NSString *_Nullable *_Nullable errOut);

NS_ASSUME_NONNULL_END
