# Changelog

所有重要变更均记录于此。版本号遵循 `<CFBundleShortVersionString> (build <CFBundleVersion>)`。

## [1.5.2] (build 24) - 2027-01-02

全面精修界面与信息架构为 **2-Tab 极致简洁底栏**（「5GA」/「工具」）、消除主/副软链误报告警，并落地安全无损打包瘦身（零新增资源、零新增系统框架）。

- **主/副软链状态机分级降噪**：拆分 `same` / `split_ready` / `split_mismatch` / `cross_carrier` / `one_side_missing`；双边均就绪且同运营商同模式时保持绿灯正常生效（弱提示「主副文件不同」），仅真实冲突/半开/跨网报橙色并给出明确原因，并复用到体检报告消除重复判定。
- **原生 2-Tab 底栏与全量 Liquid Glass 恢复**：根控制器升级为 `UITabBarController`（写入期间 `isOperationBusy` 拦截切 Tab 并震动提醒；iOS 15–25 配 `UITabBarAppearance` 防黑底，iOS 26+ 保持原生悬浮胶囊底栏）。全面恢复苹果原生 iOS 26/27 **Liquid Glass**：`SA_GlassCard` 全部启用真 `UIGlassEffect` + `UICornerConfiguration`（无假白边），`MKCfgBtn` / `MKSecondaryBtn` 运行时接入 `prominentGlassButtonConfiguration` / `glassButtonConfiguration`，搭配低饱和柔和光晕折射底（`ReduceTransparency` 动态切换高可读实色回退，iOS 15–25 回退真毛玻璃）。Tab 1「5GA」（`prefersLargeTitles=NO`）严格按顺序呈现：**顶部可直接选模式并持久化 `preferred_install_mode` 的胶囊（自动推荐 / 正常 / 兼容）→ 双卡（保留 `link_state` 与 `UIRefreshControl`）→ 独立「请作者喝奶茶 · 赞赏」液态玻璃条（1 步弹半屏收款码）→ 赞助商原版大海报（`ScaleAspectFit` 零裁切）→ 底部独立居中署名与开源协议区**。
- **半屏模式选择与赞赏弹层**：点击「开启 5G/5GA」升级为原生 `UISheetPresentationController` 半屏卡片选择（推荐项置顶，高危机型强选正常模式仍保留红字二次确认）；`DonateViewController` 适配原生半屏 Sheet（深色模式纯白托底完整不裁切），主页与「工具」页复用同一弹层无重复代码。
- **Tab 2「工具」5 大 PM 分组**：`ToolsViewController` 升级为全量 `SA_GlassCard`（真 `UIGlassEffect` 连续分组圆角卡片 + 左对齐大标题，移除冗余说明 Footer 与死白表格），清晰收拢 5 组 10 行且 `viewWillAppear:` 自动重同步：① **排查与诊断**（问题指南、运行日志与报告、素材完整性自检）；② **备份与恢复**（安全备份与恢复及计数 pill badge，保留官方兜底与清理自动备份）；③ **保护与日常开关**（目录防回写锁含 busy 防重入与失败回弹、连 Wi-Fi 保持 5G SA、全局 5G 状态栏图标单一入口并同步回主页）；④ **开发者调试**（默认关闭的 USB 调试通道 `task.json`，开启前二次确认）；⑤ **关于与支持**（赞赏支持、开源协议与版权声明）。
- **二级页全面精修与无障碍/内存优化**：删除死代码 `MKRowCard`；背景光晕仅在首页运行轻量漂移（其余页静态柔和光晕折射，离屏更省电）；补齐 `UIAccessibilityIsReduceTransparencyEnabled` 动态切换高可读实色回退、Dynamic Type、≥44pt 热区与按压触觉反馈；日志页 4 层顶栏压为 2 层、指南页补搜索并同步新入口文案、赞赏页修同心圆角与自适应高度、备份页精简行高并加左滑导出/删除。
- **安全无损打包瘦身**：UI 文件启用 `-Oz`（引擎与 `Vendor/WQAccess` 保持 `-O2`），新增安全符号剥离（macOS `xcrun strip -x`；Linux `ld64.lld -Wl,-S` 并按需检测 `llvm-strip-17`/`llvm-strip`），三处 ZIP 打包统一升级至 `compresslevel=9`。

## [1.5.1] (build 23) - 2026-12-31

修复 `iPhone 18 Pro Max` 机型识别误伤，并开放全部机型自选「正常模式 / 兼容模式」（系统仅按硬件与基带特征给出推荐与风险提示）。

- **补齐 `iPhone19,7` 识别名并区分美版/非美版**：`SA_FriendlyDeviceName` 明确区分 `iPhone19,3`（`iPhone 18 Pro Max（美版）` · 高通 X80）与 `iPhone19,7`（`iPhone 18 Pro Max（非美版）` · 苹果 C2 基带），不再显示笼统的「未识别机型」。
- **解除 `iPhone19,3` 因非常规 PRI/板号导致的硬拦截**：副卡/外卡/卡贴包触发 `priExplicitUnknownNonX80` 时，不再连坐锁死整机；改为标注异常槽位/板号/PRI 并推荐兼容模式，仍允许用户自选正常模式。
- **全部机型自选「正常模式 / 兼容模式」**：新增 `installForSlot:carrierType:modeOverride:error:`（`full` / `compat` / `auto`）；点「开启 5G/5GA」弹窗内推荐项置顶标 `（推荐）`；已知 C1/C1X/C2（含 `iPhone19,7`）、≤iPhone 13 与未核验机型标红高危提示，强行选「正常模式」写入 X80 PRI 需二次确认。
- **状态识别与文案同步**：记录每卡 `last_mode_<slot>`，确保用户在非 `legacy_overlay_only` 机型选用兼容模式后状态正确显示「兼容模式已开启」；同步主页机型胶囊、一屏摘要与问题指南文案。

