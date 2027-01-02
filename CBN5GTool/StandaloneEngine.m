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

#import "CBNTrace.h"
#import "CBNProfileCheck.h"
#import "StandaloneEngine+Internal.h"
#import "WQAccess.h"
#import "WQHotdog.h"
#import <CoreTelephony/CTTelephonyNetworkInfo.h>
#import <CoreTelephony/CTCarrier.h>

#import <CommonCrypto/CommonDigest.h>
#import <sys/stat.h>
#ifndef UF_IMMUT
#define UF_IMMUT 0x0002
#endif
#import <sys/types.h>
#import <fcntl.h>
#import <unistd.h>
#import <errno.h>
#import <string.h>
#import <stdio.h>
#import <stdlib.h>
#import <sys/utsname.h>

// hotd0g 内部辅助符号（WQHotdog.m 中非 static 导出）
#import "WQHotdog.h"
extern BOOL wq_hotdog_supports(NSString *path);

static NSString * const kCBRoot        = @"/private/var/mobile/Library/Carrier Bundles";
static NSString * const kOverlayDir    = @"/private/var/mobile/Library/Carrier Bundles/Overlay";
static NSString * const kBundleLinksDir= @"/private/var/mobile/Library/Carrier Bundles/BundleLinks";
static NSString * const kCBLibDir      = @"/private/var/mobile/Library/Carrier Bundles/Library";
static NSString * const kPrefsLinkDir  = @"/private/var/mobile/Library/Carrier Bundles/Library/Preferences";
static NSString * const kQPEDir        = @"/private/var/mobile/Library/Carrier Bundles/QPE";
static NSString * const kQPEBundleDir  = @"/private/var/mobile/Library/Carrier Bundles/QPE/Default.bundle";
static NSString * const kCarrierLabDir = @"/private/var/mobile/Library/Carrier Bundles/CarrierLab.bundle";
static NSString * const kSigDir        = @"/private/var/mobile/Library/Carrier Bundles/CarrierLab.bundle/signatures";
static NSString * const kCBNBundle     = @"/System/Library/Carrier Bundles/iPhone/CBN_cn.bundle";
static NSString * const kSysDefaultBdl = @"/System/Library/Carrier Bundles/iPhone/Default.bundle";
static NSString * const kSysBundlesRoot = @"/System/Library/Carrier Bundles/iPhone";

static NSString * const kTargetPRIVersion = @"6.2.162";
static NSString * const kTargetPRIRelPath =
    @"../../../../../../private/var/mobile/Library/Carrier Bundles/CarrierLab.bundle/overrides_V53_V54_V57.der.pri";

static NSString * const kPRIAssetSHA = @"f8d5caf6a1a39e53a04ea2c68dd33e0e134073c516af121d97f712baa59ff383";
static NSString * const kSigCommonSHA = @"7e711539e11a3eae1e9f89534f3b8c29a30a743af9cc5146f6d9bd33afe9588c";
static NSString * const kSigOverrideSHA = @"769e055b155da66b4c66df0181c140598c76e200a0371784a4056fc470334642";

static NSError *SA_MakeErrorCode(NSInteger code, NSString *msg) {
    return [NSError errorWithDomain:@"SAGA" code:code userInfo:@{NSLocalizedDescriptionKey: msg ?: @"未知错误"}];
}
static NSError *SA_MakeError(NSString *msg) {
    return SA_MakeErrorCode(2, msg);
}

static void SA_NSUnlockCleanup(NSLock **_lock) {
    [* _lock unlock];
}

#pragma mark - 纯 C / Foundation 底层工具函数

static NSString *SA_SHA256Hex(NSData *data) {
    if (!data) return @"";
    unsigned char md[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, md);
    NSMutableString *ms = [NSMutableString stringWithCapacity:64];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++) [ms appendFormat:@"%02x", md[i]];
    return ms.lowercaseString;
}

static NSString *SA_ErrStr(int e) {
    return [NSString stringWithFormat:@"%s (errno %d)", strerror(e), e];
}

// 读取并强校验 App 内置官方素材：区分「缺失/不可读」「空文件」「长度/SHA 不符」，绝不放宽校验
NSData *SA_LoadAndVerifyBundledAsset(NSString *filename, NSString *expectedSHA, NSString **errOut) {
    NSString *bundlePath = [NSBundle mainBundle].bundlePath ?: @"";
    NSString *srcPath = [bundlePath stringByAppendingPathComponent:filename ?: @""];
    NSString *tip = @"请从官方 GitHub Release 重新下载未签名 IPA 并用常用自签工具重签，勿使用第三方二改/代签包";
    NSError *readErr = nil;
    NSData *srcData = [NSData dataWithContentsOfFile:srcPath options:0 error:&readErr];
    if (!srcData) {
        if (errOut) {
            NSString *detail = readErr.localizedDescription ?: @"文件不存在或无读取权限";
            *errOut = [NSString stringWithFormat:@"App 内置官方素材 %@ 缺失或不可读（%@）。%@", filename, detail, tip];
        }
        return nil;
    }
    if (srcData.length == 0) {
        if (errOut) *errOut = [NSString stringWithFormat:@"App 内置官方素材 %@ 为空文件（0 字节）。%@", filename, tip];
        return nil;
    }
    NSString *gotSHA = SA_SHA256Hex(srcData);
    NSString *wantSHA = (expectedSHA ?: @"").lowercaseString;
    if (!wantSHA.length || ![gotSHA isEqualToString:wantSHA]) {
        if (errOut) {
            NSString *gotPfx = [gotSHA substringToIndex:MIN((NSUInteger)12, gotSHA.length)];
            NSString *wantPfx = [wantSHA substringToIndex:MIN((NSUInteger)12, wantSHA.length)];
            *errOut = [NSString stringWithFormat:@"App 内置官方素材 %@ 内容校验失败（实得 %lu B / SHA %@，期望 %@）。%@",
                       filename, (unsigned long)srcData.length, gotPfx, wantPfx, tip];
        }
        return nil;
    }
    return srcData;
}

// 从 Overlay 文件名提取版本号（如 device+carrier+46000+V64+74.0.2.plist -> 74.0.2）
static NSString *SA_ExtractOverlayVersion(NSString *filename) {
    if (![filename isKindOfClass:[NSString class]] || !filename.length) return @"";
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^device\\+carrier\\+[0-9]+(?:\\+[^+]+)?\\+([0-9]+(?:\\.[0-9]+)+)\\.plist$" options:0 error:nil];
    NSTextCheckingResult *m = [re firstMatchInString:filename options:0 range:NSMakeRange(0, filename.length)];
    if (m && m.numberOfRanges >= 2) {
        return [filename substringWithRange:[m rangeAtIndex:1]] ?: @"";
    }
    return @"";
}

static BOOL SA_Lstat(NSString *path, struct stat *st) {
    memset(st, 0, sizeof(*st));
    return lstat(path.fileSystemRepresentation, st) == 0;
}

static NSString *SA_ReadLink(NSString *path) {
    char buf[PATH_MAX];
    ssize_t n = readlink(path.fileSystemRepresentation, buf, sizeof(buf) - 1);
    if (n < 0) return nil;
    buf[n] = '\0';
    return [NSString stringWithUTF8String:buf];
}

static BOOL SA_ExistsDir(NSString *path) {
    if (!path.length) return NO;
    struct stat st;
    if (stat(path.fileSystemRepresentation, &st) == 0) return S_ISDIR(st.st_mode);
    if (errno == EPERM || errno == EACCES) {
        wq_grant(path);
        if (stat(path.fileSystemRepresentation, &st) == 0) return S_ISDIR(st.st_mode);
    }
    return NO;
}

static NSString *SA_NormalizePrivateVar(NSString *path) {
    if (![path isKindOfClass:[NSString class]] || !path.length) return @"";
    NSString *p = [path stringByStandardizingPath];
    if ([p hasPrefix:@"/var/"]) p = [@"/private" stringByAppendingString:p];
    return p;
}

// 把软链 linkPath 的 readlink 目标（可能是相对路径）解析为规范化绝对路径（统一归一化到 /private/var）
static NSString *SA_ResolvedLinkAbsPath(NSString *linkPath) {
    if (!linkPath.length) return nil;
    NSString *t = SA_ReadLink(linkPath);
    if (!t.length) return nil;
    NSString *raw = [t hasPrefix:@"/"] ? t : [[linkPath stringByDeletingLastPathComponent] stringByAppendingPathComponent:t];
    NSString *norm = SA_NormalizePrivateVar(raw);
    return norm.length ? norm : nil;
}

static NSString *SA_RedactLogPath(NSString *raw) {
    if (!raw.length || ![raw containsString:@"_ID-"]) return raw ?: @"";
    NSArray<NSString *> *parts = [raw pathComponents];
    NSMutableArray<NSString *> *out = [NSMutableArray arrayWithCapacity:parts.count];
    for (NSString *seg in parts) {
        if ([seg containsString:@"_ID-"]) {
            if ([seg hasSuffix:@".plist"]) {
                [out addObject:CBNRedactedOverlayName(seg)];
            } else {
                NSRange r = [seg rangeOfString:@"_ID-"];
                NSString *prefix = [seg substringToIndex:r.location];
                [out addObject:[NSString stringWithFormat:@"%@_ID-(已隐藏)%@", prefix, [seg hasSuffix:@".bundle"] ? @".bundle" : @""]];
            }
        } else {
            [out addObject:seg];
        }
    }
    return [NSString pathWithComponents:out];
}

static NSDictionary *SA_ReadManifestJSON(NSString *path) {
    NSData *d = [NSData dataWithContentsOfFile:path];
    if (!d.length) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? (NSDictionary *)obj : nil;
}

static NSArray<NSString *> *SA_ManagedLockDirs(void) {
    NSMutableArray<NSString *> *dirs = [NSMutableArray arrayWithArray:@[kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kOverlayDir]];
    struct stat stQ;
    if (SA_Lstat(kQPEDir, &stQ) && S_ISDIR(stQ.st_mode)) [dirs addObject:kQPEDir];
    return dirs;
}

static BOOL SA_ExistsSymlink(NSString *path, NSString **targetOut) {
    struct stat st;
    if (!SA_Lstat(path, &st)) return NO;
    if (!S_ISLNK(st.st_mode)) return NO;
    if (targetOut) *targetOut = SA_ReadLink(path);
    return YES;
}

// 给已存在路径或最近存在的祖先目录申请沙盒扩展授权（token 对子树生效）
static void SA_GrantUpTree(NSString *path) {
    NSString *cur = SA_NormalizePrivateVar(path);
    for (int i = 0; i < 8 && cur.length > 1; i++) {
        struct stat st;
        if (lstat(cur.fileSystemRepresentation, &st) == 0) {
            wq_grant(cur);
            return;
        }
        cur = [cur stringByDeletingLastPathComponent];
    }
}

// 前向声明：SA_PrepareDirWritable / SA_SafeSymlink 定义于后文
static BOOL SA_PrepareDirWritable(NSString *dir, NSMutableArray<NSString *> *createdDirs, NSString **errOut);
static BOOL SA_SafeSymlink(NSString *linkPath, NSString *targetPath, NSString **errOut);

// 生成文件权限诊断信息（便于定位 root 属主文件导致的 EACCES）
static NSString *SA_PermDiag(NSString *path) {
    struct stat st;
    unsigned int fuid = 99999, fmode = 0, fflags = 0;
    if (SA_Lstat(path, &st)) {
        fuid = (unsigned int)st.st_uid;
        fmode = (unsigned int)(st.st_mode & 0777);
        fflags = (unsigned int)st.st_flags;
    }
    return [NSString stringWithFormat:@"[文件uid=%u 权限=%03o flags=0x%x 当前进程uid=%u]", fuid, fmode, fflags, (unsigned int)geteuid()];
}

// 底层通用写文件：优先原地覆写（行为与旧版一致）；若因文件属主/权限返回 EACCES/EPERM，
// 自动改用「同目录临时文件写入 + rename 原子替换」，绕过 root 属主只读文件的限制。
// 安全红线：绝不写入软链/非普通文件；同目录建临时文件保证同文件系统原子替换；失败自动清理临时文件，原文件保持原样。
static BOOL SA_WriteInPlace(NSString *path, NSData *data, NSString **errOut) {
    if (!data) {
        if (errOut) *errOut = [NSString stringWithFormat:@"写入数据为空: %@", path];
        return NO;
    }
    struct stat st;
    BOOL exists = SA_Lstat(path, &st);
    if (exists && !S_ISREG(st.st_mode)) {
        if (errOut) *errOut = [NSString stringWithFormat:@"拒绝写入非普通文件（可能为软链）: %@", path];
        return NO;
    }
    NSString *parentDir = [path stringByDeletingLastPathComponent];
    SA_GrantUpTree(parentDir);
    wq_grant(parentDir);
    wq_grant(path);

    const char *cpath = path.fileSystemRepresentation;

    // 辅助宏：将已打开 fd 写满并校验（成功返回 YES，失败 close 并设置 *errOut）
    // 说明：为保持旧版原地写语义，此处内联展开写入流程

    // ── 第一级：原地截断写入 ──
    int fd = open(cpath, O_WRONLY | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0644);
    if (fd < 0 && (errno == EPERM || errno == EACCES)) {
        wq_grant(parentDir);
        wq_grant(path);
        fd = open(cpath, O_WRONLY | O_CREAT | O_NOFOLLOW | O_CLOEXEC, 0644);
    }

    if (fd >= 0) {
        BOOL wOk = YES;
        int wErr = 0;
        NSString *stage = @"";
        if (ftruncate(fd, 0) != 0) { wOk = NO; wErr = errno; stage = @"ftruncate 失败"; }
        if (wOk && lseek(fd, 0, SEEK_SET) < 0) { wOk = NO; wErr = errno; stage = @"lseek 失败"; }
        const uint8_t *p = (const uint8_t *)data.bytes;
        NSUInteger total = data.length, off = 0;
        while (wOk && off < total) {
            ssize_t w = write(fd, p + off, total - off);
            if (w < 0) {
                if (errno == EINTR) continue;
                wOk = NO; wErr = errno; stage = @"write 失败";
                break;
            }
            off += (NSUInteger)w;
        }
        if (wOk) fsync(fd);
        close(fd);
        if (wOk) {
            chmod(cpath, 0644);
            NSData *readBack = [NSData dataWithContentsOfFile:path];
            if (readBack && [SA_SHA256Hex(readBack) isEqualToString:SA_SHA256Hex(data)]) {
                return YES;
            }
            stage = @"写后读回哈希不一致";
            wErr = EIO;
            wOk = NO;
        }
        // 原地写中途失败：不盲走 rename，如实返回（若是 EACCES/EPERM 继续走下面的原子替换兜底）
        if (wErr != EACCES && wErr != EPERM) {
            if (errOut) *errOut = [NSString stringWithFormat:@"%@ %@: %@ %@", stage, path, SA_ErrStr(wErr), SA_PermDiag(path)];
            return NO;
        }
    } else {
        int e0 = errno;
        if (e0 != EACCES && e0 != EPERM) {
            if (errOut) *errOut = [NSString stringWithFormat:@"open 失败 %@: %@ %@", path, SA_ErrStr(e0), SA_PermDiag(path)];
            return NO;
        }
    }

    // ── 第二级兜底：仅对已存在的普通文件（非软链），走同目录临时文件 + rename 原子替换 ──
    // 触发场景：目标文件属主为 root（0644/0600/0444）导致 mobile 进程 open(O_WRONLY) 报 EACCES。
    // Unix 下只要父目录可写且无粘滞位限制，rename 可直接替换目标文件，新文件属主自动为当前进程(mobile)。
    if (exists) {
        // 先尝试轻量解锁（若当前进程恰好是属主则无需替换 inode）
        struct stat stNow;
        if (SA_Lstat(path, &stNow) && S_ISREG(stNow.st_mode)) {
            if (stNow.st_flags & UF_IMMUT) chflags(cpath, stNow.st_flags & ~UF_IMMUT);
            if ((stNow.st_mode & 0200) == 0) chmod(cpath, 0644);
        }
        int fd2 = open(cpath, O_WRONLY | O_TRUNC | O_NOFOLLOW | O_CLOEXEC, 0644);
        if (fd2 >= 0) {
            BOOL w2 = (ftruncate(fd2, 0) == 0);
            const uint8_t *p = (const uint8_t *)data.bytes;
            NSUInteger total = data.length, off = 0;
            while (w2 && off < total) {
                ssize_t w = write(fd2, p + off, total - off);
                if (w < 0) { if (errno == EINTR) continue; w2 = NO; break; }
                off += (NSUInteger)w;
            }
            if (w2) fsync(fd2);
            close(fd2);
            if (w2) {
                chmod(cpath, 0644);
                NSData *rb = [NSData dataWithContentsOfFile:path];
                if (rb && [SA_SHA256Hex(rb) isEqualToString:SA_SHA256Hex(data)]) return YES;
            }
        }

        // 正式走临时文件原子替换
        struct stat stBefore;
        if (!SA_Lstat(path, &stBefore) || !S_ISREG(stBefore.st_mode)) {
            if (errOut) *errOut = [NSString stringWithFormat:@"目标已变为非普通文件，中止替换: %@ %@", path, SA_PermDiag(path)];
            return NO;
        }
        SA_PrepareDirWritable(parentDir, nil, nil);
        SA_GrantUpTree(parentDir);
        wq_grant(parentDir);

        NSString *baseName = path.lastPathComponent ?: @"file";
        NSString *tmpPath = [parentDir stringByAppendingPathComponent:[NSString stringWithFormat:@".%@.wtmp.XXXXXX", baseName]];
        char *tmpCStr = strdup(tmpPath.fileSystemRepresentation);
        if (!tmpCStr) {
            if (errOut) *errOut = [NSString stringWithFormat:@"内存不足，无法替换 %@", path];
            return NO;
        }
        int tfd = mkstemp(tmpCStr);
        if (tfd < 0) {
            int te = errno;
            free(tmpCStr);
            if (errOut) *errOut = [NSString stringWithFormat:@"创建临时文件失败 %@: %@ %@", parentDir, SA_ErrStr(te), SA_PermDiag(path)];
            return NO;
        }
        NSString *realTmp = [NSString stringWithUTF8String:tmpCStr];
        free(tmpCStr);
        wq_grant(realTmp);

        BOOL tOk = YES;
        int tErr = 0;
        NSString *tStage = @"write";
        const uint8_t *tp = (const uint8_t *)data.bytes;
        NSUInteger tTotal = data.length, tOff = 0;
        while (tOff < tTotal) {
            ssize_t w = write(tfd, tp + tOff, tTotal - tOff);
            if (w < 0) {
                if (errno == EINTR) continue;
                tOk = NO; tErr = errno; break;
            }
            tOff += (NSUInteger)w;
        }
        if (tOk && fchmod(tfd, 0644) != 0) { /* 权限设置失败不致命，rename 后再 chmod */ }
        if (tOk) fsync(tfd);
        close(tfd);
        tfd = -1;

        if (tOk) {
            // 保留原普通权限位（确保至少 0644 可读）并清掉用户锁
            chflags(realTmp.fileSystemRepresentation, 0);
            chmod(realTmp.fileSystemRepresentation, 0644);
            // 若 rename 因目标文件 uchg 被拒，先对目标清 uchg 再重试一次
            wq_grant(realTmp);
            wq_grant(parentDir);
            if (rename(realTmp.fileSystemRepresentation, cpath) != 0) {
                int re1 = errno;
                if (re1 == EPERM || re1 == EACCES || re1 == EBUSY) {
                    struct stat stT;
                    if (SA_Lstat(path, &stT)) {
                        chflags(cpath, stT.st_flags & ~UF_IMMUT);
                        wq_grant(path);
                    }
                }
                if (rename(realTmp.fileSystemRepresentation, cpath) != 0) {
                    tOk = NO; tErr = errno; tStage = @"原子替换 rename 失败";
                }
            }
        }
        if (tOk) {
            chmod(cpath, 0644);
            chown(cpath, 501, 501); // 已是属主时忽略权限错误
            NSData *rb = [NSData dataWithContentsOfFile:path];
            if (rb && [SA_SHA256Hex(rb) isEqualToString:SA_SHA256Hex(data)]) {
                return YES;
            }
            tOk = NO; tErr = EIO; tStage = @"替换后读回哈希不一致";
        }

        // 兜底也失败：清理临时文件，原文件未被原地截断破坏
        unlink(realTmp.fileSystemRepresentation);
        if (errOut) *errOut = [NSString stringWithFormat:@"%@ %@: %@ %@", tStage, path, SA_ErrStr(tErr), SA_PermDiag(path)];
        return NO;
    }

    if (errOut) *errOut = [NSString stringWithFormat:@"open 失败 %@: Permission denied %@ (非原地权限问题)", path, SA_PermDiag(path)];
    return NO;
}

// 准备目录可写（去 uchg、0755、必要时 mkdir）。createdDirs 记录新建的目录用于回滚 rmdir
// 安全红线：仅归一化后位于 CBRoot 本身或其子目录的路径才会修改 mode / flags，更上层系统目录绝不动权限
static BOOL SA_PrepareDirWritable(NSString *dir, NSMutableArray<NSString *> *createdDirs, NSString **errOut) {
    NSString *normRoot = SA_NormalizePrivateVar(kCBRoot);
    NSString *normDir = SA_NormalizePrivateVar(dir);
    NSString *cbPrefix = [normRoot stringByAppendingString:@"/"];
    BOOL isInsideCB = [normDir hasPrefix:cbPrefix];
    BOOL isCBRoot = [normDir isEqualToString:normRoot];

    struct stat st;
    BOOL ex = SA_Lstat(dir, &st);
    if (!ex && (errno == EPERM || errno == EACCES)) {
        SA_GrantUpTree(dir);
        wq_grant(dir);
        ex = SA_Lstat(dir, &st);
    }

    if (!ex) {
        NSString *parent = [dir stringByDeletingLastPathComponent];
        if (parent.length > 1) {
            if (!SA_PrepareDirWritable(parent, createdDirs, errOut)) return NO;
        }
        SA_GrantUpTree(parent);
        wq_grant(parent);
        BOOL didCreate = NO;
        if (mkdir(dir.fileSystemRepresentation, 0755) == 0) {
            didCreate = YES;
        } else if (errno != EEXIST) {
            int e = errno;
            if (errOut) *errOut = [NSString stringWithFormat:@"mkdir 失败 %@: %@", dir, SA_ErrStr(e)];
            return NO;
        }
        if (didCreate && createdDirs && ![createdDirs containsObject:dir]) {
            [createdDirs addObject:dir];
        }
        if (!SA_Lstat(dir, &st)) {
            if (errOut) *errOut = [NSString stringWithFormat:@"新建目录后仍无法访问: %@", dir];
            return NO;
        }
    }

    if (!S_ISDIR(st.st_mode)) {
        if (errOut) *errOut = [NSString stringWithFormat:@"目标不是目录（拒绝操作）: %@", dir];
        return NO;
    }

    // CBRoot 之上的系统根层目录只确认可访问，绝不动 mode / flags
    if (!isInsideCB && !isCBRoot) {
        wq_grant(dir);
        return YES;
    }

    wq_grant(dir);
    if ((st.st_flags & UF_IMMUT) != 0) {
        chflags(dir.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
    }
    if (chmod(dir.fileSystemRepresentation, 0755) != 0) {
        wq_grant(dir);
        if (chmod(dir.fileSystemRepresentation, 0755) != 0) {
            int e = errno;
            if (errOut) *errOut = [NSString stringWithFormat:@"chmod 0755 失败 %@: %@", dir, SA_ErrStr(e)];
            return NO;
        }
    }
    if (SA_Lstat(dir, &st) && (st.st_flags & UF_IMMUT) != 0) {
        chflags(dir.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
    }
    return YES;
}

// 给目录加锁：先 chmod，后 chflags
static BOOL SA_ApplyDirMode(NSString *dir, mode_t mode, BOOL setImmutable, NSString **errOut) {
    wq_grant(dir);
    struct stat st;
    unsigned int curFlags = SA_Lstat(dir, &st) ? st.st_flags : 0;
    if ((curFlags & UF_IMMUT) != 0) {
        chflags(dir.fileSystemRepresentation, curFlags & ~UF_IMMUT);
    }
    if (chmod(dir.fileSystemRepresentation, mode) != 0) {
        wq_grant(dir);
        if (chmod(dir.fileSystemRepresentation, mode) != 0) {
            if (errOut) *errOut = [NSString stringWithFormat:@"chmod %o 失败 %@: %@", mode, dir, SA_ErrStr(errno)];
            return NO;
        }
    }
    if (setImmutable) {
        unsigned int f = SA_Lstat(dir, &st) ? st.st_flags : 0;
        int e1 = 0;
        if (chflags(dir.fileSystemRepresentation, f | UF_IMMUT) != 0) {
            e1 = errno;
            wq_grant(dir);
            if (chflags(dir.fileSystemRepresentation, f | UF_IMMUT) != 0) {
                e1 = errno;
            }
        }
        // 读取确认 uchg 状态（记录诊断信息到 errOut，不硬中止安装）
        if (SA_Lstat(dir, &st) && (st.st_flags & UF_IMMUT) == 0) {
            NSString *msg = e1
                ? [NSString stringWithFormat:@"uchg 未置位（%@，flags=0x%x）", SA_ErrStr(e1), (unsigned int)st.st_flags]
                : [NSString stringWithFormat:@"uchg 未置位（flags=0x%x）", (unsigned int)st.st_flags];
            NSLog(@"[5GA] warning: %@ on %@", msg, dir);
            if (errOut) *errOut = msg;
        }
    }
    return YES;
}

static BOOL SA_EnsureSymlink(NSString *linkPath, NSString *targetPath, NSString **errOut) {
    NSString *parentDir = [linkPath stringByDeletingLastPathComponent];
    NSString *existingTarget = nil;
    if (SA_ExistsSymlink(linkPath, &existingTarget)) {
        if ([existingTarget isEqualToString:targetPath]) return YES;
    }
    struct stat st;
    if (SA_Lstat(linkPath, &st)) {
        if (S_ISDIR(st.st_mode)) {
            if (errOut) *errOut = [NSString stringWithFormat:@"软链位置存在真实目录，拒绝删除: %@", linkPath];
            return NO;
        }
        if (unlink(linkPath.fileSystemRepresentation) != 0) {
            SA_PrepareDirWritable(parentDir, nil, nil);
            wq_grant(parentDir);
            wq_grant(linkPath);
            if (unlink(linkPath.fileSystemRepresentation) != 0) {
                int e = errno;
                if (errOut) *errOut = [NSString stringWithFormat:@"unlink 旧软链失败 %@: %@", linkPath, SA_ErrStr(e)];
                return NO;
            }
        }
    }
    if (symlink(targetPath.fileSystemRepresentation, linkPath.fileSystemRepresentation) != 0) {
        SA_PrepareDirWritable(parentDir, nil, nil);
        wq_grant(parentDir);
        if (symlink(targetPath.fileSystemRepresentation, linkPath.fileSystemRepresentation) != 0) {
            int e = errno;
            if (errOut) *errOut = [NSString stringWithFormat:@"symlink 失败 %@ -> %@: %@", linkPath, targetPath, SA_ErrStr(e)];
            return NO;
        }
    }
    NSString *checkT = nil;
    if (!SA_ExistsSymlink(linkPath, &checkT) || ![checkT isEqualToString:targetPath]) {
        if (errOut) *errOut = [NSString stringWithFormat:@"软链读回校验失败: %@", linkPath];
        return NO;
    }
    return YES;
}

// 递归复制目录（用于从系统复制 Default.bundle；所有新建文件/目录记录以便回滚）
static BOOL SA_CopyDirTree(NSString *src, NSString *dst, NSMutableArray<NSString *> *createdFiles, NSMutableArray<NSString *> *createdDirs, NSString **errOut) {
    if (!SA_PrepareDirWritable(dst, createdDirs, errOut)) return NO;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSArray *items = [fm contentsOfDirectoryAtPath:src error:nil];
    if (!items) {
        if (errOut) *errOut = [NSString stringWithFormat:@"无法列出源目录 %@", src];
        return NO;
    }
    for (NSString *name in items) {
        NSString *sPath = [src stringByAppendingPathComponent:name];
        NSString *dPath = [dst stringByAppendingPathComponent:name];
        NSString *lnTarget = nil;
        if (SA_ExistsSymlink(sPath, &lnTarget)) {
            if (symlink(lnTarget.fileSystemRepresentation, dPath.fileSystemRepresentation) == 0 && createdFiles) {
                [createdFiles addObject:dPath]; // 记录创建的软链（unlink 也可删）
            }
        } else {
            struct stat st;
            if (SA_Lstat(sPath, &st) && S_ISDIR(st.st_mode)) {
                if (!SA_CopyDirTree(sPath, dPath, createdFiles, createdDirs, errOut)) return NO;
            } else {
                NSData *d = [NSData dataWithContentsOfFile:sPath];
                if (!d) {
                    if (errOut) *errOut = [NSString stringWithFormat:@"读取系统文件失败 %@", sPath];
                    return NO;
                }
                struct stat dstSt;
                BOOL dstExisted = SA_Lstat(dPath, &dstSt);
                if (!SA_WriteInPlace(dPath, d, errOut)) return NO;
                if (!dstExisted && createdFiles) [createdFiles addObject:dPath];
            }
        }
    }
    return YES;
}

#pragma mark - 机型兼容 / 备份白名单 / 日志尾留工具

static NSString *SA_MachineIdentifier(void) {
    struct utsname un;
    uname(&un);
    return [NSString stringWithUTF8String:un.machine] ?: @"";
}

static NSString *SA_FriendlyDeviceName(NSString *machine) {
    if (!machine.length) return @"未知机型";
    static NSDictionary<NSString *, NSString *> *map = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{
            @"iPhone14,2": @"iPhone 13 Pro",
            @"iPhone14,3": @"iPhone 13 Pro Max",
            @"iPhone14,4": @"iPhone 13 mini",
            @"iPhone14,5": @"iPhone 13",
            @"iPhone14,6": @"iPhone SE (3rd)",
            @"iPhone14,7": @"iPhone 14",
            @"iPhone14,8": @"iPhone 14 Plus",
            @"iPhone15,2": @"iPhone 14 Pro",
            @"iPhone15,3": @"iPhone 14 Pro Max",
            @"iPhone15,4": @"iPhone 15",
            @"iPhone15,5": @"iPhone 15 Plus",
            @"iPhone16,1": @"iPhone 15 Pro",
            @"iPhone16,2": @"iPhone 15 Pro Max",
            @"iPhone17,1": @"iPhone 16 Pro",
            @"iPhone17,2": @"iPhone 16 Pro Max",
            @"iPhone17,3": @"iPhone 16",
            @"iPhone17,4": @"iPhone 16 Plus",
            @"iPhone17,5": @"iPhone 16e",
            @"iPhone18,1": @"iPhone 17 Pro",
            @"iPhone18,2": @"iPhone 17 Pro Max",
            @"iPhone18,3": @"iPhone 17",
            @"iPhone18,4": @"iPhone Air",
            @"iPhone19,2": @"iPhone 18 Pro",
            @"iPhone19,3": @"iPhone 18 Pro Max（美版）",
            @"iPhone19,7": @"iPhone 18 Pro Max（非美版）"
        };
    });
    return map[machine] ?: machine;
}

static BOOL SA_TextContainsOwnBundle(NSString *s) {
    if (![s isKindOfClass:[NSString class]] || !s.length) return NO;
    for (NSString *ob in @[@"CarrierLab.bundle", @"CMCC5GA.bundle", @"Unicom5GA.bundle", @"CUniqHK5GA.bundle", @"SingTel5GA.bundle", @"Telecom5GA.bundle"]) {
        if ([s rangeOfString:ob].location != NSNotFound) return YES;
    }
    return NO;
}

static NSString *SA_ExtractBoardCode(NSString *filename) {
    if (![filename isKindOfClass:[NSString class]] || !filename.length) return @"";
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^device\\+carrier\\+[^+]+\\+([A-Z][0-9]{2,3}[A-Z]?)\\+[0-9]+(?:\\.[0-9]+)+\\.plist$" options:0 error:nil];
    NSTextCheckingResult *m = [re firstMatchInString:filename options:0 range:NSMakeRange(0, filename.length)];
    if (m && m.numberOfRanges >= 2) {
        return [filename substringWithRange:[m rangeAtIndex:1]] ?: @"";
    }
    return @"";
}

static BOOL SA_IsAllowedBackupTargetPath(NSString *path, BOOL isDir) {
    NSString *normRoot = SA_NormalizePrivateVar(kCBRoot);
    NSString *norm = SA_NormalizePrivateVar(path);
    if (!norm.length) return NO;
    if (isDir && [norm isEqualToString:normRoot]) return YES;
    NSString *pfx = [normRoot stringByAppendingString:@"/"];
    if (![norm hasPrefix:pfx]) return NO;
    NSString *rel = [norm substringFromIndex:pfx.length];
    NSArray *allowed = @[@"Overlay", @"BundleLinks", @"Library", @"QPE", @"CarrierLab.bundle", @"CMCC5GA.bundle", @"Unicom5GA.bundle", @"CUniqHK5GA.bundle", @"SingTel5GA.bundle", @"Telecom5GA.bundle"];
    for (NSString *top in allowed) {
        if ([rel isEqualToString:top] || [rel hasPrefix:[top stringByAppendingString:@"/"]]) return YES;
    }
    return NO;
}

static NSString * const kNonPublicBundleDir = @"/System/Library/Carrier Bundles/iPhone/NonPublicNetwork.bundle";
static NSString * const kNonPublicDefaultVer = @"0.1.161";

static NSString *SA_Preferred5GIndicator(void) {
    NSString *v = [NSUserDefaults.standardUserDefaults stringForKey:@"nr_icon_pref"];
    NSSet *allowed = [NSSet setWithArray:@[@"NRCA", @"NRPlus", @"NRUC", @"NRUWB"]];
    return (v.length && [allowed containsObject:v]) ? v : @"NRCA";
}

static BOOL SA_SAOnWiFiEnabled(void) {
    return [NSUserDefaults.standardUserDefaults boolForKey:@"sa_on_wifi_enabled"];
}

// 动态解析系统 NonPublicNetwork.bundle 内的高通 .der.pri（适配港澳漫游 CMHK / CTM 等，无文件则安全返回 NO）
static BOOL SA_ResolveNonPublicPri(NSString *overlayPath, NSString **relPathOut, NSString **versionOut) {
    wq_grant(kSysBundlesRoot);
    wq_grant(kNonPublicBundleDir);
    if (!SA_ExistsDir(kNonPublicBundleDir)) return NO;
    NSArray<NSString *> *entries = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:kNonPublicBundleDir error:nil]
                                    sortedArrayUsingSelector:@selector(compare:)];
    if (!entries.count) return NO;
    NSString *hw = SA_ExtractBoardCode(overlayPath.lastPathComponent);
    NSString *hwBase = ([hw hasSuffix:@"AP"] && hw.length > 2) ? [hw substringToIndex:hw.length - 2] : hw;
    BOOL isX80Board = (hwBase.length > 0 && [hwBase hasPrefix:@"V"]);
    BOOL preferX80 = (isX80Board || hw.length == 0);
    NSString *chosenPri = nil;
    NSString *chosenVer = nil;
    BOOL chosenPreferred = NO;

    for (NSString *entry in entries) {
        if (![entry hasPrefix:@"overrides_"] || ![entry hasSuffix:@".plist"]) continue;
        if (isX80Board && [entry hasPrefix:@"overrides_D"]) continue;
        NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[kNonPublicBundleDir stringByAppendingPathComponent:entry]];
        if (![d isKindOfClass:[NSDictionary class]]) continue;
        NSString *pn = [d[@"DerPriFileName"] isKindOfClass:[NSString class]] ? d[@"DerPriFileName"] : nil;
        if (!pn.length || ![pn hasSuffix:@".der.pri"]) continue;
        if (isX80Board && [pn hasPrefix:@"overrides_D"]) continue;
        NSString *priFull = [kNonPublicBundleDir stringByAppendingPathComponent:pn];
        struct stat stP;
        if (!SA_Lstat(priFull, &stP)) continue;
        NSString *ver = [d[@"DerPriFileVersion"] isKindOfClass:[NSString class]] ? d[@"DerPriFileVersion"] : nil;
        BOOL hwMatch = (hw.length > 0 && ([entry containsString:hw] || [pn containsString:hw]))
                    || (hwBase.length > 0 && ([entry containsString:hwBase] || [pn containsString:hwBase]));
        BOOL x80Pref = (preferX80 && ([entry containsString:@"V53_V54_V57"] || [pn containsString:@"V53_V54_V57"]));
        if (hwMatch) {
            chosenPri = pn;
            chosenVer = ver.length ? ver : kNonPublicDefaultVer;
            chosenPreferred = YES;
            break;
        }
        if (x80Pref && !chosenPreferred) {
            chosenPri = pn;
            chosenVer = ver.length ? ver : kNonPublicDefaultVer;
            chosenPreferred = YES;
        } else if (!chosenPri && (!preferX80 || [pn containsString:@"V"])) {
            chosenPri = pn;
            chosenVer = ver.length ? ver : kNonPublicDefaultVer;
        }
    }
    if (!chosenPri) {
        for (NSString *entry in entries) {
            if (![entry hasSuffix:@".der.pri"]) continue;
            if (isX80Board && [entry hasPrefix:@"overrides_D"]) continue;
            BOOL hwMatch = (hw.length > 0 && [entry containsString:hw])
                        || (hwBase.length > 0 && [entry containsString:hwBase]);
            BOOL x80Pref = (preferX80 && [entry containsString:@"V53_V54_V57"]);
            if (hwMatch) {
                chosenPri = entry;
                chosenVer = kNonPublicDefaultVer;
                break;
            }
            if (x80Pref && !chosenPreferred) {
                chosenPri = entry;
                chosenVer = kNonPublicDefaultVer;
                chosenPreferred = YES;
            } else if (!chosenPri && (!preferX80 || [entry containsString:@"V"])) {
                chosenPri = entry;
                chosenVer = kNonPublicDefaultVer;
            }
        }
    }
    if (!chosenPri.length) return NO;
    if (relPathOut) *relPathOut = [@"../../../../../../System/Library/Carrier Bundles/iPhone/NonPublicNetwork.bundle" stringByAppendingPathComponent:chosenPri];
    if (versionOut) *versionOut = chosenVer ?: kNonPublicDefaultVer;
    return YES;
}

static void SA_TrimLogFileTail(NSString *path, unsigned long long maxBytes, unsigned long long keepBytes) {
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    unsigned long long fsz = attrs ? attrs.fileSize : 0;
    if (fsz <= maxBytes) return;
    NSFileHandle *fh = [NSFileHandle fileHandleForReadingAtPath:path];
    if (!fh) return;
    [fh seekToFileOffset:(fsz - keepBytes)];
    NSData *tail = [fh readDataToEndOfFile];
    [fh closeFile];
    if (!tail.length) return;
    NSUInteger start = 0;
    const uint8_t *bytes = tail.bytes;
    while (start < tail.length && start < 512 && bytes[start] != '\n') start++;
    if (start < tail.length && bytes[start] == '\n') start++;
    else start = 0;
    NSUInteger utfLim = start + 4;
    while (start < tail.length && start < utfLim && (bytes[start] & 0xC0) == 0x80) start++;
    NSData *clean = (start > 0) ? [tail subdataWithRange:NSMakeRange(start, tail.length - start)] : tail;
    NSMutableData *out = [NSMutableData dataWithData:[@"--- (早期日志超过 512 KB，已自动保留末尾 256 KB) ---\n" dataUsingEncoding:NSUTF8StringEncoding]];
    [out appendData:clean];
    [out writeToFile:path atomically:YES];
}

#pragma mark - StandaloneEngine

@implementation StandaloneEngine

+ (NSString *)appVersionShort {
    NSString *v = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    return v.length ? v : @"1.5.2";
}

+ (NSString *)appBuildString {
    NSString *b = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"];
    return b.length ? b : @"24";
}

- (void)recordLastOperationSummary:(NSString *)op slot:(nullable NSString *)slot carrierType:(nullable NSString *)cType ok:(BOOL)ok detail:(nullable NSString *)detail {
    @try {
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        if (!docs.length) return;
        NSDateFormatter *df = [[NSDateFormatter alloc] init];
        df.dateFormat = @"yyyy-MM-dd HH:mm:ss";
        NSString *slotTxt = slot.length ? [NSString stringWithFormat:@"卡 %@", slot] : @"整机";
        NSString *ctTxt = cType.length ? [self carrierTitleForType:cType] : @"";
        NSString *line = [NSString stringWithFormat:@"时间：%@\n操作：%@（%@%@）\n结果：%@\n详情：%@\n",
                          [df stringFromDate:[NSDate date]], op ?: @"操作", slotTxt,
                          ctTxt.length ? [NSString stringWithFormat:@" · %@", ctTxt] : @"",
                          ok ? @"成功" : @"失败", detail.length ? detail : @"无"];
        [line writeToFile:[docs stringByAppendingPathComponent:@"last_op_summary.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    } @catch (__unused NSException *ex) {}
}

- (nullable NSString *)lastDiagnosticSummaryText {
    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    if (!docs.length) return nil;
    NSString *p = [docs stringByAppendingPathComponent:@"diag_summary_latest.txt"];
    return [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil];
}

// 机型与基带分级推荐（允许全部机型自选正常/兼容模式，仅做推荐与高危提示）：
// 1) x80_full（推荐正常模式）：iPhone 17 系列（18,1/18,2/18,3）与美版 iPhone 18 Pro Max（19,3），且未见非常规 PRI/板号；
// 2) legacy_overlay_only（推荐兼容模式，riskLevel=caution）：iPhone 14/15/16 高通系列、未收录但呈旧高通特征，或 19,3/18,x 检测到非常规 PRI/板号；
// 3) blocked（高危提示，推荐兼容模式，riskLevel=high_risk）：16e（17,5 C1）、iPhone Air（18,4 C1X）、18 Pro（19,2 C2）、非美版 18 Pro Max（19,7 C2）、iPhone 13 及更早与未核验机型。
- (NSDictionary *)deviceCompatibilityInfo {
    return [self deviceCompatibilityWithGrant:NO];
}

- (NSDictionary *)deviceCompatibilityWithGrant:(BOOL)grant {
    NSString *machine = SA_MachineIdentifier();
    NSSet *knownX80 = [NSSet setWithArray:@[@"iPhone18,1", @"iPhone18,2", @"iPhone18,3", @"iPhone19,3"]];
    NSSet *knownLegacyQcom = [NSSet setWithArray:@[
        @"iPhone14,7", @"iPhone14,8",
        @"iPhone15,2", @"iPhone15,3", @"iPhone15,4", @"iPhone15,5",
        @"iPhone16,1", @"iPhone16,2",
        @"iPhone17,1", @"iPhone17,2", @"iPhone17,3", @"iPhone17,4"
    ]];
    NSSet *blockedExplicit = [NSSet setWithArray:@[@"iPhone17,5", @"iPhone18,4", @"iPhone19,2", @"iPhone19,7"]];
    NSSet *knownX80Boards = [NSSet setWithArray:@[@"V53", @"V54", @"V57", @"V64"]];

    BOOL machineKnownX80 = [knownX80 containsObject:machine];
    BOOL machineKnownLegacy = [knownLegacyQcom containsObject:machine];
    BOOL machineExplicitlyBad = NO;
    if ([blockedExplicit containsObject:machine]) {
        machineExplicitlyBad = YES;
    } else if ([machine hasPrefix:@"iPhone"]) {
        NSString *rest = [machine substringFromIndex:6];
        NSInteger major = [rest integerValue];
        if (major > 0 && major <= 13) machineExplicitlyBad = YES;
        else if (major == 14 && !machineKnownLegacy) machineExplicitlyBad = YES;
    } else if (machine.length > 0 && ![machine isEqualToString:@"arm64"] && ![machine isEqualToString:@"x86_64"]) {
        machineExplicitlyBad = YES;
    }

    if (grant) {
        [self ensureBaseGrants];
        wq_grant(kPrefsLinkDir);
        wq_grant(kOverlayDir);
    }

    NSString *boardHint = @"";
    NSString *priVer = @"";
    NSString *priName = @"";
    BOOL priConfirmedX80 = NO;
    BOOL priLooksLegacyQcom = NO;
    BOOL priExplicitUnknownNonX80 = NO;
    NSString *unknownSlotHint = @"";
    NSString *unknownBoardHint = @"";
    NSString *unknownPriName = @"";
    NSString *legacyHint = nil;

    for (NSString *sl in @[@"1", @"2"]) {
        for (NSString *lp in @[[kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", sl]],
                               [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", sl]]]) {
            NSString *absT = SA_ResolvedLinkAbsPath(lp);
            if (!absT.length || ![absT hasSuffix:@".plist"]) continue;
            NSString *bd = SA_ExtractBoardCode(absT.lastPathComponent);
            if (bd.length && !boardHint.length) boardHint = bd;
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:absT];
            NSString *pv = [d[@"DerPriFileVersion"] isKindOfClass:[NSString class]] ? d[@"DerPriFileVersion"] : @"";
            NSString *pn = [d[@"DerPriFileName"] isKindOfClass:[NSString class]] ? d[@"DerPriFileName"] : @"";
            if (pv.length && !priVer.length) priVer = pv;
            if (pn.length && !priName.length) priName = pn;

            if (bd.length && [bd hasPrefix:@"D"]) {
                priLooksLegacyQcom = YES;
                if (!legacyHint.length) legacyHint = [NSString stringWithFormat:@"旧代板号 %@", bd];
            } else if (pn.length && [pn rangeOfString:@"overrides_D"].location != NSNotFound) {
                priLooksLegacyQcom = YES;
                if (!legacyHint.length) legacyHint = [NSString stringWithFormat:@"原生 PRI %@", pn.lastPathComponent];
            } else if (pv.length && ([pv hasPrefix:@"5."] || [pv hasPrefix:@"6.0."] || [pv hasPrefix:@"6.1."])) {
                priLooksLegacyQcom = YES;
                if (!legacyHint.length) legacyHint = [NSString stringWithFormat:@"原生 PRI %@", pv];
            } else if (pn.length && [pn rangeOfString:@"overrides_V53_V54_V57.der.pri"].location != NSNotFound && [pv hasPrefix:@"6.2."]) {
                priConfirmedX80 = YES;
            } else if (bd.length && [knownX80Boards containsObject:bd]) {
                priConfirmedX80 = YES;
            }

            // 逐个检查全部 4 个软链，记录异常槽位/板号/PRI（避免副卡异常被主卡遮蔽）
            if (!priExplicitUnknownNonX80) {
                if (pn.length > 0
                    && [pn rangeOfString:@"overrides_V53_V54_V57"].location == NSNotFound
                    && [pn rangeOfString:@"overrides_D"].location == NSNotFound
                    && [pn rangeOfString:@"NonPublicNetwork.bundle/"].location == NSNotFound) {
                    priExplicitUnknownNonX80 = YES;
                    unknownSlotHint = sl;
                    unknownBoardHint = bd ?: @"";
                    unknownPriName = pn;
                } else if (bd.length > 0 && ![knownX80Boards containsObject:bd] && ![bd hasPrefix:@"D"]) {
                    priExplicitUnknownNonX80 = YES;
                    unknownSlotHint = sl;
                    unknownBoardHint = bd;
                    unknownPriName = pn ?: @"";
                }
            }
        }
    }

    NSString *mode = @"blocked";
    NSString *recommendedMode = @"compat";
    NSString *riskLevel = @"high_risk";
    BOOL compatible = NO;
    BOOL canFallback = NO;
    BOOL canForceFull = NO;
    NSString *reason = @"";
    if (machineExplicitlyBad) {
        NSString *extra = [machine isEqualToString:@"iPhone19,7"] ? @"（非美版 iPhone 18 Pro Max 为 C2 基带）"
                        : ([machine isEqualToString:@"iPhone19,2"] ? @"（iPhone 18 Pro 暂按 C2 基带识别）"
                        : ([machine isEqualToString:@"iPhone18,4"] ? @"（iPhone Air 为 C1X 基带）"
                        : ([machine isEqualToString:@"iPhone17,5"] ? @"（iPhone 16e 为 C1 基带）" : @"")));
        reason = [NSString stringWithFormat:@"当前机型 %@%@ 非已核验高通 X80 设备，推荐「兼容模式」（不写 PRI、不动软链）；若强行选「正常模式」写入高通 PRI 可能导致无服务。", machine.length ? machine : @"未知", extra];
    } else if (machineKnownLegacy || (!machineKnownX80 && priLooksLegacyQcom)) {
        // 已知 X80 硬件（如美版 iPhone19,3 搭载 72.0.1 旧运营商包）绝不被 PRI 版本前缀或旧代特征误降级为老高通兼容模式
        mode = @"legacy_overlay_only";
        recommendedMode = @"compat";
        riskLevel = @"caution";
        compatible = YES;
        canFallback = NO;
        canForceFull = (machineKnownLegacy && !priExplicitUnknownNonX80);
        reason = [NSString stringWithFormat:@"老高通机型（%@%@）：推荐「兼容模式」（保留原生 PRI 与软链，仅开启 5G / SA / VoNR / NRCA 开关），也可自选「正常模式（实验，同 v1.4.5）」。",
                  machine.length ? machine : @"未知",
                  legacyHint.length ? [NSString stringWithFormat:@" · %@", legacyHint] : @""];
    } else if (priExplicitUnknownNonX80) {
        NSString *slTxt = unknownSlotHint.length ? [NSString stringWithFormat:@"卡 %@ ", unknownSlotHint] : @"";
        if (machineKnownX80) {
            mode = @"legacy_overlay_only";
            recommendedMode = @"compat";
            riskLevel = @"caution";
            compatible = YES;
            canFallback = NO;
            canForceFull = YES;
            reason = [NSString stringWithFormat:@"美版 X80 机型 %@ 在%@检测到非常规板号/PRI（%@ / %@，常见于海外 eSIM 或卡贴包）。稳妥起见推荐「兼容模式」；如确认是美版 X80 也可自选「正常模式」。",
                      machine.length ? machine : @"未知",
                      slTxt,
                      unknownBoardHint.length ? unknownBoardHint : @"-",
                      unknownPriName.length ? unknownPriName.lastPathComponent : @"-"];
        } else {
            reason = [NSString stringWithFormat:@"当前设备 %@ 在%@检测到非 X80 板号/PRI（%@ / %@），可能是 C2 或其他基带变体。推荐「兼容模式」；强行选「正常模式」风险较高。",
                      machine.length ? machine : @"未知",
                      slTxt,
                      unknownBoardHint.length ? unknownBoardHint : @"-",
                      unknownPriName.length ? unknownPriName.lastPathComponent : @"-"];
        }
    } else if (machineKnownX80 || priConfirmedX80) {
        mode = @"x80_full";
        recommendedMode = @"full";
        riskLevel = @"none";
        compatible = YES;
        canFallback = YES;
        canForceFull = YES;
        reason = machineKnownX80
            ? [NSString stringWithFormat:@"美版 / X80 完整支持（%@）：推荐「正常模式」，也可自选「兼容模式」。", machine]
            : [NSString stringWithFormat:@"已核验 6.2.x PRI（%@）：推荐「正常模式」，也可自选「兼容模式」。", machine];
    } else {
        reason = [NSString stringWithFormat:@"未识别的机型 %@（暂未核验是否为 X80 / 高通基带），推荐「兼容模式」（不写 PRI）；也可自选「正常模式」（高危）。请点「日志 → 运行体检」反馈帮助补充机型表。", machine.length ? machine : @"未知"];
    }

    return @{
        @"mode": mode,
        @"recommendedMode": recommendedMode,
        @"riskLevel": riskLevel,
        @"compatible": @(compatible),
        @"canUseOfficialFallback": @(canFallback),
        @"canForceFullMode": @(canForceFull),
        @"machine": machine,
        @"friendlyName": SA_FriendlyDeviceName(machine),
        @"boardHint": boardHint,
        @"priVersion": priVer,
        @"priName": priName,
        @"reason": reason
    };
}

+ (NSString *)appVersionDisplay {
    return [NSString stringWithFormat:@"%@ (%@)", [self appVersionShort], [self appBuildString]];
}

+ (instancetype)sharedEngine {
    static StandaloneEngine *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[StandaloneEngine alloc] init]; });
    return s;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _opLock = [[NSLock alloc] init];
        _runtimeCreatedFiles = [NSMutableArray array];
        _runtimeCreatedDirs = [NSMutableArray array];
    }
    return self;
}

- (void)setLogHandler:(void (^)(NSString *))handler {
    // 修复 v1.1 / v6.0 致命 Bug：此处曾写成 self.logHandler = handler 导致无限递归 setter 死循环，
    // 主线程卡死 20 秒触发 iOS watchdog (0x8BADF00D)，表现为白屏后闪退。直接赋值 ivar 并 copy block。
    _logHandler = [handler copy];
}

- (void)log:(NSString *)fmt, ... {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    NSLog(@"[5GA助手] %@", msg);

    // 同步落盘到 Documents/engine_log.txt，方便连接数据线用电脑直接拉取（也便于 App 内日志中心查看）
    @try {
        static NSDateFormatter *tf = nil;
        static dispatch_once_t onceTok;
        dispatch_once(&onceTok, ^{
            tf = [[NSDateFormatter alloc] init];
            tf.dateFormat = @"yyyy-MM-dd HH:mm:ss.SSS";
        });
        NSString *line = [NSString stringWithFormat:@"%@  %@\n", [tf stringFromDate:[NSDate date]], msg];
        NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
        NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
        if (docs) {
            NSString *path = [docs stringByAppendingPathComponent:@"engine_log.txt"];
            @synchronized (self) {
                NSFileManager *fm = NSFileManager.defaultManager;
                if (![fm fileExistsAtPath:path]) {
                    [data writeToFile:path atomically:YES];
                } else {
                    SA_TrimLogFileTail(path, 512ULL * 1024ULL, 256ULL * 1024ULL);
                    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:path];
                    if (fh) {
                        [fh seekToEndOfFile];
                        [fh writeData:data];
                        [fh closeFile];
                    } else {
                        [data writeToFile:path atomically:YES];
                    }
                }
            }
        }
    } @catch (__unused NSException *ex) {}

    if (self.logHandler) self.logHandler(msg);
}

- (void)reportProgress:(NSInteger)step total:(NSInteger)total title:(NSString *)title {
    CBNProgressBlock block = self.progressHandler;
    if (!block) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        block(step, total, title);
    });
}

#pragma mark - 路径与配置辅助

- (NSString *)normalizeSlot:(NSString *)slot {
    return [slot isEqualToString:@"1"] ? @"1" : @"2";
}

- (NSString *)mccmncForSlot:(NSString *)slot {
    @try {
        CTTelephonyNetworkInfo *ti = [[CTTelephonyNetworkInfo alloc] init];
        NSDictionary *provs = ti.serviceSubscriberCellularProviders;
        CTCarrier *c = provs[[self normalizeSlot:slot]];
        if (!c && provs.count == 2) {
            NSString *altKey = [[self normalizeSlot:slot] isEqualToString:@"1"] ? @"0" : @"1";
            c = provs[altKey];
        }
        NSString *mcc = c.mobileCountryCode ?: @"";
        NSString *mnc = c.mobileNetworkCode ?: @"";
        if (mcc.length == 0 || mnc.length == 0) return @"";
        NSString *full = [mcc stringByAppendingString:mnc];
        return full;
    } @catch (__unused NSException *ex) {}
    return @"";
}

- (NSString *)carrierNameForSlot:(NSString *)slot {
    @try {
        CTTelephonyNetworkInfo *ti = [[CTTelephonyNetworkInfo alloc] init];
        CTCarrier *c = ti.serviceSubscriberCellularProviders[[self normalizeSlot:slot]];
        return c.carrierName ?: @"";
    } @catch (__unused NSException *ex) {}
    return @"";
}

- (NSString *)suggestedCBNSlot {
    for (NSString *sl in @[@"2", @"1"]) {
        NSString *m = [self mccmncForSlot:sl];
        NSString *cn = [self carrierNameForSlot:sl];
        if ([m isEqualToString:@"46015"] || [cn containsString:@"广电"] || [cn.lowercaseString containsString:@"broadnet"]) {
            return sl;
        }
    }
    return @"2";
}

- (NSString *)systemBundleForMCCMNC:(NSString *)mccmnc {
    if (mccmnc.length < 5) return nil;
    // 三大运营商常见 MNC 先精确映射
    static NSDictionary *map = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{
            @"CMCC_cn.bundle": @[@"46000", @"46002", @"46004", @"46007", @"46008", @"46013"],
            @"Unicom_cn.bundle": @[@"46001", @"46006", @"46009", @"46010"],
            @"Unicom_hk.bundle": @[@"45407"],
            @"SingTel_sg.bundle": @[@"52501"],
            @"ChinaTelecom_USIM_cn.bundle": @[@"46003", @"46005", @"46011", @"46012"]
        };
    });
    NSString *base = @"/System/Library/Carrier Bundles/iPhone";
    NSFileManager *fm = NSFileManager.defaultManager;
    for (NSString *bname in map) {
        if ([map[bname] containsObject:mccmnc]) {
            NSString *p = [base stringByAppendingPathComponent:bname];
            if (SA_ExistsDir(p)) return p;
        }
    }
    // 遍历系统运营商包匹配 SupportedSIMs
    NSArray *all = [fm contentsOfDirectoryAtPath:base error:nil] ?: @[];
    for (NSString *name in all) {
        if (![name hasSuffix:@".bundle"]) continue;
        NSString *bp = [base stringByAppendingPathComponent:name];
        NSArray *plists = [fm contentsOfDirectoryAtPath:bp error:nil] ?: @[];
        for (NSString *pf in plists) {
            if (![pf hasSuffix:@".plist"]) continue;
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[bp stringByAppendingPathComponent:pf]];
            id sims = d[@"SupportedSIMs"];
            if ([sims isKindOfClass:[NSArray class]] && [sims containsObject:mccmnc]) return bp;
        }
    }
    return nil;
}


- (NSArray<NSString *> *)workDirsForSlot:(NSString *)slot {
    return @[kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kOverlayDir];
}

- (NSArray<NSString *> *)linkPathsForSlot:(NSString *)slot {
    NSString *s = [self normalizeSlot:slot];
    return @[
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", s]],
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", s]] ,
        [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", s]],
        [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", s]],
        [kBundleLinksDir stringByAppendingPathComponent:@"CarrierDefault.bundle"]
    ];
}

- (NSArray<NSDictionary *> *)bundledAssetsSpec {
    return @[
        @{@"src": @"cbn_official_6162.der.pri", @"dst": [kCarrierLabDir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": kPRIAssetSHA},
        @{@"src": @"cbn_sig_common.plist",      @"dst": [kSigDir stringByAppendingPathComponent:@"common.plist"], @"sha": kSigCommonSHA},
        @{@"src": @"cbn_sig_override.plist",    @"dst": [kSigDir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": kSigOverrideSHA},
        @{@"src": @"cbn_sig_override.plist",    @"dst": [kSigDir stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": kSigOverrideSHA},
    ];
}

// 提取本机硬件代号（例如 V64）：先扫 Overlay 已有文件名，再默认 V64
- (NSString *)detectHardwareCode {
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil];
    NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^device\\+carrier\\+[0-9]+\\+([A-Z0-9]+)\\+" options:0 error:nil];
    for (NSString *f in files) {
        NSTextCheckingResult *m = [re firstMatchInString:f options:0 range:NSMakeRange(0, f.length)];
        if (m && m.numberOfRanges >= 2) {
            NSString *code = [f substringWithRange:[m rangeAtIndex:1]];
            if (code.length > 0) return code;
        }
    }
    return @"V64";
}

// 扫描 Overlay 下属于 46015 的全部 plist 文件
- (NSArray<NSString *> *)existingCBNOverlayPaths {
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *f in files) {
        if ([f hasPrefix:@"device+carrier+46015"] && [f hasSuffix:@".plist"]) {
            [out addObject:[kOverlayDir stringByAppendingPathComponent:f]];
        }
    }
    return out;
}

// 查找系统 CBN_cn.bundle 中匹配本机 46015 模板的路径（优先 73.0）
- (NSString *)findSystemTemplateOverlayPath {
    NSString *hw = [self detectHardwareCode];
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kCBNBundle error:nil] ?: @[];
    NSString *prefix = [NSString stringWithFormat:@"device+carrier+46015+%@+", hw];
    NSString *best = nil;
    for (NSString *f in files) {
        if (![f hasPrefix:prefix] || ![f hasSuffix:@".plist"]) continue;
        if ([f containsString:@"73.0"]) return [kCBNBundle stringByAppendingPathComponent:f];
        if (!best) best = [kCBNBundle stringByAppendingPathComponent:f];
    }
    // 若本机 hw 未匹配到，退而搜索任意 73.0 46015 模板
    if (!best) {
        for (NSString *f in files) {
            if ([f hasPrefix:@"device+carrier+46015"] && [f hasSuffix:@".plist"] && [f containsString:@"73.0"]) {
                return [kCBNBundle stringByAppendingPathComponent:f];
            }
        }
    }
    return best;
}

// 内置兜底的广电 73.0 字典（与实测生效参数一致，运行时再统一覆写两键）
- (NSDictionary *)fallbackCBNDictionary {
    NSString *p = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:@"cbn_73_fallback.plist"];
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
    if (d.count > 10) return d;
    return @{
        @"DerPriFileName": kTargetPRIRelPath,
        @"DerPriFileVersion": kTargetPRIVersion,
        @"Show5GStandaloneSwitch": @YES,
        @"ShowVoNRSwitch": @YES,
        @"SupportsVoNR": @YES,
        @"ShowVolteSwitch": @YES,
        @"Enable5GStandaloneByDefault": @YES
    };
}

// 决定主软链指向的 Overlay 文件路径与原字典底稿。
// 原则（完全对齐真机已生效状态）：只写主软链指向的 73.0 文件，绝不动系统维护的 74.0.2 等其它 Overlay！
- (NSDictionary *)planOverlayTargets {
    NSArray<NSString *> *existing = [self existingCBNOverlayPaths];
    NSString *primary = nil;
    NSDictionary *baseDict = nil;

    // 1) 优先复用 Overlay 中已存在的 73.0
    for (NSString *p in existing) {
        if ([p.lastPathComponent containsString:@"73.0"]) {
            primary = p;
            baseDict = [NSDictionary dictionaryWithContentsOfFile:p];
            if (baseDict) break;
        }
    }

    // 2) 全新机器（无 73.0）：优先用系统 CommCenter 已为 46015 实时生成的 Overlay（如 74.0.2，含完整本机 IMS/APN 参数）做底稿
    if (!primary) {
        NSString *hw = [self detectHardwareCode];
        NSArray *sortedExisting = [existing sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
            return [b.lastPathComponent compare:a.lastPathComponent]; // 版本号高的优先（74.0.2 优先于其它）
        }];
        for (NSString *p in sortedExisting) {
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
            if (d.count > 10) {
                baseDict = d;
                [self log:@"  使用系统实时生成的 %@ 作为 73.0 底稿（完整保留本机 IMS/APN 参数）", p.lastPathComponent];
                break;
            }
        }
        if (!baseDict) {
            // 3) 若系统还没在 Overlay 生成 46015 文件，尝试系统 CBN_cn.bundle 模板
            NSString *tmplPath = [self findSystemTemplateOverlayPath];
            if (tmplPath) baseDict = [NSDictionary dictionaryWithContentsOfFile:tmplPath];
            if (!baseDict) {
                NSString *carrierPlist = [kCBNBundle stringByAppendingPathComponent:@"carrier.plist"];
                baseDict = [NSDictionary dictionaryWithContentsOfFile:carrierPlist];
            }
            if (!baseDict) baseDict = [self fallbackCBNDictionary];
        }
        NSString *newFileName = [NSString stringWithFormat:@"device+carrier+46015+%@+73.0.plist", hw];
        primary = [kOverlayDir stringByAppendingPathComponent:newFileName];
    }

    if (!baseDict) baseDict = [self fallbackCBNDictionary];
    return @{@"primary": primary, @"dict": baseDict};
}

// 补齐另一卡槽（非广电卡）软链：只建原本不存在的软链，绝不改动另一张卡的 Overlay 文件内容！
- (void)ensureOtherSlotLinksIfNeededForTargetSlot:(NSString *)s createdFiles:(NSMutableArray *)createdFiles createdDirs:(NSMutableArray *)createdDirs {
    NSString *other = [s isEqualToString:@"1"] ? @"2" : @"1";
    NSString *mccmnc = [self mccmncForSlot:other];
    if (mccmnc.length == 0) {
        [self log:@"  另一卡槽（卡 %@）未检测到 SIM 卡运营商信息，跳过补链。", other];
        return;
    }
    [self log:@"  检查另一卡槽（卡 %@，运营商号 %@）软链一致性（只补缺、不改原配置）…", other, mccmnc];
    NSString *otherBundle = [self systemBundleForMCCMNC:mccmnc];
    NSString *cBL = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", other]];
    NSString *oBL = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", other]];

    if (otherBundle.length > 0) {
        for (NSString *lp in @[cBL, oBL]) {
            struct stat st;
            if (!SA_Lstat(lp, &st)) { // 原本不存在才建
                NSString *pe = nil;
                if (SA_EnsureSymlink(lp, otherBundle, &pe)) {
                    [createdFiles addObject:lp];
                    [self log:@"    已补齐 %@ → %@", lp.lastPathComponent, otherBundle.lastPathComponent];
                }
            }
        }
    }

    // 找该卡现有 Overlay 文件（优先 73.0，否则系统生成的版本文件；只链接不修改内容）
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
    NSString *prefix = [NSString stringWithFormat:@"device+carrier+%@+", mccmnc];
    NSMutableArray *cands = [NSMutableArray array];
    for (NSString *f in files) {
        if ([f hasPrefix:prefix] && [f hasSuffix:@".plist"]) [cands addObject:[kOverlayDir stringByAppendingPathComponent:f]];
    }
    NSString *otherOv = nil;
    for (NSString *p in cands) {
        if ([p.lastPathComponent containsString:@"73.0"]) { otherOv = p; break; }
    }
    if (!otherOv) otherOv = [[cands sortedArrayUsingSelector:@selector(compare:)] lastObject];
    if (otherOv.length > 0) {
        NSString *cPL = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", other]];
        NSString *oPL = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", other]];
        for (NSString *lp in @[cPL, oPL]) {
            struct stat st;
            if (!SA_Lstat(lp, &st)) {
                NSString *pe = nil;
                if (SA_EnsureSymlink(lp, otherOv, &pe)) {
                    [createdFiles addObject:lp];
                    [self log:@"    已补齐 %@ → %@", lp.lastPathComponent, SA_RedactLogPath(otherOv.lastPathComponent)];
                }
            }
        }
    } else {
        [self log:@"    未找到卡 %@ 现有 Overlay 文件，保持其系统默认路径不动。", other];
    }
}

#pragma mark - 全运营商通用辅助

- (NSString *)carrierTitleForType:(NSString *)type {
    if ([type isEqualToString:@"cbn"]) return @"中国广电";
    if ([type isEqualToString:@"cmcc"]) return @"中国移动";
    if ([type isEqualToString:@"unicom"]) return @"中国联通";
    if ([type isEqualToString:@"cuniq"]) return @"CUniq HK";
    if ([type isEqualToString:@"singtel"]) return @"Singtel";
    if ([type isEqualToString:@"hkroam"]) return @"港澳漫游 5G SA";
    if ([type isEqualToString:@"telecom"]) return @"中国电信";
    return @"未识别运营商";
}

- (NSArray<NSString *> *)mccmncListForCarrierType:(NSString *)type {
    if ([type isEqualToString:@"cbn"]) return @[@"46015"];
    if ([type isEqualToString:@"cmcc"]) return @[@"46000", @"46002", @"46004", @"46007", @"46008", @"46013"];
    if ([type isEqualToString:@"unicom"]) return @[@"46001", @"46006", @"46009", @"46010"];
    if ([type isEqualToString:@"cuniq"]) return @[@"45407"];
    if ([type isEqualToString:@"singtel"]) return @[@"52501"];
    if ([type isEqualToString:@"hkroam"]) return @[@"45412", @"45500", @"45501", @"45502", @"45503", @"45504", @"45505", @"45506", @"45507"];
    if ([type isEqualToString:@"telecom"]) return @[@"46011", @"46003", @"46005", @"46012"];
    return @[];
}

- (NSString *)bundleNameForCarrierType:(NSString *)type {
    if ([type isEqualToString:@"cbn"]) return @"CBN_cn.bundle";
    if ([type isEqualToString:@"cmcc"]) return @"CMCC_cn.bundle";
    if ([type isEqualToString:@"unicom"]) return @"Unicom_cn.bundle";
    if ([type isEqualToString:@"cuniq"]) return @"Unicom_hk.bundle";
    if ([type isEqualToString:@"singtel"]) return @"SingTel_sg.bundle";
    if ([type isEqualToString:@"telecom"]) return @"ChinaTelecom_USIM_cn.bundle";
    return @"";
}

- (NSString *)priBundleDirNameForCarrierType:(NSString *)type {
    if ([type isEqualToString:@"cbn"]) return @"CarrierLab.bundle";
    if ([type isEqualToString:@"cmcc"]) return @"CMCC5GA.bundle";
    if ([type isEqualToString:@"unicom"]) return @"Unicom5GA.bundle";
    if ([type isEqualToString:@"cuniq"]) return @"CUniqHK5GA.bundle";
    if ([type isEqualToString:@"singtel"]) return @"SingTel5GA.bundle";
    if ([type isEqualToString:@"telecom"]) return @"Telecom5GA.bundle";
    return @"";
}

- (NSString *)targetPRIVersionForCarrierType:(NSString *)type {
    if ([type isEqualToString:@"cuniq"] || [type isEqualToString:@"hkroam"]) return kNonPublicDefaultVer;
    if ([type isEqualToString:@"singtel"]) return @"6.2.161";
    return kTargetPRIVersion;
}

- (NSString *)priRelPathForCarrierType:(NSString *)type {
    NSString *dir = [self priBundleDirNameForCarrierType:type];
    if (!dir.length) return @"";
    return [NSString stringWithFormat:@"../../../../../../private/var/mobile/Library/Carrier Bundles/%@/overrides_V53_V54_V57.der.pri", dir];
}

- (NSString *)priAbsPathForCarrierType:(NSString *)type {
    NSString *dir = [self priBundleDirNameForCarrierType:type];
    if (!dir.length) return @"";
    return [NSString stringWithFormat:@"%@/%@/overrides_V53_V54_V57.der.pri", kCBRoot, dir];
}

- (NSString *)carrierTypeFromMCCMNC:(NSString *)code {
    if (code.length < 5) return nil;
    for (NSString *t in @[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"]) {
        if ([[self mccmncListForCarrierType:t] containsObject:code]) return t;
        // 前缀匹配（如 46012 已在列表，双保险按前 4~5 位精确码表匹配）
    }
    return nil;
}

static BOOL SA_OverlayNameMatchesMCC(NSString *bn, NSString *mc) {
    if (!bn.length || !mc.length) return NO;
    NSString *exactPrefix = [NSString stringWithFormat:@"device+carrier+%@+", mc];
    if ([bn hasPrefix:exactPrefix]) return YES;
    // 兼容卡贴自定义长文件名，例如 device+carrier+46011<IMSI后缀>_ID-<ICCID>_ID-.bundle+V64+73.0.plist
    NSString *imsiPrefix = [NSString stringWithFormat:@"device+carrier+%@", mc];
    if ([bn hasPrefix:imsiPrefix] && [bn containsString:@"_ID-"] && bn.length > imsiPrefix.length) {
        unichar next = [bn characterAtIndex:imsiPrefix.length];
        if (next >= '0' && next <= '9') return YES;
    }
    return NO;
}

- (NSString *)carrierTypeForSlotAuto:(NSString *)slot {
    NSString *simCode = [self mccmncForSlot:slot];
    NSString *t = [self carrierTypeFromMCCMNC:simCode];
    if (t) return t;

    // SIM 上报为空或被卡贴伪装时，依次检查 carrier/operator 软链与 BundleLinks 软链（兼容卡贴长文件名如 46011..._ID-...）
    NSString *s = [self normalizeSlot:slot];
    NSRegularExpression *ovRe = [NSRegularExpression regularExpressionWithPattern:@"device\\+carrier\\+([0-9]{5})" options:0 error:nil];
    NSArray<NSString *> *plistLinks = @[
        [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", s]],
        [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", s]]
    ];
    for (NSString *lp in plistLinks) {
        NSString *targetName = SA_ReadLink(lp);
        if (!targetName.length) continue;
        NSTextCheckingResult *match = [ovRe firstMatchInString:targetName options:0 range:NSMakeRange(0, targetName.length)];
        if (match) {
            NSString *code = [targetName substringWithRange:[match rangeAtIndex:1]];
            t = [self carrierTypeFromMCCMNC:code];
            if (t) return t;
        }
    }

    NSRegularExpression *bdlRe = [NSRegularExpression regularExpressionWithPattern:@"^([0-9]{5})(?:$|[^0-9]|[0-9]+_ID-)" options:0 error:nil];
    NSArray<NSString *> *bdlLinks = @[
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", s]],
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", s]]
    ];
    for (NSString *lp in bdlLinks) {
        NSString *targetName = SA_ReadLink(lp).lastPathComponent;
        if (!targetName.length) continue;
        NSTextCheckingResult *match = [bdlRe firstMatchInString:targetName options:0 range:NSMakeRange(0, targetName.length)];
        if (match) {
            NSString *code = [targetName substringWithRange:[match rangeAtIndex:1]];
            t = [self carrierTypeFromMCCMNC:code];
            if (t) return t;
        }
    }

    // 再参考卡槽名称描述
    NSString *cname = [self carrierNameForSlot:slot] ?: @"";
    if ([cname containsString:@"广电"]) return @"cbn";
    if ([cname containsString:@"移动"]) return @"cmcc";
    if ([cname.lowercaseString containsString:@"cuniq"]) return @"cuniq";
    if ([cname.lowercaseString containsString:@"singtel"]) return @"singtel";
    if ([cname.lowercaseString containsString:@"cmhk"] || [cname.lowercaseString containsString:@"ctm"] || [cname containsString:@"澳门电讯"]) return @"hkroam";
    if ([cname containsString:@"联通"]) return @"unicom";
    if ([cname containsString:@"电信"]) return @"telecom";
    return @"unknown";
}

- (NSString *)normalizeCarrierType:(NSString *)type forSlot:(NSString *)slot {
    NSArray *valid = @[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"];
    if (type && [valid containsObject:type]) return type;
    return [self carrierTypeForSlotAuto:slot];
}

- (NSDictionary *)carrierInfoForSlot:(NSString *)slot forcedType:(NSString *)forcedType {
    NSString *s = [self normalizeSlot:slot];
    NSString *type = [self normalizeCarrierType:forcedType forSlot:s];
    NSString *simCode = [self mccmncForSlot:s] ?: @"";
    NSArray *list = [self mccmncListForCarrierType:type];
    NSString *mccmnc = list.count ? list[0] : simCode;
    if (simCode.length >= 5 && [list containsObject:simCode]) mccmnc = simCode;
    NSString *plmnPref = [[NSUserDefaults standardUserDefaults] stringForKey:[NSString stringWithFormat:@"plmn_pref_%@", s]] ?: @"auto";
    BOOL plmnManual = (plmnPref.length == 5 && [list containsObject:plmnPref]);
    if (plmnManual) mccmnc = plmnPref;

    NSString *bName = [self bundleNameForCarrierType:type];
    NSString *baseSys = @"/System/Library/Carrier Bundles/iPhone";
    NSString *bundlePath = bName.length ? [baseSys stringByAppendingPathComponent:bName] : nil;
    BOOL bundleFound = bundlePath ? SA_ExistsDir(bundlePath) : NO;
    if (!bundleFound && mccmnc.length >= 5) {
        NSString *alt = [self systemBundleForMCCMNC:mccmnc];
        if (alt.length) { bundlePath = alt; bundleFound = YES; bName = alt.lastPathComponent; }
    }
    return @{
        @"slot": s,
        @"type": type,
        @"title": [self carrierTitleForType:type],
        @"mccmnc": mccmnc ?: @"",
        @"mccmncList": list,
        @"simMCCMNC": simCode,
        @"plmnManual": @(plmnManual),
        @"plmnPref": plmnPref ?: @"auto",
        @"bundleName": bName ?: @"",
        @"bundlePath": bundlePath ?: @"",
        @"bundleFound": @(bundleFound)
    };
}

- (NSArray<NSString *> *)existingOverlayPathsForMCCMNCList:(NSArray<NSString *> *)mccList {
    NSArray *files = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *f in files) {
        if (![f hasSuffix:@".plist"] || ![f hasPrefix:@"device+carrier+"]) continue;
        for (NSString *code in mccList) {
            if (SA_OverlayNameMatchesMCC(f, code)) {
                [out addObject:[kOverlayDir stringByAppendingPathComponent:f]];
                break;
            }
        }
    }
    return out;
}

- (NSDictionary *)planOverlayTargetsForCarrierInfo:(NSDictionary *)info {
    NSArray<NSString *> *mccList = info[@"mccmncList"] ?: @[];
    NSString *mcc = info[@"mccmnc"] ?: (mccList.firstObject ?: @"46015");
    BOOL isCBN = [info[@"type"] isEqualToString:@"cbn"];
    NSArray<NSString *> *existing = [self existingOverlayPathsForMCCMNCList:mccList];
    NSString *primary = nil;
    NSDictionary *baseDict = nil;

    // 1) 广电优先复用已存在的 73.0；其它运营商优先复用当前 com.apple.carrier_<slot>.plist 指向的同名文件
    if (isCBN) {
        for (NSString *p in existing) {
            if ([p.lastPathComponent containsString:@"73.0"]) {
                NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
                if (d.count > 0) { primary = p; baseDict = d; break; }
            }
        }
    } else {
        NSString *s = info[@"slot"];
        NSString *curLink = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", s]];
        char buf[1024];
        ssize_t n = readlink(curLink.fileSystemRepresentation, buf, sizeof(buf) - 1);
        if (n > 0) {
            buf[n] = '\0';
            NSString *curPath = [NSString stringWithUTF8String:buf];
            if ([existing containsObject:curPath]) {
                NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:curPath];
                if (d.count > 0) { primary = curPath; baseDict = d; }
            }
        }
    }

    // 2) 其次复用 Overlay 中版本号最高且字典完整的已有文件
    NSString *newFileName = nil;
    if (!baseDict) {
        NSArray *sortedExisting = [existing sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
            return [b.lastPathComponent compare:a.lastPathComponent];
        }];
        for (NSString *p in sortedExisting) {
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
            if (d.count > 5) {
                baseDict = d;
                newFileName = [p lastPathComponent];
                [self log:@"  使用该运营商现有 Overlay %@ 作为底稿（完整保留原 IMS/APN 等参数）", SA_RedactLogPath(newFileName)];
                break;
            }
        }
    }

    // 3) 若 Overlay 里还没有该运营商文件，从系统对应 bundle 找官方模板
    NSString *bundlePath = info[@"bundlePath"];
    if (!baseDict && bundlePath.length > 0) {
        NSString *hw = [self detectHardwareCode];
        NSArray *bFiles = [NSFileManager.defaultManager contentsOfDirectoryAtPath:bundlePath error:nil] ?: @[];
        // 优先找硬件专属或通用的 device+carrier+ 模板
        NSMutableArray<NSString *> *tmpls = [NSMutableArray array];
        for (NSString *f in bFiles) {
            if ([f hasPrefix:@"device+carrier+"] && [f hasSuffix:@".plist"]) [tmpls addObject:f];
        }
        [tmpls sortUsingSelector:@selector(compare:)];
        for (NSString *f in tmpls) {
            NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:[bundlePath stringByAppendingPathComponent:f]];
            if (d.count > 5) {
                baseDict = d;
                // 用系统模板原文件名规则替换为当前 mccmnc（保持模板自身的版本后缀）
                NSRegularExpression *re = [NSRegularExpression regularExpressionWithPattern:@"^(device\\+carrier\\+)[0-9]+(\\+[^+]+\\+.*)$" options:0 error:nil];
                NSString *mapped = [re stringByReplacingMatchesInString:f options:0 range:NSMakeRange(0, f.length) withTemplate:[NSString stringWithFormat:@"$1%@$2", mcc]] ?: f;
                newFileName = mapped;
                [self log:@"  使用系统官方 bundle 模板 %@ 作为底稿", f];
                break;
            }
        }
        if (!baseDict) {
            NSDictionary *cp = [NSDictionary dictionaryWithContentsOfFile:[bundlePath stringByAppendingPathComponent:@"carrier.plist"]];
            if (cp.count > 0) baseDict = cp;
        }
        (void)hw;
    }
    if (!isCBN && !newFileName) {
        newFileName = [NSString stringWithFormat:@"device+carrier+%@+73.0.plist", mcc];
    }
    if (isCBN && !newFileName) {
        newFileName = [NSString stringWithFormat:@"device+carrier+%@+%@+73.0.plist", mcc, [self detectHardwareCode]];
    }
    if (!primary) primary = [kOverlayDir stringByAppendingPathComponent:newFileName];

    if (!baseDict) {
        if (isCBN) baseDict = [self fallbackCBNDictionary];
        else baseDict = @{};
    }

    // 非广电分支：若底稿没有 PRI 两键，尝试从系统 carrier.plist 补齐原生 PRI 声明（绝不跨运营商替换 PRI）
    if (!isCBN && bundlePath.length > 0) {
        NSMutableDictionary *mb = [baseDict mutableCopy];
        if (!mb[@"DerPriFileName"] || !mb[@"DerPriFileVersion"]) {
            NSDictionary *cp = [NSDictionary dictionaryWithContentsOfFile:[bundlePath stringByAppendingPathComponent:@"carrier.plist"]];
            if (!mb[@"DerPriFileName"] && cp[@"DerPriFileName"]) mb[@"DerPriFileName"] = cp[@"DerPriFileName"];
            if (!mb[@"DerPriFileVersion"] && cp[@"DerPriFileVersion"]) mb[@"DerPriFileVersion"] = cp[@"DerPriFileVersion"];
        }
        baseDict = mb;
    }
    return @{@"primary": primary ?: @"", @"dict": baseDict ?: @{}};
}

#pragma mark - hotd0g 与授权准备

- (void)warmHotdogServices {
    dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^{
        wq_hotdog_probe_service(NULL, NULL);
    });
}

- (BOOL)hotdogCarrierReady {
    return wq_hotdog_has_carrier();
}

- (BOOL)setHotdogCarrierURL:(NSURL *)url {
    if (!url) return NO;
    return wq_hotdog_set_carrier_url(url);
}

// 对 Carrier Bundles 根目录与所有关键目录申请访问授权（仅在失败或异常时写 trace，避免轮询刷屏）
- (BOOL)ensureBaseGrants {
    @try {
        SA_GrantUpTree(kCBRoot);
        BOOL okRoot = wq_grant(kCBRoot);
        SA_GrantUpTree(kOverlayDir);
        BOOL okOv = wq_grant(kOverlayDir);
        for (NSString *d in @[kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir]) {
            struct stat st;
            if (SA_Lstat(d, &st)) wq_grant(d);
        }
        BOOL ok = okRoot && okOv;
        if (!ok) {
            CBNTraceLog(@"ensureBaseGrants failed: okRoot=%d okOv=%d", okRoot, okOv);
        }
        return ok;
    } @catch (NSException *ex) {
        CBNTraceLog(@"ensureBaseGrants caught NSException: %@ - %@", ex.name, ex.reason);
        [self log:@"⚠️ 沙盒授权过程捕获异常（已拦截未闪退）：%@", ex.reason ?: @"未知异常"];
        return NO;
    }
}

- (BOOL)ensureSystemAccess {
    CBNTraceLog(@"ensureSystemAccess enter");
    @try {
        if ([self ensureBaseGrants]) return YES;
        CBNTraceLog(@"ensureSystemAccess first pass failed, probing hotdog service");
        wq_hotdog_probe_service(NULL, NULL);
        usleep(500000);
        BOOL r = [self ensureBaseGrants];
        CBNTraceLog(@"ensureSystemAccess second pass => %d", r);
        return r;
    } @catch (NSException *ex) {
        CBNTraceLog(@"ensureSystemAccess caught NSException: %@ - %@", ex.name, ex.reason);
        return NO;
    }
}

- (BOOL)ensureSystemAccessOnce {
    return [self ensureBaseGrants];
}

- (NSString *)accessStatusText {
    NSString *s = wq_hotdog_status();
    return s.length ? s : @"未知状态";
}

#pragma mark - 只读体检

static NSString *SA_InferMCCFromOverlayName(NSString *path) {
    if (!path.length) return @"";
    NSString *code = CBNProfileIdentity(path)[@"code"];
    if ([code isKindOfClass:[NSString class]] && code.length == 5) return code;
    static NSRegularExpression *sMccRe;
    static dispatch_once_t sMccOnce;
    dispatch_once(&sMccOnce, ^{
        sMccRe = [NSRegularExpression regularExpressionWithPattern:@"device\\+carrier\\+([0-9]{5})" options:0 error:nil];
    });
    NSString *bn = path.lastPathComponent ?: @"";
    NSTextCheckingResult *mr = [sMccRe firstMatchInString:bn options:0 range:NSMakeRange(0, bn.length)];
    return mr ? [bn substringWithRange:[mr rangeAtIndex:1]] : @"";
}

static NSDictionary *SA_EvalOverlaySide(StandaloneEngine *eng,
                                        NSString *rawAbsPath,
                                        NSString *expectedCarrierType,
                                        NSString *priBundleDir,
                                        NSString *priRel,
                                        NSString *priAbs,
                                        NSString *expectedPriVer,
                                        BOOL allowLegacyMode) {
    NSString *absPath = SA_NormalizePrivateVar(rawAbsPath);
    if (!absPath.length) {
        return @{
            @"abs": @"", @"name": @"", @"redacted": @"(无)",
            @"keyCount": @0, @"readable": @NO, @"ready": @NO, @"nonPlist": @NO,
            @"mode": @"missing", @"carrierType": @"", @"mcc": @"",
            @"sw": @NO, @"def": @NO, @"sa": @NO, @"nrca": @NO,
            @"vonr": @NO, @"vonrSup": @NO, @"wifiSA": @NO, @"nrIndicator": @"",
            @"imsApnOK": @NO, @"carrierDomain": @"", @"priVer": @"", @"priName": @""
        };
    }
    NSString *mcc = SA_InferMCCFromOverlayName(absPath);
    NSString *sideCarrier = mcc.length ? ([eng carrierTypeFromMCCMNC:mcc] ?: @"") : @"";
    NSString *redacted = CBNRedactedOverlayName(absPath.lastPathComponent);
    if (![absPath hasSuffix:@".plist"]) {
        return @{
            @"abs": absPath, @"name": absPath.lastPathComponent ?: @"", @"redacted": redacted,
            @"keyCount": @0, @"readable": @NO, @"ready": @NO, @"nonPlist": @YES,
            @"mode": @"unreadable", @"carrierType": sideCarrier, @"mcc": mcc,
            @"sw": @NO, @"def": @NO, @"sa": @NO, @"nrca": @NO,
            @"vonr": @NO, @"vonrSup": @NO, @"wifiSA": @NO, @"nrIndicator": @"",
            @"imsApnOK": @NO, @"carrierDomain": @"", @"priVer": @"", @"priName": @""
        };
    }
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:absPath];
    if (![d isKindOfClass:[NSDictionary class]] || d.count == 0) {
        return @{
            @"abs": absPath, @"name": absPath.lastPathComponent ?: @"", @"redacted": redacted,
            @"keyCount": @0, @"readable": @NO, @"ready": @NO, @"nonPlist": @NO,
            @"mode": @"unreadable", @"carrierType": sideCarrier, @"mcc": mcc,
            @"sw": @NO, @"def": @NO, @"sa": @NO, @"nrca": @NO,
            @"vonr": @NO, @"vonrSup": @NO, @"wifiSA": @NO, @"nrIndicator": @"",
            @"imsApnOK": @NO, @"carrierDomain": @"", @"priVer": @"", @"priName": @""
        };
    }
    NSString *pn = [d[@"DerPriFileName"] isKindOfClass:[NSString class]] ? d[@"DerPriFileName"] : @"";
    NSString *pv = [d[@"DerPriFileVersion"] isKindOfClass:[NSString class]] ? d[@"DerPriFileVersion"] : @"";
    BOOL sw = CBNTrue(d[@"Show5GStandaloneSwitch"]);
    BOOL def = CBNTrue(d[@"Enable5GStandaloneByDefault"]);
    BOOL sa = sw || def;
    NSString *curInd = [d[@"DataIndicatorOverrideForNRMmwave"] isKindOfClass:[NSString class]] ? d[@"DataIndicatorOverrideForNRMmwave"] : @"";
    BOOL nrca = curInd.length > 0;
    BOOL vonrSw = CBNTrue(d[@"ShowVoNRSwitch"]);
    BOOL vonrSup = CBNTrue(d[@"SupportsVoNR"]);
    BOOL curWifiSA = CBNTrue(d[@"AllowSAOnWiFiAssociation"]);
    BOOL curApnOK = CBNHasIMSAccessPoint(d[@"apns"]);
    NSString *curDom = @"";
    if ([d[@"IMSConfig"] isKindOfClass:[NSDictionary class]] && [d[@"IMSConfig"][@"SIM"] isKindOfClass:[NSDictionary class]]) {
        id cd = d[@"IMSConfig"][@"SIM"][@"CarrierDomain"];
        if ([cd isKindOfClass:[NSString class]]) curDom = cd;
    }

    BOOL priMatch = CBNPriNameMatchesExpected(pn, priBundleDir, priRel, priAbs, expectedCarrierType);
    if (!priMatch && pn.length > 0 && priAbs.length > 0) {
        NSString *r1 = [[kOverlayDir stringByAppendingPathComponent:pn] stringByStandardizingPath] ?: @"";
        NSString *r2 = [[kCBLibDir stringByAppendingPathComponent:pn] stringByStandardizingPath] ?: @"";
        NSString *r3 = [[kPrefsLinkDir stringByAppendingPathComponent:pn] stringByStandardizingPath] ?: @"";
        if ([r1 isEqualToString:priAbs] || [r2 isEqualToString:priAbs] || [r3 isEqualToString:priAbs]) priMatch = YES;
    }
    BOOL priVerOK = (pv.length > 0 && expectedPriVer.length > 0 && [pv isEqualToString:expectedPriVer]);
    BOOL roamMatch = ([pn containsString:@"NonPublicNetwork.bundle/"] && [pn hasSuffix:@".der.pri"] && pv.length > 0 && sw && def && vonrSw && vonrSup);
    BOOL legacySwitchesReady = (allowLegacyMode && sw && def && nrca && vonrSw && vonrSup);

    NSString *mode = @"notReady";
    BOOL ready = NO;
    if (priMatch && priVerOK) {
        mode = @"fullPri";
        ready = YES;
    } else if (roamMatch) {
        mode = @"roam";
        ready = YES;
    } else if (legacySwitchesReady) {
        mode = @"legacy";
        ready = YES;
    } else if (priMatch && !pv.length) {
        mode = @"priVerMissing";
    }

    return @{
        @"abs": absPath, @"name": absPath.lastPathComponent ?: @"", @"redacted": redacted,
        @"keyCount": @(d.count), @"readable": @YES, @"ready": @(ready), @"nonPlist": @NO,
        @"mode": mode, @"carrierType": sideCarrier, @"mcc": mcc,
        @"sw": @(sw), @"def": @(def), @"sa": @(sa), @"nrca": @(nrca),
        @"vonr": @(vonrSw), @"vonrSup": @(vonrSup), @"wifiSA": @(curWifiSA), @"nrIndicator": curInd,
        @"imsApnOK": @(curApnOK), @"carrierDomain": curDom, @"priVer": pv, @"priName": pn
    };
}

static NSDictionary *SA_ClassifyLinkPair(NSDictionary *cpEval, NSDictionary *opEval) {
    NSString *cpAbs = cpEval[@"abs"] ?: @"";
    NSString *opAbs = opEval[@"abs"] ?: @"";
    BOOL cpRead = [cpEval[@"readable"] boolValue];
    BOOL opRead = [opEval[@"readable"] boolValue];
    BOOL cpReady = [cpEval[@"ready"] boolValue];
    BOOL opReady = [opEval[@"ready"] boolValue];
    BOOL cpNonPlist = [cpEval[@"nonPlist"] boolValue];
    BOOL opNonPlist = [opEval[@"nonPlist"] boolValue];
    NSString *cpMode = cpEval[@"mode"] ?: @"missing";
    NSString *opMode = opEval[@"mode"] ?: @"missing";
    NSString *cpType = cpEval[@"carrierType"] ?: @"";
    NSString *opType = opEval[@"carrierType"] ?: @"";

    if ((!cpAbs.length && !opAbs.length) || (cpAbs.length && opAbs.length && [cpAbs isEqualToString:opAbs])) {
        return @{@"link_state": @"same", @"link_conflict": @NO, @"link_split_ready": @NO, @"link_note": @""};
    }
    if ((cpAbs.length > 0) != (opAbs.length > 0)) {
        BOOL anyReadable = (cpRead || opRead);
        BOOL anyNonPlist = (cpNonPlist || opNonPlist);
        return @{
            @"link_state": @"one_side_missing",
            @"link_conflict": @(anyReadable || anyNonPlist),
            @"link_split_ready": @NO,
            @"link_note": cpAbs.length ? @"operator 软链缺失" : @"carrier 软链缺失"
        };
    }
    if (cpType.length && opType.length && ![cpType isEqualToString:opType]) {
        return @{@"link_state": @"cross_carrier", @"link_conflict": @YES, @"link_split_ready": @NO, @"link_note": @"主副跨运营商"};
    }
    if (!cpRead && !opRead) {
        return @{
            @"link_state": @"split_mismatch",
            @"link_conflict": @(cpNonPlist || opNonPlist),
            @"link_split_ready": @NO,
            @"link_note": (cpNonPlist || opNonPlist) ? @"主副软链含非 plist" : @"主副文件均不可读"
        };
    }
    if (!cpRead) {
        return @{
            @"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO,
            @"link_note": cpNonPlist ? @"carrier 非 plist" : @"carrier 不可读"
        };
    }
    if (!opRead) {
        return @{
            @"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO,
            @"link_note": opNonPlist ? @"operator 非 plist" : @"operator 不可读"
        };
    }
    if (cpReady && opReady) {
        if ([cpMode isEqualToString:opMode]) {
            return @{@"link_state": @"split_ready", @"link_conflict": @NO, @"link_split_ready": @YES, @"link_note": @"主副文件不同"};
        }
        return @{@"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO, @"link_note": @"主副模式不一致"};
    }
    if (cpReady && !opReady) {
        return @{
            @"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO,
            @"link_note": [opMode isEqualToString:@"priVerMissing"] ? @"operator PRI 未声明" : @"operator 未就绪"
        };
    }
    if (!cpReady && opReady) {
        return @{
            @"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO,
            @"link_note": [cpMode isEqualToString:@"priVerMissing"] ? @"carrier PRI 未声明" : @"carrier 未就绪"
        };
    }
    return @{@"link_state": @"split_mismatch", @"link_conflict": @YES, @"link_split_ready": @NO, @"link_note": @"主副均未就绪"};
}

- (NSDictionary *)statusWithSlot:(NSString *)slot {
    return [self statusWithSlot:slot carrierType:nil];
}

- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot {
    return [self statusWithSystemGrantForSlot:slot carrierType:nil];
}

- (NSDictionary *)statusWithSlot:(NSString *)slot carrierType:(NSString *)type {
    @try {
        CBNTraceLog(@"statusWithSlot(%@, %@) start", slot, type ?: @"auto");
        NSDictionary *info = [self carrierInfoForSlot:slot forcedType:type];
        NSString *s = info[@"slot"];
        NSString *cType = info[@"type"] ?: @"unknown";

        NSString *cb = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", s]];
        NSString *ob = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", s]];
        NSString *cp = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", s]];
        NSString *op = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", s]];

        NSMutableArray<NSString *> *linkDetails = [NSMutableArray array];
        NSInteger linkOK = 0;
        struct stat st;
        NSArray *targets = @[cb, ob, cp, op];
        NSArray *labels = @[@"CarrierBundle", @"OperatorBundle", @"carrier.plist", @"operator.plist"];
        for (int i = 0; i < 4; i++) {
            NSString *lp = targets[i];
            NSString *t = SA_ReadLink(lp);
            BOOL ok = NO;
            if (t.length > 0) {
                ok = YES;
                if (ok) linkOK++;
            }
            NSString *shown = t ? SA_RedactLogPath(t) : nil;
            [linkDetails addObject:[NSString stringWithFormat:@"  %@：%@", labels[i], shown ?: (SA_Lstat(lp, &st) ? @"普通文件/目录(非软链)" : @"不存在")]];
        }

        NSArray *wDirs = @[kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kOverlayDir];
        NSInteger lockedDirs = 0;
        NSMutableArray<NSString *> *dirLines = [NSMutableArray array];
        for (NSString *d in wDirs) {
            if (stat(d.fileSystemRepresentation, &st) == 0) {
                BOOL isLocked = ((st.st_mode & 0777) == 0555) || (st.st_flags & UF_IMMUT);
                if (isLocked) lockedDirs++;
                [dirLines addObject:[NSString stringWithFormat:@"  %@：权限 %o，防回写锁 %@", d.lastPathComponent, st.st_mode & 07777, isLocked ? @"已开启" : @"未开启"]];
            } else {
                [dirLines addObject:[NSString stringWithFormat:@"  %@：无法读取属性 (errno=%d)", d.lastPathComponent, errno]];
            }
        }

        // 仅核对当前软链（carrier_<S> / operator_<S>）实际指向目标；双边分别完整评估并核验同运营商与同模式（不提前 break）
        NSString *cpAbs = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(cp));
        NSString *opAbs = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(op));

        NSString *priBundleDir = [self priBundleDirNameForCarrierType:cType];
        NSString *priRel = [self priRelPathForCarrierType:cType];
        NSString *priAbsRaw = [self priAbsPathForCarrierType:cType];
        NSString *priAbs = priAbsRaw.length ? ([priAbsRaw stringByStandardizingPath] ?: @"") : @"";
        NSString *expectedPriVer = [self targetPRIVersionForCarrierType:cType];
        NSString *compatModeNow = [self deviceCompatibilityInfo][@"mode"] ?: @"";
        BOOL isLegacyMode = [compatModeNow isEqualToString:@"legacy_overlay_only"];
        BOOL userPickedCompat = [[NSUserDefaults.standardUserDefaults stringForKey:[NSString stringWithFormat:@"last_mode_%@", s]] isEqualToString:@"compat"];
        BOOL allowLegacyMode = (isLegacyMode || [compatModeNow isEqualToString:@"blocked"] || userPickedCompat);

        NSDictionary *cpEval = SA_EvalOverlaySide(self, cpAbs, cType, priBundleDir, priRel, priAbs, expectedPriVer, allowLegacyMode);
        NSDictionary *opEval = (opAbs.length && [opAbs isEqualToString:cpAbs])
            ? cpEval
            : SA_EvalOverlaySide(self, opAbs, cType, priBundleDir, priRel, priAbs, expectedPriVer, allowLegacyMode);
        NSDictionary *linkInfo = SA_ClassifyLinkPair(cpEval, opEval);
        NSString *linkState = linkInfo[@"link_state"] ?: @"same";
        BOOL linkConflict = [linkInfo[@"link_conflict"] boolValue];
        BOOL linkSplitReady = [linkInfo[@"link_split_ready"] boolValue];
        NSString *linkNote = linkInfo[@"link_note"] ?: @"";

        BOOL cpRead = [cpEval[@"readable"] boolValue];
        BOOL opRead = [opEval[@"readable"] boolValue];
        BOOL cpReady = [cpEval[@"ready"] boolValue];
        BOOL opReady = [opEval[@"ready"] boolValue];
        NSString *cpMode = cpEval[@"mode"] ?: @"missing";
        NSString *opMode = opEval[@"mode"] ?: @"missing";

        NSDictionary *effSide = nil;
        if (cpReady) effSide = cpEval;
        else if (opReady) effSide = opEval;
        else if ([cpMode isEqualToString:@"priVerMissing"]) effSide = cpEval;
        else if ([opMode isEqualToString:@"priVerMissing"]) effSide = opEval;
        else if (cpRead) effSide = cpEval;
        else if (opRead) effSide = opEval;

        BOOL ovReadable = (cpRead || opRead);
        BOOL foundReady = (cpReady || opReady);
        BOOL priVerMissing = (!foundReady && ([cpMode isEqualToString:@"priVerMissing"] || [opMode isEqualToString:@"priVerMissing"]));
        BOOL configLooksReady = (ovReadable && foundReady && !linkConflict);
        NSString *effMode = effSide[@"mode"] ?: @"";
        BOOL roamReady = (configLooksReady && [effMode isEqualToString:@"roam"]);
        BOOL legacyReady = (configLooksReady && [effMode isEqualToString:@"legacy"]);

        BOOL saOn = [effSide[@"sa"] boolValue];
        BOOL saSwitchOn = [effSide[@"sw"] boolValue];
        BOOL saDefaultOn = [effSide[@"def"] boolValue];
        BOOL nrcaOn = [effSide[@"nrca"] boolValue];
        BOOL vonrOn = [effSide[@"vonr"] boolValue];
        BOOL wifiSAOn = [effSide[@"wifiSA"] boolValue];
        BOOL imsApnOK = [effSide[@"imsApnOK"] boolValue];
        NSString *nrIndicator = effSide[@"nrIndicator"] ?: @"";
        NSString *carrierDomain = effSide[@"carrierDomain"] ?: @"";
        NSString *rawPv = effSide[@"priVer"] ?: @"";
        NSString *rawPn = effSide[@"priName"] ?: @"";
        NSString *matchedFile = foundReady ? (effSide[@"name"] ?: @"") : (priVerMissing ? (effSide[@"name"] ?: @"") : @"");
        NSString *effOvPath = (effSide && [(NSString *)effSide[@"abs"] length])
            ? effSide[@"abs"]
            : (cpAbs.length ? cpAbs : (opAbs.length ? opAbs : ([self planOverlayTargetsForCarrierInfo:info][@"primary"] ?: @"")));

        // 仅返回实际读到的 PRI 版本，绝不拿预期值冒充实读值
        NSString *priVer = ovReadable
            ? (rawPv.length ? rawPv : (legacyReady ? @"原生PRI(未声明版本)" : @"未声明"))
            : @"未读取(需授权)";
        NSString *priName = ovReadable
            ? (rawPn.length ? rawPn : (foundReady ? @"原生PRI" : @"系统默认 PRI"))
            : @"未读取(需授权)";

        NSString *summary = nil;
        if (linkConflict) {
            summary = [NSString stringWithFormat:@"%@ 主/副软链异常（卡 %@ · %@）", info[@"title"], s, linkNote.length ? linkNote : @"请核对"];
        } else if (configLooksReady) {
            if (roamReady) {
                summary = [NSString stringWithFormat:@"港澳漫游 5G SA 已开启（卡 %@%@）", s, linkSplitReady ? @" · 主副文件不同" : @""];
            } else if (legacyReady) {
                summary = [NSString stringWithFormat:@"%@ 兼容模式已开启（卡 %@ · 保留原生 PRI%@）", info[@"title"], s, linkSplitReady ? @" · 主副文件不同" : @""];
            } else {
                summary = [NSString stringWithFormat:@"%@ 5G/5GA 配置已开启（卡 %@%@）", info[@"title"], s, linkSplitReady ? @" · 主副文件不同" : @""];
            }
        } else if (ovReadable && priVerMissing) {
            summary = [NSString stringWithFormat:@"%@ 检测到工具配置（卡 %@ · PRI 版本未声明，请核对）", info[@"title"], s];
        } else if (ovReadable) {
            summary = [NSString stringWithFormat:@"%@ 当前为系统原生配置（卡 %@）", info[@"title"], s];
        } else {
            summary = [NSString stringWithFormat:@"%@ 状态待读取（未获读取权限，未判定为未开启）", info[@"title"]];
        }

        NSDictionary *ident = CBNProfileIdentity(effOvPath);
        NSString *ovVer = ident[@"version"] ?: SA_ExtractOverlayVersion(effOvPath.lastPathComponent);
        NSString *redactedEff = CBNRedactedOverlayName(effOvPath.lastPathComponent);
        NSMutableString *rep = [NSMutableString string];
        NSUInteger lockTotal = SA_ManagedLockDirs().count;
        BOOL writtenFullPri = (foundReady && isLegacyMode && !legacyReady && !roamReady);
        NSString *priHint = writtenFullPri ? @"全量实验" : (isLegacyMode ? @"保留原生" : (roamReady ? @"来自 NonPublicNetwork" : [NSString stringWithFormat:@"预期 %@", expectedPriVer]));
        NSString *readyText = configLooksReady
            ? (linkSplitReady ? @"是（主副指向不同文件，均已就绪）" : @"是")
            : (linkConflict ? [NSString stringWithFormat:@"否（%@）", linkNote.length ? linkNote : @"主/副软链异常"]
               : (priVerMissing ? @"待核对（PRI 版本未声明）" : (ovReadable ? @"否" : @"未知(未读到)")));
        NSString *linkStateText = linkSplitReady
            ? @"均已就绪（主副指向不同文件）"
            : (linkConflict ? [NSString stringWithFormat:@"异常（%@）", linkNote.length ? linkNote : @"主副不一致"]
               : ([linkState isEqualToString:@"same"] ? @"一致" : (linkNote.length ? linkNote : linkState)));
        [rep appendFormat:@"══ 状态体检报告 ══\n卡槽：卡 %@\n运营商：%@（主用码 %@，SIM 上报 %@）\nOverlay 是否成功读取：%@\n是否已开启本工具配置：%@\n生效文件：%@（版本 %@）\n  主/副软链状态：%@\n  PRI 版本：%@（%@）\n  PRI 路径：%@\n  独立 5G 开关（Show5GStandaloneSwitch）：%@\n  SA 默认开启（Enable5GStandaloneByDefault）：%@\n  SA on Wi-Fi（AllowSAOnWiFiAssociation）：%@\n  5G 图标（DataIndicatorOverrideForNRMmwave）：%@\n  VoNR 开关：%@\n  IMS APN：%@\n  IMS CarrierDomain：%@\n软链存在数（仅供参考）：%ld/4\n防回写目录锁：%ld/%lu\n",
            s, info[@"title"], info[@"mccmnc"], [(NSString *)info[@"simMCCMNC"] length] ? info[@"simMCCMNC"] : @"未读到",
            ovReadable ? @"是" : @"否（沙盒权限未开，非判定未开启）",
            readyText,
            redactedEff, ovVer.length ? ovVer : @"未知",
            linkStateText,
            priVer, priHint, priName,
            saSwitchOn ? @"开" : @"关/隐藏", saDefaultOn ? @"开" : @"关",
            wifiSAOn ? @"开" : @"关", nrIndicator.length ? nrIndicator : @"无", vonrOn ? @"开" : @"关/未开",
            ovReadable ? (imsApnOK ? @"有" : @"未在 Overlay 中声明") : @"未知",
            carrierDomain.length ? carrierDomain : @"(自动/未硬编码)",
            (long)linkOK, (long)lockedDirs, (unsigned long)lockTotal];
        if (![cpAbs isEqualToString:opAbs] && (cpAbs.length || opAbs.length)) {
            [rep appendFormat:@"  双边核对：\n    carrier_%@：%@ | mode=%@ | PRI=%@ | SA=%@/%@ VoNR=%@/%@ NR=%@\n    operator_%@：%@ | mode=%@ | PRI=%@ | SA=%@/%@ VoNR=%@/%@ NR=%@\n",
                s, cpEval[@"redacted"], cpMode, [(NSString *)cpEval[@"priVer"] length] ? cpEval[@"priVer"] : @"-",
                [cpEval[@"sw"] boolValue] ? @"开" : @"关", [cpEval[@"def"] boolValue] ? @"开" : @"关",
                [cpEval[@"vonr"] boolValue] ? @"开" : @"关", [cpEval[@"vonrSup"] boolValue] ? @"开" : @"关",
                [(NSString *)cpEval[@"nrIndicator"] length] ? cpEval[@"nrIndicator"] : @"-",
                s, opEval[@"redacted"], opMode, [(NSString *)opEval[@"priVer"] length] ? opEval[@"priVer"] : @"-",
                [opEval[@"sw"] boolValue] ? @"开" : @"关", [opEval[@"def"] boolValue] ? @"开" : @"关",
                [opEval[@"vonr"] boolValue] ? @"开" : @"关", [opEval[@"vonrSup"] boolValue] ? @"开" : @"关",
                [(NSString *)opEval[@"nrIndicator"] length] ? opEval[@"nrIndicator"] : @"-"];
        }
        [rep appendString:@"\n── 软链详情 ──\n"];
        for (NSString *l in linkDetails) [rep appendFormat:@"%@\n", l];
        [rep appendString:@"\n── 目录权限 ──\n"];
        for (NSString *d in dirLines) [rep appendFormat:@"%@\n", d];

        return @{
            @"ok": @(configLooksReady),
            @"pri_version_missing": @(priVerMissing),
            @"expected_pri_version": expectedPriVer,
            @"legacy_compat": @(legacyReady),
            @"roam_sa": @(roamReady),
            @"sa_on_wifi": @(wifiSAOn),
            @"nr_indicator": nrIndicator,
            @"link_conflict": @(linkConflict),
            @"link_state": linkState,
            @"link_split_ready": @(linkSplitReady),
            @"link_note": linkNote,
            @"ims_apn_ok": @(imsApnOK),
            @"carrier_domain": carrierDomain,
            @"ov_readable": @(ovReadable),
            @"grant_ok": @(ovReadable),
            @"carrier_title": info[@"title"] ?: @"未识别运营商",
            @"carrier_type": cType,
            @"mccmnc": info[@"mccmnc"] ?: @"",
            @"sim_mccmnc": info[@"simMCCMNC"] ?: @"",
            @"slot": s,
            @"link_ok": @(linkOK),
            @"pri_version": priVer ?: @"",
            @"ov_version": ovVer ?: @"",
            @"matched_file": matchedFile ?: @"",
            @"sa_on": @(saOn),
            @"sa_switch_on": @(saSwitchOn),
            @"sa_default_on": @(saDefaultOn),
            @"nrca_on": @(nrcaOn),
            @"vonr_on": @(vonrOn),
            @"locked_dirs": @(lockedDirs),
            @"dir_locked": @(lockedDirs >= 4),
            @"summary": summary,
            @"report_text": rep
        };
    } @catch (NSException *ex) {
        CBNTraceLog(@"statusWithSlot caught NSException: %@", ex.reason);
        return @{
            @"ok": @NO, @"ov_readable": @NO, @"grant_ok": @NO,
            @"summary": [NSString stringWithFormat:@"状态读取异常（已拦截）：%@", ex.reason ?: @""],
            @"report_text": [NSString stringWithFormat:@"读取捕获到异常：\n%@", ex.reason ?: @""]
        };
    }
}

- (NSDictionary *)statusWithSystemGrantForSlot:(NSString *)slot carrierType:(NSString *)type {
    @try {
        CBNTraceLog(@"statusWithSystemGrantForSlot(%@, %@) start", slot, type ?: @"auto");
        if (![self ensureBaseGrants]) {
            NSMutableDictionary *m = [[self statusWithSlot:slot carrierType:type] mutableCopy];
            m[@"grant_ok"] = @NO;
            return m;
        }
        // 提权后再完整读取一遍（此时 Overlay 目录和 CarrierLab 可读）
        return [self statusWithSlot:slot carrierType:type];
    } @catch (NSException *ex) {
        CBNTraceLog(@"statusWithSystemGrantForSlot caught NSException: %@", ex.reason);
        return @{
            @"ok": @NO, @"grant_ok": @NO,
            @"summary": [NSString stringWithFormat:@"授权异常（已拦截）：%@", ex.reason ?: @""],
            @"report_text": [NSString stringWithFormat:@"授权时捕获到异常，已拦截未崩溃：\n%@\n\n%@", ex.reason ?: @"", [ex.callStackSymbols componentsJoinedByString:@"\n"]]
        };
    }
}

#pragma mark - 备份与回滚

- (NSString *)backupsRootDir {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"CBN5GA_Standalone_v6"];
}

- (NSString *)safeBackupsRootDir {
    return [NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject stringByAppendingPathComponent:@"SafeBackups"];
}

- (BOOL)hasOriginalBackup {
    NSString *m = [[self backupsRootDir] stringByAppendingPathComponent:@"original_baseline/manifest.json"];
    return [NSFileManager.defaultManager fileExistsAtPath:m];
}

// 记录一组路径在修改前的状态（支持附加自定义元数据，如手动备份备注/时间戳）
- (BOOL)recordSnapshotForDirs:(NSArray<NSString *> *)dirs
                        links:(NSArray<NSString *> *)links
                     overlays:(NSArray<NSString *> *)overlayPaths
                    extraFiles:(NSArray<NSString *> *)extraFiles
                        backupDir:(NSString *)backupDir {
    return [self recordSnapshotForDirs:dirs links:links overlays:overlayPaths extraFiles:extraFiles metadata:nil backupDir:backupDir];
}

- (BOOL)recordSnapshotForDirs:(NSArray<NSString *> *)dirs
                        links:(NSArray<NSString *> *)links
                     overlays:(NSArray<NSString *> *)overlayPaths
                   extraFiles:(NSArray<NSString *> *)extraFiles
                     metadata:(nullable NSDictionary *)metadata
                    backupDir:(NSString *)backupDir {
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm createDirectoryAtPath:backupDir withIntermediateDirectories:YES attributes:nil error:nil]) return NO;
    NSString *filesDir = [backupDir stringByAppendingPathComponent:@"files"];
    if (![fm createDirectoryAtPath:filesDir withIntermediateDirectories:YES attributes:nil error:nil]) return NO;

    BOOL dirtyBaseline = NO;
    NSMutableDictionary *mDirs = [NSMutableDictionary dictionary];
    for (NSString *rawD in dirs) {
        NSString *d = SA_NormalizePrivateVar(rawD);
        if (!d.length) continue;
        struct stat st;
        if (SA_Lstat(d, &st)) {
            mDirs[d] = @{@"existed": @YES, @"mode": @(st.st_mode & 07777), @"flags": @(st.st_flags), @"is_symlink": @(S_ISLNK(st.st_mode))};
            if (([d isEqualToString:SA_NormalizePrivateVar(kOverlayDir)] || [d isEqualToString:SA_NormalizePrivateVar(kBundleLinksDir)] || [d isEqualToString:SA_NormalizePrivateVar(kPrefsLinkDir)]) && (st.st_flags & UF_IMMUT)) {
                dirtyBaseline = YES;
            }
        } else {
            mDirs[d] = @{@"existed": @NO};
        }
    }

    NSMutableDictionary *mLinks = [NSMutableDictionary dictionary];
    for (NSString *rawL in links) {
        NSString *l = SA_NormalizePrivateVar(rawL);
        if (!l.length) continue;
        struct stat st;
        if (SA_Lstat(l, &st)) {
            if (S_ISLNK(st.st_mode)) {
                NSString *tgt = SA_ReadLink(l) ?: @"";
                if (SA_TextContainsOwnBundle(tgt)) dirtyBaseline = YES;
                mLinks[l] = @{@"existed": @YES, @"kind": @"symlink", @"target": tgt};
            } else if (S_ISREG(st.st_mode)) {
                NSData *b = [NSData dataWithContentsOfFile:l];
                if (!b) return NO;
                NSString *key = [NSString stringWithFormat:@"link_%lu.bin", (unsigned long)([l hash] & 0xffffffff)];
                if (![b writeToFile:[filesDir stringByAppendingPathComponent:key] atomically:YES]) return NO;
                mLinks[l] = @{@"existed": @YES, @"kind": @"file", @"file": key, @"sha256": SA_SHA256Hex(b)};
            } else {
                mLinks[l] = @{@"existed": @YES, @"kind": @"other"};
            }
        } else {
            mLinks[l] = @{@"existed": @NO};
        }
    }

    NSMutableDictionary *mOv = [NSMutableDictionary dictionary];
    for (NSString *rawP in overlayPaths) {
        NSString *p = SA_NormalizePrivateVar(rawP);
        if (!p.length) continue;
        struct stat st;
        if (SA_Lstat(p, &st) && S_ISREG(st.st_mode)) {
            NSData *b = [NSData dataWithContentsOfFile:p];
            if (b) {
                NSDictionary *pd = [NSDictionary dictionaryWithContentsOfFile:p];
                if ([pd[@"DerPriFileName"] isKindOfClass:[NSString class]] && SA_TextContainsOwnBundle(pd[@"DerPriFileName"])) {
                    dirtyBaseline = YES;
                }
                NSString *key = [[SA_SHA256Hex(b) substringToIndex:24] stringByAppendingString:@".orig"];
                if (![b writeToFile:[filesDir stringByAppendingPathComponent:key] atomically:YES]) return NO;
                mOv[p] = @{@"existed": @YES, @"file": key, @"sha256": SA_SHA256Hex(b)};
            } else {
                return NO;
            }
        } else if (SA_Lstat(p, &st)) {
            return NO; // 非普通文件（例如意外软链）显式中止以防备份不全
        } else {
            mOv[p] = @{@"existed": @NO};
        }
    }

    NSMutableDictionary *mExtra = [NSMutableDictionary dictionary];
    for (NSString *rawP in extraFiles) {
        NSString *p = SA_NormalizePrivateVar(rawP);
        if (!p.length) continue;
        struct stat st;
        if (SA_Lstat(p, &st) && S_ISREG(st.st_mode)) {
            NSData *b = [NSData dataWithContentsOfFile:p];
            if (b) {
                if (SA_TextContainsOwnBundle(p)) dirtyBaseline = YES;
                NSString *key = [[SA_SHA256Hex(b) substringToIndex:24] stringByAppendingString:@".bin"];
                if (![b writeToFile:[filesDir stringByAppendingPathComponent:key] atomically:YES]) return NO;
                mExtra[p] = @{@"existed": @YES, @"file": key, @"sha256": SA_SHA256Hex(b)};
            } else {
                return NO;
            }
        } else {
            mExtra[p] = @{@"existed": @NO};
        }
    }

    NSMutableDictionary *manifest = [@{
        @"version": @7,
        @"app_version": [StandaloneEngine appVersionDisplay],
        @"hw_machine": SA_MachineIdentifier(),
        @"ios_version": UIDevice.currentDevice.systemVersion ?: @"",
        @"is_dirty_baseline": @(dirtyBaseline),
        @"date": [[NSDate date] description],
        @"dirs": mDirs,
        @"links": mLinks,
        @"overlays": mOv,
        @"extra_files": mExtra
    } mutableCopy];
    if ([metadata isKindOfClass:[NSDictionary class]]) {
        for (NSString *mk in metadata) {
            if (manifest[mk] == nil && metadata[mk] != nil) manifest[mk] = metadata[mk];
        }
    }
    NSData *json = [NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:nil];
    if (!json) return NO;
    NSString *mPath = [backupDir stringByAppendingPathComponent:@"manifest.json"];
    if (![json writeToFile:mPath atomically:YES]) return NO;

    // 落盘后抽检所有记录引用的备份文件确实存在
    for (NSDictionary *dict in @[mOv, mExtra]) {
        for (NSString *k in dict) {
            NSDictionary *rec = dict[k];
            if ([rec[@"existed"] boolValue] && rec[@"file"]) {
                if (![fm fileExistsAtPath:[filesDir stringByAppendingPathComponent:rec[@"file"]]]) return NO;
            }
        }
    }
    return YES;
}

// 本次安装过程中新建的所有文件/软链/目录清单保存到 runtime_created.json，便于回滚精确清理
- (void)saveCreatedListToBackupDir:(NSString *)backupDir {
    NSDictionary *d = @{@"files": self.runtimeCreatedFiles ?: @[], @"dirs": self.runtimeCreatedDirs ?: @[]};
    NSData *j = [NSJSONSerialization dataWithJSONObject:d options:0 error:nil];
    [j writeToFile:[backupDir stringByAppendingPathComponent:@"created.json"] atomically:YES];
}

- (BOOL)restoreOriginalWithError:(NSError **)error {
    return [self restoreLastSnapshotWithError:error];
}

#pragma mark - 一键安装

- (BOOL)installForSlot:(NSString *)slot error:(NSError **)error {
    return [self installForSlot:slot carrierType:nil error:error];
}

- (NSString *)findUsableSystemBundlePathForInfo:(NSDictionary *)info {
    NSString *type = info[@"type"];
    NSString *s = info[@"slot"];
    NSString *bName = info[@"bundleName"] ?: @"";
    NSString *baseSys = @"/System/Library/Carrier Bundles/iPhone";
    wq_grant(baseSys);
    wq_grant(@"/System/Library/Carrier Bundles");

    // 1) 本卡当前 BundleLinks/Carrier<S>Bundle.bundle 软链指向的真实目录优先
    NSArray *bLinks = @[
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", s]],
        [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", s]]
    ];
    for (NSString *lp in bLinks) {
        NSString *absT = SA_ResolvedLinkAbsPath(lp);
        if (absT.length && [absT hasSuffix:@".bundle"] && SA_ExistsDir(absT)) {
            CBNTraceLog(@"findUsableSystemBundlePath: matched from existing link %@ -> %@", lp.lastPathComponent, SA_RedactLogPath(absT));
            return absT;
        }
    }

    // 2) 按真实包名匹配（含常见别名）
    NSMutableArray<NSString *> *candNames = [NSMutableArray array];
    if (bName.length) [candNames addObject:bName];
    if ([type isEqualToString:@"cbn"]) [candNames addObjectsFromArray:@[@"CBN_cn.bundle", @"Broadnet_cn.bundle"]];
    if ([type isEqualToString:@"cmcc"]) [candNames addObjectsFromArray:@[@"CMCC_cn.bundle", @"ChinaMobile_cn.bundle"]];
    if ([type isEqualToString:@"unicom"]) [candNames addObjectsFromArray:@[@"Unicom_cn.bundle", @"ChinaUnicom_cn.bundle"]];
    if ([type isEqualToString:@"cuniq"]) [candNames addObjectsFromArray:@[@"Unicom_hk.bundle"]];
    if ([type isEqualToString:@"singtel"]) [candNames addObjectsFromArray:@[@"SingTel_sg.bundle"]];
    if ([type isEqualToString:@"telecom"]) [candNames addObjectsFromArray:@[@"ChinaTelecom_USIM_cn.bundle", @"ChinaTelecom_cn.bundle"]];

    for (NSString *nm in candNames) {
        NSString *p = [baseSys stringByAppendingPathComponent:nm];
        wq_grant(p);
        if (SA_ExistsDir(p)) return p;
    }

    // 3) 遍历系统 Carrier Bundles 目录，按目录名关键词匹配
    NSArray *all = [NSFileManager.defaultManager contentsOfDirectoryAtPath:baseSys error:nil] ?: @[];
    NSArray *kws = nil;
    if ([type isEqualToString:@"cbn"]) kws = @[@"cbn", @"broadnet"];
    else if ([type isEqualToString:@"cmcc"]) kws = @[@"mobile", @"cmcc"];
    else if ([type isEqualToString:@"unicom"]) kws = @[@"unicom_cn"];
    else if ([type isEqualToString:@"cuniq"]) kws = @[@"unicom_hk"];
    else if ([type isEqualToString:@"singtel"]) kws = @[@"singtel"];
    else if ([type isEqualToString:@"telecom"]) kws = @[@"telecom", @"ctcc"];

    for (NSString *name in all) {
        if (![name hasSuffix:@".bundle"]) continue;
        NSString *low = name.lowercaseString;
        BOOL hit = NO;
        for (NSString *kw in kws) {
            if ([low containsString:kw]) { hit = YES; break; }
        }
        if (hit) {
            NSString *p = [baseSys stringByAppendingPathComponent:name];
            if (SA_ExistsDir(p)) return p;
        }
    }
    return nil;
}

// 将一个普通 Overlay plist 文件原地覆写（只修改传入的 fields 字典中的键，其余原样保留），写后读回校验
- (BOOL)patchOverlayFileInPlace:(NSString *)path fields:(NSDictionary *)fields expectedOrigCount:(NSUInteger *)origCountOut error:(NSError **)error {
    struct stat st;
    if (!SA_Lstat(path, &st)) {
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"目标 Overlay 文件不存在：%@", path.lastPathComponent]);
        return NO;
    }
    if (!S_ISREG(st.st_mode)) {
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"拒绝写入非普通文件（可能为软链）：%@", path.lastPathComponent]);
        return NO;
    }
    NSDictionary *origD = [NSDictionary dictionaryWithContentsOfFile:path];
    if (origD.count == 0) {
        // 目录 0555 下文件本身可读；若读不到先尝试 grant 父目录与文件本身再读一次
        wq_grant([path stringByDeletingLastPathComponent]);
        wq_grant(path);
        origD = [NSDictionary dictionaryWithContentsOfFile:path];
    }
    if (origD.count == 0) {
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"无法读取 Overlay 原配置字典（%@），已中止未改动", path.lastPathComponent]);
        return NO;
    }
    if (origCountOut) *origCountOut = origD.count;

    NSMutableDictionary *md = [origD mutableCopy];
    for (NSString *k in fields) md[k] = fields[k];

    NSData *xmlData = [NSPropertyListSerialization dataWithPropertyList:md format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!xmlData) {
        if (error) *error = SA_MakeError(@"Overlay plist 序列化为 XML 失败");
        return NO;
    }

    NSString *posixErr = nil;
    wq_grant([path stringByDeletingLastPathComponent]);
    wq_grant(path);
    if (st.st_flags & UF_IMMUT) chflags(path.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
    BOOL wok = SA_WriteInPlace(path, xmlData, &posixErr);
    if (!wok) {
        // 若因父目录锁或 flags 写失败，临时解锁父目录后再原地覆写一次（写完后续统一恢复 0555 锁）
        NSString *parent = [path stringByDeletingLastPathComponent];
        NSString *tmpE = nil;
        if (SA_PrepareDirWritable(parent, nil, &tmpE)) {
            if (st.st_flags & UF_IMMUT) chflags(path.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
            wok = SA_WriteInPlace(path, xmlData, &posixErr);
        }
    }
    if (!wok) {
        if (error) *error = SA_MakeError(posixErr ?: [NSString stringWithFormat:@"写入 %@ 失败", path.lastPathComponent]);
        return NO;
    }

    // 对齐已验证要求：权限 0644，属主 mobile(501)（chown 不支持时忽略）
    chmod(path.fileSystemRepresentation, 0644);
    chown(path.fileSystemRepresentation, 501, 501);

    NSDictionary *back = [NSDictionary dictionaryWithContentsOfFile:path];
    if (!back) {
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"写入后读回 %@ 失败", path.lastPathComponent]);
        return NO;
    }
    for (NSString *k in fields) {
        id want = fields[k];
        id got = back[k];
        if (!want || ![got isEqual:want]) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@ 写入后校验未通过（键 %@ 不匹配）", path.lastPathComponent, k]);
            return NO;
        }
    }
    // 允许新增 fields 内的目标键（官方 74.0.2 Overlay 常原本不含 DerPriFileName/DerPriFileVersion，补写后 50→52 属正常）；
    // 安全护栏：原有非目标键必须全部存在且值完全相等，且不得出现 fields 之外的陌生新增键（比单纯数个数更严格）。
    for (NSString *okKey in origD) {
        if (fields[okKey] != nil) continue;
        id v0 = origD[okKey];
        id v1 = back[okKey];
        if (!v1 || ![v0 isEqual:v1]) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@ 写入后原有键 %@ 的值改变或丢失，已中止保护", path.lastPathComponent, okKey]);
            return NO;
        }
    }
    for (NSString *bkKey in back) {
        if (!origD[bkKey] && !fields[bkKey]) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@ 写入后出现非预期新增键 %@，已中止保护", path.lastPathComponent, bkKey]);
            return NO;
        }
    }
    return YES;
}

// 老高通（14/15/16 系列）安全兼容模式：保留原生 PRI（DerPriFileName / DerPriFileVersion）与全部软链不动，
// 仅在现有 Overlay 文件上原地开启独立 5G / VoNR / 5GA 开关（及可选手动 PLMN），不写入 X80 的 6.2.162 PRI 目录。
- (NSDictionary *)directoryLockStatus {
    NSArray<NSString *> *dirs = SA_ManagedLockDirs();
    NSInteger locked = 0, readable = 0;
    struct stat st;
    for (NSString *d in dirs) {
        if (SA_Lstat(d, &st)) {
            readable++;
            if (((st.st_mode & 0777) == 0555) || (st.st_flags & UF_IMMUT)) locked++;
        }
    }
    return @{
        @"lockedCount": @(locked),
        @"total": @((NSInteger)dirs.count),
        @"allLocked": @(readable == (NSInteger)dirs.count && locked == (NSInteger)dirs.count),
        @"readable": @(readable > 0)
    };
}

- (BOOL)setCarrierDirectoriesLocked:(BOOL)locked error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有其他操作正在执行，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;
    if (![self ensureBaseGrants]) {
        if (error) *error = SA_MakeErrorCode(1001, @"未取得系统目录读写权限，目录锁状态未改动。");
        return NO;
    }
    NSArray<NSString *> *dirs = SA_ManagedLockDirs();
    NSMutableArray<NSString *> *errs = [NSMutableArray array];
    for (NSString *d in dirs) {
        if (!SA_ExistsDir(d)) continue;
        NSString *ue = nil;
        if (!SA_ApplyDirMode(d, locked ? 0555 : 0755, locked, &ue)) {
            [errs addObject:[NSString stringWithFormat:@"%@：%@", d.lastPathComponent, ue ?: @"失败"]];
        }
    }
    if (errs.count > 0) {
        NSString *msg = [errs componentsJoinedByString:@"；"];
        [self log:@"❌ 手动%@目录失败：%@", locked ? @"锁定" : @"解锁", msg];
        [self recordLastOperationSummary:(locked ? @"锁定目录" : @"解锁目录") slot:nil carrierType:nil ok:NO detail:msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }
    NSString *cntStr = [NSString stringWithFormat:@"%lu/%lu", (unsigned long)dirs.count, (unsigned long)dirs.count];
    [self log:@"%@ %lu 个配置目录（0%@%@）", locked ? @"🔒 已手动锁定" : @"🔓 已手动解锁", (unsigned long)dirs.count, locked ? @"555" : @"755", locked ? @"+uchg" : @"，未删已写配置"];
    [self recordLastOperationSummary:(locked ? @"锁定目录" : @"解锁目录") slot:nil carrierType:nil ok:YES detail:(locked ? [cntStr stringByAppendingString:@" 已锁定"] : [cntStr stringByAppendingString:@" 已解锁（不删除配置）"])];
    return YES;
}

// 港澳漫游 5G SA（CMHK / CTM 等）：保留原卡 Overlay（VoLTE / IMS / APN 不变），挂载系统内置 NonPublicNetwork.bundle 的高通 .der.pri（致谢 taotao5/CarrierSA）
- (BOOL)installRoamingSAForSlot:(NSString *)slot error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个操作正在进行中，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;
    NSString *s = [self normalizeSlot:slot];
    [self reportProgress:0 total:4 title:@"① 检查漫游卡 Overlay 与系统 PRI"];
    [self log:@"══ 开始港澳漫游 5G SA 增强（卡 %@ · 方案致谢 taotao5/CarrierSA）══", s];

    if (![self ensureBaseGrants]) {
        if (error) *error = SA_MakeErrorCode(1001, @"系统目录读写权限未就绪，未改动任何文件。");
        return NO;
    }
    NSArray *links = [self linkPathsForSlot:s];
    NSString *ovPrefix = [SA_NormalizePrivateVar(kOverlayDir) stringByAppendingString:@"/"];
    NSMutableOrderedSet<NSString *> *targets = [NSMutableOrderedSet orderedSet];
    for (NSString *lp in @[links[2], links[3]]) {
        NSString *absT = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(lp));
        if (!absT.length || ![absT hasPrefix:ovPrefix] || ![absT hasSuffix:@".plist"]) continue;
        struct stat stT;
        if (SA_Lstat(absT, &stT) && S_ISREG(stT.st_mode)) [targets addObject:absT];
    }
    if (targets.count == 0) {
        NSString *msg = [NSString stringWithFormat:@"未读到卡 %@ 位于 Overlay 目录且为普通文件的原生配置，请确认该卡已插好并启用。", s];
        [self recordLastOperationSummary:@"港澳漫游 5G SA" slot:s carrierType:@"hkroam" ok:NO detail:msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }

    NSString *npRel = nil;
    NSString *npVer = nil;
    if (!SA_ResolveNonPublicPri(targets.firstObject, &npRel, &npVer)) {
        NSString *msg = @"当前系统未找到或无法读取 NonPublicNetwork.bundle 的高通 .der.pri（可能是苹果自研基带机型或系统限制），已安全中止。";
        [self log:@"❌ %@", msg];
        [self recordLastOperationSummary:@"港澳漫游 5G SA" slot:s carrierType:@"hkroam" ok:NO detail:msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }
    [self log:@"  已解析系统漫游 PRI：%@ (ver=%@)", npRel.lastPathComponent, npVer];

    [self reportProgress:1 total:4 title:@"② 自动备份当前配置"];
    NSString *root = [self backupsRootDir];
    NSString *baseDir = [root stringByAppendingPathComponent:@"original_baseline"];
    if (![NSFileManager.defaultManager fileExistsAtPath:[baseDir stringByAppendingPathComponent:@"manifest.json"]]) {
        if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                                   links:[self allKnownBackupLinks]
                                overlays:[self allKnownBackupOverlays]
                              extraFiles:[self allKnownBackupExtraFiles]
                               backupDir:baseDir]) {
            if (error) *error = SA_MakeErrorCode(1002, @"原始基线备份保存失败，已安全中止（未改动手机）。");
            return NO;
        }
    }
    NSString *ts = [NSString stringWithFormat:@"%f", [NSDate date].timeIntervalSince1970];
    NSString *snapDir = [root stringByAppendingPathComponent:[@"install_" stringByAppendingString:ts]];
    NSMutableSet *allLinks = [NSMutableSet setWithArray:[self linkPathsForSlot:@"1"]];
    [allLinks addObjectsFromArray:[self linkPathsForSlot:@"2"]];
    NSArray *dirsSnap = @[kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir];
    if (![self recordSnapshotForDirs:dirsSnap links:allLinks.allObjects overlays:targets.array extraFiles:@[] metadata:@{@"slot": s, @"carrier_type": @"hkroam", @"install_mode": @"nonpublic_roaming"} backupDir:snapDir]) {
        if (error) *error = SA_MakeErrorCode(1002, @"写入前快照保存失败，已安全中止（未改动手机）。");
        return NO;
    }
    [self writeCreatedFiles:@[] dirs:@[] toSnapshotDir:snapDir mergeWithBaseline:YES];

    [self reportProgress:2 total:4 title:@"③ 原地注入漫游 SA 与 SA on Wi-Fi"];
    NSString *posixErr = nil;
    SA_PrepareDirWritable(kCBRoot, nil, &posixErr);
    BOOL ok = SA_PrepareDirWritable(kOverlayDir, nil, &posixErr);
    NSString *failReason = ok ? nil : (posixErr ?: @"Overlay 目录解锁失败");
    NSString *iconVal = SA_Preferred5GIndicator();
    NSDictionary *fields = @{
        @"Show5GSwitch": @YES,
        @"Show5GStandaloneSwitch": @YES,
        @"Enable5GStandaloneByDefault": @YES,
        @"AllowSAOnWiFiAssociation": @YES,
        @"SupportsVoNR": @YES,
        @"ShowVoNRSwitch": @YES,
        @"DataIndicatorOverrideForNRMmwave": iconVal,
        @"DerPriFileName": npRel,
        @"DerPriFileVersion": npVer
    };

    for (NSString *tp in targets) {
        if (!ok) break;
        NSUInteger origCnt = 0;
        NSError *pe = nil;
        if (![self patchOverlayFileInPlace:tp fields:fields expectedOrigCount:&origCnt error:&pe]) {
            ok = NO;
            failReason = pe.localizedDescription ?: [NSString stringWithFormat:@"原地补写 %@ 失败", SA_RedactLogPath(tp.lastPathComponent)];
            break;
        }
        chmod(tp.fileSystemRepresentation, 0644);
        chown(tp.fileSystemRepresentation, 501, 501);
        [self log:@"  ✅ 已原地增强漫游 SA：%@（保留原卡 IMS/APN，键数 %lu）", SA_RedactLogPath(tp.lastPathComponent), (unsigned long)origCnt];
    }

    BOOL rbOK = YES;
    NSString *rbMsg = nil;
    if (ok) {
        [self reportProgress:3 total:4 title:@"④ 锁定配置目录防回写"];
        for (NSString *d in @[kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir]) {
            if (!SA_ExistsDir(d)) continue;
            NSString *lw = nil;
            SA_ApplyDirMode(d, 0555, YES, &lw);
            struct stat stD;
            if (SA_Lstat(d, &stD)) {
                [self log:@"  锁定目录 %@：mode=%04o, uchg=%@%@", d.lastPathComponent, stD.st_mode & 07777, (stD.st_flags & UF_IMMUT) ? @"有" : @"无", lw.length ? [NSString stringWithFormat:@"（%@）", lw] : @""];
            }
        }
    } else {
        NSError *rbErr = nil;
        rbOK = [self restoreFromSnapshotDirUnlocked:snapDir error:&rbErr];
        if (!rbOK) {
            rbMsg = rbErr.localizedDescription ?: @"回滚未完成";
            [self log:@"⚠️ 港澳漫游 SA 失败后自动回滚异常：%@", rbMsg];
        }
    }

    NSDictionary *sm = SA_ReadManifestJSON([snapDir stringByAppendingPathComponent:@"manifest.json"]);
    NSDictionary *rootRec = sm[@"dirs"][kCBRoot];
    if ([rootRec[@"existed"] boolValue]) {
        wq_grant(kCBRoot);
        chflags(kCBRoot.fileSystemRepresentation, 0);
        chmod(kCBRoot.fileSystemRepresentation, (mode_t)[rootRec[@"mode"] unsignedIntValue]);
        chflags(kCBRoot.fileSystemRepresentation, (unsigned int)[rootRec[@"flags"] unsignedIntValue]);
    }

    if (ok) {
        [snapDir writeToFile:[root stringByAppendingPathComponent:@"last_install_snapshot.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
        [self reportProgress:4 total:4 title:@"完成！请手动关机再开机"];
        [self recordLastOperationSummary:@"港澳漫游 5G SA" slot:s carrierType:@"hkroam" ok:YES detail:[NSString stringWithFormat:@"更新 %lu 个 Overlay（NonPublic PRI %@ + SA on Wi-Fi）", (unsigned long)targets.count, npVer]];
        [self log:@"🎉 卡 %@ 港澳漫游 5G SA 增强完成！请【手动关机等屏幕全黑约 10 秒再开机】。", s];
        return YES;
    }

    NSString *fullFail = rbOK
        ? [NSString stringWithFormat:@"%@（已自动回滚原状）", failReason ?: @"写入失败"]
        : [NSString stringWithFormat:@"%@（自动回滚异常：%@，请手动恢复）", failReason ?: @"写入失败", rbMsg ?: @"未知错误"];
    [self recordLastOperationSummary:@"港澳漫游 5G SA" slot:s carrierType:@"hkroam" ok:NO detail:fullFail];
    if (error) *error = SA_MakeError(fullFail);
    return NO;
}

- (BOOL)installLegacyOverlayOnlyForSlot:(NSString *)slot carrierType:(NSString *)type compat:(NSDictionary *)compat error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个写入或恢复操作正在进行中，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;
    NSString *s = [self normalizeSlot:slot];
    NSDictionary *info = [self carrierInfoForSlot:s forcedType:type];
    NSString *cType = info[@"type"];

    [self reportProgress:0 total:4 title:@"① 收集本卡现有 Overlay（兼容模式）"];
    [self log:@"══ 开始老高通兼容模式：卡 %@（%@）· %@ ══", s, info[@"title"], compat[@"machine"] ?: @""];
    [self log:@"  策略：保留原生 PRI 与软链不动，不写入 X80 6.2.162 PRI 文件，仅原地补写 SA / VoNR / NRCA 开关。"];

    if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"] containsObject:cType]) {
        NSString *msg = @"未能确定当前运营商类型，请先在卡片右上角「更改」指定运营商。";
        [self log:@"❌ 兼容模式中止：%@", msg];
        [self recordLastOperationSummary:@"兼容模式开启" slot:s carrierType:cType ok:NO detail:msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }
    if (![self ensureBaseGrants]) {
        NSString *msg = @"系统目录读写权限未就绪，未改动任何文件。";
        [self log:@"❌ 兼容模式中止：%@", msg];
        [self recordLastOperationSummary:@"兼容模式开启" slot:s carrierType:cType ok:NO detail:msg];
        if (error) *error = SA_MakeErrorCode(1001, msg);
        return NO;
    }

    NSArray *myLinks = [[self linkPathsForSlot:s] subarrayWithRange:NSMakeRange(0, 4)];
    NSString *otherS = [s isEqualToString:@"1"] ? @"2" : @"1";
    NSArray *mccList = info[@"mccmncList"] ?: [self mccmncListForCarrierType:cType];

    // 仅保护异网副卡引用；双卡同运营商允许同步更新共享 Overlay
    BOOL otherSameCarrier = [[self carrierTypeForSlotAuto:otherS] isEqualToString:cType];
    NSMutableSet *otherRefs = [NSMutableSet set];
    for (NSString *lp in [self linkPathsForSlot:otherS]) {
        NSString *absT = SA_ResolvedLinkAbsPath(lp);
        if (!absT.length) continue;
        NSString *bn = absT.lastPathComponent;
        BOOL matchesMyMCC = NO;
        if ([bn hasPrefix:@"device+carrier+"] && [bn hasSuffix:@".plist"]) {
            for (NSString *mc in mccList) {
                if (SA_OverlayNameMatchesMCC(bn, mc)) { matchesMyMCC = YES; otherSameCarrier = YES; break; }
            }
        }
        if (!(otherSameCarrier && matchesMyMCC)) [otherRefs addObject:SA_NormalizePrivateVar(absT)];
    }

    wq_grant(kOverlayDir);
    NSString *ovPrefix = [SA_NormalizePrivateVar(kOverlayDir) stringByAppendingString:@"/"];
    NSMutableOrderedSet<NSString *> *targets = [NSMutableOrderedSet orderedSet];
    for (NSString *lp in @[myLinks[2], myLinks[3]]) {
        NSString *absT = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(lp));
        struct stat st;
        if (absT.length && [absT hasPrefix:ovPrefix] && [absT hasSuffix:@".plist"] && ![otherRefs containsObject:absT] && SA_Lstat(absT, &st) && S_ISREG(st.st_mode)) {
            [targets addObject:absT];
        }
    }
    for (NSString *p in [self existingOverlayPathsForMCCMNCList:mccList]) {
        NSString *np = SA_NormalizePrivateVar(p);
        struct stat st;
        if (![otherRefs containsObject:np] && SA_Lstat(np, &st) && S_ISREG(st.st_mode)) [targets addObject:np];
    }

    if (targets.count == 0) {
        NSString *msg = [NSString stringWithFormat:@"未检测到卡 %@（%@）现有的 Overlay 文件。兼容模式不会改动软链或新建 PRI 目录，已安全中止（未做任何改动）。", s, info[@"title"]];
        [self log:@"❌ %@", msg];
        [self recordLastOperationSummary:@"兼容模式开启" slot:s carrierType:cType ok:NO detail:msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }

    [self reportProgress:1 total:4 title:@"② 保存写入前完整快照"];
    NSString *root = [self backupsRootDir];
    NSString *baseDir = [root stringByAppendingPathComponent:@"original_baseline"];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm fileExistsAtPath:[baseDir stringByAppendingPathComponent:@"manifest.json"]]) {
        if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                                   links:[self allKnownBackupLinks]
                                overlays:[self allKnownBackupOverlays]
                              extraFiles:[self allKnownBackupExtraFiles]
                               backupDir:baseDir]) {
            if (error) *error = SA_MakeErrorCode(1002, @"原始基线备份保存失败，已安全中止（未改动手机）。");
            return NO;
        }
    }
    NSString *ts = [NSString stringWithFormat:@"%f", [NSDate date].timeIntervalSince1970];
    NSString *snapDir = [root stringByAppendingPathComponent:[@"install_" stringByAppendingString:ts]];
    NSDictionary *snapMeta = @{@"slot": s, @"carrier_type": cType, @"install_mode": @"legacy_overlay_only"};
    NSMutableSet *allLinks = [NSMutableSet setWithArray:[self linkPathsForSlot:@"1"]];
    [allLinks addObjectsFromArray:[self linkPathsForSlot:@"2"]];
    NSArray *dirsSnap = @[kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir];
    if (![self recordSnapshotForDirs:dirsSnap links:allLinks.allObjects overlays:targets.array extraFiles:@[] metadata:snapMeta backupDir:snapDir]) {
        if (error) *error = SA_MakeErrorCode(1002, @"写入前快照保存失败，已安全中止（未改动手机）。");
        return NO;
    }
    [self writeCreatedFiles:@[] dirs:@[] toSnapshotDir:snapDir mergeWithBaseline:YES];

    [self reportProgress:2 total:4 title:@"③ 原地开启 5G/VoNR/5GA（保留原生 PRI）"];
    NSString *posixErr = nil;
    SA_PrepareDirWritable(kCBRoot, nil, &posixErr);
    BOOL ok = SA_PrepareDirWritable(kOverlayDir, nil, &posixErr);
    NSString *failReason = ok ? nil : (posixErr ?: @"Overlay 目录解锁失败");
    BOOL plmnManual = [info[@"plmnManual"] boolValue];
    NSString *useMcc = info[@"mccmnc"] ?: @"";

    for (NSString *tp in targets) {
        if (!ok) break;
        NSMutableDictionary *fields = [@{
            @"Show5GSwitch": @YES,
            @"Enable5GAutoByDefault": @YES,
            @"Show5GStandaloneSwitch": @YES,
            @"Enable5GStandaloneByDefault": @YES,
            @"ShowVoNRSwitch": @YES,
            @"SupportsVoNR": @YES,
            @"DataIndicatorOverrideForNRMmwave": SA_Preferred5GIndicator()
        } mutableCopy];
        if (SA_SAOnWiFiEnabled()) fields[@"AllowSAOnWiFiAssociation"] = @YES;
        if (plmnManual && useMcc.length >= 5) {
            NSDictionary *cur = [NSDictionary dictionaryWithContentsOfFile:tp];
            if ([cur isKindOfClass:[NSDictionary class]]) {
                NSString *mcc3 = [useMcc substringToIndex:3];
                NSString *mnc3 = [NSString stringWithFormat:@"%03ld", (long)[[useMcc substringFromIndex:3] integerValue]];
                NSString *domain = [NSString stringWithFormat:@"ims.mnc%@.mcc%@.3gppnetwork.org", mnc3, mcc3];
                if ([cur[@"SupportedSIMs"] isKindOfClass:[NSArray class]] && ![cur[@"SupportedSIMs"] containsObject:useMcc]) {
                    NSMutableArray *simsArr = [cur[@"SupportedSIMs"] mutableCopy];
                    [simsArr insertObject:useMcc atIndex:0];
                    fields[@"SupportedSIMs"] = simsArr;
                }
                NSMutableDictionary *imsD = [cur[@"IMSConfig"] isKindOfClass:[NSDictionary class]] ? [cur[@"IMSConfig"] mutableCopy] : [NSMutableDictionary dictionary];
                NSMutableDictionary *imsSim = [imsD[@"SIM"] isKindOfClass:[NSDictionary class]] ? [imsD[@"SIM"] mutableCopy] : [NSMutableDictionary dictionary];
                imsSim[@"impuFormat"] = @[@"imsi@carrierDomain"];
                imsSim[@"impiFormat"] = @"imsi@carrierDomain";
                imsSim[@"CarrierDomain"] = domain;
                imsD[@"SIM"] = imsSim;
                fields[@"IMSConfig"] = imsD;
                [self log:@"  兼容模式按手动 PLMN（%@）写入 IMS 归属域：%@", useMcc, domain];
            }
        }
        NSUInteger origCnt = 0;
        NSError *pe = nil;
        if (![self patchOverlayFileInPlace:tp fields:fields expectedOrigCount:&origCnt error:&pe]) {
            ok = NO;
            failReason = pe.localizedDescription ?: [NSString stringWithFormat:@"原地补写 %@ 失败", SA_RedactLogPath(tp.lastPathComponent)];
            break;
        }
        chmod(tp.fileSystemRepresentation, 0644);
        chown(tp.fileSystemRepresentation, 501, 501);
        NSDictionary *chk = [NSDictionary dictionaryWithContentsOfFile:tp];
        [self log:@"  ✅ 原地补写完成：%@（原生 PRI=%@/%@ 原样保留，键数 %lu -> %lu）",
            SA_RedactLogPath(tp.lastPathComponent), chk[@"DerPriFileVersion"] ?: @"(无)",
            [chk[@"DerPriFileName"] isKindOfClass:[NSString class]] ? [(NSString *)chk[@"DerPriFileName"] lastPathComponent] : @"(无)",
            (unsigned long)origCnt, (unsigned long)chk.count];
    }

    if (ok) {
        [self reportProgress:3 total:4 title:@"④ 锁定配置目录防回写"];
        for (NSString *d in @[kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir]) {
            if (!SA_ExistsDir(d)) continue;
            NSString *lw = nil;
            SA_ApplyDirMode(d, 0555, YES, &lw);
            struct stat stD;
            if (SA_Lstat(d, &stD)) {
                [self log:@"  %@：mode=%04o, uchg=%@%@", d.lastPathComponent, stD.st_mode & 07777,
                    (stD.st_flags & UF_IMMUT) ? @"有" : @"无", lw.length ? [NSString stringWithFormat:@"（提示：%@）", lw] : @""];
            }
        }
    }

    if (!ok) {
        [self log:@"❌ 兼容模式失败（%@），正在自动回滚…", failReason ?: @"未知"];
        NSError *rbErr = nil;
        BOOL rbOK = [self restoreFromSnapshotDirUnlocked:snapDir error:&rbErr];
        [self recordLastOperationSummary:@"兼容模式开启" slot:s carrierType:cType ok:NO detail:(failReason ?: @"失败")];
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@（%@）", failReason ?: @"兼容模式未完成", rbOK ? @"已自动恢复原状" : @"请手动点恢复配置"]);
        return NO;
    }

    NSDictionary *sm = SA_ReadManifestJSON([snapDir stringByAppendingPathComponent:@"manifest.json"]);
    NSDictionary *rootRec = sm[@"dirs"][kCBRoot];
    if ([rootRec[@"existed"] boolValue]) {
        wq_grant(kCBRoot);
        chflags(kCBRoot.fileSystemRepresentation, 0);
        chmod(kCBRoot.fileSystemRepresentation, (mode_t)[rootRec[@"mode"] unsignedIntValue]);
        chflags(kCBRoot.fileSystemRepresentation, (unsigned int)[rootRec[@"flags"] unsignedIntValue]);
    }
    [snapDir writeToFile:[root stringByAppendingPathComponent:@"last_install_snapshot.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [NSUserDefaults.standardUserDefaults setObject:@"compat" forKey:[NSString stringWithFormat:@"last_mode_%@", s]];

    [self reportProgress:4 total:4 title:@"✅ 兼容模式完成，请手动关机再开机"];
    [self log:@"🎉 卡 %@（%@）兼容模式写入完成（更新 %lu 个 Overlay，原生 PRI 与软链未改动）。请【手动关机等屏幕全黑约 10 秒再开机】生效。", s, info[@"title"], (unsigned long)targets.count];
    [self recordLastOperationSummary:@"兼容模式开启" slot:s carrierType:cType ok:YES detail:[NSString stringWithFormat:@"更新 %lu 个 Overlay（保留原生 PRI），需手动关机重启", (unsigned long)targets.count]];
    return YES;
}

- (BOOL)installForSlot:(NSString *)slot carrierType:(NSString *)type error:(NSError **)error {
    return [self installForSlot:slot carrierType:type modeOverride:@"auto" error:error];
}

- (BOOL)installForSlot:(NSString *)slot carrierType:(NSString *)type forceFullMode:(BOOL)forceFull error:(NSError **)error {
    return [self installForSlot:slot carrierType:type modeOverride:(forceFull ? @"full" : @"auto") error:error];
}

- (BOOL)installForSlot:(NSString *)slot carrierType:(NSString *)type modeOverride:(NSString *)modeOverride error:(NSError **)error {
    NSDictionary *compat = [self deviceCompatibilityWithGrant:YES];
    NSString *mode = compat[@"mode"] ?: @"blocked";
    NSString *risk = compat[@"riskLevel"] ?: @"high_risk";
    NSString *ov = (modeOverride.length > 0) ? modeOverride.lowercaseString : @"auto";
    BOOL explicitCompat = [ov isEqualToString:@"compat"];
    BOOL explicitFull = [ov isEqualToString:@"full"];

    NSString *normSlot = [self normalizeSlot:slot];
    NSString *preType = [[self carrierInfoForSlot:normSlot forcedType:type] objectForKey:@"type"];
    if (!explicitCompat && !explicitFull) {
        if (![compat[@"compatible"] boolValue]) {
            NSString *msg = compat[@"reason"] ?: @"当前机型与本工具不匹配，已拦截写入。";
            [self log:@"❌ 机型校验拦截：%@", msg];
            [self recordLastOperationSummary:@"开启 5G/5GA" slot:normSlot carrierType:type ok:NO detail:msg];
            if (error) *error = SA_MakeErrorCode(1010, msg);
            return NO;
        }
        if ([mode isEqualToString:@"legacy_overlay_only"]) {
            explicitCompat = YES;
        } else {
            explicitFull = YES;
        }
    }

    if ([preType isEqualToString:@"hkroam"]) {
        if ([risk isEqualToString:@"high_risk"]) {
            [self log:@"⚠️ 用户已确认在高危/未核验机型（%@）上尝试港澳漫游 5G SA。", compat[@"machine"] ?: @""];
        }
        return [self installRoamingSAForSlot:normSlot error:error];
    }
    if (explicitCompat) {
        if ([risk isEqualToString:@"high_risk"]) {
            [self log:@"⚠️ 用户已在高危/未核验机型（%@）上选择「兼容模式」：保留原生 PRI 与软链，仅开启 Overlay 开关。", compat[@"machine"] ?: @""];
        }
        return [self installLegacyOverlayOnlyForSlot:normSlot carrierType:type compat:compat error:error];
    }
    if ([risk isEqualToString:@"high_risk"]) {
        [self log:@"⚠️ 用户已二次确认在高危/非 X80 机型（%@）上强行开启「正常模式」：将写入官方 Overlay 与 PRI，写入前自动备份；若异常请立即点「恢复配置」。", compat[@"machine"] ?: @""];
    } else if ([risk isEqualToString:@"caution"]) {
        [self log:@"⚠️ 用户已自选在 %@ 上开启「正常模式（全量）」：将写入官方 Overlay 与 PRI，写入前自动备份；若异常请点「恢复配置」。", compat[@"machine"] ?: @""];
    }
    if (![preType isEqualToString:@"cbn"] && [@[@"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:preType]) {
        return [self installOtherCarrierForSlot:normSlot carrierType:preType error:error];
    }
    NSLock *opLockRef = _opLock;
    [opLockRef lock];
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;
    NSString *s = [self normalizeSlot:slot];

    NSDictionary *info = [self carrierInfoForSlot:s forcedType:type];
    NSString *cType = info[@"type"];
    BOOL isCBN = [cType isEqualToString:@"cbn"];
    NSArray *mccList = info[@"mccmncList"] ?: @[];

    [self reportProgress:0 total:5 title:@"① 检查当前配置与软链状态"];
    [self log:@"══ 开始安装 5G/5GA 配置（目标：卡 %@ · %@ %@） ══", s, info[@"title"], info[@"mccmnc"]];

    if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"hkroam", @"telecom"] containsObject:cType]) {
        NSString *msg = @"未能确定当前运营商类型，请点卡片右上角「更改」指定运营商后再试。";
        [self log:@"❌ 安装中止：%@", msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }

    // 确保基础授权已生效（失败先打清楚日志）
    if (![self ensureBaseGrants]) {
        NSString *msg = @"系统目录读写权限未就绪，未改动任何文件。请保持 App 在前台亮屏后重试。";
        [self log:@"❌ 安装中止：%@", msg];
        if (error) *error = SA_MakeErrorCode(1001, msg);
        return NO;
    }

    // 读取本卡 4 条软链当前真实指向并打印（便于诊断，绝不盲改）
    NSString *cBundleLink = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Carrier%@Bundle.bundle", s]];
    NSString *oBundleLink = [kBundleLinksDir stringByAppendingPathComponent:[NSString stringWithFormat:@"Operator%@Bundle.bundle", s]];
    NSString *cPlistLink  = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.carrier_%@.plist", s]];
    NSString *oPlistLink  = [kPrefsLinkDir stringByAppendingPathComponent:[NSString stringWithFormat:@"com.apple.operator_%@.plist", s]];

    NSString *t_cb = SA_ReadLink(cBundleLink);
    NSString *t_ob = SA_ReadLink(oBundleLink);
    NSString *t_cp = SA_ReadLink(cPlistLink);
    NSString *t_op = SA_ReadLink(oPlistLink);
    [self log:@"当前卡 %@ 软链现状：", s];
    [self log:@"  CarrierBundle.bundle -> %@", t_cb ? SA_RedactLogPath(t_cb) : @"(未建立)"];
    [self log:@"  OperatorBundle.bundle -> %@", t_ob ? SA_RedactLogPath(t_ob) : @"(未建立)"];
    [self log:@"  carrier.plist        -> %@", t_cp ? SA_RedactLogPath(t_cp) : @"(未建立)"];
    [self log:@"  operator.plist       -> %@", t_op ? SA_RedactLogPath(t_op) : @"(未建立)"];

    NSMutableArray<NSString *> *createdFiles = [NSMutableArray array];
    NSMutableArray<NSString *> *createdDirs = [NSMutableArray array];

    // 收集本运营商已存在的 Overlay 普通文件（73.0、74.0.2 等全部覆盖，符合真机验证方案）
    NSMutableSet *targetSet = [NSMutableSet set];
    NSString *res_cp = SA_ResolvedLinkAbsPath(cPlistLink);
    NSString *res_op = SA_ResolvedLinkAbsPath(oPlistLink);
    struct stat stTmp;
    for (NSString *rp in @[res_cp ?: @"", res_op ?: @""]) {
        if (!rp.length) continue;
        if ([rp hasPrefix:[kOverlayDir stringByAppendingString:@"/"]] && [rp hasSuffix:@".plist"]) {
            if (SA_Lstat(rp, &stTmp) && S_ISREG(stTmp.st_mode)) [targetSet addObject:rp];
        }
    }
    NSArray *ovFiles = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
    for (NSString *f in ovFiles) {
        if (![f hasPrefix:@"device+carrier+"] || ![f hasSuffix:@".plist"]) continue;
        BOOL matchMCC = NO;
        for (NSString *mc in mccList) {
            if (SA_OverlayNameMatchesMCC(f, mc)) { matchMCC = YES; break; }
        }
        if (matchMCC) {
            NSString *fp = [kOverlayDir stringByAppendingPathComponent:f];
            if (SA_Lstat(fp, &stTmp) && S_ISREG(stTmp.st_mode)) [targetSet addObject:fp];
        }
    }

    // 已搭好软链架子判断（任一核心软链已建立即认为有现成架子，绝不重写其指向）
    BOOL hasExistingLinkScaffold = (t_cb.length > 0 || t_ob.length > 0 || t_cp.length > 0 || t_op.length > 0);

    if (hasExistingLinkScaffold) {
        [self log:@"检测到本卡已有卡贴/系统软链架子 → 保留全部现有软链指向，不删除、不重写（避免触发 DomainSymlink 校验回退）。"];
    }

    // 非广电保守保护：若既没有本运营商 Overlay、软链也没指向 Overlay，不强行改软链指向系统包，避免跨结构改动风险
    if (!isCBN && targetSet.count == 0) {
        NSString *msg = [NSString stringWithFormat:@"卡 %@（%@）当前直接由系统官方运营商包提供配置，尚未建立 Overlay 配置文件。为避免强行改动卡贴软链造成无服务，本次未对手机做任何改动。\n\n如需开启广电 5GA，请在广电卡槽右上角「更改」中确认「中国广电」，再点「开启 5G/5GA」。", s, info[@"title"]];
        [self log:@"❌ 安装中止（安全保护，未改动手机文件）：%@", msg];
        if (error) *error = SA_MakeError(msg);
        return NO;
    }

    // 准备备份（与原有安全网完全一致：原始基线 + 本次快照）
    [self reportProgress:1 total:5 title:@"② 自动备份当前配置"];
    NSString *root = [self backupsRootDir];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *baseDir = [root stringByAppendingPathComponent:@"original_baseline"];
    BOOL firstTime = ![fm fileExistsAtPath:[baseDir stringByAppendingPathComponent:@"manifest.json"]];

    NSArray *extraFilesToBackup = isCBN ? [[self bundledAssetsSpec] valueForKey:@"dst"] : @[];
    NSMutableArray *allOverlayBackups = [NSMutableArray arrayWithArray:targetSet.allObjects];
    for (NSString *p in [self existingOverlayPathsForMCCMNCList:mccList]) {
        if (![allOverlayBackups containsObject:p]) [allOverlayBackups addObject:p];
    }
    NSMutableSet *allLinkSet = [NSMutableSet setWithArray:[self linkPathsForSlot:@"1"]];
    [allLinkSet addObjectsFromArray:[self linkPathsForSlot:@"2"]];
    NSMutableArray *dirsToSnap = [NSMutableArray arrayWithArray:@[kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir]];
    if (isCBN) [dirsToSnap addObjectsFromArray:@[kCarrierLabDir, kSigDir, kQPEBundleDir]];

    if (firstTime) {
        [self log:@"首次安装：正在保存全量原始基线备份到 App 沙盒…"];
        if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                                   links:[self allKnownBackupLinks]
                                overlays:[self allKnownBackupOverlays]
                              extraFiles:[self allKnownBackupExtraFiles]
                                backupDir:baseDir]) {
            NSString *msg = @"原始基线备份未能写入 App 沙盒，已中止，手机系统文件未做任何改动。";
            [self log:@"❌ 安装中止：%@", msg];
            if (error) *error = SA_MakeErrorCode(1002, msg);
            return NO;
        }
        [self log:@"✅ 原始基线备份已保存（可随时点「恢复原配置」回滚）。"];
    }
    NSString *ts = [NSString stringWithFormat:@"%f", [NSDate date].timeIntervalSince1970];
    NSString *snapDir = [root stringByAppendingPathComponent:[@"install_" stringByAppendingString:ts]];
    NSDictionary *snapMeta = @{@"slot": s, @"carrier_type": cType};
    if (![self recordSnapshotForDirs:dirsToSnap links:allLinkSet.allObjects overlays:allOverlayBackups extraFiles:extraFilesToBackup metadata:snapMeta backupDir:snapDir]) {
        NSString *msg = @"本次写入前快照保存失败，已安全中止，手机系统文件未改动。";
        [self log:@"❌ 安装中止：%@", msg];
        if (error) *error = SA_MakeErrorCode(1002, msg);
        return NO;
    }
    [self log:@"✅ 本次写入前快照已保存。"];

    [self reportProgress:2 total:5 title:@"③ 写入官方参数与配置"];
    NSString *posixErr = nil;

    BOOL writeOK = YES;
    NSError *writeErr = nil;

    if (isCBN) {
        // A. 广电专属：写入 4 个官方 6.2.162 PRI 与签名素材（已在位且 SHA256 一致则自动跳过）
        [self log:@"正在核对广电官方 6.2.162 PRI 与签名文件（共 4 项）…"];
        if (!SA_PrepareDirWritable(kCarrierLabDir, createdDirs, &posixErr)) {
            writeOK = NO;
            writeErr = SA_MakeError(posixErr ?: @"CarrierLab 目录准备失败");
        } else if (!SA_PrepareDirWritable(kSigDir, createdDirs, &posixErr)) {
            writeOK = NO;
            writeErr = SA_MakeError(posixErr ?: @"signatures 目录准备失败");
        }

        if (writeOK) {
            for (NSDictionary *spec in [self bundledAssetsSpec]) {
                NSString *assetErr = nil;
                NSData *srcData = SA_LoadAndVerifyBundledAsset(spec[@"src"], spec[@"sha"], &assetErr);
                if (!srcData) {
                    writeOK = NO;
                    writeErr = SA_MakeError(assetErr ?: [NSString stringWithFormat:@"App 内置官方素材校验失败（%@）", spec[@"src"]]);
                    break;
                }
                NSString *dst = spec[@"dst"];
                struct stat stF;
                BOOL dstExistedBefore = (SA_Lstat(dst, &stF) && S_ISREG(stF.st_mode));
                if (dstExistedBefore) {
                    NSData *cur = [NSData dataWithContentsOfFile:dst];
                    if (cur && [SA_SHA256Hex(cur) isEqualToString:spec[@"sha"]]) {
                        [self log:@"  素材已在位且哈希一致，跳过：%@", dst.lastPathComponent];
                        continue;
                    }
                    if (stF.st_flags & UF_IMMUT) chflags(dst.fileSystemRepresentation, stF.st_flags & ~UF_IMMUT);
                }
                if (!SA_WriteInPlace(dst, srcData, &posixErr)) {
                    writeOK = NO;
                    writeErr = SA_MakeError([NSString stringWithFormat:@"官方素材写入失败 %@（%@）", dst.lastPathComponent, posixErr ?: @""]);
                    break;
                }
                chmod(dst.fileSystemRepresentation, 0644);
                if (!dstExistedBefore && ![createdFiles containsObject:dst]) [createdFiles addObject:dst];
                [self log:@"  ✅ 素材写入成功：%@", dst.lastPathComponent];
            }
        }

        // B. 确定 Overlay 目标：优先修改现有所有本运营商 Overlay（73.0 + 74.0.2 等）；纯裸机没有时才生成一个 73.0
        NSMutableArray *targets = [NSMutableArray arrayWithArray:targetSet.allObjects];
        if (writeOK && targets.count == 0) {
            NSString *newName = [NSString stringWithFormat:@"device+carrier+%@+%@+73.0.plist", info[@"mccmnc"] ?: @"46015", [self detectHardwareCode]];
            NSString *newPath = [kOverlayDir stringByAppendingPathComponent:newName];
            [self log:@"Overlay 下暂无本运营商配置，使用内置官方广电 73.0 底稿新建：%@", newName];
            if (!SA_PrepareDirWritable(kOverlayDir, createdDirs, &posixErr)) {
                writeOK = NO;
                writeErr = SA_MakeError([NSString stringWithFormat:@"Overlay 目录解锁失败（%@）", posixErr ?: @""]);
            } else {
                NSDictionary *baseDict = [self planOverlayTargetsForCarrierInfo:info][@"dict"];
                if (![baseDict isKindOfClass:[NSDictionary class]] || baseDict.count < 5) baseDict = [self fallbackCBNDictionary];
                NSMutableDictionary *md = [baseDict mutableCopy];
                md[@"DerPriFileVersion"] = kTargetPRIVersion;
                md[@"DerPriFileName"] = kTargetPRIRelPath;
                md[@"Show5GStandaloneSwitch"] = @YES;
                md[@"Enable5GStandaloneByDefault"] = @YES;
                md[@"ShowVoNRSwitch"] = @YES;
                md[@"SupportsVoNR"] = @YES;
                md[@"DataIndicatorOverrideForNRMmwave"] = SA_Preferred5GIndicator();
                if (SA_SAOnWiFiEnabled()) md[@"AllowSAOnWiFiAssociation"] = @YES;
                NSData *xml = [NSPropertyListSerialization dataWithPropertyList:md format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
                if (!xml || !SA_WriteInPlace(newPath, xml, &posixErr)) {
                    writeOK = NO;
                    writeErr = SA_MakeError([NSString stringWithFormat:@"新建 73.0 Overlay 失败（%@）", posixErr ?: @""]);
                } else {
                    chmod(newPath.fileSystemRepresentation, 0644);
                    chown(newPath.fileSystemRepresentation, 501, 501);
                    [createdFiles addObject:newPath];
                    [targets addObject:newPath];
                }
            }
        }

        // C. 广电写入 DerPri 两键 + 显式开启独立 5G 与独立 5G 语音（VoNR）开关，其余原参数保持原值
        if (writeOK) {
            [self log:@"开始覆写广电 Overlay 参数（写入 DerPri 两键并开启独立 5G / VoNR 开关，其余键保持原值）："];
            for (NSString *tp in targets) {
                NSDictionary *curOv = [NSDictionary dictionaryWithContentsOfFile:tp];
                NSMutableDictionary *fieldsCBN = [@{
                    @"DerPriFileVersion": kTargetPRIVersion,
                    @"DerPriFileName": kTargetPRIRelPath,
                    @"Show5GStandaloneSwitch": @YES,
                    @"Enable5GStandaloneByDefault": @YES,
                    @"ShowVoNRSwitch": @YES,
                    @"SupportsVoNR": @YES,
                    @"DataIndicatorOverrideForNRMmwave": SA_Preferred5GIndicator()
                } mutableCopy];
                if (SA_SAOnWiFiEnabled()) fieldsCBN[@"AllowSAOnWiFiAssociation"] = @YES;
                NSUInteger origCnt = 0;
                NSError *eIn = nil;
                if (![self patchOverlayFileInPlace:tp fields:fieldsCBN expectedOrigCount:&origCnt error:&eIn]) {
                    writeOK = NO;
                    writeErr = eIn;
                    break;
                }
                [self log:@"  ✅ 广电参数已写入并校验通过：%@（SA开关=1，SA默认=1，VoNR开关=1）", SA_RedactLogPath(tp.lastPathComponent)];
            }
        }

        // D. 软链处理：已存在的一律不碰；仅对「完全不存在」的软链做最小补齐（全新裸机场景）
        if (writeOK) {
            NSString *sysBundle = [self findUsableSystemBundlePathForInfo:info];
            if (sysBundle) [self log:@"定位到可用系统运营商包：%@", sysBundle];
            else [self log:@"未在系统目录读到独立 CBN_cn.bundle 实体目录（不影响已搭好软链的 Overlay/PRI 生效）。"];

            NSString *mainOvTarget = [targets firstObject];
            for (NSArray *pair in @[@[cBundleLink, sysBundle ?: @""], @[oBundleLink, sysBundle ?: @""], @[cPlistLink, mainOvTarget ?: @""], @[oPlistLink, mainOvTarget ?: @""]]) {
                NSString *lp = pair[0];
                NSString *target = pair[1];
                if (SA_ReadLink(lp).length > 0) continue; // 已有软链：坚决不动！
                struct stat stL;
                if (SA_Lstat(lp, &stL)) continue; // 位置已有实体对象：不碰
                if (target.length == 0) continue; // 无安全目标则不盲建
                NSString *parentDir = [lp stringByDeletingLastPathComponent];
                if (SA_PrepareDirWritable(parentDir, createdDirs, &posixErr)) {
                    if (SA_EnsureSymlink(lp, target, &posixErr)) {
                        if (![createdFiles containsObject:lp]) [createdFiles addObject:lp];
                        [self log:@"  补齐缺失软链：%@ -> %@", lp.lastPathComponent, target.lastPathComponent];
                    } else {
                        [self log:@"  提示：补齐软链 %@ 未成功（%@），已保留其余配置", lp.lastPathComponent, posixErr ?: @""];
                    }
                }
            }
        }
    } else {
        // 非广电：仅对已有 Overlay 开启 5G SA / VoNR 开关，PRI 保持原生，不改软链
        [self log:@"非广电方案：仅在本卡已有的官方 Overlay 上开启「独立 5G（SA）」与「VoNR」开关，沿用系统原生 PRI，不改动软链。"];
        NSDictionary *fields = @{@"Show5GStandaloneSwitch": @YES, @"ShowVoNRSwitch": @YES};
        for (NSString *tp in targetSet) {
            NSUInteger origCnt = 0;
            NSError *eIn = nil;
            if (![self patchOverlayFileInPlace:tp fields:fields expectedOrigCount:&origCnt error:&eIn]) {
                writeOK = NO;
                writeErr = eIn;
                break;
            }
            [self log:@"  ✅ 已开启开关并校验通过：%@（保留其余全部原参数）", SA_RedactLogPath(tp.lastPathComponent)];
        }
    }

    if (writeOK) {
        [self reportProgress:4 total:5 title:@"⑤ 保持目录防回写锁"];
        NSArray<NSString *> *lockDirsCBN = SA_ManagedLockDirs();
        [self log:@"正在确认 %lu 个工作目录的 0555 + uchg 防回写锁状态…", (unsigned long)lockDirsCBN.count];
        for (NSString *d in lockDirsCBN) {
            NSString *lockWarn = nil;
            SA_ApplyDirMode(d, 0555, YES, &lockWarn);
            struct stat stD;
            if (SA_Lstat(d, &stD)) {
                [self log:@"  %@：mode=%04o, uchg=%@%@", d.lastPathComponent, stD.st_mode & 07777,
                    (stD.st_flags & UF_IMMUT) ? @"有" : @"无",
                    lockWarn.length ? [NSString stringWithFormat:@"（提示：%@）", lockWarn] : @""];
            }
        }
    }

    if (!writeOK) {
        [self log:@"❌ 安装中止：%@，正在自动回滚本次已改动项到写入前快照…", writeErr.localizedDescription ?: @"未知错误"];
        for (NSString *d in @[kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kOverlayDir, kCBRoot, kCarrierLabDir, kSigDir]) {
            SA_PrepareDirWritable(d, nil, nil);
        }
        NSError *rbErrCBN = nil;
        BOOL rbOKCBN = [self restoreFromSnapshotDirUnlocked:snapDir error:&rbErrCBN];
        [self log:@"%@", rbOKCBN ? @"✅ 已自动回滚到本次写入前状态（原软链、原 Overlay 字节与目录权限均已恢复）。" : [NSString stringWithFormat:@"⚠️ 自动回滚提示：%@（请点「恢复原配置」重试）", rbErrCBN.localizedDescription ?: @""]];
        [self recordLastOperationSummary:@"开启 5G/5GA" slot:s carrierType:cType ok:NO detail:(writeErr.localizedDescription ?: @"写入未完成")];
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@（%@）", writeErr.localizedDescription ?: @"配置写入未完成", rbOKCBN ? @"已自动恢复原状" : @"请点「恢复原配置」手动回滚"]);
        return NO;
    }

    // 保存新建清单并与 original_baseline 合并（供「恢复原配置」精确回滚）
    self.runtimeCreatedFiles = [NSMutableArray arrayWithArray:createdFiles];
    self.runtimeCreatedDirs = [NSMutableArray arrayWithArray:createdDirs];
    [self saveCreatedListToBackupDir:snapDir];
    NSString *oldCreatedPath = [baseDir stringByAppendingPathComponent:@"created.json"];
    NSDictionary *old = nil;
    NSData *ocData = [NSData dataWithContentsOfFile:oldCreatedPath];
    if (ocData) old = [NSJSONSerialization JSONObjectWithData:ocData options:0 error:nil];
    NSMutableSet *fset = [NSMutableSet setWithArray:createdFiles];
    NSMutableSet *dset = [NSMutableSet setWithArray:createdDirs];
    if ([old[@"files"] isKindOfClass:[NSArray class]]) [fset addObjectsFromArray:old[@"files"]];
    if ([old[@"dirs"] isKindOfClass:[NSArray class]]) [dset addObjectsFromArray:old[@"dirs"]];
    NSDictionary *merged = @{@"files": fset.allObjects, @"dirs": dset.allObjects};
    NSData *j = [NSJSONSerialization dataWithJSONObject:merged options:0 error:nil];
    [j writeToFile:oldCreatedPath atomically:YES];

    [snapDir writeToFile:[root stringByAppendingPathComponent:@"last_install_snapshot.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [NSUserDefaults.standardUserDefaults setObject:@"full" forKey:[NSString stringWithFormat:@"last_mode_%@", s]];
    [self reportProgress:5 total:5 title:@"✅ 写入完成，请手动关机再开机"];
    [self log:@"🎉 %@（卡 %@）配置写入完成！软链指向已保留，请【手动关机再开机】使基带重新加载 6.2.162 PRI。", info[@"title"], s];
    [self recordLastOperationSummary:@"开启 5G/5GA" slot:s carrierType:cType ok:YES detail:@"写入完成，需手动关机等 10 秒再开机"];
    return YES;
}
// 将指定运行期新建清单写入快照目录（可选合并到 original_baseline），供失败回滚或日后「恢复原配置」使用
- (void)writeCreatedFiles:(NSArray *)cf dirs:(NSArray *)cd toSnapshotDir:(NSString *)dir mergeWithBaseline:(BOOL)merge {
    NSFileManager *fm = NSFileManager.defaultManager;
    [fm createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    NSDictionary *payload = @{@"files": cf ?: @[], @"dirs": cd ?: @[]};
    NSData *j = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    [j writeToFile:[dir stringByAppendingPathComponent:@"created.json"] atomically:YES];

    if (merge) {
        NSString *baseDir = [[self backupsRootDir] stringByAppendingPathComponent:@"original_baseline"];
        if ([fm fileExistsAtPath:[baseDir stringByAppendingPathComponent:@"manifest.json"]]) {
            NSString *bp = [baseDir stringByAppendingPathComponent:@"created.json"];
            NSDictionary *old = nil;
            NSData *oc = [NSData dataWithContentsOfFile:bp];
            if (oc) old = [NSJSONSerialization JSONObjectWithData:oc options:0 error:nil];
            NSMutableSet *fs = [NSMutableSet setWithArray:cf ?: @[]];
            NSMutableSet *ds = [NSMutableSet setWithArray:cd ?: @[]];
            if ([old[@"files"] isKindOfClass:[NSArray class]]) [fs addObjectsFromArray:old[@"files"]];
            if ([old[@"dirs"] isKindOfClass:[NSArray class]]) [ds addObjectsFromArray:old[@"dirs"]];
            NSData *mj = [NSJSONSerialization dataWithJSONObject:@{@"files": fs.allObjects, @"dirs": ds.allObjects} options:0 error:nil];
            [mj writeToFile:bp atomically:YES];
        }
    }
}

// 无锁回滚到指定快照目录（支持原有 manifest.json 字典结构；严格区分新建文件与原本存在的文件）
- (BOOL)restoreFromSnapshotDirUnlocked:(NSString *)baseDir error:(NSError **)error {
    NSString *manifestPath = [baseDir stringByAppendingPathComponent:@"manifest.json"];
    NSData *mData = [NSData dataWithContentsOfFile:manifestPath];
    NSDictionary *m = mData ? [NSJSONSerialization JSONObjectWithData:mData options:0 error:nil] : nil;
    if (![m isKindOfClass:[NSDictionary class]]) {
        if (error) *error = SA_MakeErrorCode(1004, @"备份清单损坏，为安全起见未执行任何恢复操作。");
        return NO;
    }
    NSString *filesDir = [baseDir stringByAppendingPathComponent:@"files"];

    // 1. 写前完整性预校验：只要任一待恢复文件缺失或 SHA-256 不匹配，立即中止（绝不半恢复破坏系统配置）
    NSMutableDictionary *mLinks = [m[@"links"] isKindOfClass:[NSDictionary class]] ? m[@"links"] : @{};
    NSMutableDictionary *mOv = [m[@"overlays"] isKindOfClass:[NSDictionary class]] ? m[@"overlays"] : @{};
    NSMutableDictionary *mExtra = [m[@"extra_files"] isKindOfClass:[NSDictionary class]] ? m[@"extra_files"] : @{};
    for (NSDictionary *dict in @[mLinks, mOv, mExtra]) {
        for (NSString *k in dict) {
            NSDictionary *rec = dict[k];
            if (![rec isKindOfClass:[NSDictionary class]] || ![rec[@"existed"] boolValue]) continue;
            NSString *relFile = rec[@"file"];
            BOOL isSymlinkRec = (dict == mLinks && [rec[@"kind"] isKindOfClass:[NSString class]] && [rec[@"kind"] isEqualToString:@"symlink"]);
            if (![relFile isKindOfClass:[NSString class]] || !relFile.length) {
                if (!isSymlinkRec) {
                    if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份记录缺少文件，已中止恢复：%@", SA_RedactLogPath(k.lastPathComponent)]);
                    return NO;
                }
                continue;
            }
            if ([relFile containsString:@"/"] || [relFile containsString:@"\\"] || [relFile isEqualToString:@".."] || [relFile isEqualToString:@"."]) {
                if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份文件名异常，已中止恢复：%@", relFile]);
                return NO;
            }
            NSData *b = [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:relFile]];
            if (!b) {
                if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份文件缺失，已中止恢复：%@", k.lastPathComponent]);
                return NO;
            }
            NSString *wantSHA = [rec[@"sha256"] isKindOfClass:[NSString class]] ? rec[@"sha256"] : @"";
            if (wantSHA.length && ![SA_SHA256Hex(b) isEqualToString:wantSHA.lowercaseString]) {
                if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份文件 SHA-256 校验失败，已中止恢复：%@", k.lastPathComponent]);
                return NO;
            }
        }
    }

    // 2. 解锁所有相关目录（包含新建的三家运营商独立目录）
    NSMutableSet<NSString *> *allDirsToUnlock = [NSMutableSet setWithArray:@[
        kCBRoot, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kOverlayDir, kQPEDir, kCarrierLabDir, kSigDir, kQPEBundleDir,
        [kCBRoot stringByAppendingPathComponent:@"CMCC5GA.bundle"],
        [kCBRoot stringByAppendingPathComponent:@"CMCC5GA.bundle/signatures"],
        [kCBRoot stringByAppendingPathComponent:@"Unicom5GA.bundle"],
        [kCBRoot stringByAppendingPathComponent:@"Unicom5GA.bundle/signatures"],
        [kCBRoot stringByAppendingPathComponent:@"CUniqHK5GA.bundle"],
        [kCBRoot stringByAppendingPathComponent:@"CUniqHK5GA.bundle/signatures"],
        [kCBRoot stringByAppendingPathComponent:@"SingTel5GA.bundle"],
        [kCBRoot stringByAppendingPathComponent:@"SingTel5GA.bundle/signatures"],
        [kCBRoot stringByAppendingPathComponent:@"Telecom5GA.bundle"],
        [kCBRoot stringByAppendingPathComponent:@"Telecom5GA.bundle/signatures"]
    ]];
    if ([m[@"dirs"] isKindOfClass:[NSDictionary class]]) [allDirsToUnlock addObjectsFromArray:[m[@"dirs"] allKeys] ?: @[]];
    NSMutableArray<NSString *> *writeErrs = [NSMutableArray array];
    for (NSString *d in allDirsToUnlock) {
        if (!SA_ExistsDir(d)) continue;
        NSString *ue = nil;
        if (!SA_PrepareDirWritable(d, nil, &ue) && ue.length) {
            [self log:@"  ⚠️ 目录解锁提示 %@：%@", d.lastPathComponent, ue];
        }
    }

    // 3. 判断某路径在快照里原本是否存在（用于护栏：绝不误删原本存在的文件）
    NSString *cDataPath = [baseDir stringByAppendingPathComponent:@"created.json"];
    NSData *cData = [NSData dataWithContentsOfFile:cDataPath];
    NSDictionary *created = cData ? [NSJSONSerialization JSONObjectWithData:cData options:0 error:nil] : nil;
    NSArray *cFiles = [created[@"files"] isKindOfClass:[NSArray class]] ? created[@"files"] : @[];
    NSArray *cDirs = [created[@"dirs"] isKindOfClass:[NSArray class]] ? created[@"dirs"] : @[];

    NSArray *sortedCF = [cFiles sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return a.length > b.length ? NSOrderedAscending : (a.length < b.length ? NSOrderedDescending : NSOrderedSame);
    }];
    for (NSString *f in sortedCF) {
        if (![f isKindOfClass:[NSString class]] || !SA_IsAllowedBackupTargetPath(f, NO)) continue;
        NSString *nf = SA_NormalizePrivateVar(f);
        if ([mLinks[nf][@"existed"] boolValue] || [mOv[nf][@"existed"] boolValue] || [mExtra[nf][@"existed"] boolValue] ||
            [mLinks[f][@"existed"] boolValue] || [mOv[f][@"existed"] boolValue] || [mExtra[f][@"existed"] boolValue]) continue;
        struct stat st;
        if (SA_Lstat(nf, &st) && !S_ISDIR(st.st_mode)) {
            chflags(nf.fileSystemRepresentation, 0);
            if (unlink(nf.fileSystemRepresentation) != 0 && errno != ENOENT) {
                NSString *em = [NSString stringWithFormat:@"清理新建项失败 %@: %@", nf.lastPathComponent, SA_ErrStr(errno)];
                [self log:@"  ❌ %@", em];
                [writeErrs addObject:em];
            }
        }
    }

    // 3. 恢复软链（原本存在的恢复原指向；原本不存在的若仍在且是软链则删除）
    for (NSString *lp in mLinks) {
        NSDictionary *rec = mLinks[lp];
        if (![rec isKindOfClass:[NSDictionary class]]) {
            [writeErrs addObject:[NSString stringWithFormat:@"软链记录损坏：%@", lp.lastPathComponent]];
            continue;
        }
        SA_PrepareDirWritable([lp stringByDeletingLastPathComponent], nil, nil);
        BOOL existed = [rec[@"existed"] boolValue];
        struct stat st;
        if (!existed) {
            if (SA_Lstat(lp, &st) && S_ISLNK(st.st_mode)) {
                if (unlink(lp.fileSystemRepresentation) != 0 && errno != ENOENT) {
                    NSString *em = [NSString stringWithFormat:@"移除软链失败 %@: %@", lp.lastPathComponent, SA_ErrStr(errno)];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                }
            }
            continue;
        }
        NSString *kind = rec[@"kind"];
        if ([kind isEqualToString:@"symlink"]) {
            NSString *t = rec[@"target"] ?: @"";
            if (SA_Lstat(lp, &st)) {
                if (S_ISDIR(st.st_mode) && !S_ISLNK(st.st_mode)) {
                    NSString *em = [NSString stringWithFormat:@"软链位置被真实目录占用：%@", lp.lastPathComponent];
                    [self log:@"  ⚠️ %@", em];
                    [writeErrs addObject:em];
                    continue;
                }
                if (unlink(lp.fileSystemRepresentation) != 0 && errno != ENOENT) {
                    NSString *em = [NSString stringWithFormat:@"替换软链失败 %@: %@", lp.lastPathComponent, SA_ErrStr(errno)];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                    continue;
                }
            }
            if (symlink(t.fileSystemRepresentation, lp.fileSystemRepresentation) != 0) {
                NSString *em = [NSString stringWithFormat:@"恢复软链失败 %@: %@", lp.lastPathComponent, SA_ErrStr(errno)];
                [self log:@"  ❌ %@", em];
                [writeErrs addObject:em];
            }
        } else if ([kind isEqualToString:@"file"]) {
            NSString *rf = [rec[@"file"] isKindOfClass:[NSString class]] ? rec[@"file"] : nil;
            NSData *b = rf.length ? [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:rf]] : nil;
            if (!b) {
                [writeErrs addObject:[NSString stringWithFormat:@"缺少软链备份文件：%@", lp.lastPathComponent]];
            } else {
                if (SA_Lstat(lp, &st) && S_ISLNK(st.st_mode)) unlink(lp.fileSystemRepresentation);
                NSString *we = nil;
                if (SA_WriteInPlace(lp, b, &we)) {
                    chmod(lp.fileSystemRepresentation, 0644);
                } else {
                    NSString *em = [NSString stringWithFormat:@"恢复文件失败 %@: %@", lp.lastPathComponent, we ?: @"写入失败"];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                }
            }
        }
    }

    // 4. 恢复 Overlay 原字节
    for (NSString *op in mOv) {
        NSDictionary *rec = mOv[op];
        if (![rec isKindOfClass:[NSDictionary class]]) {
            [writeErrs addObject:[NSString stringWithFormat:@"Overlay 记录损坏：%@", SA_RedactLogPath(op.lastPathComponent)]];
            continue;
        }
        SA_PrepareDirWritable([op stringByDeletingLastPathComponent], nil, nil);
        struct stat st;
        if (![rec[@"existed"] boolValue]) {
            if (SA_Lstat(op, &st) && S_ISREG(st.st_mode)) {
                chflags(op.fileSystemRepresentation, 0);
                if (unlink(op.fileSystemRepresentation) != 0 && errno != ENOENT) {
                    NSString *em = [NSString stringWithFormat:@"删除新建 Overlay 失败 %@: %@", op.lastPathComponent, SA_ErrStr(errno)];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                }
            }
            continue;
        }
        NSString *rf = [rec[@"file"] isKindOfClass:[NSString class]] ? rec[@"file"] : nil;
        NSData *b = rf.length ? [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:rf]] : nil;
        if (!b) {
            [writeErrs addObject:[NSString stringWithFormat:@"缺少 Overlay 备份文件：%@", SA_RedactLogPath(op.lastPathComponent)]];
        } else {
            if (SA_Lstat(op, &st) && st.st_flags & UF_IMMUT) chflags(op.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
            NSString *we = nil;
            if (SA_WriteInPlace(op, b, &we)) {
                chmod(op.fileSystemRepresentation, 0644);
                chown(op.fileSystemRepresentation, 501, 501);
            } else {
                NSString *em = [NSString stringWithFormat:@"恢复 Overlay 失败 %@: %@", op.lastPathComponent, we ?: @"写入失败"];
                [self log:@"  ❌ %@", em];
                [writeErrs addObject:em];
            }
        }
    }

    // 5. 恢复官方 PRI/签名素材原字节（extra_files 只动普通文件）
    for (NSString *fp in mExtra) {
        NSDictionary *rec = mExtra[fp];
        if (![rec isKindOfClass:[NSDictionary class]]) {
            [writeErrs addObject:[NSString stringWithFormat:@"素材记录损坏：%@", fp.lastPathComponent]];
            continue;
        }
        SA_PrepareDirWritable([fp stringByDeletingLastPathComponent], nil, nil);
        struct stat st;
        if ([rec[@"existed"] boolValue]) {
            NSString *rf = [rec[@"file"] isKindOfClass:[NSString class]] ? rec[@"file"] : nil;
            NSData *b = rf.length ? [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:rf]] : nil;
            if (!b) {
                [writeErrs addObject:[NSString stringWithFormat:@"缺少素材备份文件：%@", fp.lastPathComponent]];
            } else {
                if (SA_Lstat(fp, &st) && st.st_flags & UF_IMMUT) chflags(fp.fileSystemRepresentation, st.st_flags & ~UF_IMMUT);
                NSString *we = nil;
                if (SA_WriteInPlace(fp, b, &we)) {
                    chmod(fp.fileSystemRepresentation, 0644);
                } else {
                    NSString *em = [NSString stringWithFormat:@"恢复素材失败 %@: %@", fp.lastPathComponent, we ?: @"写入失败"];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                }
            }
        } else if (![rec[@"existed"] boolValue]) {
            if (SA_Lstat(fp, &st) && S_ISREG(st.st_mode)) {
                chflags(fp.fileSystemRepresentation, 0);
                if (unlink(fp.fileSystemRepresentation) != 0 && errno != ENOENT) {
                    NSString *em = [NSString stringWithFormat:@"删除新建素材失败 %@: %@", fp.lastPathComponent, SA_ErrStr(errno)];
                    [self log:@"  ❌ %@", em];
                    [writeErrs addObject:em];
                }
            }
        }
    }

    // 6. 恢复新建目录清理（先深后浅 rmdir，仅删空目录）并保持公共目录可写未锁（防止把旧锁原样锁死）
    NSMutableArray *allNewDirs = [NSMutableArray arrayWithArray:cDirs];
    if ([m[@"dirs"] isKindOfClass:[NSDictionary class]]) {
        for (NSString *d in m[@"dirs"]) if (![m[@"dirs"][d][@"existed"] boolValue] && ![allNewDirs containsObject:d]) [allNewDirs addObject:d];
    }
    NSArray *sortedND = [allNewDirs sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return a.length > b.length ? NSOrderedAscending : (a.length < b.length ? NSOrderedDescending : NSOrderedSame);
    }];
    for (NSString *d in sortedND) {
        if (![d isKindOfClass:[NSString class]] || !SA_IsAllowedBackupTargetPath(d, YES)) continue;
        struct stat st;
        if (SA_Lstat(d, &st) && S_ISDIR(st.st_mode) && !S_ISLNK(st.st_mode)) {
            chflags(d.fileSystemRepresentation, 0);
            chmod(d.fileSystemRepresentation, 0755);
            rmdir(d.fileSystemRepresentation); // 非空目录 rmdir 自动失败保留，绝不 rm -rf
        }
    }

    NSSet *publicWorkDirs = [NSSet setWithArray:@[
        SA_NormalizePrivateVar(kOverlayDir),
        SA_NormalizePrivateVar(kBundleLinksDir),
        SA_NormalizePrivateVar(kCBLibDir),
        SA_NormalizePrivateVar(kPrefsLinkDir),
        SA_NormalizePrivateVar(kQPEDir)
    ]];
    NSDictionary *mDirs = [m[@"dirs"] isKindOfClass:[NSDictionary class]] ? m[@"dirs"] : @{};
    NSArray *sortedRestoreDirs = [[mDirs allKeys] sortedArrayUsingComparator:^NSComparisonResult(NSString *a, NSString *b) {
        return a.length > b.length ? NSOrderedAscending : (a.length < b.length ? NSOrderedDescending : NSOrderedSame);
    }];
    for (NSString *d in sortedRestoreDirs) {
        NSDictionary *rec = mDirs[d];
        if (![rec isKindOfClass:[NSDictionary class]] || ![rec[@"existed"] boolValue] || !SA_ExistsDir(d)) continue;
        NSString *nd = SA_NormalizePrivateVar(d);
        SA_PrepareDirWritable(nd, nil, nil);
        // 公共工作目录恢复后统一解锁为 0755/无 uchg，避免把旧版或脏基线拍到的 0555+uchg 重新锁死导致重启后系统无法自愈
        if ([publicWorkDirs containsObject:nd]) {
            NSString *ue = nil;
            if (!SA_ApplyDirMode(nd, 0755, NO, &ue) && ue.length) {
                [self log:@"  ⚠️ 目录解锁失败 %@：%@", nd.lastPathComponent, ue];
            }
            continue;
        }
        mode_t mode = (mode_t)[rec[@"mode"] unsignedIntValue];
        unsigned int flags = (unsigned int)[rec[@"flags"] unsignedIntValue];
        if (chflags(nd.fileSystemRepresentation, 0) != 0 && errno != ENOENT && errno != EOPNOTSUPP) {
            [self log:@"  ⚠️ 清除目录标记失败 %@：%@", nd.lastPathComponent, SA_ErrStr(errno)];
        }
        if (chmod(nd.fileSystemRepresentation, mode) != 0) {
            [self log:@"  ⚠️ 恢复目录权限失败 %@：%@", nd.lastPathComponent, SA_ErrStr(errno)];
        }
        if (flags != 0 && chflags(nd.fileSystemRepresentation, flags) != 0 && errno != EOPNOTSUPP) {
            [self log:@"  ⚠️ 恢复目录标记失败 %@：%@", nd.lastPathComponent, SA_ErrStr(errno)];
        }
    }
    if (writeErrs.count > 0) {
        NSArray *shown = (writeErrs.count > 3) ? [writeErrs subarrayWithRange:NSMakeRange(0, 3)] : writeErrs;
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"恢复过程有 %lu 项写入失败：%@%@",
            (unsigned long)writeErrs.count, [shown componentsJoinedByString:@"；"],
            (writeErrs.count > 3) ? @" 等（详情见运行日志）" : @""]);
        return NO;
    }
    return YES;
}

- (BOOL)restoreLastSnapshotWithError:(NSError **)error {
    NSLock *opLockRef = _opLock;
    [opLockRef lock];
    @try {
        if (![self ensureBaseGrants]) {
            if (error) *error = SA_MakeErrorCode(1001, @"系统目录沙盒授权未就绪");
            return NO;
        }
        NSString *root = [self backupsRootDir];
        NSString *dirToUse = nil;

        NSString *lastP = [root stringByAppendingPathComponent:@"last_install_snapshot.txt"];
        NSString *lastDir = [[[NSString alloc] initWithContentsOfFile:lastP encoding:NSUTF8StringEncoding error:nil] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (lastDir.length && [[NSFileManager defaultManager] fileExistsAtPath:[lastDir stringByAppendingPathComponent:@"manifest.json"]]) {
            dirToUse = lastDir;
        } else {
            NSArray *sub = [NSFileManager.defaultManager contentsOfDirectoryAtPath:root error:nil] ?: @[];
            NSArray *sorted = [sub sortedArrayUsingSelector:@selector(compare:)];
            for (NSString *name in [sorted reverseObjectEnumerator]) {
                if (![name hasPrefix:@"install_"]) continue;
                NSString *mp = [[root stringByAppendingPathComponent:name] stringByAppendingPathComponent:@"manifest.json"];
                if ([NSFileManager.defaultManager fileExistsAtPath:mp]) { dirToUse = [root stringByAppendingPathComponent:name]; break; }
            }
        }
        if (!dirToUse) dirToUse = [root stringByAppendingPathComponent:@"original_baseline"];
        if (![[NSFileManager defaultManager] fileExistsAtPath:[dirToUse stringByAppendingPathComponent:@"manifest.json"]]) {
            if (error) *error = SA_MakeErrorCode(1003, @"未找到本工具保存的安装前备份（本工具尚未成功执行过安装）。");
            return NO;
        }
        [self log:@"══ 开始回滚最近一次写入前快照：%@ ══", dirToUse.lastPathComponent];
        BOOL ok = [self restoreFromSnapshotDirUnlocked:dirToUse error:error];
        if (ok) [self log:@"✅ 回滚完成，已按快照恢复原文件、原软链与目录权限/锁状态。请手动关机再开机生效。"];
        else [self log:@"❌ 回滚未完成：%@", error ? (*error).localizedDescription : @"未知"];
        return ok;
    } @finally {
        [opLockRef unlock];
    }
}

// 单卡隔离恢复（v1.3.2）：只还原本卡的 4 条软链（不含共享的 CarrierDefault.bundle）、本运营商 Overlay 与本运营商 PRI 素材，
// 严格不触碰另一张卡的软链与配置内容。合并各历史快照里属于本卡/本运营商的最早写入前记录，再复用统一回滚器精确还原。
- (BOOL)restoreForSlot:(NSString *)slot carrierType:(NSString *)type error:(NSError **)error {
    return [self restoreForSlot:slot carrierType:type includeSharedOverlay:NO error:error];
}

- (BOOL)restoreForSlot:(NSString *)slot carrierType:(NSString *)type includeSharedOverlay:(BOOL)includeShared error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    [opLockRef lock];
    @try {
        NSString *s = [self normalizeSlot:slot];
        NSString *otherS = [s isEqualToString:@"1"] ? @"2" : @"1";
        NSDictionary *info = [self carrierInfoForSlot:s forcedType:type];
        NSString *cType = info[@"type"];
        [self log:@"══ 开始恢复卡 %@（%@）原生配置（%@）══", s, info[@"title"], includeShared ? @"含双卡共享 Overlay" : @"单卡隔离恢复"];

        if (![self ensureBaseGrants]) {
            if (error) *error = SA_MakeErrorCode(1001, @"系统目录沙盒授权未就绪，未执行恢复。");
            return NO;
        }

        NSArray *myLinksAll = [self linkPathsForSlot:s];
        NSArray *myLinks = [myLinksAll subarrayWithRange:NSMakeRange(0, 4)];
        NSMutableSet *linkWhitelist = [NSMutableSet set];
        for (NSString *lp in myLinks) [linkWhitelist addObject:SA_NormalizePrivateVar(lp)];

        // 另一张卡当前软链引用的目标文件（异网绝不触碰；双卡同运营商仅在用户确认 includeShared=YES 时连同共享 Overlay 一起恢复）
        NSArray *mccList = [self mccmncListForCarrierType:cType];
        BOOL otherSameCarrier = [[self carrierTypeForSlotAuto:otherS] isEqualToString:cType];
        NSMutableSet *otherRefs = [NSMutableSet set];
        for (NSString *lp in [self linkPathsForSlot:otherS]) {
            NSString *absT = SA_ResolvedLinkAbsPath(lp);
            if (!absT.length) continue;
            NSString *bn = absT.lastPathComponent;
            BOOL matchesMyMCC = NO;
            if ([bn hasPrefix:@"device+carrier+"] && [bn hasSuffix:@".plist"]) {
                for (NSString *mc in mccList) {
                    if (SA_OverlayNameMatchesMCC(bn, mc)) { matchesMyMCC = YES; otherSameCarrier = YES; break; }
                }
            }
            if (!(includeShared && matchesMyMCC)) [otherRefs addObject:SA_NormalizePrivateVar(absT)];
        }
        if (otherSameCarrier && !includeShared) {
            [self log:@"  提示：检测到另一张卡（卡 %@）与本卡同属%@且共享 Overlay，本次仅恢复本卡软链；若要还原共享 Overlay，请在弹窗中选择「连同双卡共享配置一起恢复」。", otherS, info[@"title"]];
        }

        // 本运营商 Overlay 白名单（排除受保护的异卡引用）
        NSMutableSet *ovWhitelist = [NSMutableSet set];
        wq_grant(kOverlayDir);
        for (NSString *p in [self existingOverlayPathsForMCCMNCList:mccList]) {
            NSString *np = SA_NormalizePrivateVar(p);
            if (![otherRefs containsObject:np]) [ovWhitelist addObject:np];
        }
        for (NSString *lp in @[myLinks[2], myLinks[3]]) {
            NSString *absT = SA_ResolvedLinkAbsPath(lp);
            NSString *np = SA_NormalizePrivateVar(absT);
            if (np.length && [np hasPrefix:[SA_NormalizePrivateVar(kOverlayDir) stringByAppendingString:@"/"]] && [np hasSuffix:@".plist"] && ![otherRefs containsObject:np]) {
                [ovWhitelist addObject:np];
            }
        }

        // 本运营商独立 PRI/签名素材白名单
        NSArray *spec = [self bundledAssetsSpecForCarrierType:cType];
        NSMutableSet *extraWhitelist = [NSMutableSet set];
        for (NSDictionary *sp in spec) if (sp[@"dst"]) [extraWhitelist addObject:SA_NormalizePrivateVar(sp[@"dst"])];

        NSString *root = [self backupsRootDir];
        NSFileManager *fm = NSFileManager.defaultManager;
        NSMutableArray<NSString *> *candidates = [NSMutableArray array];

        // 历史快照按时间从旧到新排列：越早的快照里记录的是越接近原生未改动的状态，每个路径只取首次出现的写入前记录
        NSString *baseline = [root stringByAppendingPathComponent:@"original_baseline"];
        if ([fm fileExistsAtPath:[baseline stringByAppendingPathComponent:@"manifest.json"]]) [candidates addObject:baseline];

        NSArray *subs = [fm contentsOfDirectoryAtPath:root error:nil] ?: @[];
        NSMutableArray *instDirs = [NSMutableArray array];
        for (NSString *n in subs) {
            if ([n hasPrefix:@"install_"]) {
                NSString *p = [root stringByAppendingPathComponent:n];
                if ([fm fileExistsAtPath:[p stringByAppendingPathComponent:@"manifest.json"]]) [instDirs addObject:p];
            }
        }
        [instDirs sortUsingSelector:@selector(compare:)];
        [candidates addObjectsFromArray:instDirs];

        NSMutableDictionary *mergedLinks = [NSMutableDictionary dictionary];
        NSMutableDictionary *mergedOv = [NSMutableDictionary dictionary];
        NSMutableDictionary *mergedExtra = [NSMutableDictionary dictionary];
        NSMutableDictionary *srcFilesDirOf = [NSMutableDictionary dictionary]; // key -> 备份 .orig 所在源快照 files 目录
        NSMutableDictionary *mDirs = [NSMutableDictionary dictionary];

        for (NSString *dirPath in candidates) {
            NSData *md = [NSData dataWithContentsOfFile:[dirPath stringByAppendingPathComponent:@"manifest.json"]];
            NSDictionary *m = md ? [NSJSONSerialization JSONObjectWithData:md options:0 error:nil] : nil;
            if (![m isKindOfClass:[NSDictionary class]]) continue;
            NSString *filesDir = [dirPath stringByAppendingPathComponent:@"files"];

            NSDictionary *mL = [m[@"links"] isKindOfClass:[NSDictionary class]] ? m[@"links"] : @{};
            for (NSString *k in mL) {
                NSString *nk = SA_NormalizePrivateVar(k);
                if (![linkWhitelist containsObject:nk] || mergedLinks[nk]) continue;
                mergedLinks[nk] = mL[k];
                srcFilesDirOf[nk] = filesDir;
            }

            NSDictionary *mO = [m[@"overlays"] isKindOfClass:[NSDictionary class]] ? m[@"overlays"] : @{};
            for (NSString *k in mO) {
                NSString *nk = SA_NormalizePrivateVar(k);
                if (![ovWhitelist containsObject:nk] || mergedOv[nk]) continue;
                mergedOv[nk] = mO[k];
                srcFilesDirOf[nk] = filesDir;
            }

            NSDictionary *mE = [m[@"extra_files"] isKindOfClass:[NSDictionary class]] ? m[@"extra_files"] : @{};
            for (NSString *k in mE) {
                NSString *nk = SA_NormalizePrivateVar(k);
                if (![extraWhitelist containsObject:nk] || mergedExtra[nk]) continue;
                mergedExtra[nk] = mE[k];
                srcFilesDirOf[nk] = filesDir;
            }

            // 按目录逐键补齐原始权限（不再在抓到 1 个目录后就提前终止）
            if ([m[@"dirs"] isKindOfClass:[NSDictionary class]]) {
                NSDictionary *mdirs = m[@"dirs"];
                for (NSString *rawD in mdirs) {
                    NSString *nd = SA_NormalizePrivateVar(rawD);
                    if (!mDirs[nd] && [mdirs[rawD][@"existed"] boolValue]) mDirs[nd] = mdirs[rawD];
                }
            }
        }

        // 白名单内当前真实存在但任何快照都没记录过的 Overlay / 素材文件，视为本工具新建项，恢复时精确清理
        for (NSString *p in ovWhitelist) {
            if (!mergedOv[p] && SA_ExistsDir(p) == NO) {
                struct stat st;
                if (SA_Lstat(p, &st) && S_ISREG(st.st_mode)) mergedOv[p] = @{@"existed": @NO};
            }
        }
        for (NSString *p in extraWhitelist) {
            if (!mergedExtra[p]) {
                struct stat st;
                if (SA_Lstat(p, &st) && S_ISREG(st.st_mode)) mergedExtra[p] = @{@"existed": @NO};
            }
        }

        // 若完全没有任何属于本卡/本运营商的快照记录，则不做盲删，安全中止提示用户
        if (mergedLinks.count == 0 && mergedOv.count == 0) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"未找到卡 %@（%@）对应的安装前备份记录，为保护手机原配置已取消恢复（未做任何改动）。", s, info[@"title"]]);
            return NO;
        }

        // 在临时目录组装过滤后的 manifest，备份原字节复制到 tmp/files 后复用已验证的回滚函数
        NSString *tmpDir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"_scoped_restore_%d_%u", getpid(), arc4random()]];
        NSString *tmpFiles = [tmpDir stringByAppendingPathComponent:@"files"];
        [fm removeItemAtPath:tmpDir error:nil];
        if (![fm createDirectoryAtPath:tmpFiles withIntermediateDirectories:YES attributes:nil error:nil]) {
            if (error) *error = SA_MakeError(@"无法创建恢复临时目录。");
            return NO;
        }

        BOOL copyOK = YES;
        for (NSDictionary *dict in @[mergedLinks, mergedOv, mergedExtra]) {
            for (NSString *k in dict) {
                NSDictionary *rec = dict[k];
                if ([rec[@"existed"] boolValue] && rec[@"file"]) {
                    NSString *srcF = [srcFilesDirOf[k] stringByAppendingPathComponent:rec[@"file"]];
                    NSData *b = [NSData dataWithContentsOfFile:srcF];
                    if (!b.length) { copyOK = NO; [self log:@"  ❌ 备份原文件缺失：%@", srcF]; break; }
                    if (![b writeToFile:[tmpFiles stringByAppendingPathComponent:rec[@"file"]] atomically:YES]) { copyOK = NO; break; }
                }
            }
            if (!copyOK) break;
        }

        if (copyOK) {
            NSDictionary *manifest = @{
                @"version": @6,
                @"date": [[NSDate date] description],
                @"dirs": mDirs,
                @"links": mergedLinks,
                @"overlays": mergedOv,
                @"extra_files": mergedExtra
            };
            NSData *mj = [NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:nil];
            if (!mj || ![mj writeToFile:[tmpDir stringByAppendingPathComponent:@"manifest.json"] atomically:YES]) copyOK = NO;
        }

        if (!copyOK) {
            [fm removeItemAtPath:tmpDir error:nil];
            if (error) *error = SA_MakeError(@"备份原字节校验或临时组装失败，已安全中止，未执行恢复。");
            return NO;
        }

        // 恢复前自动保存一次 pre_restore_* 安全点，避免单卡恢复后悔
        NSDate *preNow = [NSDate date];
        NSString *preName = [NSString stringWithFormat:@"pre_restore_%@_%04x", SA_FormatBackupStamp(preNow, YES), (unsigned int)(arc4random() & 0xffff)];
        NSString *preDir = [root stringByAppendingPathComponent:preName];
        NSDictionary *preMeta = @{
            @"manual_kind": @"pre_restore_v1",
            @"manual_ts": @(preNow.timeIntervalSince1970),
            @"manual_created_at": SA_FormatBackupStamp(preNow, NO),
            @"slot": s,
            @"carrier_type": cType,
            @"manual_note": [NSString stringWithFormat:@"恢复卡 %@（%@）前自动保存", s, info[@"title"]]
        };
        if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                                   links:[self allKnownBackupLinks]
                                overlays:[self allKnownBackupOverlays]
                              extraFiles:[self allKnownBackupExtraFiles]
                                metadata:preMeta
                               backupDir:preDir]) {
            [fm removeItemAtPath:preDir error:nil];
            if (error) *error = SA_MakeErrorCode(1002, @"恢复前自动保存安全点失败，已取消恢复（未做任何改动）。");
            return NO;
        }
        [self log:@"  已保存恢复前安全点：%@", preName];
        [self log:@"  本次恢复范围：本卡软链 %lu 条，Overlay %lu 个，PRI 素材 %lu 个。",
            (unsigned long)mergedLinks.count, (unsigned long)mergedOv.count, (unsigned long)mergedExtra.count];

        NSError *rbErr = nil;
        BOOL ok = [self restoreFromSnapshotDirUnlocked:tmpDir error:&rbErr];
        [fm removeItemAtPath:tmpDir error:nil];

        if (ok) {
            [self recordLastOperationSummary:(includeShared ? @"恢复本卡与共享配置" : @"恢复本卡配置") slot:s carrierType:cType ok:YES detail:[NSString stringWithFormat:@"已还原（安全点 %@），需手动关机重启", preName]];
            [self log:@"✅ 卡 %@（%@）已恢复原配置：目录已保持解锁（安全点：%@）。请【手动关机再开机】生效。", s, info[@"title"], preName];
            return YES;
        } else {
            NSString *em = rbErr.localizedDescription ?: @"回滚执行未完全成功，请查看运行日志。";
            [self recordLastOperationSummary:@"恢复本卡配置" slot:s carrierType:cType ok:NO detail:em];
            if (error) *error = rbErr ?: SA_MakeError(em);
            return NO;
        }
    } @finally {
        [opLockRef unlock];
    }
}

#pragma mark - 安全备份管理模块（SafeBackups + 自动快照统一管理）

static BOOL SA_SafeSingleFilename(NSString *name) {
    if (![name isKindOfClass:[NSString class]] || name.length == 0) return NO;
    if ([name isEqualToString:@"."] || [name isEqualToString:@".."]) return NO;
    if ([name containsString:@"/"] || [name containsString:@"\\"]) return NO;
    return YES;
}

static BOOL SA_IsAllowedBackupDir(NSString *path, NSString *safeRoot, NSString *autoRoot) {
    if (![path isKindOfClass:[NSString class]] || !path.length) return NO;
    NSString *stdPath = SA_NormalizePrivateVar(path);
    NSString *parent = [stdPath stringByDeletingLastPathComponent];
    NSString *base = [stdPath lastPathComponent];
    if (!SA_SafeSingleFilename(base)) return NO;
    NSString *stdSafe = SA_NormalizePrivateVar(safeRoot);
    NSString *stdAuto = SA_NormalizePrivateVar(autoRoot);
    return ([parent isEqualToString:stdSafe] || [parent isEqualToString:stdAuto]);
}

static unsigned long long SA_DirTotalSize(NSString *dir) {
    unsigned long long total = 0;
    NSFileManager *fm = NSFileManager.defaultManager;
    NSDirectoryEnumerator *en = [fm enumeratorAtPath:dir];
    NSString *rel = nil;
    while ((rel = [en nextObject])) {
        NSString *full = [dir stringByAppendingPathComponent:rel];
        struct stat st;
        if (SA_Lstat(full, &st) && S_ISREG(st.st_mode)) {
            total += (unsigned long long)st.st_size;
        }
    }
    return total;
}

static NSString *SA_FormatBackupStamp(NSDate *date, BOOL forFilename) {
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    df.dateFormat = forFilename ? @"yyyyMMdd_HHmmss" : @"yyyy-MM-dd HH:mm:ss";
    return [df stringFromDate:date ?: [NSDate date]];
}

- (NSArray<NSString *> *)allKnownBackupDirs {
    NSMutableOrderedSet<NSString *> *set = [NSMutableOrderedSet orderedSetWithArray:@[
        kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir, kCarrierLabDir, kSigDir, kQPEBundleDir
    ]];
    for (NSString *ct in @[@"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"]) {
        NSString *pd = [kCBRoot stringByAppendingPathComponent:[self priBundleDirNameForCarrierType:ct]];
        [set addObject:pd];
        [set addObject:[pd stringByAppendingPathComponent:@"signatures"]];
    }
    return set.array;
}

- (NSArray<NSString *> *)allKnownBackupLinks {
    NSMutableOrderedSet<NSString *> *set = [NSMutableOrderedSet orderedSet];
    [set addObjectsFromArray:[self linkPathsForSlot:@"1"]];
    [set addObjectsFromArray:[self linkPathsForSlot:@"2"]];
    return set.array;
}

- (NSArray<NSString *> *)allKnownBackupOverlays {
    wq_grant(kOverlayDir);
    NSArray *items = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
    NSMutableArray<NSString *> *out = [NSMutableArray array];
    for (NSString *f in [items sortedArrayUsingSelector:@selector(compare:)]) {
        if (![f hasSuffix:@".plist"]) continue;
        NSString *fp = [kOverlayDir stringByAppendingPathComponent:f];
        struct stat st;
        if (SA_Lstat(fp, &st) && S_ISREG(st.st_mode)) [out addObject:fp];
    }
    return out;
}

- (NSArray<NSString *> *)allKnownBackupExtraFiles {
    NSMutableOrderedSet<NSString *> *set = [NSMutableOrderedSet orderedSet];
    for (NSString *ct in @[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"]) {
        for (NSDictionary *sp in [self bundledAssetsSpecForCarrierType:ct]) {
            if ([sp[@"dst"] isKindOfClass:[NSString class]]) [set addObject:sp[@"dst"]];
        }
    }
    return set.array;
}

- (NSDictionary *)backupSummaryFromDir:(NSString *)dirPath sourceRoot:(NSString *)sourceRoot {
    NSString *mp = [dirPath stringByAppendingPathComponent:@"manifest.json"];
    NSData *md = [NSData dataWithContentsOfFile:mp];
    NSDictionary *m = md ? [NSJSONSerialization JSONObjectWithData:md options:0 error:nil] : nil;
    if (![m isKindOfClass:[NSDictionary class]]) return nil;

    NSString *name = dirPath.lastPathComponent;
    BOOL isManual = [sourceRoot isEqualToString:[self safeBackupsRootDir]];
    NSString *kind = @"auto";
    NSString *title = name;
    BOOL canDelete = YES;

    if (isManual) {
        kind = @"manual";
        NSString *note = [m[@"manual_note"] isKindOfClass:[NSString class]] ? m[@"manual_note"] : @"";
        title = note.length ? note : @"手动安全备份";
    } else if ([name isEqualToString:@"original_baseline"]) {
        kind = @"baseline";
        title = @"原始基线备份（首次写入前）";
        canDelete = NO;
    } else if ([name hasPrefix:@"pre_restore_"]) {
        kind = @"pre_restore";
        NSString *note = [m[@"manual_note"] isKindOfClass:[NSString class]] ? m[@"manual_note"] : @"";
        title = note.length ? note : @"恢复前自动安全点";
    } else if ([name hasPrefix:@"install_"]) {
        kind = @"auto";
        NSString *sl = [m[@"slot"] isKindOfClass:[NSString class]] ? m[@"slot"] : @"";
        NSString *ct = [m[@"carrier_type"] isKindOfClass:[NSString class]] ? m[@"carrier_type"] : @"";
        if (sl.length && ct.length) title = [NSString stringWithFormat:@"写入前快照（卡 %@ · %@）", sl, [self carrierTitleForType:ct]];
        else title = @"写入前自动快照";
    } else {
        return nil;
    }

    double ts = 0;
    if ([m[@"manual_ts"] respondsToSelector:@selector(doubleValue)]) {
        ts = [m[@"manual_ts"] doubleValue];
    } else if ([name hasPrefix:@"install_"]) {
        ts = [[name substringFromIndex:[@"install_" length]] doubleValue];
    }
    if (ts <= 0) {
        NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:mp error:nil];
        NSDate *mod = attrs[NSFileModificationDate];
        if (mod) ts = mod.timeIntervalSince1970;
    }

    NSString *createdAt = [m[@"manual_created_at"] isKindOfClass:[NSString class]] ? m[@"manual_created_at"] : @"";
    if (!createdAt.length) createdAt = SA_FormatBackupStamp([NSDate dateWithTimeIntervalSince1970:ts], NO);

    NSDictionary *mDirs = [m[@"dirs"] isKindOfClass:[NSDictionary class]] ? m[@"dirs"] : @{};
    NSDictionary *mLinks = [m[@"links"] isKindOfClass:[NSDictionary class]] ? m[@"links"] : @{};
    NSDictionary *mOv = [m[@"overlays"] isKindOfClass:[NSDictionary class]] ? m[@"overlays"] : @{};
    NSDictionary *mExtra = [m[@"extra_files"] isKindOfClass:[NSDictionary class]] ? m[@"extra_files"] : @{};

    NSUInteger existedLinks = 0, existedOv = 0, existedExtra = 0;
    for (NSString *k in mLinks) if ([mLinks[k] isKindOfClass:[NSDictionary class]] && [mLinks[k][@"existed"] boolValue]) existedLinks++;
    for (NSString *k in mOv) if ([mOv[k] isKindOfClass:[NSDictionary class]] && [mOv[k][@"existed"] boolValue]) existedOv++;
    for (NSString *k in mExtra) if ([mExtra[k] isKindOfClass:[NSDictionary class]] && [mExtra[k][@"existed"] boolValue]) existedExtra++;

    NSString *note = [m[@"manual_note"] isKindOfClass:[NSString class]] ? m[@"manual_note"] : @"";
    NSString *appVer = [m[@"manual_app_version"] isKindOfClass:[NSString class]] ? m[@"manual_app_version"] :
        ([m[@"app_version"] isKindOfClass:[NSString class]] ? m[@"app_version"] : @"");
    NSString *hwMachine = [m[@"hw_machine"] isKindOfClass:[NSString class]] ? m[@"hw_machine"] : @"";
    BOOL isDirtyBaseline = ([kind isEqualToString:@"baseline"] && [m[@"is_dirty_baseline"] boolValue]);
    BOOL isLegacyBaseline = ([kind isEqualToString:@"baseline"] && appVer.length == 0);
    BOOL hasDirMeta = (mDirs.count > 0);
    unsigned long long bytes = SA_DirTotalSize(dirPath);

    return @{
        @"id": name ?: @"",
        @"path": dirPath ?: @"",
        @"kind": kind,
        @"title": title,
        @"note": note,
        @"appVersion": appVer,
        @"hwMachine": hwMachine,
        @"isDirtyBaseline": @(isDirtyBaseline),
        @"isLegacyBaseline": @(isLegacyBaseline),
        @"createdAt": createdAt,
        @"ts": @(ts),
        @"dirCount": @(mDirs.count),
        @"hasDirMeta": @(hasDirMeta),
        @"linkCount": @(existedLinks),
        @"overlayCount": @(existedOv),
        @"extraFileCount": @(existedExtra),
        @"totalBytes": @(bytes),
        @"canDelete": @(canDelete),
        @"valid": @YES
    };
}

- (NSDictionary *)backupCardSummary {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];
    NSUInteger totalCnt = 0, manualCnt = 0;
    double latestTs = 0;
    for (NSString *root in @[safeRoot, autoRoot]) {
        BOOL isManual = [root isEqualToString:safeRoot];
        NSArray *items = [fm contentsOfDirectoryAtPath:root error:nil] ?: @[];
        for (NSString *name in items) {
            if (!isManual && ![name isEqualToString:@"original_baseline"] && ![name hasPrefix:@"pre_restore_"] && ![name hasPrefix:@"install_"]) continue;
            NSString *dp = [root stringByAppendingPathComponent:name];
            if (!SA_IsAllowedBackupDir(dp, safeRoot, autoRoot)) continue;
            NSString *mp = [dp stringByAppendingPathComponent:@"manifest.json"];
            if (![fm fileExistsAtPath:mp]) continue;
            totalCnt++;
            if (isManual) manualCnt++;
            NSDictionary *attrs = [fm attributesOfItemAtPath:mp error:nil];
            NSDate *mod = attrs[NSFileModificationDate];
            if (mod && mod.timeIntervalSince1970 > latestTs) latestTs = mod.timeIntervalSince1970;
        }
    }
    NSString *latestStr = (latestTs > 0) ? SA_FormatBackupStamp([NSDate dateWithTimeIntervalSince1970:latestTs], NO) : @"";
    return @{@"total": @(totalCnt), @"manual": @(manualCnt), @"latestAt": latestStr};
}

- (NSArray<NSDictionary *> *)listAllBackups {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];

    for (NSString *root in @[safeRoot, autoRoot]) {
        NSArray *items = [fm contentsOfDirectoryAtPath:root error:nil] ?: @[];
        for (NSString *name in items) {
            NSString *dp = [root stringByAppendingPathComponent:name];
            if (!SA_IsAllowedBackupDir(dp, safeRoot, autoRoot)) continue;
            NSDictionary *info = [self backupSummaryFromDir:dp sourceRoot:root];
            if (info) [out addObject:info];
        }
    }
    [out sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        double t0 = [a[@"ts"] doubleValue];
        double t1 = [b[@"ts"] doubleValue];
        if (t0 > t1) return NSOrderedAscending;
        if (t0 < t1) return NSOrderedDescending;
        return [a[@"id"] compare:b[@"id"]];
    }];
    return out;
}

- (NSDictionary *)verifyBackupAtPath:(NSString *)backupPath {
    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];
    if (!SA_IsAllowedBackupDir(backupPath, safeRoot, autoRoot)) {
        return @{@"ok": @NO, @"summary": @"备份路径非法或超出应用备份目录。"};
    }
    NSString *mp = [backupPath stringByAppendingPathComponent:@"manifest.json"];
    NSData *md = [NSData dataWithContentsOfFile:mp];
    NSDictionary *m = md ? [NSJSONSerialization JSONObjectWithData:md options:0 error:nil] : nil;
    if (![m isKindOfClass:[NSDictionary class]]) {
        return @{@"ok": @NO, @"summary": @"manifest.json 缺失或损坏，无法读取。"};
    }
    if (![m[@"links"] isKindOfClass:[NSDictionary class]] || ![m[@"overlays"] isKindOfClass:[NSDictionary class]]) {
        return @{@"ok": @NO, @"summary": @"备份清单缺少 links 或 overlays 字段。"};
    }

    NSString *filesDir = [backupPath stringByAppendingPathComponent:@"files"];
    NSDictionary *mLinks = m[@"links"];
    NSDictionary *mOv = m[@"overlays"];
    NSDictionary *mExtra = [m[@"extra_files"] isKindOfClass:[NSDictionary class]] ? m[@"extra_files"] : @{};

    NSUInteger checked = 0, linkCnt = 0, ovCnt = 0, extraCnt = 0;
    NSMutableArray<NSString *> *missing = [NSMutableArray array];
    NSMutableArray<NSString *> *mismatch = [NSMutableArray array];

    for (NSString *k in mLinks) if ([mLinks[k] isKindOfClass:[NSDictionary class]] && [mLinks[k][@"existed"] boolValue]) linkCnt++;
    for (NSString *k in mOv) if ([mOv[k] isKindOfClass:[NSDictionary class]] && [mOv[k][@"existed"] boolValue]) ovCnt++;
    for (NSString *k in mExtra) if ([mExtra[k] isKindOfClass:[NSDictionary class]] && [mExtra[k][@"existed"] boolValue]) extraCnt++;

    NSArray *sections = @[@{@"d": mLinks, @"needSHA": @NO}, @{@"d": mOv, @"needSHA": @YES}, @{@"d": mExtra, @"needSHA": @YES}];
    for (NSDictionary *sec in sections) {
        NSDictionary *dict = sec[@"d"];
        BOOL needSHA = [sec[@"needSHA"] boolValue];
        for (NSString *k in dict) {
            NSDictionary *rec = dict[k];
            if (![rec isKindOfClass:[NSDictionary class]] || ![rec[@"existed"] boolValue]) continue;
            NSString *relFile = rec[@"file"];
            BOOL isSymlinkRec = (!needSHA && [rec[@"kind"] isKindOfClass:[NSString class]] && [rec[@"kind"] isEqualToString:@"symlink"]);
            if (![relFile isKindOfClass:[NSString class]] || !relFile.length) {
                if (!isSymlinkRec) [mismatch addObject:[SA_RedactLogPath(k.lastPathComponent) stringByAppendingString:@"(缺备份文件)"]];
                continue;
            }
            checked++;
            if (!SA_SafeSingleFilename(relFile)) {
                [mismatch addObject:k.lastPathComponent];
                continue;
            }
            NSData *b = [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:relFile]];
            if (!b) {
                [missing addObject:k.lastPathComponent];
                continue;
            }
            NSString *wantSHA = [rec[@"sha256"] isKindOfClass:[NSString class]] ? rec[@"sha256"] : @"";
            if (needSHA && wantSHA.length == 0) {
                [mismatch addObject:[k.lastPathComponent stringByAppendingString:@"(缺SHA)"]];
                continue;
            }
            if (wantSHA.length && ![SA_SHA256Hex(b) isEqualToString:wantSHA.lowercaseString]) {
                [mismatch addObject:k.lastPathComponent];
            }
        }
    }

    BOOL ok = (missing.count == 0 && mismatch.count == 0);
    NSDictionary *mDirs = [m[@"dirs"] isKindOfClass:[NSDictionary class]] ? m[@"dirs"] : @{};
    NSString *summary = ok
        ? [NSString stringWithFormat:@"校验通过 ✅\n已核对 %lu 个文件（SHA-256 全部一致）\n软链：%lu 条 · Overlay：%lu 个 · PRI/签名素材：%lu 个%@",
            (unsigned long)checked, (unsigned long)linkCnt, (unsigned long)ovCnt, (unsigned long)extraCnt,
            mDirs.count == 0 ? @"\n（提示：该备份为旧版创建，不含目录权限元数据，恢复时将保持目录可写 0755）" : @""]
        : [NSString stringWithFormat:@"校验未通过 ❌\n缺失文件 %lu 个：%@\n哈希不符 %lu 个：%@",
            (unsigned long)missing.count, missing.count ? [missing componentsJoinedByString:@", "] : @"无",
            (unsigned long)mismatch.count, mismatch.count ? [mismatch componentsJoinedByString:@", "] : @"无"];

    return @{
        @"ok": @(ok),
        @"checkedFiles": @(checked),
        @"missingFiles": missing,
        @"hashMismatchFiles": mismatch,
        @"linkCount": @(linkCnt),
        @"overlayCount": @(ovCnt),
        @"extraCount": @(extraCnt),
        @"summary": summary
    };
}

- (nullable NSDictionary *)createManualBackupWithNote:(nullable NSString *)note error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有写入或恢复操作正在进行中，请稍后再创建备份。");
        return nil;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;

    if (![self ensureBaseGrants]) {
        if (error) *error = SA_MakeErrorCode(1001, @"系统目录读写权限未就绪，未创建备份。");
        return nil;
    }

    NSString *safeRoot = [self safeBackupsRootDir];
    NSFileManager *fm = NSFileManager.defaultManager;
    if (![fm createDirectoryAtPath:safeRoot withIntermediateDirectories:YES attributes:nil error:nil]) {
        if (error) *error = SA_MakeError(@"无法创建 SafeBackups 备份目录。");
        return nil;
    }

    NSDate *now = [NSDate date];
    NSString *stamp = SA_FormatBackupStamp(now, YES);
    NSString *dirName = [NSString stringWithFormat:@"manual_%@_%04x", stamp, (unsigned int)(arc4random() & 0xffff)];
    NSString *destDir = [safeRoot stringByAppendingPathComponent:dirName];
    NSString *trimmedNote = [note stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (!trimmedNote.length) trimmedNote = @"手动备份";

    NSArray *dirs = [self allKnownBackupDirs];
    NSArray *links = [self allKnownBackupLinks];
    NSArray *overlays = [self allKnownBackupOverlays];
    NSArray *extraFiles = [self allKnownBackupExtraFiles];

    NSDictionary *meta = @{
        @"manual_kind": @"safe_manual_v1",
        @"manual_ts": @(now.timeIntervalSince1970),
        @"manual_created_at": SA_FormatBackupStamp(now, NO),
        @"manual_note": trimmedNote,
        @"manual_app_version": [StandaloneEngine appVersionDisplay]
    };

    if (![self recordSnapshotForDirs:dirs links:links overlays:overlays extraFiles:extraFiles metadata:meta backupDir:destDir]) {
        [fm removeItemAtPath:destDir error:nil];
        if (error) *error = SA_MakeErrorCode(1002, @"创建手动安全备份失败（读取或落盘未完成），已清理残留目录。");
        return nil;
    }

    NSDictionary *ver = [self verifyBackupAtPath:destDir];
    if (![ver[@"ok"] boolValue]) {
        [fm removeItemAtPath:destDir error:nil];
        if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份后完整性校验未通过：%@", ver[@"summary"] ?: @""]);
        return nil;
    }

    NSDictionary *summary = [self backupSummaryFromDir:destDir sourceRoot:safeRoot];
    [self log:@"✅ 手动安全备份已保存到：%@（备注：%@，软链 %@ 条，Overlay %@ 个，素材 %@ 个）",
        destDir.lastPathComponent, trimmedNote, summary[@"linkCount"], summary[@"overlayCount"], summary[@"extraFileCount"]];
    return summary;
}

- (BOOL)restoreFromBackupPath:(NSString *)backupPath error:(NSError **)error {
    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];
    if (!SA_IsAllowedBackupDir(backupPath, safeRoot, autoRoot)) {
        if (error) *error = SA_MakeError(@"非法备份路径，已拒绝恢复。");
        return NO;
    }

    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个操作正在进行中，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;

    NSDictionary *ver = [self verifyBackupAtPath:backupPath];
    if (![ver[@"ok"] boolValue]) {
        if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份校验未通过，为保护系统配置已中止恢复：\n%@", ver[@"summary"] ?: @""]);
        return NO;
    }

    if (![self ensureBaseGrants]) {
        if (error) *error = SA_MakeErrorCode(1001, @"系统目录读写权限未就绪，未执行恢复。");
        return NO;
    }

    // 恢复前先自动保存一次回滚安全点，避免选错备份无法反悔
    NSDate *now = [NSDate date];
    NSString *preName = [NSString stringWithFormat:@"pre_restore_%@_%04x", SA_FormatBackupStamp(now, YES), (unsigned int)(arc4random() & 0xffff)];
    NSString *preDir = [autoRoot stringByAppendingPathComponent:preName];
    NSDictionary *preMeta = @{
        @"manual_kind": @"pre_restore_v1",
        @"manual_ts": @(now.timeIntervalSince1970),
        @"manual_created_at": SA_FormatBackupStamp(now, NO),
        @"manual_note": [NSString stringWithFormat:@"恢复 %@ 前自动保存", backupPath.lastPathComponent]
    };
    if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                               links:[self allKnownBackupLinks]
                            overlays:[self allKnownBackupOverlays]
                          extraFiles:[self allKnownBackupExtraFiles]
                            metadata:preMeta
                           backupDir:preDir]) {
        [NSFileManager.defaultManager removeItemAtPath:preDir error:nil];
        if (error) *error = SA_MakeErrorCode(1002, @"恢复前自动保存当前状态失败，为安全起见已取消恢复。");
        return NO;
    }
    [self log:@"══ 已自动保存恢复前安全点：%@，开始恢复备份：%@ ══", preName, backupPath.lastPathComponent];

    NSError *rbErr = nil;
    BOOL ok = [self restoreFromSnapshotDirUnlocked:backupPath error:&rbErr];
    if (ok) {
        [self log:@"✅ 已从备份 %@ 完成恢复！请【手动关机再开机】生效。如需反悔可在备份管理中选择 %@ 恢复。",
            backupPath.lastPathComponent, preName];
        return YES;
    }
    if (error) *error = rbErr ?: SA_MakeError(@"恢复备份未完全成功，请查看运行日志。");
    [self log:@"❌ 从备份 %@ 恢复失败：%@", backupPath.lastPathComponent, error ? (*error).localizedDescription : @"未知"];
    return NO;
}

// 内部无锁实现：写回官方 iPhone17 74.0.2 原生参数、去除跨目录 PRI 重定向并解锁目录
- (BOOL)restoreOfficialCleanFallbackUnlocked:(NSString *)cType slot:(nullable NSString *)useSlot preBackupNameOut:(NSString * __autoreleasing *)preNameOut error:(NSError **)error {
    NSString *title = [self carrierTitleForType:cType];

    NSDictionary *compat = [self deviceCompatibilityWithGrant:YES];
    if (![compat[@"canUseOfficialFallback"] boolValue]) {
        NSString *msg = [NSString stringWithFormat:@"%@（官方纯净兜底底稿为 X80 / iPhone 17 / 74.0.2 参数，不可用于非 X80 机型；如需还原请直接点「恢复配置」或从备份列表选择最早快照）", compat[@"reason"] ?: @"当前机型不支持官方兜底"];
        [self log:@"❌ 官方兜底被机型校验拦截：%@", msg];
        [self recordLastOperationSummary:@"官方兜底恢复" slot:useSlot carrierType:cType ok:NO detail:msg];
        if (error) *error = SA_MakeErrorCode(1010, msg);
        return NO;
    }

    if (![self ensureBaseGrants]) {
        if (error) *error = SA_MakeErrorCode(1001, @"系统目录读写权限未就绪，未执行官方兜底恢复。");
        return NO;
    }

    NSString *baseFile = [cType isEqualToString:@"cbn"]
        ? @"cbn_official_base.plist"
        : [NSString stringWithFormat:@"%@_official_742_clean.plist", cType];
    NSString *basePath = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:baseFile];
    NSDictionary *rawBase = [NSDictionary dictionaryWithContentsOfFile:basePath];
    if (![rawBase isKindOfClass:[NSDictionary class]] || rawBase.count < 20) {
        if (error) *error = SA_MakeError([NSString stringWithFormat:@"App 内置官方底稿 %@ 缺失或损坏，已中止（未改动手机）。", baseFile]);
        return NO;
    }

    // 还原为未改动的官方 74.0.2 参数（保留电信原生 mnc011；移动/联通/广电无 IMSConfig.SIM）
    NSMutableDictionary *officialDict = [rawBase mutableCopy];
    officialDict[@"DerPriFileName"] = @"overrides_V53_V54_V57.der.pri";
    officialDict[@"DerPriFileVersion"] = [self targetPRIVersionForCarrierType:cType];
    officialDict[@"Show5GStandaloneSwitch"] = @NO;
    officialDict[@"Enable5GStandaloneByDefault"] = @YES;
    officialDict[@"ShowVoNRSwitch"] = @NO;
    officialDict[@"SupportsVoNR"] = @YES;
    if (![officialDict[@"DataIndicatorOverrideForNRMmwave"] isKindOfClass:[NSString class]] || ![(NSString *)officialDict[@"DataIndicatorOverrideForNRMmwave"] length]) {
        officialDict[@"DataIndicatorOverrideForNRMmwave"] = @"NRCA";
    }
    if (![cType isEqualToString:@"telecom"] && [officialDict[@"IMSConfig"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *imsD = [officialDict[@"IMSConfig"] mutableCopy];
        [imsD removeObjectForKey:@"SIM"];
        officialDict[@"IMSConfig"] = imsD;
    }

    NSData *xml = [NSPropertyListSerialization dataWithPropertyList:officialDict format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
    if (!xml.length) {
        if (error) *error = SA_MakeError(@"官方纯净底稿序列化 XML 失败。");
        return NO;
    }

    // 恢复前先保存一次安全点，选错也能反悔
    NSString *autoRoot = [self backupsRootDir];
    NSDate *now = [NSDate date];
    NSString *preName = [NSString stringWithFormat:@"pre_restore_%@_%04x", SA_FormatBackupStamp(now, YES), (unsigned int)(arc4random() & 0xffff)];
    NSString *preDir = [autoRoot stringByAppendingPathComponent:preName];
    if (preNameOut) *preNameOut = preName;
    NSDictionary *preMeta = @{
        @"manual_kind": @"pre_restore_v1",
        @"manual_ts": @(now.timeIntervalSince1970),
        @"manual_created_at": SA_FormatBackupStamp(now, NO),
        @"manual_note": [NSString stringWithFormat:@"官方纯净兜底恢复 %@%@ 前自动保存", title, useSlot ? [NSString stringWithFormat:@"（卡 %@）", useSlot] : @""]
    };
    if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                               links:[self allKnownBackupLinks]
                            overlays:[self allKnownBackupOverlays]
                          extraFiles:[self allKnownBackupExtraFiles]
                            metadata:preMeta
                           backupDir:preDir]) {
        [NSFileManager.defaultManager removeItemAtPath:preDir error:nil];
        if (error) *error = SA_MakeErrorCode(1002, @"恢复前自动保存当前状态失败，已安全中止（未改动手机）。");
        return NO;
    }

    [self log:@"══ 开始内置官方纯净底稿兜底恢复：%@%@（安全点：%@）══", title, useSlot ? [NSString stringWithFormat:@" · 卡 %@", useSlot] : @"", preName];

    NSArray *mccList = [self mccmncListForCarrierType:cType];
    NSMutableOrderedSet<NSString *> *targets = [NSMutableOrderedSet orderedSetWithArray:[self existingOverlayPathsForMCCMNCList:mccList]];
    if (useSlot.length) {
        NSArray *sLinks = [self linkPathsForSlot:useSlot];
        NSString *ovPrefix = [SA_NormalizePrivateVar(kOverlayDir) stringByAppendingString:@"/"];
        for (NSString *lp in @[sLinks[2], sLinks[3]]) {
            NSString *absT = SA_ResolvedLinkAbsPath(lp);
            if (!absT.length || ![absT hasPrefix:ovPrefix] || ![absT hasSuffix:@".plist"]) continue;
            struct stat st;
            if (!SA_Lstat(absT, &st) || !S_ISREG(st.st_mode)) continue;
            NSString *bn = absT.lastPathComponent;
            BOOL matchesMine = NO;
            for (NSString *mc in mccList) {
                if ([bn hasPrefix:[NSString stringWithFormat:@"device+carrier+%@+", mc]]) { matchesMine = YES; break; }
            }
            if (matchesMine) [targets addObject:absT];
        }
    }

    NSMutableArray<NSString *> *errs = [NSMutableArray array];
    NSString *posixErr = nil;
    SA_PrepareDirWritable(kOverlayDir, nil, &posixErr);
    wq_grant(kOverlayDir);

    NSUInteger restoredCount = 0;
    for (NSString *tp in targets) {
        struct stat stF;
        if (!SA_Lstat(tp, &stF) || !S_ISREG(stF.st_mode)) continue;
        if (stF.st_flags & UF_IMMUT) chflags(tp.fileSystemRepresentation, stF.st_flags & ~UF_IMMUT);
        wq_grant(tp);
        NSString *we = nil;
        if (!SA_WriteInPlace(tp, xml, &we)) {
            NSString *em = [NSString stringWithFormat:@"写入 %@ 失败：%@", SA_RedactLogPath(tp.lastPathComponent), we ?: @"未知"];
            [self log:@"  ❌ %@", em];
            [errs addObject:em];
            continue;
        }
        chmod(tp.fileSystemRepresentation, 0644);
        chown(tp.fileSystemRepresentation, 501, 501);
        NSDictionary *back = [NSDictionary dictionaryWithContentsOfFile:tp];
        if (![back isKindOfClass:[NSDictionary class]] || back.count != officialDict.count || ![back[@"DerPriFileName"] isEqual:officialDict[@"DerPriFileName"]]) {
            NSString *em = [NSString stringWithFormat:@"%@ 读回校验不一致", SA_RedactLogPath(tp.lastPathComponent)];
            [self log:@"  ❌ %@", em];
            [errs addObject:em];
            continue;
        }
        restoredCount++;
        [self log:@"  ✅ 已还原官方纯净参数：%@（%lu 键，无跨目录 PRI）", SA_RedactLogPath(tp.lastPathComponent), (unsigned long)back.count];
    }
    if (targets.count == 0) {
        [self log:@"  未检测到 %@ 的现有 Overlay 文件（保持目录纯净，由系统自动生成）。", title];
    }

    // 仅把被误指到本工具自建目录的 BundleLinks 归位系统原生官方 bundle（保留卡贴机其它软链）
    NSString *sysBundle = [kSysBundlesRoot stringByAppendingPathComponent:[self bundleNameForCarrierType:cType]];
    NSSet *ownBundleNames = [NSSet setWithArray:@[@"CarrierLab.bundle", @"CMCC5GA.bundle", @"Unicom5GA.bundle", @"CUniqHK5GA.bundle", @"SingTel5GA.bundle", @"Telecom5GA.bundle"]];
    NSArray *slotsToCheck = useSlot.length ? @[useSlot] : @[@"1", @"2"];
    SA_PrepareDirWritable(kBundleLinksDir, nil, nil);
    for (NSString *sl in slotsToCheck) {
        NSArray *slLinks = [self linkPathsForSlot:sl];
        for (NSString *lp in @[slLinks[0], slLinks[1]]) {
            NSString *curLnk = SA_ReadLink(lp) ?: @"";
            if (!curLnk.length) continue;
            BOOL pointsToOwn = NO;
            for (NSString *ob in ownBundleNames) {
                if ([curLnk rangeOfString:ob].location != NSNotFound) { pointsToOwn = YES; break; }
            }
            if (!pointsToOwn) continue;
            if (!SA_ExistsDir(sysBundle)) {
                [self log:@"  提示：系统原生包 %@ 当前不可访问，未改动软链 %@", sysBundle.lastPathComponent, lp.lastPathComponent];
                continue;
            }
            NSString *le = nil;
            if (SA_SafeSymlink(lp, sysBundle, &le)) {
                [self log:@"  ✅ 已将自建目录软链归位系统官方包：%@ -> %@", lp.lastPathComponent, sysBundle.lastPathComponent];
            } else {
                NSString *em = [NSString stringWithFormat:@"归位软链失败 %@：%@", lp.lastPathComponent, le ?: @"未知"];
                [self log:@"  ❌ %@", em];
                [errs addObject:em];
            }
        }
    }

    // 重置对应卡槽手动 PLMN 偏好到「自动」
    if (useSlot.length) {
        [[NSUserDefaults standardUserDefaults] setObject:@"auto" forKey:[NSString stringWithFormat:@"plmn_pref_%@", useSlot]];
        [[NSUserDefaults standardUserDefaults] synchronize];
        [self log:@"  已将卡 %@ 的 PLMN 归属域偏好重置为「自动」。", useSlot];
    }

    // 解锁全部受管理工作目录（0755，去 uchg），让 CommCenter 可自由刷新官方配置
    for (NSString *d in SA_ManagedLockDirs()) {
        if (SA_ExistsDir(d)) {
            NSString *ue = nil;
            SA_ApplyDirMode(d, 0755, NO, &ue);
            struct stat stD;
            if (SA_Lstat(d, &stD)) {
                [self log:@"  解锁目录 %@：mode=%04o, uchg=%@", d.lastPathComponent, stD.st_mode & 07777, (stD.st_flags & UF_IMMUT) ? @"有" : @"无"];
            }
        }
    }

    // 恢复 kCBRoot 原始属性，绝不改变系统根层目录
    NSDictionary *pm = SA_ReadManifestJSON([preDir stringByAppendingPathComponent:@"manifest.json"]);
    NSDictionary *rootRec = pm[@"dirs"][kCBRoot];
    if ([rootRec[@"existed"] boolValue]) {
        wq_grant(kCBRoot);
        chflags(kCBRoot.fileSystemRepresentation, 0);
        chmod(kCBRoot.fileSystemRepresentation, (mode_t)[rootRec[@"mode"] unsignedIntValue]);
        chflags(kCBRoot.fileSystemRepresentation, (unsigned int)[rootRec[@"flags"] unsignedIntValue]);
    }

    if (errs.count > 0) {
        NSArray *shown = (errs.count > 3) ? [errs subarrayWithRange:NSMakeRange(0, 3)] : errs;
        NSString *em = [NSString stringWithFormat:@"官方兜底恢复有 %lu 项失败：%@（安全点：%@）",
            (unsigned long)errs.count, [shown componentsJoinedByString:@"；"], preName];
        [self recordLastOperationSummary:@"官方兜底恢复" slot:useSlot carrierType:cType ok:NO detail:em];
        if (error) *error = SA_MakeError(em);
        return NO;
    }

    [self recordLastOperationSummary:@"官方兜底恢复" slot:useSlot carrierType:cType ok:YES detail:[NSString stringWithFormat:@"已还原 %lu 个 Overlay 并解锁目录", (unsigned long)restoredCount]];
    [self log:@"🎉 %@ 官方纯净兜底恢复完成（还原 %lu 个 Overlay，目录已解锁）。请【手动关机再开机】生效；若需重开 5G/5GA，重启后再点「开启 5G/5GA」。",
        title, (unsigned long)restoredCount];
    return YES;
}

// 内置官方纯净底稿兜底还原：不依赖可能已被旧版污染的 original_baseline
- (BOOL)restoreOfficialCleanFallbackForCarrierType:(NSString *)carrierType slot:(nullable NSString *)slot error:(NSError **)error {
    NSString *cType = carrierType ?: @"";
    if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:cType]) {
        if (error) *error = SA_MakeError(@"港澳漫游或未指定运营商暂无内置官方兜底底稿，请从备份快照还原。");
        return NO;
    }
    NSString *useSlot = slot.length ? [self normalizeSlot:slot] : nil;

    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个写入或恢复操作正在进行中，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;
    return [self restoreOfficialCleanFallbackUnlocked:cType slot:useSlot preBackupNameOut:nil error:error];
}

// 二级强力重置：在官方纯净兜底基础上，清除本工具自建的 *5GA.bundle / CarrierLab.bundle 及失效/自建 prefs 软链
- (BOOL)deepResetCarrierForType:(NSString *)carrierType slot:(nullable NSString *)slot error:(NSError **)error {
    NSString *cType = carrierType ?: @"";
    if (![@[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:cType]) {
        if (error) *error = SA_MakeError(@"港澳漫游或未指定运营商暂无内置官方强力重置底稿，请从备份快照还原。");
        return NO;
    }
    NSString *useSlot = slot.length ? [self normalizeSlot:slot] : nil;

    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个写入或恢复操作正在进行中，请稍候再试。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;

    NSString *preName = nil;
    if (![self restoreOfficialCleanFallbackUnlocked:cType slot:useSlot preBackupNameOut:&preName error:error]) {
        return NO;
    }

    NSString *ownDirName = [self priBundleDirNameForCarrierType:cType];
    NSSet *allowedOwn = [NSSet setWithArray:@[@"CarrierLab.bundle", @"CMCC5GA.bundle", @"Unicom5GA.bundle", @"CUniqHK5GA.bundle", @"SingTel5GA.bundle", @"Telecom5GA.bundle"]];
    NSUInteger removedFiles = 0, removedLinks = 0;

    if ([allowedOwn containsObject:ownDirName]) {
        NSString *ownDir = [SA_NormalizePrivateVar(kCBRoot) stringByAppendingPathComponent:ownDirName];
        NSString *sigDir = [ownDir stringByAppendingPathComponent:@"signatures"];
        for (NSString *dir in @[sigDir, ownDir]) {
            struct stat stD;
            if (!SA_Lstat(dir, &stD) || !S_ISDIR(stD.st_mode) || S_ISLNK(stD.st_mode)) continue;
            SA_PrepareDirWritable(dir, nil, nil);
            NSArray *items = [NSFileManager.defaultManager contentsOfDirectoryAtPath:dir error:nil] ?: @[];
            for (NSString *nm in items) {
                NSString *fp = [dir stringByAppendingPathComponent:nm];
                struct stat stF;
                if (!SA_Lstat(fp, &stF) || S_ISDIR(stF.st_mode)) continue;
                chflags(fp.fileSystemRepresentation, 0);
                if (unlink(fp.fileSystemRepresentation) == 0) removedFiles++;
            }
            chflags(dir.fileSystemRepresentation, 0);
            chmod(dir.fileSystemRepresentation, 0755);
            rmdir(dir.fileSystemRepresentation); // 仅删空目录，绝不 rm -rf
        }
        [self log:@"  强力重置：已清理自建目录 %@（移除 %lu 个文件）", ownDirName, (unsigned long)removedFiles];
    }

    // 仅清理指向已不存在目标（死软链）或指向自建目录的 prefs 软链，绝不动有效系统/卡贴软链
    NSArray *slotsToCheck = useSlot.length ? @[useSlot] : @[@"1", @"2"];
    SA_PrepareDirWritable(kPrefsLinkDir, nil, nil);
    for (NSString *sl in slotsToCheck) {
        NSArray *slLinks = [self linkPathsForSlot:sl];
        for (NSString *lp in @[slLinks[2], slLinks[3]]) {
            NSString *rawT = SA_ReadLink(lp);
            if (!rawT.length) continue;
            NSString *absT = SA_ResolvedLinkAbsPath(lp) ?: @"";
            BOOL pointsToOwn = NO;
            for (NSString *ob in allowedOwn) {
                if ([rawT rangeOfString:ob].location != NSNotFound || [absT rangeOfString:ob].location != NSNotFound) {
                    pointsToOwn = YES;
                    break;
                }
            }
            struct stat stTarget;
            BOOL isDangling = (absT.length > 0 && stat(absT.fileSystemRepresentation, &stTarget) != 0 && errno != EACCES && errno != EPERM);
            if (pointsToOwn || isDangling) {
                if (unlink(lp.fileSystemRepresentation) == 0) {
                    removedLinks++;
                    [self log:@"  强力重置：已移除%@软链 %@ -> %@", isDangling ? @"失效" : @"自建目录", lp.lastPathComponent, SA_RedactLogPath(rawT)];
                }
            }
        }
    }

    [self log:@"🎉 %@ 强力重置完成（安全点：%@，清理文件 %lu 个、失效/自建软链 %lu 条）。请【手动关机再开机】，让系统重建配置。",
        [self carrierTitleForType:cType], preName ?: @"", (unsigned long)removedFiles, (unsigned long)removedLinks];
    return YES;
}

// 清理旧的自动快照（install_* 与 pre_restore_*），始终保留 original_baseline、全部手动备份与最近 keepCount 份自动快照
- (NSDictionary *)cleanupOldAutoBackupsKeepRecent:(NSUInteger)keepCount error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"当前有任务正在执行，请稍后再清理快照。");
        return @{@"ok": @NO, @"removed": @0, @"kept": @0, @"freedBytes": @0ULL};
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;

    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSMutableArray<NSDictionary *> *autos = [NSMutableArray array];
    for (NSString *name in ([fm contentsOfDirectoryAtPath:autoRoot error:nil] ?: @[])) {
        if (![name hasPrefix:@"install_"] && ![name hasPrefix:@"pre_restore_"]) continue;
        NSString *dp = [autoRoot stringByAppendingPathComponent:name];
        if (!SA_IsAllowedBackupDir(dp, safeRoot, autoRoot)) continue;
        NSDictionary *info = [self backupSummaryFromDir:dp sourceRoot:autoRoot];
        if (info) [autos addObject:info];
    }
    [autos sortUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        double t0 = [a[@"ts"] doubleValue], t1 = [b[@"ts"] doubleValue];
        return (t0 > t1) ? NSOrderedAscending : ((t0 < t1) ? NSOrderedDescending : [a[@"id"] compare:b[@"id"]]);
    }];

    NSUInteger removed = 0, kept = 0;
    unsigned long long freed = 0;
    for (NSUInteger i = 0; i < autos.count; i++) {
        NSDictionary *bk = autos[i];
        if (i < keepCount) { kept++; continue; }
        NSString *dp = bk[@"path"];
        if (!SA_IsAllowedBackupDir(dp, safeRoot, autoRoot)) { kept++; continue; }
        unsigned long long sz = [bk[@"totalBytes"] unsignedLongLongValue];
        if ([fm removeItemAtPath:dp error:nil]) {
            removed++;
            freed += sz;
        } else {
            kept++;
        }
    }
    [self log:@"已清理旧自动快照 %lu 份（释放 %llu B），保留最近 %lu 份、原始基线及全部手动备份。",
        (unsigned long)removed, freed, (unsigned long)kept];
    return @{@"ok": @YES, @"removed": @(removed), @"kept": @(kept), @"freedBytes": @(freed)};
}

- (BOOL)deleteBackupAtPath:(NSString *)backupPath error:(NSError **)error {
    NSString *safeRoot = [self safeBackupsRootDir];
    NSString *autoRoot = [self backupsRootDir];
    if (!SA_IsAllowedBackupDir(backupPath, safeRoot, autoRoot)) {
        if (error) *error = SA_MakeError(@"非法备份路径，拒绝删除。");
        return NO;
    }
    if ([[backupPath lastPathComponent] isEqualToString:@"original_baseline"]) {
        if (error) *error = SA_MakeError(@"原始基线备份（original_baseline）受保护，不能删除。");
        return NO;
    }
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"当前有任务正在执行，请稍后再删除备份。");
        return NO;
    }
    __attribute__((cleanup(SA_NSUnlockCleanup))) NSLock *autoCleanupLock = opLockRef;

    NSError *rmErr = nil;
    BOOL ok = [NSFileManager.defaultManager removeItemAtPath:backupPath error:&rmErr];
    if (!ok && error) *error = rmErr ?: SA_MakeError(@"删除备份目录失败。");
    if (ok) [self log:@"已删除备份：%@", backupPath.lastPathComponent];
    return ok;
}

- (nullable NSURL *)exportBackupAtPath:(NSString *)backupPath error:(NSError **)error {
    NSDictionary *ver = [self verifyBackupAtPath:backupPath];
    if (![ver[@"ok"] boolValue]) {
        if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"备份校验未通过，取消导出：%@", ver[@"summary"] ?: @""]);
        return nil;
    }
    NSData *md = [NSData dataWithContentsOfFile:[backupPath stringByAppendingPathComponent:@"manifest.json"]];
    NSDictionary *manifest = md ? [NSJSONSerialization JSONObjectWithData:md options:0 error:nil] : nil;
    if (![manifest isKindOfClass:[NSDictionary class]]) {
        if (error) *error = SA_MakeError(@"读取 manifest.json 失败。");
        return nil;
    }

    NSString *filesDir = [backupPath stringByAppendingPathComponent:@"files"];
    NSMutableDictionary<NSString *, NSString *> *filesB64 = [NSMutableDictionary dictionary];
    for (NSString *section in @[@"links", @"overlays", @"extra_files"]) {
        NSDictionary *dict = [manifest[section] isKindOfClass:[NSDictionary class]] ? manifest[section] : @{};
        for (NSString *k in dict) {
            NSDictionary *rec = dict[k];
            if (![rec isKindOfClass:[NSDictionary class]] || ![rec[@"existed"] boolValue]) continue;
            NSString *rel = rec[@"file"];
            if (!SA_SafeSingleFilename(rel) || filesB64[rel]) continue;
            NSData *raw = [NSData dataWithContentsOfFile:[filesDir stringByAppendingPathComponent:rel]];
            if (!raw) {
                if (error) *error = SA_MakeError([NSString stringWithFormat:@"导出时读取备份文件失败：%@", rel]);
                return nil;
            }
            filesB64[rel] = [raw base64EncodedStringWithOptions:0];
        }
    }

    NSDictionary *bundle = @{
        @"format": @"cbn5ga_backup_bundle_v1",
        @"exported_at": SA_FormatBackupStamp([NSDate date], NO),
        @"name": backupPath.lastPathComponent ?: @"backup",
        @"manifest": manifest,
        @"files_b64": filesB64
    };
    NSData *outData = [NSJSONSerialization dataWithJSONObject:bundle options:NSJSONWritingPrettyPrinted error:nil];
    if (!outData.length) {
        if (error) *error = SA_MakeError(@"打包导出备份 JSON 失败。");
        return nil;
    }
    NSString *outName = [NSString stringWithFormat:@"%@.cbnbackup.json", backupPath.lastPathComponent ?: @"backup"];
    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:outName];
    if (![outData writeToFile:outPath atomically:YES]) {
        if (error) *error = SA_MakeError(@"写入临时导出文件失败。");
        return nil;
    }
    return [NSURL fileURLWithPath:outPath];
}

- (nullable NSDictionary *)importBackupFromURL:(NSURL *)fileURL error:(NSError **)error {
    if (!fileURL) {
        if (error) *error = SA_MakeError(@"未选中有效的备份文件。");
        return nil;
    }
    BOOL scoped = [fileURL startAccessingSecurityScopedResource];
    NSData *raw = nil;
    NSError *readErr = nil;
    @try {
        NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:fileURL.path error:nil];
        unsigned long long sz = [attrs[NSFileSize] unsignedLongLongValue];
        if (sz > 32ULL * 1024ULL * 1024ULL) {
            if (error) *error = SA_MakeError(@"备份文件超过 32 MB 限制，已拒绝导入。");
            return nil;
        }
        raw = [NSData dataWithContentsOfURL:fileURL options:0 error:&readErr];
    } @finally {
        if (scoped) [fileURL stopAccessingSecurityScopedResource];
    }
    if (!raw.length) {
        if (error) *error = readErr ?: SA_MakeError(@"无法读取所选备份文件。");
        return nil;
    }
    NSDictionary *bundle = [NSJSONSerialization JSONObjectWithData:raw options:0 error:nil];
    if (![bundle isKindOfClass:[NSDictionary class]] || ![bundle[@"format"] isEqualToString:@"cbn5ga_backup_bundle_v1"]) {
        if (error) *error = SA_MakeError(@"文件格式不匹配（仅支持本工具导出的 .cbnbackup.json）。");
        return nil;
    }
    NSDictionary *origManifest = [bundle[@"manifest"] isKindOfClass:[NSDictionary class]] ? bundle[@"manifest"] : nil;
    NSDictionary *filesB64 = [bundle[@"files_b64"] isKindOfClass:[NSDictionary class]] ? bundle[@"files_b64"] : @{};
    if (!origManifest || ![origManifest[@"links"] isKindOfClass:[NSDictionary class]] || ![origManifest[@"overlays"] isKindOfClass:[NSDictionary class]]) {
        if (error) *error = SA_MakeError(@"导入包缺少有效的 manifest 数据。");
        return nil;
    }

    NSString *bakMachine = [origManifest[@"hw_machine"] isKindOfClass:[NSString class]] ? origManifest[@"hw_machine"] : @"";
    NSString *curMachine = SA_MachineIdentifier();
    if (bakMachine.length && curMachine.length && ![bakMachine isEqualToString:curMachine]) {
        if (error) *error = SA_MakeErrorCode(1010, [NSString stringWithFormat:@"备份机型（%@）与当前设备（%@）不匹配，已拒绝导入以防写坏基带配置。", bakMachine, curMachine]);
        return nil;
    }

    NSDictionary *origDirs = [origManifest[@"dirs"] isKindOfClass:[NSDictionary class]] ? origManifest[@"dirs"] : @{};
    for (NSString *dirPath in origDirs) {
        if (!SA_IsAllowedBackupTargetPath(dirPath, YES)) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"备份清单包含非白名单目录路径，已拒绝导入：%@", dirPath ?: @""]);
            return nil;
        }
    }
    for (NSString *section in @[@"links", @"overlays", @"extra_files"]) {
        NSDictionary *dict = [origManifest[section] isKindOfClass:[NSDictionary class]] ? origManifest[section] : @{};
        for (NSString *targetPath in dict) {
            if (!SA_IsAllowedBackupTargetPath(targetPath, NO)) {
                if (error) *error = SA_MakeError([NSString stringWithFormat:@"备份清单包含非白名单路径，已拒绝导入：%@", targetPath ?: @""]);
                return nil;
            }
            NSDictionary *rec = dict[targetPath];
            if ([rec isKindOfClass:[NSDictionary class]] && [rec[@"existed"] boolValue] && rec[@"file"]) {
                NSString *rf = rec[@"file"];
                if (!SA_SafeSingleFilename(rf) || ![filesB64[rf] isKindOfClass:[NSString class]]) {
                    if (error) *error = SA_MakeError([NSString stringWithFormat:@"备份包缺少引用文件或文件名非法：%@", rf ?: @""]);
                    return nil;
                }
            }
        }
    }

    NSString *safeRoot = [self safeBackupsRootDir];
    NSFileManager *fm = NSFileManager.defaultManager;
    NSDate *now = [NSDate date];
    NSString *dirName = [NSString stringWithFormat:@"manual_%@_%04x", SA_FormatBackupStamp(now, YES), (unsigned int)(arc4random() & 0xffff)];
    NSString *destDir = [safeRoot stringByAppendingPathComponent:dirName];
    NSString *filesDir = [destDir stringByAppendingPathComponent:@"files"];
    if (![fm createDirectoryAtPath:filesDir withIntermediateDirectories:YES attributes:nil error:nil]) {
        if (error) *error = SA_MakeError(@"无法创建导入备份目录。");
        return nil;
    }

    for (NSString *fname in filesB64) {
        if (!SA_SafeSingleFilename(fname) || ![filesB64[fname] isKindOfClass:[NSString class]]) {
            [fm removeItemAtPath:destDir error:nil];
            if (error) *error = SA_MakeError(@"备份包内文件名非法，已中止导入。");
            return nil;
        }
        NSData *dec = [[NSData alloc] initWithBase64EncodedString:filesB64[fname] options:NSDataBase64DecodingIgnoreUnknownCharacters];
        if (!dec || ![dec writeToFile:[filesDir stringByAppendingPathComponent:fname] atomically:YES]) {
            [fm removeItemAtPath:destDir error:nil];
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"解码或写入备份文件失败：%@", fname]);
            return nil;
        }
    }

    NSMutableDictionary *manifest = [origManifest mutableCopy];
    NSString *origNote = [origManifest[@"manual_note"] isKindOfClass:[NSString class]] ? origManifest[@"manual_note"] : @"导入备份";
    if (![origNote containsString:@"导入"]) origNote = [origNote stringByAppendingString:@"（导入）"];
    manifest[@"manual_kind"] = @"safe_manual_v1";
    manifest[@"manual_ts"] = @(now.timeIntervalSince1970);
    manifest[@"manual_created_at"] = SA_FormatBackupStamp(now, NO);
    manifest[@"manual_note"] = origNote;
    NSData *mj = [NSJSONSerialization dataWithJSONObject:manifest options:NSJSONWritingPrettyPrinted error:nil];
    if (!mj || ![mj writeToFile:[destDir stringByAppendingPathComponent:@"manifest.json"] atomically:YES]) {
        [fm removeItemAtPath:destDir error:nil];
        if (error) *error = SA_MakeError(@"写入导入清单 manifest.json 失败。");
        return nil;
    }

    NSDictionary *ver = [self verifyBackupAtPath:destDir];
    if (![ver[@"ok"] boolValue]) {
        [fm removeItemAtPath:destDir error:nil];
        if (error) *error = SA_MakeErrorCode(1005, [NSString stringWithFormat:@"导入后完整性校验失败：%@", ver[@"summary"] ?: @""]);
        return nil;
    }
    [self log:@"✅ 已导入并校验通过外部备份：%@（%@）", dirName, origNote];
    return [self backupSummaryFromDir:destDir sourceRoot:safeRoot];
}

// 通用四件套素材规格（广电沿用已验证的 CarrierLab.bundle；移动/联通/电信用各自独立的目录，彻底隔离）
- (NSArray<NSDictionary *> *)bundledAssetsSpecForCarrierType:(NSString *)type {
    if ([type isEqualToString:@"cbn"] || type.length == 0) return [self bundledAssetsSpec];
    NSString *dirName = [self priBundleDirNameForCarrierType:type];
    if (!dirName.length) return @[];
    NSString *dir = [kCBRoot stringByAppendingPathComponent:dirName];
    NSString *sig = [dir stringByAppendingPathComponent:@"signatures"];
    if ([type isEqualToString:@"cmcc"]) {
        return @[
            @{@"src": @"cmcc_bundle_carrier.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.plist"], @"sha": @"db7a12c50c3044d3830aa1309b3290fd520d325950a20f4ef6f1b32360d5950f"},
            @{@"src": @"cmcc_bundle_info.plist", @"dst": [dir stringByAppendingPathComponent:@"Info.plist"], @"sha": @"079d770bc7b2681bd4cb0936943059036234ad73f80915e5bada5746ffaf3dc0"},
            @{@"src": @"cmcc_bundle_root_override.plist", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"5a61c5cee6feda16f33fb074d302adf2980a19b86cdc5a044945a0ef0eaeade6"},
            @{@"src": @"cmcc_pri.der.pri", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": @"96809ec751f10f285efde96d8a0dc4196e63ac620345acc27b6b6e744caf55bc"},
            @{@"src": @"cmcc_sig_common.plist", @"dst": [sig stringByAppendingPathComponent:@"common.plist"], @"sha": @"7f0febb183e3bca93169700e4aa541e7a82f4f3fd64966b900b0945a790bd7d3"},
            @{@"src": @"cmcc_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"5b548d1697ed05088692022f0f53b683709f0940c36af1f1a30485c645559ba7"},
            @{@"src": @"cmcc_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": @"5b548d1697ed05088692022f0f53b683709f0940c36af1f1a30485c645559ba7"}
        ];
    }
    if ([type isEqualToString:@"unicom"]) {
        return @[
            @{@"src": @"unicom_bundle_carrier.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.plist"], @"sha": @"e37359f8f4ad5897d88652f339ae942b1d798a3d6b6199a443132e819a6bbd90"},
            @{@"src": @"unicom_bundle_info.plist", @"dst": [dir stringByAppendingPathComponent:@"Info.plist"], @"sha": @"ddbfcabe01a33d0841c27d8490c0bdc6809f0c568661e75ff10b5f8acd4fff33"},
            @{@"src": @"unicom_bundle_root_override.plist", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"b26cd11c8247d356baeee8e9207eed1792aadc9ba06d75517e89f0f16d8fc04f"},
            @{@"src": @"unicom_pri.der.pri", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": @"e6616fef9639f626bed1f787551909271a942def1047486206e493e35d83c98c"},
            @{@"src": @"unicom_sig_common.plist", @"dst": [sig stringByAppendingPathComponent:@"common.plist"], @"sha": @"e551a1b617b8be60e5b8cf3df949bc93066792c6d43aaa6cb3ad8aa6134405d5"},
            @{@"src": @"unicom_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"0634ca104c40562a2aca41df4393998c7ad45a214f5332a1c801395f5d03f3b6"},
            @{@"src": @"unicom_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": @"0634ca104c40562a2aca41df4393998c7ad45a214f5332a1c801395f5d03f3b6"}
        ];
    }
    if ([type isEqualToString:@"cuniq"]) {
        return @[
            @{@"src": @"cuniq_bundle_carrier.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.plist"], @"sha": @"3452217b75863ecfd74c40c5c946cf4142ae67e41f0fd30e5c0e79f0b2796ecb"},
            @{@"src": @"cuniq_bundle_info.plist", @"dst": [dir stringByAppendingPathComponent:@"Info.plist"], @"sha": @"1221d025cded18532277729858878c0005913c2fbb231281c2e00fc70aabc660"},
            @{@"src": @"cuniq_bundle_root_override.plist", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"9c9b50250ee615998b8d1004569278d81b23f6e5b22c7bb28bacd81c6bd25e38"},
            @{@"src": @"cuniq_pri.der.pri", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": @"162bef843f671eb2e8187e09b2b4c21d9f13352869d80590d93b16d4ae0f7506"},
            @{@"src": @"cuniq_sig_common.plist", @"dst": [sig stringByAppendingPathComponent:@"common.plist"], @"sha": @"a5db49f6d9b5dc9f9532724cc9c14a8dbd816bab0574e3149ab6f3372195670f"},
            @{@"src": @"cuniq_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"2b2dcca173c22ead25262f5ae2b2a0b32fa90f2ee9657e52e0cce676c9823020"},
            @{@"src": @"cuniq_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": @"2b2dcca173c22ead25262f5ae2b2a0b32fa90f2ee9657e52e0cce676c9823020"}
        ];
    }
    if ([type isEqualToString:@"singtel"]) {
        return @[
            @{@"src": @"singtel_bundle_carrier.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.plist"], @"sha": @"8139b7c998a555e0f51ae4e5ef827fde64d19706d37543404de8f706fa5c4ffb"},
            @{@"src": @"singtel_bundle_info.plist", @"dst": [dir stringByAppendingPathComponent:@"Info.plist"], @"sha": @"5ef53148a50bd41c1ba6bb3f29613b4e8680157b7204fd76965e0c97639055f5"},
            @{@"src": @"singtel_bundle_root_override.plist", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"88ae39ce0139a6a520fa0434dd14f0eae2c8d448268c1ec85092cb3e5360d71a"},
            @{@"src": @"singtel_pri.der.pri", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": @"7e0c1d8276aeda3b5383c98ef6f12fc39bd287592db5e970966fbf37bc2d70c5"},
            @{@"src": @"singtel_sig_common.plist", @"dst": [sig stringByAppendingPathComponent:@"common.plist"], @"sha": @"dcd170acd04f5b210572e444a41cb72ed3d8ac43a33c3ef8e242ae0ece180642"},
            @{@"src": @"singtel_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"2a0f2286c364be2a3303516efb7ec55aedd36b82f6a98b25a858b03ba0cb0325"},
            @{@"src": @"singtel_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": @"2a0f2286c364be2a3303516efb7ec55aedd36b82f6a98b25a858b03ba0cb0325"}
        ];
    }
    if ([type isEqualToString:@"telecom"]) {
        return @[
            @{@"src": @"telecom_bundle_carrier.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.plist"], @"sha": @"cf13d1e62d7ba1ca18274b533c005d7382de8f8af7ba6491f58ef20e3ccd27be"},
            @{@"src": @"telecom_bundle_info.plist", @"dst": [dir stringByAppendingPathComponent:@"Info.plist"], @"sha": @"eaa165807e3a7825305a0eb4d6823f1fd2893f2cc4485b3f97db28f47290488c"},
            @{@"src": @"telecom_bundle_root_override.plist", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"b9c90bdddb9811d1ee7eed8844f2bfec8657c2398ca4b0889b7d034492c098d5"},
            @{@"src": @"telecom_pri.der.pri", @"dst": [dir stringByAppendingPathComponent:@"overrides_V53_V54_V57.der.pri"], @"sha": @"d0cfab57722bdd415f9f3c131255aed1c853fd0cb0827b1547dcb8ea68c75b72"},
            @{@"src": @"telecom_sig_common.plist", @"dst": [sig stringByAppendingPathComponent:@"common.plist"], @"sha": @"da94d2e0add29ad65ce0f93aab2bc205b5ac95eb9ff2ee1446c724042dbe1db8"},
            @{@"src": @"telecom_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V53_V54_V57.plist"], @"sha": @"bc45c382f9140f59308f058654cdaf75920d040c871feea0376fe761a41647d2"},
            @{@"src": @"telecom_sig_override.plist", @"dst": [sig stringByAppendingPathComponent:@"overrides_V64AP.plist"], @"sha": @"bc45c382f9140f59308f058654cdaf75920d040c871feea0376fe761a41647d2"},
            @{@"src": @"telecom_bundle_eri.plist", @"dst": [dir stringByAppendingPathComponent:@"ERI.plist"], @"sha": @"9c16d5b6967baaa7b51e1db154696b8a8445e5030141e2e7a77ac0fbb3e11215"},
            @{@"src": @"telecom_bundle_loctable.plist", @"dst": [dir stringByAppendingPathComponent:@"carrier.loctable"], @"sha": @"c61fced171019ccc3a2320559dac18e6328d18c192a1a023d584785ff0437372"}
        ];
    }
    return @[];
}

- (NSDictionary *)officialBaseDictForCarrierType:(NSString *)type {
    NSString *key = ([type isEqualToString:@"cbn"] || type.length == 0) ? @"cbn" : type;
    NSString *baseName = ([key isEqualToString:@"cuniq"] || [key isEqualToString:@"singtel"])
        ? [NSString stringWithFormat:@"%@_official_742_clean.plist", key]
        : [NSString stringWithFormat:@"%@_official_base.plist", key];
    NSString *p = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:baseName];
    NSDictionary *d = [NSDictionary dictionaryWithContentsOfFile:p];
    return ([d isKindOfClass:[NSDictionary class]] && d.count > 5) ? d : nil;
}

// 安全创建/替换软链：拒绝删除任何非软链实体；优先临时软链 + rename 原子替换，失败再退回 SA_EnsureSymlink
static BOOL SA_SafeSymlink(NSString *linkPath, NSString *targetPath, NSString **errOut) {
    struct stat st;
    if (SA_Lstat(linkPath, &st) && !S_ISLNK(st.st_mode)) {
        if (errOut) *errOut = [NSString stringWithFormat:@"软链位置存在实体文件/目录（非软链），拒绝覆盖：%@", linkPath];
        return NO;
    }
    NSString *cur = SA_ReadLink(linkPath);
    if (cur && [cur isEqualToString:targetPath]) return YES;

    NSString *dir = [linkPath stringByDeletingLastPathComponent];
    NSString *tmp = [dir stringByAppendingPathComponent:[NSString stringWithFormat:@".sa_lnk_%d_%u", getpid(), arc4random()]];
    unlink(tmp.fileSystemRepresentation);
    if (symlink(targetPath.fileSystemRepresentation, tmp.fileSystemRepresentation) == 0) {
        if (rename(tmp.fileSystemRepresentation, linkPath.fileSystemRepresentation) == 0) {
            NSString *now = SA_ReadLink(linkPath);
            if (now && [now isEqualToString:targetPath]) return YES;
        }
        unlink(tmp.fileSystemRepresentation);
    }
    return SA_EnsureSymlink(linkPath, targetPath, errOut);
}

// 非广电（移动/联通/电信）专属 5G/5GA 安装（v1.2.3：真机实测修正版，严格对齐广电已验证架构）：
// 根因回顾：1.2.1 用缺了 IMSConfig.Signaling 的合并底稿覆盖了 73.0，并把官方 Show5GStandaloneSwitch/ShowVoNRSwitch
// 从 False 强改成 True，同时只改 73.0 漏改 74.0.2、把 Carrier1Bundle 软链改到自建目录，引发 personality mismatch 与掉回 4G。
// 本版修复：
// 1) 以内置「手机未动过的官方 74.0.2 原文件 63 键纯净底稿」统一恢复本运营商 Overlay，两份文件最终内容 100% 一致；
// 2) 只在官方 63 键上原地写入 DerPriFileVersion 与 DerPriFileName 两键（NRCA 官方底稿已自带，保持官方值不动），共 65 键；
// 3) CarrierBundle/OperatorBundle 软链若被误改到自建目录，一律恢复回系统原生官方 bundle；已有 plist 软链坚决不动。
- (BOOL)installOtherCarrierForSlot:(NSString *)s carrierType:(NSString *)cType error:(NSError **)error {
    NSLock *opLockRef = _opLock;
    if (![opLockRef tryLock]) {
        if (error) *error = SA_MakeError(@"已有另一个写入或恢复操作正在进行中，请稍候再试。");
        return NO;
    }
    @try {
        NSDictionary *info = [self carrierInfoForSlot:s forcedType:cType];
        NSArray *spec = [self bundledAssetsSpecForCarrierType:cType];
        [self log:@"══ 开始写入 %@（卡 %@）5G/5GA 方案（v%@ build %@）══", info[@"title"], s, [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString]];
        [self log:@"开源免费 (GPL-3.0-or-later) · 作者 biglod <biglod@163.com> · https://github.com/biglod/iphone18promax5ga"];

        if (![@[@"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"] containsObject:cType] || spec.count == 0) {
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"未找到 %@ 的内置官方参数素材，已安全中止（未做任何改动）。", info[@"title"] ?: @"该运营商"]);
            return NO;
        }
        if (![self ensureBaseGrants]) {
            if (error) *error = SA_MakeErrorCode(1001, @"系统目录读写权限未就绪，未改动任何文件。");
            return NO;
        }

        // 读取内置官方纯净底稿：移动为手机原件 63 键；联通/电信为官方 carrier.plist 与 overrides 深度合并（完整保留 IMSConfig.Signaling）生成的官方原貌
        NSString *cleanBaseName = [NSString stringWithFormat:@"%@_official_742_clean.plist", cType];
        NSString *cleanBasePath = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:cleanBaseName];
        NSDictionary *cleanBase = [NSDictionary dictionaryWithContentsOfFile:cleanBasePath];
        if (![cleanBase isKindOfClass:[NSDictionary class]] || cleanBase.count < 20) {
            if (error) *error = SA_MakeError(@"内置官方纯净底稿读取失败，已安全中止（未改动手机文件）。");
            return NO;
        }

        [self reportProgress:0 total:5 title:@"① 收集本运营商 Overlay 并核对软链"];
        NSArray *myLinksAll = [self linkPathsForSlot:s];
        NSArray *myLinks = [myLinksAll subarrayWithRange:NSMakeRange(0, 4)];
        NSString *otherS = [s isEqualToString:@"2"] ? @"1" : @"2";
        NSMutableSet *mccSet = [NSMutableSet setWithArray:[self mccmncListForCarrierType:cType]];
        for (NSString *m in (info[@"mccmncList"] ?: @[])) [mccSet addObject:m];
        if (info[@"mccmnc"]) [mccSet addObject:info[@"mccmnc"]];
        NSArray *mccList = mccSet.allObjects;

        // 保护异网副卡正在引用的 Overlay；若另一张卡同属本运营商（如双卡移动共享 46000 Overlay），绝不跳过，确保两卡引用文件全部同步更新
        BOOL otherSameCarrier = [[self carrierTypeForSlotAuto:otherS] isEqualToString:cType];
        NSMutableSet *otherRefs = [NSMutableSet set];
        for (NSString *lp in [self linkPathsForSlot:otherS]) {
            NSString *absT = SA_ResolvedLinkAbsPath(lp);
            if (!absT.length) continue;
            NSString *bn = absT.lastPathComponent;
            BOOL matchesMyMCC = NO;
            if ([bn hasPrefix:@"device+carrier+"] && [bn hasSuffix:@".plist"]) {
                for (NSString *mc in mccList) {
                    if (SA_OverlayNameMatchesMCC(bn, mc)) { matchesMyMCC = YES; break; }
                }
            }
            if (matchesMyMCC) {
                otherSameCarrier = YES;
                continue;
            }
            [otherRefs addObject:absT];
        }
        if (otherSameCarrier) {
            [self log:@"检测到双卡同运营商（卡 %@ 与卡 %@ 共享%@ Overlay），已将共享 Overlay 纳入同步写入，防止副卡漏写卡 LTE。", s, otherS, info[@"title"]];
        }

        NSString *priDir = [kCBRoot stringByAppendingPathComponent:[self priBundleDirNameForCarrierType:cType]];
        NSString *sigDir = [priDir stringByAppendingPathComponent:@"signatures"];
        NSString *priRel = [self priRelPathForCarrierType:cType];

        for (NSString *lp in myLinks) {
            struct stat st;
            if (SA_Lstat(lp, &st) && !S_ISLNK(st.st_mode)) {
                if (error) *error = SA_MakeError([NSString stringWithFormat:@"位置 %@ 是实体文件或目录（非软链），出于安全已中止，未改动。", lp]);
                return NO;
            }
        }

        NSString *cpCurAbs = SA_ResolvedLinkAbsPath(myLinks[2]);
        NSString *opCurAbs = SA_ResolvedLinkAbsPath(myLinks[3]);
        [self log:@"本卡当前软链：\n  %@ -> %@\n  %@ -> %@\n  %@ -> %@\n  %@ -> %@",
            [(NSString *)myLinks[0] lastPathComponent], SA_ReadLink(myLinks[0]).length ? SA_RedactLogPath(SA_ReadLink(myLinks[0])) : @"(无)",
            [(NSString *)myLinks[1] lastPathComponent], SA_ReadLink(myLinks[1]).length ? SA_RedactLogPath(SA_ReadLink(myLinks[1])) : @"(无)",
            [(NSString *)myLinks[2] lastPathComponent], SA_ReadLink(myLinks[2]).length ? SA_RedactLogPath(SA_ReadLink(myLinks[2])) : @"(无)",
            [(NSString *)myLinks[3] lastPathComponent], SA_ReadLink(myLinks[3]).length ? SA_RedactLogPath(SA_ReadLink(myLinks[3])) : @"(无)"];

        NSMutableSet *targetSet = [NSMutableSet set];
        struct stat stTmp;
        for (NSString *rp in @[cpCurAbs ?: @"", opCurAbs ?: @""]) {
            if (!rp.length || [otherRefs containsObject:rp]) continue;
            if ([rp hasPrefix:[kOverlayDir stringByAppendingString:@"/"]] && [rp hasSuffix:@".plist"]) {
                if (SA_Lstat(rp, &stTmp) && S_ISREG(stTmp.st_mode)) [targetSet addObject:rp];
            }
        }
        wq_grant(kOverlayDir);
        NSArray *ovFiles = [NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[];
        for (NSString *f in ovFiles) {
            if (![f hasPrefix:@"device+carrier+"] || ![f hasSuffix:@".plist"]) continue;
            BOOL matchMCC = NO;
            for (NSString *mc in mccList) {
                if (SA_OverlayNameMatchesMCC(f, mc)) { matchMCC = YES; break; }
            }
            if (!matchMCC) continue;
            NSString *fp = [kOverlayDir stringByAppendingPathComponent:f];
            if ([otherRefs containsObject:fp]) continue;
            if (SA_Lstat(fp, &stTmp) && S_ISREG(stTmp.st_mode)) [targetSet addObject:fp];
        }
        // 动态收集需统一写入的 Overlay 版本号：预设 73.0 / 74.0 / 74.0.2 + 当前软链与已有同运营商文件中出现的版本（兼容未来 iOS 升级如 74.1 / 75.0），
        // 且在下方 ovBakSet 之前加入，保证新建文件被写前快照记录为 existed=NO、回滚时精确清理。
        NSString *hwCode = [self detectHardwareCode] ?: @"V64";
        NSMutableOrderedSet<NSString *> *ensuredVersions = [cType isEqualToString:@"singtel"]
            ? [NSMutableOrderedSet orderedSetWithArray:@[@"74.0"]]
            : [NSMutableOrderedSet orderedSetWithArray:@[@"73.0", @"74.0", @"74.0.2"]];
        for (NSString *rp in @[cpCurAbs ?: @"", opCurAbs ?: @""]) {
            NSString *v = SA_ExtractOverlayVersion(rp.lastPathComponent);
            if (v.length) [ensuredVersions addObject:v];
        }
        for (NSString *ep in targetSet.allObjects) {
            NSString *v = SA_ExtractOverlayVersion(ep.lastPathComponent);
            if (v.length) [ensuredVersions addObject:v];
        }
        NSMutableSet *mccToEnsure = [NSMutableSet set];
        if ([mccList containsObject:info[@"mccmnc"]]) [mccToEnsure addObject:info[@"mccmnc"]];
        NSString *simMc = info[@"simMCCMNC"] ?: @"";
        if ([mccList containsObject:simMc]) [mccToEnsure addObject:simMc];
        for (NSString *m in mccToEnsure) {
            for (NSString *ver in ensuredVersions) {
                NSString *fp = [kOverlayDir stringByAppendingPathComponent:[NSString stringWithFormat:@"device+carrier+%@+%@+%@.plist", m, hwCode, ver]];
                if ([otherRefs containsObject:fp]) continue;
                struct stat stF2;
                if (!SA_Lstat(fp, &stF2) || S_ISREG(stF2.st_mode)) [targetSet addObject:fp];
            }
        }
        NSMutableArray *shortNames = [NSMutableArray array];
        for (NSString *tp in [targetSet.allObjects sortedArrayUsingSelector:@selector(compare:)]) [shortNames addObject:SA_RedactLogPath(tp.lastPathComponent)];
        [self log:@"已收集 Overlay 目标 %lu 个（%@）：%@",
            (unsigned long)targetSet.count, [ensuredVersions.array componentsJoinedByString:@"/"],
            [shortNames componentsJoinedByString:@", "]];

        [self reportProgress:1 total:5 title:@"② 保存写入前完整快照（可随时回滚）"];
        NSString *root = [self backupsRootDir];
        NSString *baseDir = [root stringByAppendingPathComponent:@"original_baseline"];
        NSFileManager *fm = NSFileManager.defaultManager;

        NSMutableSet *allLinkSet = [NSMutableSet set];
        [allLinkSet addObjectsFromArray:[self linkPathsForSlot:@"1"]];
        [allLinkSet addObjectsFromArray:[self linkPathsForSlot:@"2"]];

        NSMutableSet *ovBakSet = [NSMutableSet setWithArray:targetSet.allObjects];
        for (NSString *p in @[cpCurAbs ?: @"", opCurAbs ?: @""]) {
            if (p.length && SA_Lstat(p, &stTmp) && S_ISREG(stTmp.st_mode)) [ovBakSet addObject:p];
        }
        for (NSString *p in [self existingOverlayPathsForMCCMNCList:mccList]) {
            if (SA_Lstat(p, &stTmp) && S_ISREG(stTmp.st_mode)) [ovBakSet addObject:p];
        }
        NSArray *extraBak = [spec valueForKey:@"dst"];
        NSArray *dirsSnap = @[kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir, kQPEDir, priDir, sigDir];

        if (![fm fileExistsAtPath:[baseDir stringByAppendingPathComponent:@"manifest.json"]]) {
            if (![self recordSnapshotForDirs:[self allKnownBackupDirs]
                                       links:[self allKnownBackupLinks]
                                    overlays:[self allKnownBackupOverlays]
                                  extraFiles:[self allKnownBackupExtraFiles]
                                    backupDir:baseDir]) {
                if (error) *error = SA_MakeErrorCode(1002, @"原始基线备份保存失败，已安全中止（未写入任何文件）。");
                return NO;
            }
        }
        NSString *ts = [NSString stringWithFormat:@"%f", [NSDate date].timeIntervalSince1970];
        NSString *snapDir = [root stringByAppendingPathComponent:[@"install_" stringByAppendingString:ts]];
        int seq = 0;
        while ([fm fileExistsAtPath:snapDir]) {
            seq++;
            snapDir = [root stringByAppendingPathComponent:[NSString stringWithFormat:@"install_%@_%d", ts, seq]];
        }
        NSDictionary *snapMeta = @{@"slot": s, @"carrier_type": cType};
        if (![self recordSnapshotForDirs:dirsSnap links:allLinkSet.allObjects overlays:ovBakSet.allObjects extraFiles:extraBak metadata:snapMeta backupDir:snapDir]) {
            if (error) *error = SA_MakeErrorCode(1002, @"本次写入前快照保存失败，已安全中止（未写入任何文件）。");
            return NO;
        }
        [self log:@"✅ 写前快照已保存：%@", snapDir.lastPathComponent];

        NSMutableArray *createdFiles = [NSMutableArray array];
        NSMutableArray *createdDirs = [NSMutableArray array];
        for (NSString *lp in allLinkSet) {
            struct stat st; if (!SA_Lstat(lp, &st)) [createdFiles addObject:lp];
        }
        for (NSString *p in ovBakSet) {
            struct stat st; if (!SA_Lstat(p, &st) && ![createdFiles containsObject:p]) [createdFiles addObject:p];
        }
        for (NSDictionary *a in spec) {
            struct stat st; if (!SA_Lstat(a[@"dst"], &st) && ![createdFiles containsObject:a[@"dst"]]) [createdFiles addObject:a[@"dst"]];
        }

        NSString *posixErr = nil;
        BOOL ok = YES;
        NSString *failReason = nil;

        // 第 3 步：写入本运营商官方 PRI 与签名素材（仅作 DerPri 指向载体）
        if (ok) {
            [self reportProgress:2 total:5 title:[NSString stringWithFormat:@"③ 写入%@官方 PRI 与签名", info[@"title"]]];
            SA_PrepareDirWritable(kCBRoot, nil, &posixErr);
            if (!SA_PrepareDirWritable(priDir, createdDirs, &posixErr)) { ok = NO; failReason = posixErr ?: @"参数目录准备失败"; }
            if (ok && !SA_PrepareDirWritable(sigDir, createdDirs, &posixErr)) { ok = NO; failReason = posixErr ?: @"签名目录准备失败"; }

            if (ok) {
                for (NSDictionary *sp in spec) {
                    NSString *assetErr = nil;
                    NSData *srcData = SA_LoadAndVerifyBundledAsset(sp[@"src"], sp[@"sha"], &assetErr);
                    if (!srcData) {
                        ok = NO; failReason = assetErr ?: [NSString stringWithFormat:@"App 内置官方素材 %@ 校验失败", sp[@"src"]];
                        break;
                    }
                    NSString *dst = sp[@"dst"];
                    NSData *cur = [NSData dataWithContentsOfFile:dst];
                    if (cur.length && [SA_SHA256Hex(cur) isEqualToString:sp[@"sha"]]) {
                        [self log:@"  素材已在位且 SHA256 一致，跳过：%@", dst.lastPathComponent];
                        continue;
                    }
                    struct stat stF;
                    if (SA_Lstat(dst, &stF) && (stF.st_flags & UF_IMMUT)) chflags(dst.fileSystemRepresentation, stF.st_flags & ~UF_IMMUT);
                    if (!SA_WriteInPlace(dst, srcData, &posixErr)) {
                        ok = NO; failReason = [NSString stringWithFormat:@"写入素材 %@ 失败：%@", dst.lastPathComponent, posixErr ?: @""];
                        break;
                    }
                    chmod(dst.fileSystemRepresentation, 0644);
                    chown(dst.fileSystemRepresentation, 501, 501);
                    [self log:@"  ✅ 已写入官方素材：%@", dst.lastPathComponent];
                }
            }
            if (ok) {
                chmod(priDir.fileSystemRepresentation, 0755);
                chmod(sigDir.fileSystemRepresentation, 0755);
                chflags(priDir.fileSystemRepresentation, 0);
                chflags(sigDir.fileSystemRepresentation, 0);
            }
        }

        // 第 4 步：用官方 63 键纯净底稿 + DerPri 两键统一所有本卡 Overlay（确保 73.0 与 74.0.2 完全一致）
        NSMutableArray *ovWriteList = [NSMutableArray arrayWithArray:[targetSet.allObjects sortedArrayUsingSelector:@selector(compare:)]] ?: [NSMutableArray array];
        if (cpCurAbs.length && [ovWriteList containsObject:cpCurAbs]) {
            [ovWriteList removeObject:cpCurAbs];
            [ovWriteList insertObject:cpCurAbs atIndex:0];
        }
        NSString *hw = [self detectHardwareCode] ?: @"V64";
        NSString *mcc = [info[@"mccmnc"] length] ? info[@"mccmnc"] : ([mccList.firstObject length] ? mccList.firstObject : @"46000");
        if (ok && ovWriteList.count == 0) {
            NSString *candName = [NSString stringWithFormat:@"device+carrier+%@+%@+73.0.plist", mcc, hw];
            NSString *candPath = [kOverlayDir stringByAppendingPathComponent:candName];
            [ovWriteList addObject:candPath];
            [createdFiles addObject:candPath];
        }
        NSString *targetOverlay = ovWriteList.firstObject ?: cpCurAbs;

        if (ok) {
            [self reportProgress:3 total:5 title:@"④ 用官方纯净底稿写入 Overlay（含 SA/VoNR/NRCA 开关与 DerPri）"];
            NSMutableDictionary *finalDict = [cleanBase mutableCopy];
            [finalDict removeObjectForKey:@"DerPriFileVersion"];
            [finalDict removeObjectForKey:@"DerPriFileName"];

            // DerPriFileVersion 严格取官方 bundle overrides 原值（大陆 6.2.162 / CUniq HK 0.1.161 / Singtel 6.2.161），DerPriFileName 指向已写入官方 PRI 原字节的载体目录
            NSString *officialPriVer = [self targetPRIVersionForCarrierType:cType];
            for (NSDictionary *sp in spec) {
                if ([sp[@"src"] hasSuffix:@"_bundle_root_override.plist"]) {
                    NSString *opPath = [[NSBundle mainBundle].bundlePath stringByAppendingPathComponent:sp[@"src"]];
                    NSDictionary *ovPl = [NSDictionary dictionaryWithContentsOfFile:opPath];
                    if ([ovPl[@"DerPriFileVersion"] isKindOfClass:[NSString class]]) officialPriVer = ovPl[@"DerPriFileVersion"];
                    break;
                }
            }
            finalDict[@"DerPriFileVersion"] = officialPriVer;
            finalDict[@"DerPriFileName"] = priRel;

            BOOL plmnManual = [info[@"plmnManual"] boolValue];
            if (plmnManual) {
                // 用户手动指定 PLMN：精确对齐 IMS 归属域 CarrierDomain 与 SupportedSIMs（移动/联通/电信通用）
                NSString *useMcc = info[@"mccmnc"] ?: @"";
                if (useMcc.length >= 5) {
                    NSString *mcc3 = [useMcc substringToIndex:3];
                    NSInteger mncInt = [[useMcc substringFromIndex:3] integerValue];
                    NSString *mnc3 = [NSString stringWithFormat:@"%03ld", (long)mncInt];
                    NSString *domain = [NSString stringWithFormat:@"ims.mnc%@.mcc%@.3gppnetwork.org", mnc3, mcc3];

                    if ([finalDict[@"SupportedSIMs"] isKindOfClass:[NSArray class]] && ![finalDict[@"SupportedSIMs"] containsObject:useMcc]) {
                        NSMutableArray *simsArr = [finalDict[@"SupportedSIMs"] mutableCopy];
                        [simsArr insertObject:useMcc atIndex:0];
                        finalDict[@"SupportedSIMs"] = simsArr;
                    }

                    NSMutableDictionary *imsD = [finalDict[@"IMSConfig"] isKindOfClass:[NSDictionary class]] ? [finalDict[@"IMSConfig"] mutableCopy] : [NSMutableDictionary dictionary];
                    NSMutableDictionary *imsSim = [imsD[@"SIM"] isKindOfClass:[NSDictionary class]] ? [imsD[@"SIM"] mutableCopy] : [NSMutableDictionary dictionary];
                    imsSim[@"impuFormat"] = @[@"imsi@carrierDomain"];
                    imsSim[@"impiFormat"] = @"imsi@carrierDomain";
                    imsSim[@"CarrierDomain"] = domain;
                    imsD[@"SIM"] = imsSim;
                    finalDict[@"IMSConfig"] = imsD;
                    [self log:@"  已按手动指定 PLMN（%@）精确写入 IMS 归属域：%@", useMcc, domain];
                }
            } else {
                // 自动模式：严格保留官方底稿原生 IMS 结构，不硬编码 CarrierDomain（防止移动 46002/46007/46008 或联通 46009 / CUniq HK / Singtel 等号码因写死归属域导致无法打电话）
                if (([cType isEqualToString:@"unicom"] || [cType isEqualToString:@"cmcc"] || [cType isEqualToString:@"cuniq"] || [cType isEqualToString:@"singtel"]) && [finalDict[@"IMSConfig"] isKindOfClass:[NSDictionary class]]) {
                    NSMutableDictionary *imsD = [finalDict[@"IMSConfig"] mutableCopy];
                    [imsD removeObjectForKey:@"SIM"];
                    finalDict[@"IMSConfig"] = imsD;
                    [self log:@"  %@自动模式：对齐官方原生 IMS 配置（移除硬编码 CarrierDomain），由系统按 SIM 真实 IMSI 自动匹配归属域。", info[@"title"] ?: @""];
                } else {
                    [self log:@"  自动模式：保留官方底稿原生 IMS 归属域参数（未手动指定 PLMN）。"];
                }
            }

            // 显式强制开启独立 5G 开关、独立 5G 语音（VoNR）开关与默认 SA，并确保 5GA (NRCA) 标识存在
            finalDict[@"Show5GStandaloneSwitch"] = @YES;
            finalDict[@"Enable5GStandaloneByDefault"] = @YES;
            finalDict[@"ShowVoNRSwitch"] = @YES;
            finalDict[@"SupportsVoNR"] = @YES;
            if ([cType isEqualToString:@"singtel"] && ![NSUserDefaults.standardUserDefaults objectForKey:@"nr_icon_pref"]) {
                // 未手动选择图标时保留 Singtel 官方 5G+ (NRPlus) 标识
                if (![finalDict[@"DataIndicatorOverrideForNRMmwave"] isKindOfClass:[NSString class]]) {
                    finalDict[@"DataIndicatorOverrideForNRMmwave"] = @"NRPlus";
                }
            } else {
                finalDict[@"DataIndicatorOverrideForNRMmwave"] = SA_Preferred5GIndicator();
            }
            if (SA_SAOnWiFiEnabled()) finalDict[@"AllowSAOnWiFiAssociation"] = @YES;

            NSData *xml = [NSPropertyListSerialization dataWithPropertyList:finalDict format:NSPropertyListXMLFormat_v1_0 options:0 error:nil];
            if (!xml.length) { ok = NO; failReason = @"Overlay 字典序列化 XML 失败"; }

            if (ok) {
                SA_PrepareDirWritable(kOverlayDir, createdDirs, &posixErr);
                wq_grant(kOverlayDir);
                for (NSString *tp in ovWriteList) {
                    struct stat stF;
                    if (SA_Lstat(tp, &stF)) {
                        if (stF.st_flags & UF_IMMUT) chflags(tp.fileSystemRepresentation, stF.st_flags & ~UF_IMMUT);
                    }
                    wq_grant(tp);
                    if (!SA_WriteInPlace(tp, xml, &posixErr)) {
                        ok = NO; failReason = [NSString stringWithFormat:@"写入 %@ 失败：%@", SA_RedactLogPath(tp.lastPathComponent), posixErr ?: @""];
                        break;
                    }
                    chmod(tp.fileSystemRepresentation, 0644);
                    chown(tp.fileSystemRepresentation, 501, 501);
                    NSDictionary *back = [NSDictionary dictionaryWithContentsOfFile:tp];
                    BOOL allMatch = (back.count == finalDict.count);
                    if (allMatch) {
                        for (NSString *k in finalDict) {
                            if (![back[k] isEqual:finalDict[k]]) { allMatch = NO; break; }
                        }
                    }
                    if (!allMatch) {
                        ok = NO; failReason = [NSString stringWithFormat:@"写入 %@ 后逐键读回校验不一致", SA_RedactLogPath(tp.lastPathComponent)];
                        break;
                    }
                    [self log:@"  ✅ 已统一为官方纯净参数并校验通过：%@（共 %lu 键，SA开关=%@，SA默认=%@，VoNR开关=%@，NRCA=%@）",
                        SA_RedactLogPath(tp.lastPathComponent), (unsigned long)back.count,
                        back[@"Show5GStandaloneSwitch"] ?: @"(无)", back[@"Enable5GStandaloneByDefault"] ?: @"(无)",
                        back[@"ShowVoNRSwitch"] ?: @"(无)", back[@"DataIndicatorOverrideForNRMmwave"] ?: @"(无)"];
                }
            }
        }

        // 第 5 步：软链归位与最小补齐（已有软链不重定向）
        if (ok) {
            [self reportProgress:4 total:5 title:@"⑤ 恢复原生软链架子与防回写锁"];
            SA_PrepareDirWritable(kBundleLinksDir, createdDirs, &posixErr);
            SA_PrepareDirWritable(kPrefsLinkDir, createdDirs, &posixErr);

            NSString *sysBundleDefault = @"/System/Library/Carrier Bundles/iPhone/CMCC_cn.bundle";
            if ([cType isEqualToString:@"unicom"]) sysBundleDefault = @"/System/Library/Carrier Bundles/iPhone/Unicom_cn.bundle";
            if ([cType isEqualToString:@"cuniq"]) sysBundleDefault = @"/System/Library/Carrier Bundles/iPhone/Unicom_hk.bundle";
            if ([cType isEqualToString:@"singtel"]) sysBundleDefault = @"/System/Library/Carrier Bundles/iPhone/SingTel_sg.bundle";
            if ([cType isEqualToString:@"telecom"]) sysBundleDefault = @"/System/Library/Carrier Bundles/iPhone/ChinaTelecom_USIM_cn.bundle";

            for (NSString *lp in @[myLinks[0], myLinks[1]]) {
                NSString *curAbs = SA_ResolvedLinkAbsPath(lp);
                NSString *curLnk = SA_ReadLink(lp) ?: @"";
                if ((curAbs.length && [curAbs isEqualToString:priDir]) || [curLnk rangeOfString:priDir.lastPathComponent].location != NSNotFound) {
                    if (!SA_SafeSymlink(lp, sysBundleDefault, &posixErr)) {
                        ok = NO; failReason = [NSString stringWithFormat:@"归位软链 %@ 失败：%@", lp.lastPathComponent, posixErr ?: @""];
                        break;
                    }
                    [self log:@"  ✅ 已将误改的软链恢复原系统指向：%@ -> %@", lp.lastPathComponent, sysBundleDefault];
                } else if (!curLnk.length) {
                    struct stat stL;
                    if (!SA_Lstat(lp, &stL)) {
                        if (SA_SafeSymlink(lp, sysBundleDefault, &posixErr)) {
                            if (![createdFiles containsObject:lp]) [createdFiles addObject:lp];
                            [self log:@"  补齐缺失 Bundle 软链：%@ -> %@", lp.lastPathComponent, sysBundleDefault];
                        }
                    }
                } else {
                    [self log:@"  保留现有 Bundle 软链指向不动：%@ -> %@", lp.lastPathComponent, SA_RedactLogPath(curLnk)];
                }
            }

            BOOL plmnManualLink = [info[@"plmnManual"] boolValue];
            if (ok && plmnManualLink) {
                NSString *plmn = info[@"mccmnc"] ?: @"";
                NSString *targetOv = nil;
                NSString *curVer = SA_ExtractOverlayVersion(cpCurAbs.lastPathComponent);
                NSString *preferCur = curVer.length
                    ? [kOverlayDir stringByAppendingPathComponent:[NSString stringWithFormat:@"device+carrier+%@+%@+%@.plist", plmn, hw, curVer]]
                    : nil;
                NSString *prefer740 = [kOverlayDir stringByAppendingPathComponent:[NSString stringWithFormat:@"device+carrier+%@+%@+74.0.plist", plmn, hw]];
                NSString *prefer742 = [kOverlayDir stringByAppendingPathComponent:[NSString stringWithFormat:@"device+carrier+%@+%@+74.0.2.plist", plmn, hw]];
                if (preferCur.length && [ovWriteList containsObject:preferCur]) {
                    targetOv = preferCur;
                } else if ([ovWriteList containsObject:prefer742]) {
                    targetOv = prefer742;
                } else if ([ovWriteList containsObject:prefer740]) {
                    targetOv = prefer740;
                } else {
                    for (NSString *p in ovWriteList) {
                        if ([p.lastPathComponent hasPrefix:[NSString stringWithFormat:@"device+carrier+%@+", plmn]]) { targetOv = p; break; }
                    }
                }
                if (!targetOv.length) targetOv = targetOverlay;
                if (targetOv.length) {
                    for (NSString *lp in @[myLinks[2], myLinks[3]]) {
                        SA_PrepareDirWritable([lp stringByDeletingLastPathComponent], createdDirs, &posixErr);
                        wq_grant([lp stringByDeletingLastPathComponent]);
                        if (!SA_SafeSymlink(lp, targetOv, &posixErr)) {
                            ok = NO; failReason = [NSString stringWithFormat:@"手动 PLMN 软链指向失败 %@：%@", lp.lastPathComponent, posixErr ?: @""];
                            break;
                        }
                        [self log:@"  ✅ 已按手动 PLMN（%@）设置 Overlay 软链：%@ -> %@", plmn, lp.lastPathComponent, SA_RedactLogPath(targetOv.lastPathComponent)];
                    }
                }
            } else if (ok) {
                for (NSString *lp in @[myLinks[2], myLinks[3]]) {
                    if (SA_ReadLink(lp).length > 0) {
                        [self log:@"  保留现有 Overlay 软链指向不动：%@ -> %@", lp.lastPathComponent, SA_RedactLogPath(SA_ReadLink(lp))];
                        continue;
                    }
                    struct stat stL;
                    if (SA_Lstat(lp, &stL)) continue;
                    if (targetOverlay.length && SA_SafeSymlink(lp, targetOverlay, &posixErr)) {
                        if (![createdFiles containsObject:lp]) [createdFiles addObject:lp];
                        [self log:@"  补齐缺失 Overlay 软链：%@ -> %@", lp.lastPathComponent, SA_RedactLogPath(targetOverlay.lastPathComponent)];
                    }
                }
            }
        }

        if (ok) {
            NSArray<NSString *> *lockDirs = SA_ManagedLockDirs();
            [self log:@"正在确认 %lu 个工作目录的 0555 + uchg 防回写锁状态…", (unsigned long)lockDirs.count];
            for (NSString *d in lockDirs) {
                NSString *lockWarn = nil;
                SA_ApplyDirMode(d, 0555, YES, &lockWarn);
                struct stat stD;
                if (SA_Lstat(d, &stD)) {
                    [self log:@"  %@：mode=%04o, uchg=%@%@", d.lastPathComponent, stD.st_mode & 07777,
                        (stD.st_flags & UF_IMMUT) ? @"有" : @"无",
                        lockWarn.length ? [NSString stringWithFormat:@"（提示：%@）", lockWarn] : @""];
                }
            }
        }

        NSDictionary *sm = SA_ReadManifestJSON([snapDir stringByAppendingPathComponent:@"manifest.json"]);
        NSDictionary *rootRec = sm[@"dirs"][kCBRoot];
        if ([rootRec[@"existed"] boolValue]) {
            unsigned int rmode = [rootRec[@"mode"] unsignedIntValue];
            unsigned int rflags = [rootRec[@"flags"] unsignedIntValue];
            wq_grant(kCBRoot);
            chflags(kCBRoot.fileSystemRepresentation, 0);
            chmod(kCBRoot.fileSystemRepresentation, (mode_t)rmode);
            chflags(kCBRoot.fileSystemRepresentation, rflags);
        }

        [self writeCreatedFiles:createdFiles dirs:createdDirs toSnapshotDir:snapDir mergeWithBaseline:YES];
        [snapDir writeToFile:[root stringByAppendingPathComponent:@"last_install_snapshot.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
        self.runtimeCreatedFiles = [NSMutableArray arrayWithArray:createdFiles];
        self.runtimeCreatedDirs = [NSMutableArray arrayWithArray:createdDirs];

        if (!ok) {
            [self log:@"❌ 写入中途失败（%@），正在自动回滚到写入前快照…", failReason ?: @"未知"];
            NSError *rbErr = nil;
            BOOL rbOK = [self restoreFromSnapshotDirUnlocked:snapDir error:&rbErr];
            [self log:@"%@", rbOK ? @"✅ 已自动回滚到写入前状态，手机文件恢复原样。" : [NSString stringWithFormat:@"⚠️ 自动回滚提示：%@", rbErr.localizedDescription ?: @""]];
            [self recordLastOperationSummary:@"开启 5G/5GA" slot:s carrierType:cType ok:NO detail:(failReason ?: @"写入未完成")];
            if (error) *error = SA_MakeError([NSString stringWithFormat:@"%@（%@）", failReason ?: @"写入未完成", rbOK ? @"已自动恢复原状" : @"请点「恢复原配置」手动回滚"]);
            return NO;
        }

        [NSUserDefaults.standardUserDefaults setObject:@"full" forKey:[NSString stringWithFormat:@"last_mode_%@", s]];
        [self reportProgress:5 total:5 title:@"✅ 写入完成，请手动关机再开机"];
        [self log:@"🎉 %@（卡 %@）5G/5GA 配置写入完成！已同步统一全部匹配版本 Overlay，软链保持原生指向。请【手动关机再开机】生效。", info[@"title"], s];
        [self recordLastOperationSummary:@"开启 5G/5GA" slot:s carrierType:cType ok:YES detail:@"写入完成，需手动关机等 10 秒再开机"];
        return YES;
    } @finally {
        [opLockRef unlock];
    }
}

// 精简一屏摘要 + 紧凑详情体检报告（自动落盘 diag_summary_latest.txt 与 deep_diag_latest.txt）
- (NSDictionary *)deepDiagnosticSnapshotGrant:(BOOL)grant {
    BOOL granted = grant ? [self ensureBaseGrants] : NO;
    wq_grant(kCBRoot);
    wq_grant(kOverlayDir);
    wq_grant(kBundleLinksDir);
    wq_grant(kPrefsLinkDir);
    wq_grant(kSysBundlesRoot);
    wq_grant(@"/System/Library/Carrier Bundles");

    NSString *docs = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject;
    NSDateFormatter *df = [[NSDateFormatter alloc] init];
    df.dateFormat = @"yyyy-MM-dd HH:mm:ss";
    NSString *nowStr = [df stringFromDate:[NSDate date]];
    NSDictionary *compat = [self deviceCompatibilityWithGrant:NO];
    NSString *machine = compat[@"machine"] ?: SA_MachineIdentifier();
    NSString *friendly = compat[@"friendlyName"] ?: machine;
    NSString *iosVer = UIDevice.currentDevice.systemVersion ?: @"?";

    NSMutableString *sum = [NSMutableString string];
    [sum appendFormat:@"【5GA助手 v%@ (%@) 一屏摘要】%@\n", [StandaloneEngine appVersionShort], [StandaloneEngine appBuildString], nowStr];
    NSString *mLine = [friendly isEqualToString:machine] ? machine : [NSString stringWithFormat:@"%@ (%@)", friendly, machine];
    NSString *authStr = !grant ? @"未请求" : (granted ? @"成功" : @"未通过");
    [sum appendFormat:@"机型：%@ · iOS %@ · 授权：%@\n", mLine, iosVer, authStr];
    NSString *riskLv = compat[@"riskLevel"] ?: @"high_risk";
    NSString *recMode = compat[@"recommendedMode"] ?: @"compat";
    NSString *compatLine = [riskLv isEqualToString:@"none"] ? @"✅ 推荐正常模式（X80 完整）"
                         : ([riskLv isEqualToString:@"caution"] ? [NSString stringWithFormat:@"⚠️ 推荐%@模式（%@）", [recMode isEqualToString:@"full"] ? @"正常" : @"兼容", compat[@"reason"] ?: @"请核对"]
                         : [NSString stringWithFormat:@"⚠️ 高危机型 · 推荐兼容模式（%@）", compat[@"reason"] ?: @"非已核验高通 X80"]);
    [sum appendFormat:@"兼容：%@\n", compatLine];

    NSString *lastOp = docs ? [NSString stringWithContentsOfFile:[docs stringByAppendingPathComponent:@"last_op_summary.txt"] encoding:NSUTF8StringEncoding error:nil] : nil;
    if (lastOp.length) {
        NSString *one = [[lastOp stringByReplacingOccurrencesOfString:@"\n" withString:@" | "] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (one.length > 220) one = [[one substringToIndex:220] stringByAppendingString:@"…"];
        [sum appendFormat:@"最近操作：%@\n", one];
    }

    NSString *diagCompatMode = compat[@"mode"] ?: @"";
    BOOL diagIsLegacy = [diagCompatMode isEqualToString:@"legacy_overlay_only"] || [diagCompatMode isEqualToString:@"blocked"];
    NSMutableSet<NSString *> *activeCarriers = [NSMutableSet set];
    NSMutableString *slotDetail = [NSMutableString string];
    for (NSString *s in @[@"1", @"2"]) {
        NSString *autoT = [self carrierTypeForSlotAuto:s];
        if ([@[@"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom", @"cbn"] containsObject:autoT]) [activeCarriers addObject:autoT];
        NSArray *links5 = [self linkPathsForSlot:s];
        NSString *cpAbs = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(links5[2]));
        NSString *opAbs = SA_NormalizePrivateVar(SA_ResolvedLinkAbsPath(links5[3]));
        NSString *cbAbs = SA_ResolvedLinkAbsPath(links5[0]) ?: @"";
        NSString *priBundleDir = [self priBundleDirNameForCarrierType:autoT];
        NSString *priRel = [self priRelPathForCarrierType:autoT];
        NSString *priAbsRaw = [self priAbsPathForCarrierType:autoT];
        NSString *priAbs = priAbsRaw.length ? ([priAbsRaw stringByStandardizingPath] ?: @"") : @"";
        NSString *expectedPriVer = [self targetPRIVersionForCarrierType:autoT];
        BOOL userPickedCompat = [[NSUserDefaults.standardUserDefaults stringForKey:[NSString stringWithFormat:@"last_mode_%@", s]] isEqualToString:@"compat"];
        BOOL allowLegacyMode = (diagIsLegacy || userPickedCompat);
        NSDictionary *cpEval = SA_EvalOverlaySide(self, cpAbs, autoT, priBundleDir, priRel, priAbs, expectedPriVer, allowLegacyMode);
        NSDictionary *opEval = (opAbs.length && [opAbs isEqualToString:cpAbs])
            ? cpEval
            : SA_EvalOverlaySide(self, opAbs, autoT, priBundleDir, priRel, priAbs, expectedPriVer, allowLegacyMode);
        NSDictionary *linkInfo = SA_ClassifyLinkPair(cpEval, opEval);
        BOOL linkConflict = [linkInfo[@"link_conflict"] boolValue];
        BOOL linkSplitReady = [linkInfo[@"link_split_ready"] boolValue];
        NSString *linkNote = linkInfo[@"link_note"] ?: @"";
        NSDictionary *cpD = ([cpEval[@"readable"] boolValue] && [cpAbs hasSuffix:@".plist"]) ? [NSDictionary dictionaryWithContentsOfFile:cpAbs] : nil;
        NSString *dom = [(NSString *)cpEval[@"carrierDomain"] length] ? cpEval[@"carrierDomain"] : @"-";
        NSString *priV = [(NSString *)cpEval[@"priVer"] length] ? cpEval[@"priVer"] : @"-";
        NSString *priN = [(NSString *)cpEval[@"priName"] length] ? [(NSString *)cpEval[@"priName"] lastPathComponent] : @"-";
        NSString *cpShown = cpEval[@"redacted"] ?: @"(无)";
        NSString *opShown = opEval[@"redacted"] ?: @"(无)";
        BOOL apnOK = [cpEval[@"imsApnOK"] boolValue];
        NSString *sumLinkTag = linkSplitReady
            ? @" | 均已就绪(主副指向不同文件)"
            : (linkConflict ? [NSString stringWithFormat:@" | ⚠️%@", linkNote.length ? linkNote : @"主副软链异常"] : @"");
        NSString *detailLinkTag = linkSplitReady
            ? @" (均已就绪，主副指向不同文件)"
            : (linkConflict ? [NSString stringWithFormat:@" (⚠️%@)", linkNote.length ? linkNote : @"与 carrier 不一致"] : @"");
        [sum appendFormat:@"卡%@：%@ | %@ | PRI=%@(%@) | 键=%lu | SA=%@/%@ VoNR=%@/%@ WiFiSA=%@ NR=%@ | IMS=%@%@\n",
            s, autoT, cpShown,
            priV, priN, (unsigned long)[cpEval[@"keyCount"] unsignedIntegerValue],
            cpD[@"Show5GStandaloneSwitch"] ?: @"-", cpD[@"Enable5GStandaloneByDefault"] ?: @"-",
            cpD[@"ShowVoNRSwitch"] ?: @"-", cpD[@"SupportsVoNR"] ?: @"-",
            cpD[@"AllowSAOnWiFiAssociation"] ?: @"-",
            cpD[@"DataIndicatorOverrideForNRMmwave"] ?: @"-", dom,
            sumLinkTag];

        [slotDetail appendFormat:@"── 卡 %@（自动识别=%@）──\n", s, autoT];
        [slotDetail appendFormat:@"  CarrierBundle -> %@\n  OperatorBundle -> %@\n  carrier_%@ -> %@\n  operator_%@ -> %@%@\n",
            cbAbs.length ? CBNRedactedOverlayName(cbAbs.lastPathComponent) : @"(无)",
            CBNRedactedOverlayName((SA_ResolvedLinkAbsPath(links5[1]) ?: @"(无)").lastPathComponent),
            s, cpShown,
            s, opShown,
            detailLinkTag];
        if ([cpEval[@"readable"] boolValue]) {
            id rawSims = cpD[@"SupportedSIMs"];
            NSString *simsShown = @"(无)";
            if ([rawSims isKindOfClass:[NSArray class]]) {
                NSMutableArray<NSString *> *parts = [NSMutableArray array];
                for (id item in (NSArray *)rawSims) {
                    NSString *sv = [item description] ?: @"";
                    NSRange rr = [sv rangeOfString:@"_ID-"];
                    if (rr.location != NSNotFound) sv = [NSString stringWithFormat:@"%@_ID-(已隐藏)", [sv substringToIndex:rr.location]];
                    [parts addObject:sv];
                }
                simsShown = [NSString stringWithFormat:@"(%@)", [parts componentsJoinedByString:@", "]];
            } else if (rawSims) {
                NSString *sv = [rawSims description] ?: @"(无)";
                NSRange rr = [sv rangeOfString:@"_ID-"];
                simsShown = (rr.location != NSNotFound) ? [NSString stringWithFormat:@"%@_ID-(已隐藏)", [sv substringToIndex:rr.location]] : sv;
            }
            [slotDetail appendFormat:@"  carrier_%@ mode=%@ 键数=%lu | PRI=%@ | %@ | SA=%@/%@ VoNR=%@/%@ NR=%@ | IMS APN=%@\n  SupportedSIMs=%@ | IMS=%@\n",
                s, cpEval[@"mode"] ?: @"-", (unsigned long)[cpEval[@"keyCount"] unsignedIntegerValue], priV, priN,
                [cpEval[@"sw"] boolValue] ? @"开" : @"关", [cpEval[@"def"] boolValue] ? @"开" : @"关",
                [cpEval[@"vonr"] boolValue] ? @"开" : @"关", [cpEval[@"vonrSup"] boolValue] ? @"开" : @"关",
                [(NSString *)cpEval[@"nrIndicator"] length] ? cpEval[@"nrIndicator"] : @"-",
                apnOK ? @"有" : @"未声明",
                simsShown, dom];
        }
        if (opAbs.length && ![opAbs isEqualToString:cpAbs]) {
            if ([opEval[@"readable"] boolValue]) {
                NSString *opPriN = [(NSString *)opEval[@"priName"] length] ? [(NSString *)opEval[@"priName"] lastPathComponent] : @"-";
                [slotDetail appendFormat:@"  operator_%@ mode=%@ 键数=%lu | PRI=%@ | %@ | SA=%@/%@ VoNR=%@/%@ NR=%@\n",
                    s, opEval[@"mode"] ?: @"-", (unsigned long)[opEval[@"keyCount"] unsignedIntegerValue],
                    [(NSString *)opEval[@"priVer"] length] ? opEval[@"priVer"] : @"-", opPriN,
                    [opEval[@"sw"] boolValue] ? @"开" : @"关", [opEval[@"def"] boolValue] ? @"开" : @"关",
                    [opEval[@"vonr"] boolValue] ? @"开" : @"关", [opEval[@"vonrSup"] boolValue] ? @"开" : @"关",
                    [(NSString *)opEval[@"nrIndicator"] length] ? opEval[@"nrIndicator"] : @"-"];
            } else {
                [slotDetail appendFormat:@"  operator_%@ mode=%@（%@）\n",
                    s, opEval[@"mode"] ?: @"-", [opEval[@"nonPlist"] boolValue] ? @"非 plist 目标" : @"不可读或空文件"];
            }
        }
    }

    NSMutableArray<NSString *> *dirSum = [NSMutableArray array];
    NSMutableString *dirDetail = [NSMutableString string];
    for (NSString *d in @[kCBRoot, kOverlayDir, kBundleLinksDir, kCBLibDir, kPrefsLinkDir]) {
        struct stat st;
        if (SA_Lstat(d, &st)) {
            BOOL isLocked = (st.st_flags & UF_IMMUT) != 0;
            [dirSum addObject:[NSString stringWithFormat:@"%@=%04o%@", d.lastPathComponent, st.st_mode & 07777, isLocked ? @"锁" : @""]];
            [dirDetail appendFormat:@"  %@: mode=%04o flags=%u uchg=%@\n", d.lastPathComponent, st.st_mode & 07777, st.st_flags, isLocked ? @"有" : @"无"];
        } else {
            [dirSum addObject:[NSString stringWithFormat:@"%@=err%d", d.lastPathComponent, errno]];
            [dirDetail appendFormat:@"  %@: lstat errno=%d\n", d.lastPathComponent, errno];
        }
    }
    [sum appendFormat:@"目录：%@\n", [dirSum componentsJoinedByString:@" · "]];

    NSDictionary *assetCheck = [self verifyBundledAssets];
    [sum appendFormat:@"内置素材：%@/%@ 正常%@\n",
        assetCheck[@"passed"] ?: @0,
        @(([assetCheck[@"passed"] integerValue] + [assetCheck[@"failed"] integerValue])),
        [assetCheck[@"failed"] integerValue] > 0 ? @" ❌(有异常!)" : @" ✅"];

    NSArray<NSDictionary *> *allBaks = [self listAllBackups];
    BOOL dirtyBase = NO;
    for (NSDictionary *bk in allBaks) if ([bk[@"isDirtyBaseline"] boolValue]) dirtyBase = YES;
    [sum appendFormat:@"本地备份：%lu 份%@\n", (unsigned long)allBaks.count, dirtyBase ? @"（⚠️ 基线疑似已污染）" : @""];

    NSMutableString *r = [NSMutableString string];
    [r appendString:sum];
    [r appendFormat:@"\n开源免费 (GPL-3.0-or-later) · biglod · github.com/biglod/iphone18promax5ga\n\n"];
    [r appendString:slotDetail];
    [r appendFormat:@"\n── 关键目录权限与锁状态 ──\n%@", dirDetail];

    // Overlay 目录仅展开当前在用运营商匹配项 + 前 30 项，避免刷屏截断
    NSArray *ovAll = [[NSFileManager.defaultManager contentsOfDirectoryAtPath:kOverlayDir error:nil] ?: @[] sortedArrayUsingSelector:@selector(compare:)];
    [r appendFormat:@"\n── Overlay 目录条目（共 %lu 项，仅列关键项）──\n", (unsigned long)ovAll.count];
    NSMutableOrderedSet<NSString *> *ovShown = [NSMutableOrderedSet orderedSet];
    for (NSString *ct in activeCarriers) {
        for (NSString *mc in [self mccmncListForCarrierType:ct]) {
            for (NSString *f in ovAll) {
                if (SA_OverlayNameMatchesMCC(f, mc)) [ovShown addObject:f];
            }
        }
    }
    for (NSString *f in ovAll) {
        if (ovShown.count >= 30) break;
        [ovShown addObject:f];
    }
    for (NSString *f in ovShown) [r appendFormat:@"  %@\n", CBNRedactedOverlayName(f)];
    if (ovAll.count > ovShown.count) [r appendFormat:@"  …其余 %lu 项已省略\n", (unsigned long)(ovAll.count - ovShown.count)];

    // PRI 仅检查在用运营商或已存在文件的目录（跳过无关缺失噪声）
    [r appendString:@"\n── PRI 与签名核对（在用及已存在项）──\n"];
    for (NSString *ct in @[@"cbn", @"cmcc", @"unicom", @"cuniq", @"singtel", @"telecom"]) {
        BOOL active = [activeCarriers containsObject:ct];
        NSString *dirPath = [kCBRoot stringByAppendingPathComponent:[self priBundleDirNameForCarrierType:ct]];
        if (!active && !SA_ExistsDir(dirPath)) continue;
        NSArray *sp = [self bundledAssetsSpecForCarrierType:ct];
        [r appendFormat:@"【%@】%@\n", [self carrierTitleForType:ct], [self priBundleDirNameForCarrierType:ct]];
        for (NSDictionary *item in sp) {
            NSString *dst = item[@"dst"];
            NSData *b = [NSData dataWithContentsOfFile:dst];
            NSString *sha = SA_SHA256Hex(b);
            BOOL okH = b.length && [sha isEqualToString:item[@"sha"]];
            [r appendFormat:@"  %@：%@（%lu B）\n", dst.lastPathComponent, b ? (okH ? @"✅" : [NSString stringWithFormat:@"⚠️ SHA=%@", [sha substringToIndex:MIN((NSUInteger)12, sha.length)]]) : @"未写入", (unsigned long)b.length];
        }
    }

    if ([(NSArray *)assetCheck[@"errors"] count] > 0) {
        [r appendString:@"\n── 内置素材异常详情 ──\n"];
        for (NSString *fl in assetCheck[@"errors"]) [r appendFormat:@"  ❌ %@\n", fl];
    }

    [r appendFormat:@"\n── 本地备份清单（共 %lu 份，仅列前 10 份）──\n", (unsigned long)allBaks.count];
    NSUInteger showB = MIN((NSUInteger)10, allBaks.count);
    for (NSUInteger i = 0; i < showB; i++) {
        NSDictionary *bk = allBaks[i];
        [r appendFormat:@"  [%@] %@ | %@%@%@\n",
            bk[@"kind"] ?: @"?", bk[@"title"] ?: @"?", bk[@"createdAt"] ?: @"?",
            [bk[@"hwMachine"] length] ? [NSString stringWithFormat:@" | %@", bk[@"hwMachine"]] : @"",
            [bk[@"isDirtyBaseline"] boolValue] ? @" | ⚠️疑似脏基线" : @""];
    }

    if (docs) {
        [sum writeToFile:[docs stringByAppendingPathComponent:@"diag_summary_latest.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
        [r writeToFile:[docs stringByAppendingPathComponent:@"deep_diag_latest.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    }
    return @{@"ok": @YES, @"granted": @(granted), @"summary_text": sum, @"report_text": r};
}

@end
