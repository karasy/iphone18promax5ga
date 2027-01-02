# 踩坑错题本（PITFALLS）

记录真实设备日志、官方 IPCC 对比与云端 CI 中踩过的坑，避免后续版本重犯。

## 1. 「独立 5G」开关消失但仍有 5GA
- **现象**：移动与广电设置里的「独立 5G」开关全部消失，但状态栏/测速仍有 5GA，底层日志仍驻留 `kRatNR`（`3GPP-NR-TDD`）。
- **根因**：苹果官方 `iPhone17 74.0.2/*.ipcc`（四家全部）原生设置均为 `Show5GStandaloneSwitch = False`、`Enable5GStandaloneByDefault = True`、`DataIndicatorOverrideForNRMmwave = 'NRCA'`。旧版 `v1.3.1～v1.3.3` 用默认 `False` 的底稿覆写移动，且对广电只改 `DerPri` 两键不动开关。
- **修复**：四家 Overlay 底稿与安装逻辑均强制写入 `Show5GStandaloneSwitch = YES`、`Enable5GStandaloneByDefault = YES`、`NRCA = 'NRCA'`；卡片副行拆分 `sa_switch_on` 单独提示隐藏状态。

## 2. 广电在 `v1.3.1` 有开关，回退后突然消失
- **现象**：`v1.3.1` 与 `v1.3.3` 广电代码一致，但从废弃的 `v1.3.9` 回退后广电独立 5G 开关消失。
- **根因**：此前广电软链锁在 `device+carrier+46015+V64+73.0.plist`（该文件内 `Show5GStandaloneSwitch = True`）；`v1.3.9` 提供解锁目录锁开关并清除了 `uchg`、恢复 `0755`，导致 `CommCenter` 在重载后把卡 2 软链切到了 `device+carrier+46015+V64+74.0.2.plist`（原生 `False`）及 `/System/Library/Carrier Bundles/iPhone/46015`。
- **修复**：`v1.4.0` 对广电所有匹配 Overlay（`73.0` 与 `74.0.2`）同时开启 `Show5GStandaloneSwitch = YES` 并保持 `0555 + uchg` 防回写锁，不再依赖软链停留在 `73.0.plist`。

## 3. 广电 `cbn_official_base.plist` 缺失 42 个 `IMSConfig` 子键
- **现象**：对比官方 `CBN_cn.ipcc`（深度合并 `carrier.plist` + `overrides_V53_V54_V57.plist`），旧 `cbn_official_base.plist` 缺少 `ConferenceCalling`、`Media`、`SMS`、`Signaling`、`Voice`、`XCAP` 等 42 个子键。
- **修复**：以官方 `CBN_cn.ipcc` 深度合并结果重建 `Resources/cbn_official_base.plist`（52 键），并同步开启 `Show5GStandaloneSwitch = True`。`scripts/verify_repo.py` 已固化子键检查。

## 4. 中国移动非 `46000` 号段「能上网但打不了电话」
- **现象**：`v1.3.3` 修复了联通 `46009` 无法通话（移除 `mnc001` 硬编码），但仍有移动用户反映打不了电话。
- **根因**：官方 `CMCC_cn.ipcc` 原生**不含** `IMSConfig.SIM`，而旧 `cmcc_official_742_clean.plist` 和自动模式代码仍残留硬编码 `CarrierDomain = ims.mnc000.mcc460.3gppnetwork.org`，且引擎只对 `unicom` 执行了 `removeObjectForKey:@"SIM"`。`46002 / 46004 / 46007 / 46008` 号段因此无法正确注册 IMS 语音域。
- **修复**：移除 `cmcc_official_742_clean.plist` 中的硬编码 `IMSConfig.SIM`，引擎自动模式对 `cmcc` 与 `unicom` 统一剔除 `SIM`；PLMN 手动菜单补齐 `46004`；`scripts/verify_repo.py` 强制校验。

## 5. 双卡同运营商（双移动等）副卡漏写卡 LTE
- **现象**：两张移动卡「关于本机」都显示 `74.0.2`，但一张 5G SA，另一张只卡 4G/LTE。
- **根因**：`installOtherCarrierForSlot:` 原先用 `otherRefs` 过滤掉另一张卡软链正在引用的 Overlay；双卡同属移动时两张卡共享 `device+carrier+46000+V64+74.0.2.plist`，导致共享文件被跳过写入。
- **修复**：先算 `mccList` 再构建 `otherRefs`，另一张卡引用文件若匹配本运营商 `mccList` 则放行同步写入（异网双卡继续隔离保护）。同时提醒用户测试时互换「蜂窝数据」主副卡，排除正常 iOS DSDS 调度差异。

