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

#import "StandaloneEngine+Internal.h"

static NSString * const kSAUsbDoneNotif = @"CBN5GSAUsbTaskDone";

@implementation StandaloneEngine (DiagnosticsAndUSB)

#pragma mark - 内置官方素材完整性自检

- (NSDictionary *)verifyBundledAssets {
    NSUInteger okCnt = 0, failCnt = 0;
    NSMutableArray<NSString *> *failLines = [NSMutableArray array];
    for (NSString *ct in @[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"]) {
        for (NSDictionary *item in [self bundledAssetsSpecForCarrierType:ct]) {
            NSString *ae = nil;
            if (SA_LoadAndVerifyBundledAsset(item[@"src"], item[@"sha"], &ae)) {
                okCnt++;
            } else {
                failCnt++;
                [failLines addObject:[NSString stringWithFormat:@"[%@] %@", [self carrierTitleForType:ct], ae ?: item[@"src"]]];
            }
        }
    }
    NSString *summary = (failCnt == 0)
        ? [NSString stringWithFormat:@"安装包自检通过 ✅\n六家共 %lu 项内置官方素材全部完整且 SHA-256 一致。", (unsigned long)okCnt]
        : [NSString stringWithFormat:@"检测到 %lu 项内置素材异常 ❌（通过 %lu 项）：\n%@",
           (unsigned long)failCnt, (unsigned long)okCnt, [failLines componentsJoinedByString:@"\n"]];
    return @{@"ok": @(failCnt == 0), @"passed": @(okCnt), @"failed": @(failCnt), @"errors": failLines, @"summary": summary};
}

#pragma mark - USB 数据线电脑指令轮询（默认关闭，需显式开启 usb_automation_enabled）

- (void)startUsbPolling {
    if ([NSThread isMainThread]) {
        self.usbPaused = NO;
        if (!self.usbQueue) {
            self.usbQueue = dispatch_queue_create("com.cbn5g.usb.serial", DISPATCH_QUEUE_SERIAL);
        }
        if (self.usbTimer) return;
        __weak typeof(self) ws = self;
        self.usbTimer = [NSTimer scheduledTimerWithTimeInterval:1.2 repeats:YES block:^(NSTimer * _) {
            [ws pollUsbTaskTick];
        }];
        self.usbTimer.tolerance = 0.25;
        [[NSRunLoop mainRunLoop] addTimer:self.usbTimer forMode:NSRunLoopCommonModes];
    } else {
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [ws startUsbPolling]; });
    }
}

- (void)pauseUsbPolling {
    if ([NSThread isMainThread]) {
        self.usbPaused = YES;
        [self.usbTimer invalidate];
        self.usbTimer = nil;
    } else {
        __weak typeof(self) ws = self;
        dispatch_async(dispatch_get_main_queue(), ^{ [ws pauseUsbPolling]; });
    }
}

- (void)resumeUsbPolling {
    [self startUsbPolling];
}