## [1.5.0] (build 22) - 2026-12-31

整合 PR #8、PR #5 与 **`taotao5/CarrierSA`** 核心优点的里程碑版本（含未单独发版的 `1.4.8` 全部改动）：新增**港澳漫游 5G SA**（动态挂载系统 `NonPublicNetwork.bundle`）、**手动目录防回写锁开关**、**`SA on Wi-Fi` 试验开关**与 **5G 图标切换**，并在「港澳运营商」选择菜单内置优雅署名致谢。

### 新增与优化（致谢 `taotao5/CarrierSA` / `campsv/CarrierSwitch`，GPL-3.0-or-later）
- **港澳漫游 5G SA（`hkroam` · CMHK `45412` / CTM `455xx` 等）**：不打包额外 `.der.pri`，原地保留原卡 VoLTE / IMS / APN 并动态解析系统自带 `/System/Library/Carrier Bundles/iPhone/NonPublicNetwork.bundle/*.der.pri`（优先按板号匹配，缺失/不可读则安全报错中止），同步写入 `AllowSAOnWiFiAssociation = YES` 并提示漫游 VoNR 仅作 `SA on Wi-Fi` 前置开关。
- **手动「目录防回写锁」开关（`0555+uchg` ⇄ `0755`）**：主页新增一键开关卡片（`directoryLockStatus` / `setCarrierDirectoriesLocked:error:`），换卡（含 eSIM）或进卡贴菜单前可直接解锁而不删除已写入配置，操作完一键锁回。
- **`SA on Wi-Fi` 试验开关**：默认关闭（保护大陆 `460xx` 零回退），开启后重新点「开启 5G/5GA」即同步写入 `AllowSAOnWiFiAssociation = YES`；港澳漫游模式默认开启。
- **可选 5G 图标偏好**：卡片「更改 → 5G 图标」支持 `5GA (NRCA)`、`5G+ (NRPlus)`、`5G UC (NRUC)`、`5G UW (NRUWB)`。
- **「港澳运营商」优雅署名分组**：`更改` 菜单独立划出「港澳运营商」分组，以系统原生 `subtitle` 淡色副标题展示贡献者署名（`CUniq HK`：`PR #5 · chengbaojian6676-arch`；`港澳漫游 5G SA`：`taotao5/CarrierSA`），并同步更新 App 内声明页与 `NOTICE.txt`。
- **修复 Issue #9 / #10（全量源码复查）**：`statusWithSlot:` 不再把缺失的 `DerPriFileVersion` 伪装成预期值 `6.2.162` 或误显「已开启 5G/5GA」，改为如实返回「未声明」并独立展示「检测到配置（PRI 未声明）」及 `expected_pri_version`；同网双卡点击开启时（无论 PLMN 偏好是否一致）统一去掉矛盾的「不改动另一张卡」表述。
- **审计加固（`audit_report_d5a6145`）**：修复 `build_standalone.sh` 漏链 3 个 `.o`；USB `task.json` 轮询改默认关闭开关门控、串行队列、`64 KB` 上限与白名单校验；`CBNTrace.m` 改为双缓冲 + 纯 async-signal-safe 崩溃记录与原子日志轮转；修复 `SA_WriteInPlace` 错误指针类型、`SA_PrepareDirWritable` 路径归一化、`installRoamingSAForSlot:` 边界校验/`last_install_snapshot.txt`/回滚报错、`hkroam` 误入兜底与 `CarrierLab.bundle`、`SA_ResolveNonPublicPri` X80 板号优先、`_ID-`（`linkDetails` / `SupportedSIMs`）隐私脱敏、`initWithDocumentTypes:` 安全导入、刷新与日志切 Tab 补刷、目录锁忙碌态与准确状态回显；同步 `build_ipa_macos.sh` 资源/版权断言及 `verify_repo.py` 门禁。
- **二轮收口（`audit_report_round2_d205d9b`）**：修复 `pollUsbTaskTick` `@catch` 吞 `result.json`/通知、`task.json` 软链绕过体积检查与 `diag` 真实 `ok`；`CBNTrace.m` 加 `write()==0` 防死循环、`.trim` 确认 `fsync`/`close` 才 `rename`、`cbn_set_step` 入锁、`g_traceLogMutex` `@try/@finally` 与信号重入保护；`StandaloneEngine.m` 新增 `SA_ReadManifestJSON` 防 4 处 `nil` 崩溃、`SA_RedactLogPath` 覆盖 `tDir` 与 `engine_log.txt`、`kQPEDir` 纳入目录锁开关统一管理、`deepResetCarrierForType:` 排除 `EACCES`/`EPERM` 误判死链；「运行日志」页新增默认关闭的「USB 调试通道（task.json）」开关（开启前二次确认）与 `运行体检` 防连点，并统一多处中文文案（去重 `港澳漫游 5G SA`、Tab `体检`→`报告`、`目录防回写锁`、关机等待 10 秒再开机等）；更新微信收款码。
- **新增 Singtel 新加坡（PLMN `52501`）支持与完整社区致谢**：合入源自 `@chengbaojian6676-arch/BaoJian-Cheng`（原始资料 `j6js/iOS-Carrier-Bundles` commit `e3a0eee`）的 `SingTel_sg.bundle 74.0` 官方 6 件原件与合成干净底稿 `singtel_official_742_clean.plist`，独立 `SingTel5GA.bundle`（PRI `6.2.161`，复用 `overrides_V64AP.plist`，未手选图标时保留官方 `5G+ / NRPlus` 标识，仅处理 `74.0` Overlay）；「更改」菜单扩为「港澳及海外运营商」并在菜单副标题、`NOTICE.txt` 与 App 内声明页完整署名 PR #8 / Issue #9 & #10（`@firstlightwcx` / `dawn`）、PR #5 & Singtel（`@chengbaojian6676-arch`）、Issue #6（`@edwardluo2025-wq`）与 `taotao5/CarrierSA`（Fork 自 `campsv/CarrierSwitch`）。
- **老高通兼容/全量可选 + 卡片一级 PLMN 胶囊**：针对 iPhone 14 Plus 等老高通用户反馈（`v1.4.7` 兼容模式 40M vs `v1.4.5` 全量模式 480M），仅对 `14/15/16` 高通白名单在开启弹窗提供「兼容模式开启（推荐）」与「全量模式开启（实验，同 v1.4.5）」（C1/C1X/C2 与 ≤13 仍硬拦截），同时在兼容模式补写缺失的 `Show5GSwitch` 与 `Enable5GAutoByDefault`；主页精简重构为 iOS 分组式液态玻璃布局：顶部合并机型与实时蜂窝制式为单张双行卡；每卡 `PLMN 自动 ⌄` 改为状态副行右侧无边框轻量文字入口（与顶部「更改 ⌄」彻底拉开距离）；工具菜单（备份/指南/赞赏）与高级开关（目录锁 / Wi-Fi 保 SA）各合并为一张分组卡并修复长副标题将 `UISwitch` 挤出卡片边界的布局问题。
- **三轮终审收口（`audit_report_round3_a5b8f1e`）**：`SimCardBox` 增加 `changeMenuKey`/`plmnMenuKey` 缓存与 `isHeld` 保护（修复 3s 定时刷新导致展开滚动的「更改」菜单自动回顶）；`canForceFullMode` 补 `!priExplicitUnknownNonX80`；`restoreFromSnapshotDirUnlocked:` 逐条校验 `NSDictionary` 并上浮缺失文件错误；`verifyBackupAtPath:` 拦截 `existed:YES` 且 `file` 为空的条目；余下 14 处原始路径/软链日志统一接入 `SA_RedactLogPath`；`LogsViewController` `usbCard` 补齐 `UIStackView` 防开关裁切并重同步开关；目录防回写锁文案改为「换卡或改卡贴前关闭」（指南保留 `含 eSIM`）；清掉残余旧「体检」与 `74.0.2` 表述，目录锁计数统一取 `SA_ManagedLockDirs().count`。