## 6. `/var/mobile` 与 `/private/var/mobile` 前缀不一致误判
- **现象**：真实手机日志曾出现 `提示：本卡软链目标位于 Overlay 目录外…：/var/mobile/Library/Carrier Bundles/Overlay/...`。
- **根因**：iOS Foundation 的 `stringByStandardizingPath` 会去掉 `/private` 前缀，导致与 `kOverlayDir`（`/private/var/mobile/...`）的 `hasPrefix:` 比较失败。
- **修复**：全局单一函数 `SA_NormalizePrivateVar`（标准化后补回 `/private`），统一接入 `SA_ResolvedLinkAbsPath`、`SA_GrantUpTree`、`SA_IsAllowedBackupDir` 与备份导入路径校验。

## 7. Linux 云端构建（`clang-17 + ld64.lld + iPhoneOS16.5.sdk`）坑点
- `stub_include/xpc/xpc.h` 初始缺少 `xpc_type_t`，导致 `Foundation/NSXPCConnection.h` 报 3 个 `expected a type` 错误；且并发提交曾叠加两条不同 `typedef`（`const struct _xpc_type_s *` 与 `const void *`）触发重定义。最终保留单一 `typedef const void *xpc_type_t;`。
- Ubuntu `lld-17` 为 multi-call binary，必须通过 `ld64.lld` 文件名（`argv[0]`）启动 Mach-O 模式。
- 避免引入 `UniformTypeIdentifiers` 或 `@available` / `__builtin_available`（以免缺 `libclang_rt.ios.a` 或额外框架）。

## 8. 备份管理 UI 与导入安全细节
- 后台 `dispatch_async` block 内严禁直接解引用 `ws->_eng`（`ws` 为 `nil` 时必崩），必须先绑定强引用局部变量再判空。
- 备份/恢复/导出等耗时操作期间须禁用 `navigationController.interactivePopGestureRecognizer`，避免侧滑中断。
- `importBackupFromURL:` 除 `links`/`overlays`/`extra_files` 外，还必须校验 `dirs` 路径严格位于 `kCBRoot` 范围内。

## 9. 废弃版本（`v1.3.6～v1.3.9`）变 LTE 用户标准自救 SOP
1. 同包名覆盖安装 `v1.4.0 (build 14)`（保留原有备份）。
2. 先在「安全备份与恢复 → 新建」备份当前状态兜底。
3. 点卡片右上角「更改 → PLMN 归属域」确认回到 **「自动」**（`NSUserDefaults` 会随覆盖安装保留）。
4. 对异常卡点「开启 5G/5GA」，完成后**手动关机再开机**（全黑 10 秒，不要只开关飞行模式）。
5. 若旧版曾写坏广电 `IMSConfig`/`apns` 或软链掉成 `Default.bundle`：在「安全备份与恢复」中恢复最早的 `[基线]`（`original_baseline`）或旧版手动备份，重启后再开启；若仍无架子，用卡贴菜单重搭到正常 4G 后再刷 `v1.4.1`。

## 10. `v1.4.0` 反馈：`ShowVoNRSwitch` 隐藏、iOS `27.3.1` 的 `74.0` Overlay 与 DSDS 单通
- **「独立语音（VoNR）」开关消失**：官方 `74.0.2` 四家 IPCC 均设 `ShowVoNRSwitch = False`；`v1.4.1` 已在四家底稿与安装逻辑统一设为 `YES`（并保底 `SupportsVoNR = YES`），方便展示与在通话异常时手动回退 VoLTE。
- **iOS `27.3.1` 移动双卡重启变 `74.0`**：旧必写列表只有 `@[@"73.0", @"74.0.2"]`，漏了 `74.0`；`v1.4.1` 改为 `@[@"73.0", @"74.0", @"74.0.2"]`，手动 PLMN 软链若原指 `74.0` 则保留 `74.0`，并把 `SA_ApplyDirMode` 的 `uchg` 真实错误码（`e1`）写入 `engine_log.txt`。
- **电信+联通通话时另一卡无信号 / 30 秒无服务 / 提示无法上网**：iPhone 为 DSDS 单通硬件（非双通）；需在「设置 → 蜂窝网络 → 蜂窝数据」开启 **允许切换蜂窝数据**，挂断后自动恢复属正常。若挂断后仍长期无服务或电信作为数据卡仍断网，可先关闭刚放出的「独立 5G 语音」开关做 VoLTE 对照排查，切勿盲删电信官方 `mnc011` 或联通 `apns`。

