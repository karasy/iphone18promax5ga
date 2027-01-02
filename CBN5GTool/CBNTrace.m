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
#import <UIKit/UIKit.h>
#include <fcntl.h>
#include <unistd.h>
#include <stdlib.h>
#include <string.h>
#include <stdio.h>
#include <signal.h>
#include <errno.h>
#include <stdatomic.h>
#include <stdint.h>
#include <sys/stat.h>
#include <pthread.h>
#include <time.h>

static const unsigned long long kCBNBootTraceMaxBytes = 256ULL * 1024ULL;
static const unsigned long long kCBNBootTraceKeepBytes = 128ULL * 1024ULL;
static pthread_mutex_t g_traceLogMutex = PTHREAD_MUTEX_INITIALIZER;
static const int kCBNSigs[6] = {SIGSEGV, SIGABRT, SIGBUS, SIGILL, SIGFPE, SIGTRAP};
static struct sigaction g_prevSigActions[6];
static NSUncaughtExceptionHandler *g_prevExcHandler = NULL;

static BOOL cbn_write_all(int fd, const char *buf, size_t len) {
    if (fd < 0 || !buf) return NO;
    while (len > 0) {
        ssize_t w = write(fd, buf, len);
        if (w < 0) {
            if (errno == EINTR) continue;
            return NO;
        }
        if (w == 0) return NO;
        buf += w;
        len -= (size_t)w;
    }
    return YES;
}

static BOOL cbn_write_cstr(int fd, const char *s) {
    if (!s) return YES;
    return cbn_write_all(fd, s, strlen(s));
}

// 纯 async-signal-safe 整数与十六进制指针格式化
static void cbn_write_dec(int fd, int val) {
    char tmp[16];
    int pos = (int)sizeof(tmp);
    unsigned int u = (val < 0) ? (unsigned int)(-(long)val) : (unsigned int)val;
    if (u == 0) { tmp[--pos] = '0'; }
    while (u > 0 && pos > 0) { tmp[--pos] = (char)('0' + (u % 10U)); u /= 10U; }
    if (val < 0 && pos > 0) tmp[--pos] = '-';
    cbn_write_all(fd, tmp + pos, (size_t)((int)sizeof(tmp) - pos));
}

static void cbn_write_hex_ptr(int fd, const void *ptr) {
    static const char hex[] = "0123456789abcdef";
    uintptr_t v = (uintptr_t)ptr;
    char tmp[2 + sizeof(uintptr_t) * 2];
    tmp[0] = '0'; tmp[1] = 'x';
    int pos = (int)sizeof(tmp);
    if (v == 0) {
        cbn_write_all(fd, "0x0", 3);
        return;
    }
    while (v > 0 && pos > 2) {
        tmp[--pos] = hex[v & 0xfU];
        v >>= 4;
    }
    tmp[pos - 2] = '0';
    tmp[pos - 1] = 'x';
    cbn_write_all(fd, tmp + pos - 2, (size_t)((int)sizeof(tmp) - (pos - 2)));
}

