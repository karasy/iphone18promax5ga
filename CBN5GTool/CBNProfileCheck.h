/*
 * Copyright (C) 2026 biglod <biglod@163.com>
 * SPDX-License-Identifier: GPL-3.0-or-later
 * Adapted from PR #8 by firstlightwcx (dawn).
 * 只读诊断辅助：仅解析当前软链指向的生效 Overlay，不扫描无关残留文件，
 * 不把号码/ICCID 长串写进诊断摘要，也不硬编码单一 iOS 版本号。
 */
#import <Foundation/Foundation.h>

static inline NSDictionary *CBNProfileIdentity(NSString *path) {
    NSString *name = path.lastPathComponent;
    if (!name.length) return @{};
    static NSRegularExpression *pattern;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        pattern = [NSRegularExpression regularExpressionWithPattern:
            @"^device[+]carrier[+]([0-9]{5})(?:[0-9]+_ID-[^+/]+_ID-[.]bundle)?(?:[+][^+/]+)?[+]([0-9]+(?:[.][0-9]+)+)[.]plist\\z"
            options:0 error:NULL];
    });
    NSTextCheckingResult *m = [pattern firstMatchInString:name options:0 range:NSMakeRange(0, name.length)];
    if (!m) return @{};
    return @{@"code": [name substringWithRange:[m rangeAtIndex:1]],
             @"version": [name substringWithRange:[m rangeAtIndex:2]]};
}

static inline NSString *CBNRedactedOverlayName(NSString *name) {
    if (!name.length) return @"(无)";
    if ([name containsString:@"_ID-"]) {
        NSDictionary *ident = CBNProfileIdentity(name);
        NSString *code = ident[@"code"] ?: @"";
        NSString *ver = ident[@"version"] ?: @"版本未知";
        return code.length
            ? [NSString stringWithFormat:@"自定义改卡(%@·已隐藏号码)+%@", code, ver]
            : [NSString stringWithFormat:@"自定义改卡(已隐藏号码)+%@", ver];
    }
    return name;
}

static inline BOOL CBNTrue(id field) {
    return [field isKindOfClass:NSNumber.class]
        && CFGetTypeID((__bridge CFTypeRef)field) == CFBooleanGetTypeID()
        && [field boolValue];
}

static inline BOOL CBNHasIMSAccessPoint(id apns) {
    if (![apns isKindOfClass:NSArray.class]) return NO;
    for (id group in apns) {
        if (![group isKindOfClass:NSDictionary.class]) continue;
        id entries = group[@"configuration"] ?: @[group];
        if (![entries isKindOfClass:NSArray.class]) continue;
        for (id entry in entries) {
            if (![entry isKindOfClass:NSDictionary.class]) continue;
            id apn = entry[@"apn"];
            if ([apn isKindOfClass:NSString.class] && [[(NSString *)apn lowercaseString] isEqual:@"ims"]) return YES;
        }
    }
    return NO;
}

static inline BOOL CBNPriNameMatchesExpected(NSString *actualName,
                                              NSString *priBundleDirName,
                                              NSString *priRelPath,
                                              NSString *priAbsPath,
                                              NSString *carrierType) {
    if (!actualName.length || !priBundleDirName.length) return NO;
    if (priRelPath.length && [actualName isEqualToString:priRelPath]) return YES;
    if (priAbsPath.length && [actualName isEqualToString:priAbsPath]) return YES;
    NSString *dirMark = [NSString stringWithFormat:@"/%@/overrides_V53_V54_V57.der.pri", priBundleDirName];
    if ([actualName containsString:dirMark]) return YES;
    if ([carrierType isEqualToString:@"cmcc"] && [actualName containsString:@"CMCC5GA.bundle"]) return YES;
    return NO;
}