## 11. `v1.4.1` 反馈：污染基线、恢复静默吞错与 `unicom_pri.der.pri` 校验失败
- **问题版本污染 `original_baseline`**：若用户首次运行的是废弃版本（`v1.3.4～v1.3.9`）或其他工具，`original_baseline` 会永久保存已损坏状态且旧快照无 `app_version`。`v1.4.2` 新增 `restoreOfficialCleanFallbackForCarrierType:slot:error:`（内置官方 `iPhone17 74.0.2` 纯净兜底还原，不依赖历史备份、自动先存 `pre_restore_*` 并保留卡贴其它软链），并标注无版本旧基线；同时首次 `original_baseline` 改为全量备份双卡与四家素材。（后续反馈确认：曾反复切换旧版导致移动卡始终 `LTE` 的用户在重装系统后用新版即恢复正常，印证了旧版污染可令沙盒基线失效。）
- **`restoreFromSnapshotDirUnlocked:` 静默吞错**：此前未检查 `symlink(...)` 与 `SA_WriteInPlace(...)` 返回值，写失败也误报成功；`v1.4.2` 已统一收集 `writeErrs` 并返回 `NO`。
- **`unicom_pri.der.pri` 哈希校验失败**：核验官方 `Unicom_cn.ipcc`、仓库与 `v1.3.3/v1.4.0/v1.4.1` 发布包均完全一致（`15,947` B，SHA `e6616fef...`，`testzip()` 无 CRC 错）。单机失败系下载/签名工具丢包损坏或第三方二改包所致；`v1.4.2` 拆分为 `SA_LoadAndVerifyBundledAsset` 明确区分「缺失/不可读」「0 字节」「长度/SHA 不符」（绝不放宽校验），并在 `deep_diag_latest.txt` 加入全量内置素材自检。

## 12. `v1.4.3` UI 玻璃化与 Linux 链接坑点
- **未链接 `QuartzCore` / `CoreGraphics` 常量**：`ld64.lld` 仅链接 UIKit 等 8 个框架，使用 `kCACornerCurveContinuous`、`CGRectZero` 或错写 `UISheetPresentationDetent` 会报编译/链接失败；应改用 `@"continuous"`、`[super init]` 与 `UISheetPresentationControllerDetent`。
- **背景层占用 `subviews[0]` 导致大标题重叠**：`SA_InstallAmbientBackdrop(self.view)` 将光晕层插入 `index 0` 后，UIKit 不再自动追踪 `_scrollView` 与导航栏联动；必须保持 `_scrollView.topAnchor` 绑定 `self.view.safeAreaLayoutGuide.topAnchor` 并显式调用 `[self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll]`。
- **Linux `clang-17` 最高 SDK 上限**：`theos/sdks` 最新 release 仅至 `iPhoneOS16.5.sdk`，真液态玻璃折射边框需新版 Xcode SDK；`v1.4.5` 已切换 GitHub Actions `macos-26`（Xcode 26.6 + `iPhoneOS26.5.sdk`）作为正式构建链路。

## 13. `v1.4.5` 真 Liquid Glass、`CoreGraphics` 常量与 `Assets.car` 体积
- **未链接 `CoreGraphics` 导致 `CGAffineTransform` 符号报错**：`UIHelpers.m` 光晕微动动画使用 `CGAffineTransformMakeTranslation` / `CGAffineTransformIdentity` 会链接失败；改用结构体字面量 `(CGAffineTransform){1, 0, 0, 1, tx, ty}` 零额外框架通过。
- **`UIGlassEffect` 禁止叠加假白边与 `clipsToBounds`**：iOS 26+ 下须配合 `UICornerConfiguration`（运行时探测）渲染光学折射高光边。
- **`Assets.car` 体积来源与后续瘦身待办**：`actool` 将三套 `1024×1024` 图标编为 8 个 rendition、28 段 LZFSE 压缩块（`304 KB`）并因 `universal` 多生成了 `14.9 KB` `AppIcon76x76@2x~ipad.png`。后续计划采用方案 A：`--target-device iphone --optimization space` 无损瘦身。
- **分类方法声明警告（已清理）**：`StandaloneEngine+Diagnostics.m` 实现的方法已迁入 `StandaloneEngine (DiagnosticsAndUSB)` 分类声明，消除 `-Wobjc-protocol-method-implementation` 警告。

