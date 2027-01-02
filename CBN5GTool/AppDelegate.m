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

#import "AppDelegate.h"
#import "ViewController.h"
#import "SecondaryViewControllers.h"
#import "UIHelpers.h"
#import "StandaloneEngine.h"
#import "CBNTrace.h"

@interface AppDelegate () <UITabBarControllerDelegate>
@property (nonatomic, weak) ViewController *homeVC;
@property (nonatomic, weak) ToolsViewController *toolsVC;
@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    CBNTraceLog(@"didFinishLaunching enter");
    // 本工具仅使用 hotd0g 路线：避免 worse_query 在无 App Group 的自签环境下操作 Caches 交换
    [[NSUserDefaults standardUserDefaults] setInteger:3 forKey:@"WQAccessRoute"];
    [[NSUserDefaults standardUserDefaults] synchronize];

    ViewController *homeVC = [[ViewController alloc] init];
    UINavigationController *homeNav = [[UINavigationController alloc] initWithRootViewController:homeVC];
    homeNav.navigationBar.prefersLargeTitles = YES;
    homeNav.navigationBar.tintColor = CBNBlue();
    UIImageSymbolConfiguration *tabReg = [UIImageSymbolConfiguration configurationWithWeight:UIImageSymbolWeightRegular];
    UIImageSymbolConfiguration *tabSel = [UIImageSymbolConfiguration configurationWithWeight:UIImageSymbolWeightSemibold];
    homeNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"5GA"
                                                       image:[UIImage systemImageNamed:@"antenna.radiowaves.left.and.right" withConfiguration:tabReg]
                                               selectedImage:[UIImage systemImageNamed:@"antenna.radiowaves.left.and.right" withConfiguration:tabSel]];

    ToolsViewController *toolsVC = [[ToolsViewController alloc] init];
    UINavigationController *toolsNav = [[UINavigationController alloc] initWithRootViewController:toolsVC];
    toolsNav.navigationBar.prefersLargeTitles = YES;
    toolsNav.navigationBar.tintColor = CBNBlue();
    toolsNav.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"工具"
                                                        image:[UIImage systemImageNamed:@"wrench.and.screwdriver" withConfiguration:tabReg]
                                                selectedImage:[UIImage systemImageNamed:@"wrench.and.screwdriver.fill" withConfiguration:tabSel]];

    __weak ViewController *weakHome = homeVC;
    toolsVC.isHomeBusy = ^BOOL {
        return weakHome ? weakHome.isOperationBusy : NO;
    };
    toolsVC.onOptionsChanged = ^{
        [weakHome syncMenusFromExternalPreferences];
    };

    self.homeVC = homeVC;
    self.toolsVC = toolsVC;

    UITabBarController *tabVC = [[UITabBarController alloc] init];
    tabVC.delegate = self;
    tabVC.viewControllers = @[homeNav, toolsNav];
    tabVC.tabBar.tintColor = CBNBlue();
    // iOS 26/27 自动走系统原生 Liquid Glass 悬浮胶囊底栏；iOS 15–25 配置标准外观避免透明黑底
    if (!SA_IsLiquidGlassAvailable()) {
        UITabBarAppearance *barApp = [[UITabBarAppearance alloc] init];
        [barApp configureWithDefaultBackground];
        tabVC.tabBar.standardAppearance = barApp;
        tabVC.tabBar.scrollEdgeAppearance = barApp;
    }

    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = CBNBg();
    self.window.tintColor = CBNBlue();
    self.window.rootViewController = tabVC;
    [self.window makeKeyAndVisible];
    CBNTraceLog(@"didFinishLaunching done (window visible)");
    return YES;
}

- (BOOL)tabBarController:(UITabBarController *)tabBarController shouldSelectViewController:(UIViewController *)viewController {
    if (viewController == tabBarController.selectedViewController) return YES;
    BOOL homeBusy = (self.homeVC && self.homeVC.isOperationBusy);
    BOOL toolsBusy = (self.toolsVC && self.toolsVC.isOperationBusy);
    if (homeBusy || toolsBusy) {
        SA_HapticNotify(UINotificationFeedbackTypeWarning);
        UIViewController *top = tabBarController.selectedViewController;
        if (top && !top.presentedViewController) {
            NSString *msg = homeBusy
                ? @"正在写入或恢复配置，请等待当前操作完成后再切换页面。"
                : @"正在切换目录防回写锁状态，请稍候。";
            UIAlertController *a = [UIAlertController alertControllerWithTitle:@"操作进行中"
                                                                      message:msg
                                                               preferredStyle:UIAlertControllerStyleAlert];
            [a addAction:[UIAlertAction actionWithTitle:@"好" style:UIAlertActionStyleCancel handler:nil]];
            [top presentViewController:a animated:YES completion:nil];
        }
        return NO;
    }
    return YES;
}

- (void)applicationDidEnterBackground:(UIApplication *)application {
    [[StandaloneEngine sharedEngine] pauseUsbPolling];
}

- (void)applicationWillEnterForeground:(UIApplication *)application {
    [[StandaloneEngine sharedEngine] resumeUsbPolling];
}

@end
