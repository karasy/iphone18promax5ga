/*
 * Copyright (C) 2026 biglod <biglod@163.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Adapted from PR #8 by firstlightwcx (dawn).
 * 数据服务标识是 CoreTelephony 返回的字典键，不等同于物理卡槽序号。
 */
#import <Foundation/Foundation.h>

static inline NSString *CBNLineStatus(NSDictionary<NSString *, NSString *> *services,
                                       NSString *dataID,
                                       NSDictionary<NSString *, NSString *> *labels) {
    if (!services.count) return @"系统暂未报告蜂窝制式";
    NSString *active = dataID.length ? services[dataID] : nil;
    NSMutableArray<NSString *> *rest = [NSMutableArray array];
    for (NSString *key in services) {
        if ([key isEqual:dataID]) continue;
        [rest addObject:labels[services[key]] ?: @"其他制式"];
    }
    NSString *data = active ? (labels[active] ?: @"其他制式") : @"待确认";
    NSString *headline = [@"数据线路 · " stringByAppendingString:data];
    if (!rest.count) return headline;
    [rest sortUsingSelector:@selector(compare:)];
    return [NSString stringWithFormat:@"%@  |  %@：%@",
            headline, active ? @"其他线路" : @"已报告",
            [rest componentsJoinedByString:@"、"]];
}

static inline NSString *CBNPreferenceConflict(NSString *carrier, NSString *otherCarrier,
                                              NSString *pref, NSString *otherPref) {
    if (!carrier.length || [carrier isEqual:@"unknown"] || ![carrier isEqual:otherCarrier]) return nil;
    NSString *p1 = pref.length ? pref : @"auto";
    NSString *p2 = otherPref.length ? otherPref : @"auto";
    if (![p1 isEqual:p2]) {
        return [NSString stringWithFormat:@"两张卡同属该运营商且可能共用 Overlay，但 PLMN 偏好不同（当前 %@ vs 另一张 %@）。建议统一后再写入。",
                [p1 isEqual:@"auto"] ? @"自动" : p1,
                [p2 isEqual:@"auto"] ? @"自动" : p2];
    }
    return nil;
}