static void cbn_trim_file_if_needed(const char *path, unsigned long long maxBytes, unsigned long long keepBytes) {
    if (!path || !path[0]) return;
    struct stat st;
    if (stat(path, &st) != 0 || (unsigned long long)st.st_size <= maxBytes) return;
    int rfd = open(path, O_RDONLY);
    if (rfd < 0) return;
    off_t offset = (off_t)((unsigned long long)st.st_size - keepBytes);
    if (lseek(rfd, offset, SEEK_SET) < 0) { close(rfd); return; }
    char *buf = (char *)malloc((size_t)keepBytes + 1);
    if (!buf) { close(rfd); return; }
    size_t got = 0;
    while (got < (size_t)keepBytes) {
        ssize_t n = read(rfd, buf + got, (size_t)keepBytes - got);
        if (n < 0) { if (errno == EINTR) continue; break; }
        if (n == 0) break;
        got += (size_t)n;
    }
    close(rfd);
    if (got == 0) { free(buf); return; }
    buf[got] = '\0';
    // 对齐到下一个换行符，避免半行/半 UTF-8 字符
    size_t start = 0;
    while (start < got && start < 256 && buf[start] != '\n') start++;
    if (start < got && buf[start] == '\n') start++;
    else start = 0;
    size_t utfLim = start + 4;
    while (start < got && start < utfLim && (((unsigned char)buf[start]) & 0xC0) == 0x80) start++;
    // 原子临时文件替换：确认全部写入并落盘后才 rename，避免 ENOSPC/I/O 错误覆盖原日志
    char tmpPath[1040];
    int tn = snprintf(tmpPath, sizeof(tmpPath), "%s.trim", path);
    if (tn > 0 && tn < (int)sizeof(tmpPath)) {
        int wfd = open(tmpPath, O_WRONLY | O_CREAT | O_TRUNC, 0644);
        if (wfd >= 0) {
            BOOL okW = cbn_write_cstr(wfd, "--- (日志超上限，已保留末尾) ---\n")
                    && cbn_write_all(wfd, buf + start, got - start)
                    && (fsync(wfd) == 0);
            int cRet = close(wfd);
            if (okW && cRet == 0) {
                rename(tmpPath, path);
            } else {
                unlink(tmpPath);
            }
        }
    }
    free(buf);
}

static char g_bootPath[1024];
static char g_prevBootPath[1024];
static char g_sigPath[1024];
static char g_excPath[1024];
// 双缓冲 + 原子索引：配合 g_traceLogMutex 串行写，信号处理器只读零加锁零撕裂
static char g_lastStepBuf[2][512] = {"init", "init"};
static _Atomic int g_lastStepIdx = 0;
static _Atomic int g_inSigHandler = 0;
static stack_t g_sigStack;

static void cbn_set_step(const char *s) {
    if (!s) return;
    int next = 1 - atomic_load_explicit(&g_lastStepIdx, memory_order_relaxed);
    size_t i = 0;
    while (s[i] && i < sizeof(g_lastStepBuf[0]) - 1) {
        g_lastStepBuf[next][i] = s[i];
        i++;
    }
    g_lastStepBuf[next][i] = '\0';
    atomic_store_explicit(&g_lastStepIdx, next, memory_order_release);
}

void CBNTraceLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    const char *cstr = [msg UTF8String] ?: "";
    NSLog(@"[CBNTrace] %@", msg);

    pthread_mutex_lock(&g_traceLogMutex);
    cbn_set_step(cstr);
    cbn_trim_file_if_needed(g_bootPath, kCBNBootTraceMaxBytes, kCBNBootTraceKeepBytes);
    int fd = open(g_bootPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        char tbuf[64];
        time_t now = time(NULL);
        struct tm tmv;
        localtime_r(&now, &tmv);
        int n = snprintf(tbuf, sizeof(tbuf), "[%02d:%02d:%02d] ", tmv.tm_hour, tmv.tm_min, tmv.tm_sec);
        if (n > 0) cbn_write_all(fd, tbuf, (size_t)n);
        cbn_write_cstr(fd, cstr);
        cbn_write_cstr(fd, "\n");
        close(fd);
    }
    pthread_mutex_unlock(&g_traceLogMutex);
}

static void cbn_write_crash_record(int fd, int sig, const void *addr, const char *step) {
    cbn_write_cstr(fd, "\n[CRASH SIGNAL] signal=");
    cbn_write_dec(fd, sig);
    cbn_write_cstr(fd, " addr=");
    cbn_write_hex_ptr(fd, addr);
    cbn_write_cstr(fd, "\nlast_step=");
    cbn_write_cstr(fd, step);
    cbn_write_cstr(fd, "\n");
}

