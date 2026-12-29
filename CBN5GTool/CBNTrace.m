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
#include <time.h>

static char g_bootPath[1024];
static char g_prevBootPath[1024];
static char g_sigPath[1024];
static char g_excPath[1024];
static volatile char g_lastStep[512] = "init";
static stack_t g_sigStack;

static void cbn_write_cstr(int fd, const char *s) {
    if (fd < 0 || !s) return;
    size_t len = strlen(s);
    while (len > 0) {
        ssize_t w = write(fd, s, len);
        if (w < 0) break;
        s += w; len -= (size_t)w;
    }
}

static void cbn_set_step(const char *s) {
    if (!s) return;
    size_t i = 0;
    while (s[i] && i < sizeof(g_lastStep) - 1) { g_lastStep[i] = s[i]; i++; }
    g_lastStep[i] = '\0';
}

void CBNTraceLog(NSString *fmt, ...) {
    va_list args;
    va_start(args, fmt);
    NSString *msg = [[NSString alloc] initWithFormat:fmt arguments:args];
    va_end(args);
    const char *cstr = [msg UTF8String] ?: "";
    cbn_set_step(cstr);
    NSLog(@"[CBNTrace] %@", msg);

    int fd = open(g_bootPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        char tbuf[64];
        time_t now = time(NULL);
        struct tm tmv;
        localtime_r(&now, &tmv);
        int n = snprintf(tbuf, sizeof(tbuf), "[%02d:%02d:%02d] ", tmv.tm_hour, tmv.tm_min, tmv.tm_sec);
        if (n > 0) cbn_write_cstr(fd, tbuf);
        cbn_write_cstr(fd, cstr);
        cbn_write_cstr(fd, "\n");
        close(fd);
    }
}

static void cbn_signal_handler(int sig, siginfo_t *info, void *ctx) {
    char buf[900];
    int n = snprintf(buf, sizeof(buf), "\n[CRASH SIGNAL] signal=%d addr=%p\nlast_step=%s\n", sig, info ? info->si_addr : NULL, (const char *)g_lastStep);
    int fd = open(g_sigPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        if (n > 0) { ssize_t r = write(fd, buf, (size_t)n); (void)r; }
        close(fd);
    }
    int bfd = open(g_bootPath, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (bfd >= 0) {
        cbn_write_cstr(bfd, "\n");
        if (n > 0) { ssize_t r = write(bfd, buf, (size_t)n); (void)r; }
        close(bfd);
    }
    // 恢复默认处理后重新触发，保证系统照常生成标准 .ips 崩溃报告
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

        g_sigStack.ss_sp = malloc(65536);
        g_sigStack.ss_size = 65536;
        g_sigStack.ss_flags = 0;
        if (g_sigStack.ss_sp) sigaltstack(&g_sigStack, NULL);

        struct sigaction sa;
        memset(&sa, 0, sizeof(sa));
        sa.sa_sigaction = cbn_signal_handler;
        sa.sa_flags = SA_SIGINFO | SA_ONSTACK;
        sigemptyset(&sa.sa_mask);
        int sigs[] = {SIGSEGV, SIGABRT, SIGBUS, SIGILL, SIGFPE, SIGTRAP};
        for (int i = 0; i < 6; i++) sigaction(sigs[i], &sa, NULL);

        NSSetUncaughtExceptionHandler(&cbn_uncaught_exception_handler);
        CBNTraceLog(@"=== CBN5GTool v%@ (build %@) process boot (trace init ok) ===", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?", [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleVersion"] ?: @"?");
    });
}

NSString *CBNExportDiagnostics(void) {
    NSString *doc = NSSearchPathForDirectoriesInDomains(NSDocumentDirectory, NSUserDomainMask, YES).firstObject ?: NSTemporaryDirectory();
    NSMutableString *all = [NSMutableString string];
    [all appendFormat:@"运营商5GA助手 诊断日志汇总\n时间：%@\n系统：%@\nApp版本：%@\n\n", [NSDate date], UIDevice.currentDevice.systemVersion, [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?"];
    NSArray *names = @[@"boot_trace.log", @"exception_last.txt", @"crash_signal.log", @"boot_trace_prev.log"];
    for (NSString *n in names) {
        NSString *p = [doc stringByAppendingPathComponent:n];
        NSString *s = [NSString stringWithContentsOfFile:p encoding:NSUTF8StringEncoding error:nil];
        [all appendFormat:@"===== %@ =====\n%@\n\n", n, s ?: @"(不存在)"];
    }
    NSString *out = [doc stringByAppendingPathComponent:@"诊断日志汇总.txt"];
    [all writeToFile:out atomically:YES encoding:NSUTF8StringEncoding error:nil];
    return out;
}
