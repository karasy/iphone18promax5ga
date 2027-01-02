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

@implementation StandaloneEngine (Diagnostics)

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

@end