## [1.4.8] (build 21) - 2026-12-30

择优合入社区 [PR #8](https://github.com/biglod/iphone18promax5ga/pull/8) 与 [PR #5](https://github.com/biglod/iphone18promax5ga/pull/5) 的核心改进并修复兼容性问题：消除旧残留文件误报、主页实时分开展示蜂窝制式、体检隐私脱敏、备份直存「文件」，并新增 **CUniq HK（`PLMN 45407`）** 实验支持。

### 择优合入 PR #8（状态核对、蜂窝制式、隐私脱敏与导出体验）
- **只核对当前生效软链（修复旧 `73.0` 残留误报）**：`statusWithSlot:` 不再遍历 `Overlay/` 目录里的无关旧文件，仅读取 `com.apple.carrier_<S>.plist` 与 `com.apple.operator_<S>.plist` 实际指向的 Overlay；同步检测并提示「主/副软链不一致」（`link_conflict`）。
- **新增「当前蜂窝制式（系统实时）」卡片（`CBNLineStatus.h`）**：利用已链接的 `CoreTelephony` 将「配置字段状态」与 iOS 报告的实时制式（`4G LTE / 5G NSA / 5G NR`）分开显示，按数据服务标识跟踪线路变化，不把服务 ID 当卡槽号、也不把 NR 当 5G-A。
- **双卡 PLMN 偏好冲突提示与刷新防乱序**：写入前若两张卡同属一运营商但 `plmn_pref_*` 不一致，弹窗给出醒目提醒（不强行锁死按钮）；首页刷新新增 `_refreshGeneration` 代号防止旧结果覆盖新状态，并将 `manualType1/2` 改为 `atomic, copy`。
- **`_ID-` 长文件名隐私脱敏与字段严谨校验（`CBNProfileCheck.h`）**：摘要、详情及 Overlay 列表自动隐藏改卡长名中的号码/ICCID；`statusWithSlot:` 改用 `CFBoolean` 严格判定开关，补充 `IMS APN` 与 `CarrierDomain` 核对；备份导出升级为 `UIDocumentPickerViewController` 直存「文件」（完成/取消/销毁时自动清理临时包），指南补充「卸载 vs 删除 App」说明。
- **保留原有可用性与自救能力（修复 PR #8 的 4 项回退）**：继续兼容 `72.0.1 / 73.0 / 74.0 / 74.0.2 / 74.5.2` 等任意版本（不写死 `74.0.2`）；保留自动提权读取（避免冷启动按钮永久置灰）；保留官方纯净底稿兜底、强力重置、完整摘要字段（`PRI / SA / VoNR / NRCA / CarrierDomain / 目录锁`）以及手动关机重启指南。

### 择优合入 PR #5（新增 CUniq HK · PLMN `45407` 支持，待真机反馈核验）
- **独立 `CUniqHK5GA.bundle` 与防串包**：新增 `45407`（`Unicom_hk.bundle`）识别、手选与 PLMN 子菜单，拆细关键词 `unicom_cn` / `unicom_hk` 防止与大陆联通串包；覆盖双卡恢复、备份白名单、脏基线检测、官方兜底、强力重置与内置素材自检（五家共 34 项校验）。
- **修复 PR #5 的 4 项问题**：补齐 `signatures/overrides_V64AP.plist`（复用官方 `cuniq_sig_override.plist`，对齐大陆四家 `V64` 布局）；在 `cuniq_official_742_clean.plist` 补齐 `ShowVoNRSwitch` / `SupportsVoNR` 以通过门禁；新增 `targetPRIVersionForCarrierType:` 区分 CUniq HK **`0.1.161`** 与大陆四家 `6.2.162`（修复兜底恢复写死 `6.2.162`）；补全 `scripts/build_ipa_macos.sh` 资源断言与 `verify_repo.py` 9 份底稿校验。

## [1.4.7] (build 20) - 2026-12-30

三档机型/基带分级适配（含老高通 14/15/16 安全兼容模式）、备份恢复链路全面加固、一屏精简诊断摘要、日志尾留滚动与 `Assets.car` 无损瘦身（含未单独发包的 `1.4.6` 全部改动）。

### 新增与防误刷拦截
- **三档机型 + 基带 PRI 分级校验**：新增 `deviceCompatibilityInfo` / `deviceCompatibilityWithGrant:`，同时检查 `hw.machine` 与现有 Overlay 板号/`DerPriFileName`/`DerPriFileVersion`：
  - **X80 完整模式（`x80_full`）**：`iPhone18,1/18,2/18,3`（iPhone 17 系列）与 `iPhone19,3`（iPhone 18 Pro Max）且未见旧代板号/旧 PRI → 照常写入 `6.2.162` 官方 PRI + 完整官方 `74.0.2` Overlay；
  - **老高通安全兼容模式（`legacy_overlay_only`）**：iPhone 14/14 Plus（`14,7/14,8`）、14 Pro/PM（`15,x`）、15/15 Plus（`15,4/15,5`）、15 Pro/PM（`16,x`）、16/Plus/Pro/PM（`17,1..17,4`）→ **不创建/不写入 X80 `6.2.162` PRI 目录、不改动任何软链、原样保留本机原生 `DerPriFileName`/`DerPriFileVersion`**，仅复用 `patchOverlayFileInPlace:` 原地开启 `Show5GStandaloneSwitch` / `Enable5GStandaloneByDefault` / `ShowVoNRSwitch` / `SupportsVoNR` / `NRCA`（及可选手动 PLMN）；仍拦截官方 X80 兜底还原；
  - **硬拦截（`blocked`）**：`iPhone17,5`（16e C1）、`iPhone18,4`（iPhone Air C1X）、`iPhone19,2`（18 Pro C2）、iPhone 13 及更早与其他未核验机型 → 硬拦截写入、官方兜底与跨机型备份导入。
- **一屏精简诊断摘要（发微信/酷安不再截断）**：`deepDiagnosticSnapshotGrant:` 顶部生成 15～22 行 `diag_summary_latest.txt`（含机型、iOS 版本、X80 兼容性、最近操作结果、双卡 PRI / SA / VoNR / NRCA / `IMSConfig.SIM.CarrierDomain`、目录锁状态、素材自检与备份状态），移除早已废弃为空的 `carrierName` / `SIM MCCMNC` 噪声；详情页精简 `Overlay` 枚举与无关运营商 PRI 列表。
- **`Assets.car` 无损瘦身**：`scripts/build_ipa_macos.sh` 为 `actool` 增加 `--target-device iphone --optimization space`，剔除多余 iPad 图标槽位并压缩图集。
- **主页一行机型模式胶囊与分类问题指南**：主页 SIM 卡上方新增液态玻璃单行机型识别胶囊（展示友好机型名如 `iPhone 18 Pro Max` 与三档模式，点击查看板号 / PRI 详情并跳转对应指南或日志）；「问题指南」重构为 `GuideViewController` 分类直达列表（按症状分组，内置「运行 27 项素材自检」「打开系统设置」「前往备份 / 日志」底部快捷按钮），素材异常 / 机型拦截 / 写入失败弹窗均可一键直达对应排查页。

### 备份 / 恢复与日志重构
- **统一安全点与双卡同运营商恢复**：主页「恢复配置」`restoreForSlot:` 现于恢复前自动保存 `pre_restore_*` 安全点；双卡同运营商时不再静默跳过共享 Overlay，改为弹出选择「连同双卡共享配置一起恢复（推荐）」或「仅还原当前卡软链」。
- **修实恢复吞错与目录重新锁死**：`restoreFromSnapshotDirUnlocked:` 全面检查 `SA_PrepareDirWritable`、全部 `unlink()` 及 `chflags`/`chmod` 返回值；恢复后公共工作目录保持 `0755` 未锁状态，防止脏基线里的 `0555+uchg` 被原样锁死；`restoreForSlot:` 改为按目录键逐个补齐原始权限。
- **备份清单升级与校验加固**：`manifest.json`（v7）补记 `hw_machine`、`ios_version`、`slot`、`carrier_type` 与 `is_dirty_baseline`（自动检测 `CarrierLab`/`*5GA.bundle` 或 `0555+uchg` 脏基线并标红提示）；路径统一经 `SA_NormalizePrivateVar` 归一化；`verifyBackupAtPath:` 强制要求 `overlays`/`extra_files` 含非空 `sha256`；`importBackupFromURL:` 校验机型一致并收紧为已知 `Carrier Bundles` 子目录白名单；备份页提示重装/换签名会清空本地备份。
- **日志滚动与导出重构**：`engine_log.txt` 增加完整日期（`yyyy-MM-dd HH:mm:ss.SSS`），超 `512 KB` 时按行尾留 `256 KB`（不再整份清空），缩短 Overlay 路径日志；`boot_trace.log` 增加 `256 KB` 上限；`CBNExportDiagnostics()` 汇总摘要、最近操作、体检、运行日志尾部与崩溃轨迹；日志页 Tab 重命名为 `摘要 / 体检 / 执行 / 启动 / 异常`（有摘要时默认打开摘要），显示文件更新时间，右上角分享支持「导出完整诊断包」。
- **紧急修复（同版本资产热更新）**：修复部分搭载旧运营商包（如 `72.0.1`）的美版 `iPhone19,3`（`iPhone 18 Pro Max`）与 `iPhone18,x` 因 `priLooksLegacyQcom` 优先级高于 `machineKnownX80` 被误降级为「老高通兼容模式」的问题；`priExplicitUnknownNonX80` 改为逐个核查全部 4 个软链（防止副卡非 X80/C2 变体被主卡遮蔽）并在拦截提示中展示实际异常板号/PRI；兼容模式弹窗改为展示真实 `compat[@"reason"]`，顶部机型胶囊详情补充 `DerPriFileName` 文件名便于排查。

## [1.4.5] (build 18) - 2026-12-29

基于 `v1.4.3` 的重大视觉与架构升级：切换 **`macos-26` + Xcode 26.6 + `iPhoneOS26.5.sdk`** 编译解锁真正的 iOS 26/27 **Liquid Glass**、全页面及二级界面统一适配、新增浅色/深色/着色三态高清图标与深色零闪白启动页、拆分前后台源码模块、修复日志页主线程读大文件卡顿并移除 `LockIPCC` 引用。

### 真 Liquid Glass 与全界面美化（相对 `v1.4.3`）
- **升级至 `iPhoneOS26.5.sdk` 原生液态玻璃**：CI 切换至 `macos-26`（Xcode 26.6），解锁 iOS 26/27 原生悬浮折射胶囊导航栏与玻璃材质；通过运行时探测接入 `UIGlassEffect`（交互行开启 `interactive = YES`）与 `UICornerConfiguration`（iOS 15–25 自动回退 `SystemThinMaterial`），并去掉原先压住光学折射的假白边与 `clipsToBounds`。
- **主页更清爽**：右上角恢复清晰易读的**「日志」**文字按钮（在 SDK 26 下自动渲染为悬浮液态玻璃胶囊）；移除底部重复的「运行日志 / 体检」入口卡与页脚冗余的「适配 iOS 15+」；状态切换增加 `0.2s` 淡入过渡，光晕底增加轻量呼吸漂移（遵循系统「减弱动态效果」）。
- **全部二级界面统一适配**：
  - **安全备份与恢复**：光晕毛玻璃背景 + 半透明分组行，全面迁至 `UIListContentConfiguration` 与语义色 SF Symbol 图标（绿盾基线 / 蓝书签手动 / 橙恢复前安全点 / 灰时钟自动），并为权限等待补上「取消」按钮。
  - **运行日志**：黑色终端框重构为随深浅色自适应的 `SA_GlassCard` 液态玻璃卡片，元信息精简为单行（`engine_log.txt · xx KB`），`✅` / `⚠️` / `❌` / `══` 自动着色高亮。
  - **问题指南 / 开源协议与版权声明**：统一光晕玻璃底与透明正文滚动区，联动悬浮液态玻璃导航栏。
  - **赞赏支持**：二维码白底外包液态玻璃托框（保留纯白二维码区确保深色模式扫码正常），切换支付宝 / 微信时保存按钮平滑过渡为蓝 / 绿。
- **三态高清图标与零闪白冷启动**：新增 `CBN5GTool/Assets.xcassets`（浅色亮蓝白字 / 深色曜石深蓝 + 天蓝发光 / 着色黑白三套 `1024×1024` 图标，经 `actool` 编译）；删除 12 张旧 `Default-*.png` 与 `launch_bg.png`，`UILaunchScreen` 改用系统语义背景 `<dict/>`，彻底消除深色模式启动闪白。

### 源码拆分、修复与清理
- **模块化拆分**：`ViewController.m` 由 2,310 行拆分为 `UIHelpers.h/.m`、`SecondaryViewControllers.h/.m` 与精简版 `ViewController.m`；引擎拆分出 `StandaloneEngine+Internal.h` 与 `StandaloneEngine+Diagnostics.m`（内置素材自检 + USB 轮询）。
- **日志性能与并发修复**：`LogsViewController` 改为后台串行队列尾读（上限 256 KB，校验大小与 mtime 未变跳过重绘）；USB `task.json` 轮询改至后台 `QOS_CLASS_UTILITY` 队列并在 App 进后台时自动暂停、回前台恢复；主页合并开启/恢复流程为统一 `runSlotOperation:`（全程 `weakSelf`，消除强引用捕获）。
- **声明与死代码清理**：移除全仓 `LockIPCC` 引用（含随包 `NOTICE.txt` 与 App 内声明弹窗）；修正 `CBNTrace.m` 旧名 `广电5GA助手` → `运营商5GA助手` 及空日志提示「生成体检」→「体检」；清理死代码 `g_oldActs`、`CBNCardBg()`、`MKBtn()` 与 macOS 多余的 `-lSystem` 链接参数；版本号统一由 `Info.plist` 动态读取（消除 6 处硬编码）；备份页文件选择器增加运行时 `UTType` 探测；`verify_repo.py` 扩展覆盖全部拆分模块并新增 `LockIPCC` / 旧名回归拦截。

- **卡贴长文件名自动识别修复（同版本资产热更新，commit `2c2e0e9`）**：`carrierTypeForSlotAuto:` 正则放宽至 5 位前缀并兜底读取 `operator_<S>.plist` 与 `Operator/Carrier<S>Bundle.bundle` 软链，解决卡贴自定义长文件名（如 `46011…_ID-…_ID-.bundle`）误判为 `未识别`；新增 `SA_OverlayNameMatchesMCC` 同步兼容共享 Overlay 判断；分类声明归位后 `CBN5GTool/*.m` 零编译警告。
- **新增第三方赞助展示卡片（同版本资产更新）**：主页「赞赏支持」下方新增 3:2 液态玻璃圆角海报卡（**小钢科技 GSM** 原版海报，未改动原图，右上角标注 `赞助 · 第三方`，深色模式叠加 `0.12` 柔和压暗）；点击先弹出确认框与第三方免责声明再跳转 Safari（`https://www.xgkjgsm.com`），零广告 SDK、零联网请求。

> 说明：因 `actool` 将三套 `1024×1024` 图标编入 `Assets.car`（LZFSE 约 `304 KB`）且含 iPad `76x76@2x` 槽位，初版包体约 `895 KB`；叠加随包原版赞助海报 `Resources/sponsor_banner.jpg`（`232,952` 字节）后约 `1,126 KB`（后续版本计划启用 `--target-device iphone --optimization space` 无损瘦身）。

## [1.4.3] (build 17) - 2026-12-29

全面翻新原生玻璃质感 UI 与自动深色模式、修复写入等待阶段卡住与进度条跳变、动态适配未来 iOS Overlay 版本，并新增二级强力重置、旧快照清理与安装包自检。

### 新增与视觉升级
- **原生 UI 焕新与自动深色模式**：移除浅色锁定，全面适配系统深浅色切换；主界面、赞赏页、日志页统一铺设纯 UIKit 环境光晕毛玻璃底（`SA_InstallAmbientBackdrop`）与高光细边磨砂卡片（`SA_GlassCard`，`UIBlurEffectStyleSystemThinMaterial`），搭配原生胶囊 `UIButtonConfiguration` 按钮、SF Symbols 图标、触觉反馈、原生 `UIMenu`（含 PLMN 二级菜单）及 `UISheetPresentationController` 半屏赞赏弹层（赞赏二维码深色模式下保留纯白底确保扫码正常）。零新增系统框架、零图片资源膨胀，安装包较初版仅增约 6 KB。
- **动态 Overlay 版本匹配**：除预设 `73.0 / 74.0 / 74.0.2` 外，自动识别当前软链与目录内同运营商出现的任意新版本号（如后续系统升级的 `74.1 / 75.0`），同步写入并适配手动 PLMN 软链。
- **卡片副行直显生效版本与防回写锁**：启用后简洁展示如 `74.0.2 · 独立5G · VoNR · 已锁`（异常时高亮提示 `⚠️ 独立5G隐藏` / `⚠️ 未锁`）。
- **二级「强力重置」**：在「官方纯净底稿（兜底）」内提供「常规还原（推荐）」与「强力重置（清除自建 PRI 目录与失效/自建 prefs 软链，有锁卡贴机慎用）」。
- **清理旧自动快照**：备份管理页新增一键清理，始终保留 `original_baseline`、全部手动备份与最近 3 份自动快照。
- **安装包自检入口**：新增 `verifyBundledAssets`，启动时后台轻量自检一次（异常即弹窗提醒重下）；日志页底部新增「自检」按钮。

### 修复与体验优化
- **修复等待授权阶段「写入文件 6/6 卡住」与进度条体验**：权限重试由无上限循环收敛为最多 `3 × 1.0s`（总预算 `15s`，按 `100ms` 切片响应取消），等待授权阶段显示内联「取消」按钮；进度条改为 `5% → 20% → 100%` 连续过渡，点击状态行刷新改为单次授权尝试（`ensureSystemAccessOnce`）。
- **修复光晕底图导致导航栏大标题重叠**：`SA_InstallAmbientBackdrop` 占用 `self.view.subviews[0]` 后，恢复 `_scrollView.topAnchor` 至 `safeAreaLayoutGuide.topAnchor` 并显式绑定 `[self setContentScrollView:_scrollView forEdge:NSDirectionalRectEdgeAll]`，确保 iOS 15–27 大标题留白及滚动收起材质切换正常。
- **轮询减负**：主页 3 秒定时刷新缓存进程级授权状态，仅在未获授权、读不到 Overlay 或手动点击刷新时重新申请授权。
- **文案全面更新**：清理残留的「第 1 步 / 手动选择 ▾」「插数据线」「刚恢复显示」「新安全备份管理」等旧提示，统一改为右上角「更改」与免数据线分享 `.txt` 指引；`README.md` 更新为四家运营商均有正常可用样本。

## [1.4.2] (build 16) - 2026-12-28

修复备份/恢复系统多个真实隐患，新增官方纯净底稿兜底还原，并细化内置素材校验诊断。

### 新增
- **内置版权与开源声明**（随 commit `a2207fb` 合入本版发布包）：源码文件头、`Info.plist` (`NSHumanReadableCopyright`)、可执行文件版权常量、随包 `LICENSE` / `NOTICE.txt` / `STATEMENT.md`、主页「开源协议与版权声明」入口及日志/体检报告头部均标明作者 `biglod` 与官方仓库地址。
- **官方纯净底稿兜底还原**：在「安全备份与恢复 → 快捷操作」新增「恢复官方纯净底稿（兜底）」。当 `original_baseline` 已被旧版（`v1.3.4～v1.3.9`）或其他工具污染时，可不依赖历史备份直接写回官方 `iPhone17 74.0.2` 原生参数（去除跨目录 PRI 重定向、保留电信 `mnc011`、归位被误指到自建目录的 Bundle 软链、保留卡贴原有其它软链、重置该卡 PLMN 偏好到「自动」并解锁目录为 `0755`），执行前自动保存 `pre_restore_*` 安全点。
- **备份版本记录与轻量首页统计**：所有快照写入 `app_version`（旧版无版本的 `original_baseline` 在列表中明确标注 `旧版基线(可能已被旧版改动)`）；主页备份卡片改用 `backupCardSummary`，不再在主线程递归统计备份目录大小。
- **体检报告内置素材自检**：`deep_diag_latest.txt` 新增 `App 内置官方素材完整性自检` 小节，一次性核对四家全部 27 项内置素材。

### 修复
- **恢复过程不再静默吞错**：`restoreFromSnapshotDirUnlocked:` 检查并收集每条 `symlink` 与 `SA_WriteInPlace` 的失败原因，若任一项恢复失败则返回 `NO` 并明确报错（不再误弹「恢复完成 ✅」）。
- **首次 `original_baseline` 改为全量快照**：首次安装写入 `original_baseline` 时改为调用 `allKnownBackupDirs/Links/Overlays/ExtraFiles`，避免先装单卡后另一张卡原始文件缺失。
- **内置素材校验报错细分**（排查 `unicom_pri.der.pri` 报错）：提取 `SA_LoadAndVerifyBundledAsset`，严格区分「缺失/不可读（附系统错误）」「0 字节空文件」「长度/SHA-256 不符（附实得字节与前缀）」，并提示核对官方 Release 包与签名工具（不放宽 SHA-256 校验）。

## [1.4.1] (build 15) - 2026-12-28

针对 `v1.4.0` 发布后的用户反馈做的精准修复与诊断增强。

### 修复
- **恢复「独立 5G 语音（VoNR）」开关**：四家运营商 Overlay 底稿及广电/移动/联通/电信安装逻辑统一显式写入 `ShowVoNRSwitch = YES`、`SupportsVoNR = YES`；卡片副行同步提示 `VoNR已开` / `VoNR隐藏`（方便电信/联通通话异常用户手动关闭 VoNR 测试回退 VoLTE）。
- **覆盖 iOS `27.3.1` 的 `74.0` Overlay 文件**：`installOtherCarrierForSlot:` 必写清单由 `73.0 / 74.0.2` 扩展为 **`73.0 / 74.0 / 74.0.2`**；手动 PLMN 软链若原指 `74.0.plist` 则保留 `74.0` 后缀。
- **补全 `0555 + uchg` 防回写锁真实日志**：`SA_ApplyDirMode` 保存真实的 `chflags` `errno`（`e1`），不再被随后的 `SA_Lstat` 覆盖；移动/联通/电信与广电安装完成时均在 `engine_log.txt` 打印每个目录的 `mode`、`uchg` 状态与警告原因（仅在 `ok`/`writeOK` 时执行加锁）。
- **完善问题指南**：新增第 7 条「双卡 DSDS 通话无服务 / 30 秒无服务 / 提示无法上网 / 允许切换蜂窝数据与 VoNR 回退排查」。
- **门禁升级**：`scripts/verify_repo.py` 新增 `ShowVoNRSwitch` / `SupportsVoNR` 与 `74.0` 覆盖断言。
- **体验补全（保持 `1.4.1 build 15`）**：
  - 新增简洁蓝白 `5GA` 桌面图标（`AppIcon60x60@2x.png` 120×120、`AppIcon60x60@3x.png` 180×180，无透明通道 RGB PNG，配置 `CFBundleIcons`）。
  - `Info.plist` 补齐 `CFBundleLocalizations = ["zh_CN"]`，统一系统弹窗/分享/文件选择器中文按钮。
  - 「日志」页右上角新增 `.txt` 分享按钮，方便用户无数据线直接导出当前日志或深度体检报告。
  - 清理 `StandaloneEngine.m` `SA_PermDiag` 中未使用的 `fgid` 变量（自家源码零编译警告）。

## [1.4.0] (build 14) - 2026-12-27

基于稳定基线 `v1.3.3` 重新梳理与修复；此前 `v1.3.4～v1.3.9` 因稳定性与目录解锁回退问题已全部弃用。

### 新增
- **全新「安全备份与恢复」模块**：统一管理 `Documents/SafeBackups`（`safe_manual_v1`）与 `Documents/CBN5GA_Standalone_v6`（`original_baseline`、`install_*`、`pre_restore_*`）；支持创建备注快照、SHA-256 完整性校验、恢复前自动创建 `pre_restore_*` 安全点、单文件 `.cbnbackup.json` 导出与导入（32 MB 限额、单段文件名与 `dirs`/`links`/`overlays`/`extra_files` 越界拦截），兼容旧版 `dirs: {}` 手动备份并保护 `original_baseline` 不可删除。
- **双收款码赞赏切换**：新增 `Resources/donate_wechat.jpg`，主页赞赏卡与 `DonateViewController` 支持「支付宝 / 微信」切换并保存当前收款码。
- **Linux 云端自动构建与静态门禁**：新增 `.github/workflows/build-ipa.yml`、`scripts/build_ipa_linux.sh`、`stub_include/xpc/xpc.h`、`scripts/verify_repo.py` 及项目记忆文档（`AGENTS.md`、`docs/`、`CHANGELOG.md`）。

### 修复
- **四家运营商统一显式开启「独立 5G（SA）」开关**：覆盖移动 / 联通 / 电信 / 广电的 `73.0` 与 `74.0.2` Overlay（`Show5GStandaloneSwitch = YES`、`Enable5GStandaloneByDefault = YES`），保留 `NRCA`（5GA）标识；状态检测拆分 `sa_switch_on` / `sa_default_on` / `nrca_on` 并在卡片副行明确提示。
- **广电底稿缺失参数**：由官方 `CBN_cn.ipcc` 深度合并重建 `Resources/cbn_official_base.plist`，补齐缺失的 42 个 `IMSConfig` 子键；`cbn_73_fallback.plist` 补齐 `NRCA`。
- **中国移动非 `46000` 号段通话问题**：移除 `cmcc_official_742_clean.plist` 与自动模式中硬编码的 `IMSConfig.SIM.CarrierDomain`（`mnc000`），完全对齐官方 `CMCC_cn.ipcc`；PLMN 菜单补齐 `46004`。
- **双卡同运营商漏写共享 Overlay 与 `/var/mobile` 路径前缀误判**：`installOtherCarrierForSlot:` 不再通过 `otherRefs` 跳过同运营商共享的 `73.0`/`74.0.2`；全局引入 `SA_NormalizePrivateVar` 统一归一化 `/private/var/`。
- **UI 与安全细节**：统一 `安全备份与恢复` 与 `问题指南` 卡片节奏与内边距；去掉赞赏保存按钮硬编码 `250pt` 宽度；扩大 `更改` 热区；精简弹窗/菜单/日志页文案；备份页忙碌期间禁用侧滑返回；修复后台块直接解引用 `ws->_eng` 隐患。
- **CI 编译修复**：`build-ipa.yml` 改用 `ld64.lld-17 --version`；`stub_include/xpc/xpc.h` 补齐单一 `typedef const void *xpc_type_t;`；`build_ipa_linux.sh` 断言清单补入 `donate_wechat.jpg`。

## [1.3.4 ～ 1.3.9]（已弃用）
- 因引入过多异常（含手动关闭目录锁导致系统将广电软链改写至 `74.0.2.plist` 隐藏独立 5G 开关等）已全部弃用并停止提供。

## [1.3.3] (build 13) - 2026-12-27
- 移除联通自动模式硬编码 `mnc001`（修复 `46009` 等号码无法通话）。
- 新增手动「PLMN 归属域」选择器，联动对齐 `CarrierDomain`、`SupportedSIMs` 与 Overlay 软链。
- 修复「问题指南」整卡可点击区域。

## [1.3.2] (build 12) - 2026-12-27
- 修复部分设备因原生 Overlay 文件属主为 `root` 导致的 `EACCES (errno 13)`：新增同目录临时文件 + `rename` 原子替换兜底与权限诊断输出。

## [1.3.1] (build 11)
- 初始开源版本（GPL-3.0-or-later）：支持四家运营商官方纯净底稿与 PRI 对齐。