static void cbn_signal_handler(int sig, siginfo_t *info, void *ctx) {
    if (atomic_exchange_explicit(&g_inSigHandler, 1, memory_order_acq_rel) != 0) {
        signal(sig, SIG_DFL);
        raise(sig);
        return;
    }
    int idx = atomic_load_explicit(&g_lastStepIdx, memory_order_acquire) & 1;
    const char *step = g_lastStepBuf[idx];
    const void *addr = info ? info->si_addr : NULL;
    int fd = open(g_sigPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        cbn_write_crash_record(fd, sig, addr, step);
        close(fd);
    }
    int bfd = open(g_bootPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (bfd >= 0) {
        cbn_write_crash_record(bfd, sig, addr, step);
        close(bfd);
    }
    // 链式调用旧处理器；若返回仍未终止进程，恢复默认处理并重新触发
    for (int i = 0; i < 6; i++) {
        if (kCBNSigs[i] == sig) {
            struct sigaction *prev = &g_prevSigActions[i];
            if ((prev->sa_flags & SA_SIGINFO) && prev->sa_sigaction && prev->sa_sigaction != cbn_signal_handler) {
                prev->sa_sigaction(sig, info, ctx);
                break;
            }
            if (!(prev->sa_flags & SA_SIGINFO) && prev->sa_handler && prev->sa_handler != SIG_DFL && prev->sa_handler != SIG_IGN) {
                prev->sa_handler(sig);
                break;
            }
            break;
        }
    }
    signal(sig, SIG_DFL);
    raise(sig);
}

static void cbn_uncaught_exception_handler(NSException *exception) {
    @try {
        NSString *txt = [NSString stringWithFormat:@"[UNCAUGHT EXCEPTION]\nname=%@\nreason=%@\ndate=%@\ncallStack:\n%@\n",
                         exception.name ?: @"?", exception.reason ?: @"?", [NSDate date],
                         [exception.callStackSymbols componentsJoinedByString:@"\n"]];
        [txt writeToFile:@(g_excPath) atomically:YES encoding:NSUTF8StringEncoding error:nil];
        CBNTraceLog(@"%@", txt);
    } @catch (__unused NSException *e) {}
    if (g_prevExcHandler && g_prevExcHandler != cbn_uncaught_exception_handler) {
        g_prevExcHandler(exception);
    }
}

void CBNTraceInit(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        const char *home = getenv("HOME");
        if (!home || !home[0]) home = "/tmp";
        snprintf(g_bootPath, sizeof(g_bootPath), "%s/Documents/boot_trace.log", home);
        snprintf(g_prevBootPath, sizeof(g_prevBootPath), "%s/Documents/boot_trace_prev.log", home);
        snprintf(g_sigPath, sizeof(g_sigPath), "%s/Documents/crash_signal.log", home);
        snprintf(g_excPath, sizeof(g_excPath), "%s/Documents/exception_last.txt", home);

        // 上一次启动如果异常退出，保留它的日志供查看，不覆盖证据
        rename(g_bootPath, g_prevBootPath);
        cbn_trim_file_if_needed(g_sigPath, 128ULL * 1024ULL, 64ULL * 1024ULL);

        g_sigStack.ss_sp = malloc(65536);
        g_sigStack.ss_size = 65536;
        g_sigStack.ss_flags = 0;
        if (g_sigStack.ss_sp) sigaltstack(&g_sigStack, NULL);

        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_sigaction = cbn_signal_handler;
        sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
        sigemptyset(&sa.sa_mask);
        for (int i = 0; i < 6; i++) sigaction(kCBNSigs[i], &sa, &g_prevSigActions[i]);

        g_prevExcHandler = NSGetUncaughtExceptionHandler();
        NSSetUncaughtExceptionHandler(&cbn_uncaught_exception_handler);
        CBNTraceLog(@"=== CBN5GTool v%@ (build %@) process boot (trace init ok) ===", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"?");
    });
}