## 14. 卡贴自定义长文件名导致 `carrierTypeForSlotAuto:` 误判 `unknown`
- **现象**：用户体检报告中 `carrierName`、`SIM MCCMNC` 均为空，`com.apple.carrier_2.plist` 指向卡贴自定义包 `device+carrier+46011<IMSI后缀>_ID-<ICCID>_ID-.bundle+V64+73.0.plist`（而 `com.apple.operator_2.plist` 仍指 `46011+V64+72.0.1.plist`）。旧正则 `device\+carrier\+([0-9]{5,6})\+` 要求 5～6 位数字后紧跟 `+`，导致识别失败。
- **修复**：`carrierTypeForSlotAuto:` 放宽正则为 `device\+carrier\+([0-9]{5})`，依次兜底读取 `carrier`/`operator` 软链与 `Operator`/`Carrier` BundleLinks 软链前缀；共享 Overlay 判断封装为 `SA_OverlayNameMatchesMCC` 同步兼容卡贴 `_ID-` 长文件名。

## 15. `v1.5.0` 链接、`UISwitch` 裁切、菜单回顶与多地区运营商隔离
- **`CGPointZero` 链接 `CoreGraphics` 报错**：`SecondaryViewControllers.m` 偶现 `CGPointZero` 导致 `macos-26` 链接 `_CGPointZero` 失败；改用 `CGPointMake(0, 0)` 并在 `verify_repo.py` 新增 `CGPointZero`/`CGSizeZero`/`CGRectZero` 拦截。
- **3s 定时刷新重置打开中的 `UIButton.menu`**：每次刷新重赋 `changeBtn.menu` 会把展开滚动的菜单拉回顶部；`SimCardBox` 增加 `changeMenuKey` / `plmnMenuKey` 缓存与 `!isHeld` 保护。
- **长副标题将 `UISwitch` 挤出卡片边界**：约束写法易压缩右侧开关；统一改为横向 `UIStackView`（图标与 `UISwitch` 设 `Required` hugging/compression，文本栈设 `DefaultLow`）。
- **多地区载体差异隔离与老高通性能取舍**：CUniq HK（`45407`）独立 `0.1.161` PRI 与 `unicom_hk` 关键词防与大陆联通串包；Singtel（`52501`）仅处理 `74.0` Overlay 且保留官方 `5G+` 标识；港澳漫游 `hkroam` 禁入兜底与 `CarrierLab.bundle` 并动态读取 `NonPublicNetwork.bundle`。老高通 `14/15/16` 默认兼容模式补齐 `Show5GSwitch` / `Enable5GAutoByDefault`，仅允许主动选择实验性全量模式（`!priExplicitUnknownNonX80`）。
- **复制粘贴校验变量遗漏**：`restoreFromSnapshotDirUnlocked:` 预校验循环曾误用仅存在于 `verifyBackupAtPath:` 的 `needSHA`/`mismatch`；提交前 `git diff` 审查拦截并改为 `dict == mLinks` 与错误码 `1005` 提前返回。

## 16. `v1.5.2` 液态玻璃、2-Tab、`core.autocrlf` 与 Release/Actions 哈希差异
- **`self.title` 会覆盖底栏 Tab 标题**：在 `UITabBarController` 子导航栈里设置 `self.title = @"5GA 助手"` 会同时改写 `tabBarItem.title`（覆盖原本的 `5GA`）；应仅设置 `self.navigationItem.title`。
- **不透明 `InsetGrouped` 表格破坏玻璃统一感 & 过紧间距贴边**：`ToolsViewController` 使用 `UITableViewStyleInsetGrouped` 会渲染纯白实色行；改为 `UIScrollView` + 无缝 `SA_GlassCard(radius:24, interactive:YES)` 分组卡并保留 `14～18pt` 留白与 `46pt` 按钮高度。`SA_GlassCard` 不可仅在 `interactive:YES` 时启用 `UIGlassEffect`，否则普通卡片会失去玻璃折射感。
- **macOS Bash 3.2 `set -u` 空数组报错**：`EXTRA_OPT=()` 在 Bash 3.2 + `set -u` 下展开 `"${EXTRA_OPT[@]}"` 会触发 `unbound variable`；所有构建分支均须显式赋值（如 `EXTRA_OPT=(-O2)` / `EXTRA_OPT=(-Oz)`）。
- **Windows `core.autocrlf=true` 破坏 plist SHA-256**：切分支时 CRLF 转换会导致 12 份 `cuniq_*.plist`/`singtel_*.plist` 校验失败；已在 `.gitattributes` 锁定 `Resources/*.plist -text`。
- **Release 资产与 `main` Actions Artifact 哈希差数字节**：`v1.5.0` 发布时上传了 `ci/v1.5.0` 构建的 IPA（`1,024,454 B`），合并 `main` 后 CI 再次重编产生 `1,024,457 B`（Xcode `LC_UUID`/zip 时间戳非确定性）。后续正式发布统一先推 `main`，再下载并校验该 `main` CI 产出的同一个 IPA 上传 Release，确保三处哈希 100% 一致。