- (void)pollUsbTaskTick {
    if (self.usbPaused || self.usbTaskRunning) return;
    // 安全默认关闭：防止第三方工具借 UIFileSharingEnabled 向 Documents 投递 task.json 静默执行高危写操作
    if (![NSUserDefaults.standardUserDefaults boolForKey:@"usb_automation_enabled"]) return;
    if (!self.usbQueue) return;
    __weak typeof(self) ws = self;
    dispatch_async(self.usbQueue, ^{
        StandaloneEngine *s = ws;
        if (!s || s.usbPaused || s.usbTaskRunning) return;
        s.usbTaskRunning = YES;
        NSString *docsPath = nil;
        NSMutableDictionary *res = nil;
        BOOL shouldNotify = NO;
        @try {
            NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
            if (!docs.length) return;
            docsPath = docs;
            NSString *taskPath = [docs stringByAppendingPathComponent:@"task.json"];
            NSFileManager *fm = NSFileManager.defaultManager;
            NSDictionary *attrs = [fm attributesOfItemAtPath:taskPath error:nil];
            if (!attrs) return;
            NSString *fType = attrs[NSFileType];
            if (![fType isEqualToString:NSFileTypeRegular]) {
                [fm removeItemAtPath:taskPath error:nil];
                [s log:@"⚠️ 已拒绝并移除非常规文件（可能为软链）的 task.json"];
                return;
            }
            if (attrs.fileSize == 0) return;
            if (attrs.fileSize > 65536ULL) {
                [fm removeItemAtPath:taskPath error:nil];
                [s log:@"⚠️ 已丢弃超过 64 KB 的异常 task.json"];
                return;
            }
            NSData *td = [NSData dataWithContentsOfFile:taskPath];
            if (!td.length) return;
            NSDictionary *task = [NSJSONSerialization JSONObjectWithData:td options:0 error:nil];
            if (![task isKindOfClass:[NSDictionary class]]) {
                NSString *ignored = [docs stringByAppendingPathComponent:@"task.ignored.json"];
                [fm removeItemAtPath:ignored error:nil];
                [fm moveItemAtPath:taskPath toPath:ignored error:nil];
                [s log:@"⚠️ task.json 解析失败，已移至 task.ignored.json 防止重复空转"];
                return;
            }
            NSString *tid = [task[@"id"] isKindOfClass:[NSString class]] ? task[@"id"] : nil;
            if (!tid.length || [tid isEqualToString:s.lastUsbTaskId]) return;

            NSString *op = [task[@"op"] isKindOfClass:[NSString class]] ? task[@"op"] : @"status";
            NSString *slot = [task[@"slot"] isKindOfClass:[NSString class]] ? task[@"slot"] : @"1";
            if (![@[@"1", @"2"] containsObject:slot]) slot = nil;
            NSString *ct = [task[@"carrier_type"] isKindOfClass:[NSString class]] ? task[@"carrier_type"] : nil;
            NSSet *validCarriers = [NSSet setWithArray:@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"]];
            BOOL ctOK = (!ct.length || [validCarriers containsObject:ct]);

            // 消费即移除 task.json：避免 App 重启后重复执行旧的 install/restore 指令
            [fm removeItemAtPath:taskPath error:nil];
            s.lastUsbTaskId = tid;
            [s log:@"📱 收到电脑 USB 指令：op=%@, id=%@", op, tid];

            res = [NSMutableDictionary dictionary];
            res[@"id"] = tid;
            res[@"op"] = op;
            NSDateFormatter *df = [[NSDateFormatter alloc] init];
            df.dateFormat = @"HH:mm:ss";
            res[@"finished_at"] = [df stringFromDate:[NSDate date]];
            shouldNotify = YES;

            if (!slot) {
                res[@"ok"] = @NO;
                res[@"error"] = @"无效的 slot（仅支持 1 或 2）";
            } else if (!ctOK) {
                res[@"ok"] = @NO;
                res[@"error"] = [NSString stringWithFormat:@"不支持的 carrier_type：%@", ct];
            } else if ([op isEqualToString:@"diag"] || [op isEqualToString:@"deep_diag"]) {
                BOOL doGrant = [task[@"grant"] isKindOfClass:[NSNumber class]] ? [task[@"grant"] boolValue] : YES;
                NSDictionary *dr = [s deepDiagnosticSnapshotGrant:doGrant];
                NSString *rep = [dr[@"report_text"] isKindOfClass:[NSString class]] ? dr[@"report_text"] : @"";
                res[@"ok"] = [dr[@"ok"] isKindOfClass:[NSNumber class]] ? dr[@"ok"] : @(rep.length > 0);
                res[@"report_text"] = rep;
            } else if ([op isEqualToString:@"status"]) {
                BOOL doGrant = [task[@"grant"] isKindOfClass:[NSNumber class]] ? [task[@"grant"] boolValue] : NO;
                NSDictionary *st = doGrant ? [s statusWithSystemGrantForSlot:slot carrierType:ct] : [s statusWithSlot:slot carrierType:ct];
                res[@"ok"] = st[@"ok"] ?: @NO;
                res[@"report_text"] = st[@"report_text"] ?: st[@"summary"] ?: @"";
            } else if ([op isEqualToString:@"install"]) {
                NSError *e = nil;
                BOOL ok = [s installForSlot:slot carrierType:ct error:&e];
                res[@"ok"] = @(ok);
                if (e) res[@"error"] = e.localizedDescription ?: @"未知错误";
                res[@"report_text"] = ok ? @"USB 远程写入成功，请手动关机等屏幕全黑约 10 秒再开机。" : (e.localizedDescription ?: @"USB 远程写入未完成");
            } else if ([op isEqualToString:@"restore"]) {
                NSError *e = nil;
                BOOL ok = [s restoreForSlot:slot carrierType:ct error:&e];
                res[@"ok"] = @(ok);
                if (e) res[@"error"] = e.localizedDescription ?: @"未知错误";
                res[@"report_text"] = ok ? @"USB 远程单卡隔离恢复成功（另一张卡未改动），请手动关机等屏幕全黑约 10 秒再开机。" : (e.localizedDescription ?: @"USB 远程恢复未完成");
            } else {
                res[@"ok"] = @NO;
                res[@"error"] = [NSString stringWithFormat:@"不支持的 op：%@", op];
            }
        } @catch (NSException *ex) {
            [s log:@"⚠️ USB 任务执行异常：%@", ex.reason ?: @""];
            if (shouldNotify && res) {
                res[@"ok"] = @NO;
                res[@"error"] = ex.reason ?: @"执行异常";
                res[@"report_text"] = [NSString stringWithFormat:@"USB 任务执行异常：%@", ex.reason ?: @"未知错误"];
            }
        } @finally {
            if (shouldNotify && res && docsPath.length) {
                @try {
                    NSData *outJ = [NSJSONSerialization dataWithJSONObject:res options:NSJSONWritingPrettyPrinted error:nil];
                    if (outJ) [outJ writeToFile:[docsPath stringByAppendingPathComponent:@"result.json"] atomically:YES];
                } @catch (__unused NSException *we) {}
                NSDictionary *snapRes = [res copy];
                dispatch_async(dispatch_get_main_queue(), ^{
                    [[NSNotificationCenter defaultCenter] postNotificationName:kSAUsbDoneNotif object:snapRes];
                });
            }
            s.usbTaskRunning = NO;
        }
    });
}

@end