static NSString *cbn_read_tail_utf8(NSString *path, unsigned long long maxBytes) {
    NSDictionary *attrs = [NSFileManager.defaultManager attributesOfItemAtPath:path error:nil];
    unsigned long long fsz = attrs ? attrs.fileSize : 0;
    if (fsz == 0) return nil;
    if (fsz <= maxBytes) {
        NSData *allData = [NSData dataWithContentsOfFile:path];
        if (!allData.length) return nil;
        NSString *s = [[NSString alloc] initWithData:allData encoding:NSUTF8StringEncoding];
        return s ?: [[NSString alloc] initWithData:allData encoding:NSISOLatin1StringEncoding];
    }
    NSData *tail = nil;
    NSFileHandle *fh = nil;
    @try {
        fh = [NSFileHandle fileHandleForReadingAtPath:path];
        if (!fh) return nil;
        [fh seekToFileOffset:(fsz - maxBytes)];
        tail = [fh readDataToEndOfFile];
    } @catch (__unused NSException *ex) {
        tail = nil;
    } @finally {
        @try { [fh closeFile]; } @catch (__unused NSException *ce) {}
    }
    if (!tail.length) return nil;
    NSUInteger start = 0;
    const uint8_t *bytes = tail.bytes;
    while (start < tail.length && start < 256 && bytes[start] != '\n') start++;
    if (start < tail.length && bytes[start] == '\n') start++;
    else start = 0;
    NSUInteger utfLim = start + 4;
    while (start < tail.length && start < utfLim && (bytes[start] & 0xC0) == 0x80) start++;
    NSData *clean = (start > 0) ? [tail subdataWithRange:NSMakeRange(start, tail.length - start)] : tail;
    NSString *s = [[NSString alloc] initWithData:clean encoding:NSUTF8StringEncoding];
    if (!s) s = [[NSString alloc] initWithData:clean encoding:NSISOLatin1StringEncoding];
    return s ? [NSString stringWithFormat:@"…（仅附末尾 %llu KB）…\n%@", maxBytes / 1024ULL, s] : nil;
}

NSString *CBNExportDiagnostics(void) {
    NSString *doc = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject ?: NSTemporaryDirectory();
    NSMutableString *all = [NSMutableString string];
    NSString *ver = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?";
    NSString *bld = [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"?";
    [all appendFormat:@"运营商5GA助手 完整诊断包\n时间：%@\n系统：iOS %@\nApp 版本：%@ (build %@)\n\n",
        [NSDate date], UIDevice.currentDevice.systemVersion, ver, bld];
    NSArray<NSDictionary *> *sections = @[
        @{@"name": @"diag_summary_latest.txt", @"cap": @(64 * 1024)},
        @{@"name": @"last_op_summary.txt", @"cap": @(16 * 1024)},
        @{@"name": @"deep_diag_latest.txt", @"cap": @(128 * 1024)},
        @{@"name": @"engine_log.txt", @"cap": @(64 * 1024)},
        @{@"name": @"exception_last.txt", @"cap": @(64 * 1024)},
        @{@"name": @"crash_signal.log", @"cap": @(32 * 1024)},
        @{@"name": @"boot_trace.log", @"cap": @(32 * 1024)},
        @{@"name": @"boot_trace_prev.log", @"cap": @(32 * 1024)}
    ];
    for (NSDictionary *sec in sections) {
        NSString *n = sec[@"name"];
        unsigned long long cap = [sec[@"cap"] unsignedLongLongValue];
        NSString *p = [doc stringByAppendingPathComponent:n];
        NSString *s = nil;
        if ([n isEqualToString:@"boot_trace.log"] || [n isEqualToString:@"boot_trace_prev.log"]) {
            pthread_mutex_lock(&g_traceLogMutex);
            @try {
                s = cbn_read_tail_utf8(p, cap);
            } @catch (__unused NSException *ex) {
                s = nil;
            } @finally {
                pthread_mutex_unlock(&g_traceLogMutex);
            }
        } else {
            s = cbn_read_tail_utf8(p, cap);
        }
        if (!s.length) continue;
        [all appendFormat:@"===== %@ =====\n%@\n\n", n, s];
    }
    NSString *out = [doc stringByAppendingPathComponent:@"诊断日志汇总.txt"];
    [all writeToFile:out atomically:YES encoding:NSUTF8StringEncoding error:nil];
    return out;
}
