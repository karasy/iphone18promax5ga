# iphone18promax5ga（运营商 5GA 助手）

美版 iPhone 18 Pro Max 运营商 5G / 5GA 参数配置工具。

> **版权与转载声明**：本项目由 `biglod` 维护（邮箱：`biglod@163.com`），整体以 **GPL-3.0-or-later** 开源发布，从未授权任何第三方收费代刷、倒卖或冒充原创。引用、演示、分发或商业使用前请务必阅读完整声明：[STATEMENT.md](STATEMENT.md)。

> **说明**：旧版 `v1.3.4～v1.3.9` 已全部弃用；当前最新源码与推荐版本为 **v1.4.5 (build 18)**（基于 `v1.4.3` 切换 **`iPhoneOS26.5.sdk`** 解锁真 Liquid Glass、全二级界面/三态图标/零闪白启动页焕新、源码模块化拆分、日志性能修复并清理 `LockIPCC` 引用）。

- **四家运营商均有正常可用样本**：中国移动（46000，n41 频段跑出 5GA）、中国广电（46015）已实测；中国联通、中国电信已有社区用户正常可用反馈（不同地区、号段或卡贴环境可能存在差异）。
- **适用前提**：美版**有锁**机器仍需配合原有可用的卡贴/解锁环境，**本工具不破解运营商网络锁**。

## 未签名安装包下载
- **v1.4.5 (build 18)（最新推荐，纯未签名，Xcode 26.6 + `iPhoneOS26.5.sdk` 编译，已内置 `LICENSE` / `NOTICE.txt` / `STATEMENT.md` 与界面版权声明）**：
  - Release 页面：[运营商5GA助手 v1.4.5 (build 18)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.5)（发布时间：`2026-12-29 11:27:34 UTC+8`）
  - 浏览器直链：[Operator5GA_1.4.5_b18_sdk26.5_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/releases/latest/download/Operator5GA_1.4.5_b18_sdk26.5_unsigned.ipa)（`1,126,245` 字节，SHA-256：`cb376b81e6a44996f504ee433153d90882c5232cd4d3a77bcf13924e24e30081`）
  - CI 自动构建：[Actions 构建页](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)
- **v1.4.3 (build 17)（历史 Release，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.4.3 (build 17)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.3)（发布时间：`2026-12-29 00:31:18 UTC+8`）
- **v1.4.2 (build 16)（历史 Release，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.4.2 (build 16)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.2)（发布时间：`2026-12-28 21:00:24 UTC+8`）
- **v1.4.1 (build 15)（历史 Release，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.4.1 (build 15)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.1)（发布时间：`2026-12-28 13:03:10 UTC+8`）
- **v1.4.0 (build 14)（历史 Release，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.4.0 (build 14)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.0)（发布时间：`2026-12-27 23:12:14 UTC+8`）
- **v1.3.3 (build 13)（历史稳定版，纯未签名）**：
  - Release 页面：[运营商5GA助手 v1.3.3](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.3.3)（发布时间：`2026-12-27 21:23:35 UTC+8`）｜仓库直链：[Operator5GA_1.3.3_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/raw/refs/heads/main/packages/Operator5GA_1.3.3_unsigned.ipa)

## 仓库文档导航
- 变更日志：[CHANGELOG.md](CHANGELOG.md) ｜ 权属与声明：[STATEMENT.md](STATEMENT.md) ｜ 发布时间线与核验：[docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)
- 架构说明：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) ｜ 踩坑错题本：[docs/PITFALLS.md](docs/PITFALLS.md) ｜ 协作规范：[AGENTS.md](AGENTS.md)

## 全版本发布时间线与权属核验
所有时间均为 **北京时间（UTC+8）**，完整提交记录与 SHA-256 核验清单见 [docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md) 与 [CHANGELOG.md](CHANGELOG.md)。

| 版本 | 类型 | 源码提交时间（UTC+8） | GitHub Release 发布时间（UTC+8） | 安装包大小 | SHA-256 |
| --- | --- | --- | --- | --- | --- |
| [**v1.4.5 (build 18)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.5) | 正式 Release（最新，已更新） | `2026-12-29 13:49:56` ([`e9f0d54`](https://github.com/biglod/iphone18promax5ga/commit/e9f0d546505a622f19295484b2ad63971d4c16b6)) | `2026-12-29 11:27:34`（资产 `13:57:56` 替换） | `1,126,245` B | `cb376b81e6a44996f504ee433153d90882c5232cd4d3a77bcf13924e24e30081` |
| [**v1.4.3 (build 17)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.3) | 正式 Release | `2026-12-29 00:29:28` ([`d50f575`](https://github.com/biglod/iphone18promax5ga/commit/d50f5756eb9d959a15e9bc03250c7f4471219b56)) | `2026-12-29 00:31:18` | `613,722` B | `b1bbfe17781cc3aa61fd66a3a82483801b67d0fd1f273e691e0e9cd1ee8d5609` |
| [**v1.4.2 (build 16)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.2) | 正式 Release | `2026-12-28 17:27:12` ([`6c2dd48`](https://github.com/biglod/iphone18promax5ga/commit/6c2dd480ddbf78ff77520f8d93249b5eefa3094c)) | `2026-12-28 21:00:24` | `598,128` B | `f6aacc402cc141c1be51bb8ecb17906e82fb579d2dad379dc92cbf8093eae18d` |
| [**v1.4.1 (build 15)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.1) | 正式 Release | `2026-12-28 13:02:54` ([`efb6b2b`](https://github.com/biglod/iphone18promax5ga/commit/efb6b2b625c85a0db648d1dcb3aca8e47c55fd81)) | `2026-12-28 13:03:10` | `571,157` B | `fec6562a85149a7605868818196c78684c4c183f88e42404f420c5153e324c16` |
| [**v1.4.0 (build 14)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.4.0) | 正式 Release | `2026-12-27 21:54:00` ([`553f72d`](https://github.com/biglod/iphone18promax5ga/commit/553f72dff0a0f6a8a46f526941cbae603fa5f3df)) | `2026-12-27 23:12:14` | `531,173` B | `7053c7db55a9f114941bfbfa280a74c130e551f84ea70d2eb1c8cbf73b50458b` |
| `v1.3.4 ～ v1.3.9` | 已弃用下架 | — | 已下架 | — | — |
| [**v1.3.3 (build 13)**](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.3.3) | 正式 Release | `2026-12-27 09:48:43` ([`e83aecb`](https://github.com/biglod/iphone18promax5ga/commit/e83aecba24cc7944011908a3c9bc953d8e1c44a0)) | `2026-12-27 21:23:35` | `416,780` B | `1f6f06d755abfdd0ae71cfc3cfce34633d75996ff0402afc2a4efce56c8bf5f2` |
| `v1.3.2 (build 12)` | 源码提交（无独立包） | `2026-12-27 00:58:39` ([`03416eb`](https://github.com/biglod/iphone18promax5ga/commit/03416ebb7d02e6a8d9d9dede2ee4c6126fe98fac)) | — | — | — |
| `v1.3.1 (build 11)` | 初始开源提交 | `2026-12-26 23:15:20` ([`281ef43`](https://github.com/biglod/iphone18promax5ga/commit/281ef4374e551aabb0171d2df440540af1fa5f30)) | — | — | — |

## 更新说明（当前最新：v1.4.5 build 18，相对 v1.4.3）
- **切换 `iPhoneOS26.5.sdk` 真 Liquid Glass**：正式切至 `macos-26` + Xcode 26.6 编译，解锁原生悬浮折射胶囊导航栏、`UIGlassEffect` + `UICornerConfiguration` 液态玻璃卡片（低版本自动回退毛玻璃）与交互式玻璃按钮。
- **主页精简与全二级界面焕新**：右上角改回清晰易读的「日志」文字胶囊，删掉底部重复日志卡与「适配 iOS 15+」；状态切换加 `0.2s` 淡入、光晕微动（遵循减弱动态效果）；备份页迁至 `UIListContentConfiguration` + 语义图标并支持取消等待；日志页黑框改为自适应液态玻璃卡片并支持语义着色高亮；赞赏页二维码外包玻璃托框且随渠道切蓝/绿。
- **三态高清图标与深色零闪白启动**：新增 `Assets.xcassets`（浅色 / 深色 / 着色 `1024×1024` 图标）；删掉 12 张旧启动图并改为系统语义背景 `<dict/>` 启动页。
- **源码模块化拆分与修复**：拆出 `UIHelpers`、`SecondaryViewControllers`、`StandaloneEngine+Diagnostics`；日志改为后台尾读 256 KB 防卡顿、USB 轮询移至后台且进后台暂停；合并开启/恢复流程消除强引用；动态读取版本号、清理 `LockIPCC` 与死代码；修复卡贴自定义长文件名（`46011…_ID-…_ID-.bundle`）误判未识别并清零全部编译警告。
- **第三方赞助展示**：主页「赞赏支持」下方新增 3:2 液态玻璃原版海报卡（小钢科技 GSM，点击先弹出确认框与免责声明再跳转 Safari，纯本地零 SDK 零联网）。

## 常见问题与自救
| 反馈问题 | 原因说明与解决办法 |
| --- | --- |
| **从 `v1.3.4～v1.3.9` 等旧版升上来卡 `LTE` / 打不了电话** | 旧版可能写脏了运营商目录或污染了旧 `original_baseline`（已有用户重装系统后再刷即恢复）。**先尝试免重装自救**：覆盖装 `v1.4.5` →「安全备份与恢复 → **恢复官方纯净底稿（兜底）**」→ 关机等 10 秒再开机 → 确认「更改 → PLMN 归属域」为「自动」→ 点「开启 5G/5GA」并关机重启 |
| **提示 `unicom_pri.der.pri` 等内置素材哈希校验失败** | 官方 Release 原包已核验与苹果 `Unicom_cn.ipcc` 一致（`15,947` B，无 CRC 错）。通常是下载/转存/签名工具丢包损坏或第三方二改包所致；请重新从上方 GitHub Release 下载并核对 SHA-256，换常用工具（爱思 / AltStore / SideStore / Sideloadly）自签覆盖安装（`v1.4.2+` 会细分提示缺失、0 字节或哈希不符） |
| **「独立 5G 语音（VoNR）」选项消失** | 官方 `74.0.2` 四家默认隐藏该开关。覆盖装 `v1.4.5` → 重刷对应卡 → 手动关机等 10 秒再开机即可恢复显示 |
| **移动双卡 `74.0.2` 重启变 `74.0`，能上网打不了电话（iOS `27.3.1`）** | `v1.4.1+` 已将 `74.0` 纳入必写列表。确认「更改 → PLMN 归属域」为「自动」→ 双卡重刷并关机重启；若仍异常，点「日志」右上角分享 `engine_log.txt` 和「体检」反馈 |
| **电信 + 联通通话时另一卡没信号 / 30 秒无服务 / 提示无法上网** | iPhone 为 DSDS 双卡双待单通硬件机制（非双通），请开启「设置 → 蜂窝网络 → 蜂窝数据 → **允许切换蜂窝数据**」；挂断几秒后自动恢复属正常 |
| **电信卡通话时断网 / 信号全空 / 挂断后长期无服务** | ① 确认数据主卡或已开「允许切换蜂窝数据」；② 关掉电信卡「**独立 5G 语音（VoNR）**」回退 VoLTE 测试（保留 5G/5GA）；③ 确认已开通 VoLTE（`46003/46005` 可试切换 PLMN）；④ 仍异常请通过日志页右上角分享反馈 |

<details>
<summary>展开历史版本更新记录（v1.4.3 / v1.4.2 / v1.4.1 / v1.4.0 / v1.3.3）</summary>

### v1.4.3 (build 17)
- **原生玻璃质感 UI 与自动深色模式**：解除浅色锁定，主界面、赞赏页、日志页铺设纯 UIKit 环境光晕毛玻璃底与高光细边磨砂卡片，配合胶囊 `UIButtonConfiguration` 按钮、SF Symbols 图标、原生 `UIMenu`（含 PLMN 二级菜单）、触觉反馈与半屏赞赏弹层（二维码保持白底）；修复大标题重叠，零新增系统框架。
- **修复等待授权阶段「写入文件 6/6 卡住」并优化进度条**：权限重试收敛为最多 `3 × 1.0s`（总预算 `15s`），等待阶段提供「取消」按钮；进度条改为 `5% → 20% → 100%` 连续过渡，点击状态行改为单次授权尝试。
- **动态 Overlay 版本匹配与状态直显**：自动适配 `73.0 / 74.0 / 74.0.2` 及后续新版本（如 `74.1 / 75.0`），卡片副行直显如 `74.0.2 · 独立5G · VoNR · 已锁`。
- **二级「强力重置」、旧自动快照清理与安装包自检**：官方兜底还原页新增「强力重置」（有锁卡贴机慎用）；备份页支持一键清理旧自动快照；启动后台轻检内置素材，日志页新增「自检」按钮。
- **轮询减负与文案翻新**：主页 3 秒定时刷新缓存进程级授权状态，统一改为右上角「更改」与免数据线分享 `.txt` 指引。

### v1.4.2 (build 16)
- **新增官方纯净底稿兜底还原**：在「安全备份与恢复 → 快捷操作」新增「恢复官方纯净底稿（兜底）」，不依赖历史备份即可写回官方 `iPhone17 74.0.2` 原生参数、归位误指软链、重置该卡 PLMN 偏好到「自动」并解锁目录为 `0755`（执行前自动保存 `pre_restore_*` 安全点，保留卡贴其它软链）。
- **修复恢复静默吞错与首次全量基线快照**：逐条收集 `symlink` / 写入错误，失败即如实报错；首次 `original_baseline` 改为全量快照并记录 `app_version`（无版本旧基线会在列表中提示），主页备份卡片改为轻量统计。
- **内置版权与开源声明**：自本版起安装包内直接随附 `LICENSE`、`NOTICE.txt`、`STATEMENT.md` 及 `Info.plist` 版权字段，App 主页与「开源协议与版权声明」入口展示作者 `biglod` 与官方仓库地址。
- **内置素材校验细分诊断**：`SA_LoadAndVerifyBundledAsset` 区分缺失/不可读、0 字节、长度/SHA-256 不符；体检报告新增 27 项内置素材完整性自检。

### v1.4.1 (build 15)
- **恢复四家「独立 5G 语音（VoNR）」开关**：移动、联通、电信、广电统一开启 `ShowVoNRSwitch = YES` 与 `SupportsVoNR = YES`；卡片副行提示 `VoNR已开` / `VoNR隐藏`（通话异常时可手动关闭回退 VoLTE）。
- **兼容 iOS `27.3.1` 的 `74.0` Overlay**：移动/联通/电信必写列表扩为 `73.0 / 74.0 / 74.0.2`，手动 PLMN 软链若原指 `74.0` 则保留该后缀。
- **补全防回写锁真实日志**：写入成功后将工作目录的 `0555`、`uchg` 状态及真实 `chflags` `errno` 写入 `engine_log.txt`。
- **体验与细节补全**：新增简洁蓝白 `5GA` 桌面图标、补齐 `zh_CN` 中文本地化、「运行日志」页右上角新增 `.txt` 分享按钮、清理源码编译警告（App 本体零警告）。

### v1.4.0 (build 14)
旧版 `1.3.4～1.3.9` 已全部弃用，本版基于 `1.3.3` 干净重做，同包名覆盖升级备份不丢：
1. 移动/联通/电信/广电四家全部打开设置里的「独立 5G」开关，保留 5GA（广电软链变 `74.0.2` 也能开了）。
2. 补齐广电官方底稿缺失的 42 个 `IMSConfig` 参数。
3. 修复移动非 `46000` 号段能上网但打不了电话 / 无法接收短信（去掉硬编码 `mnc000`，改跟官方动态匹配）。
4. 修复双卡同运营商副卡漏写卡 LTE（如双卡移动只有一张卡有 5GA）的 Bug，以及 `/var/mobile` 路径漏判。
5. 新增「安全备份与恢复」：手动备注备份、SHA-256 校验、导出/导入、恢复前自动留安全点，兼容旧备份。
6. 新增微信赞赏码（支付宝/微信可切换），精简界面文案。

### v1.3.3 (build 13)
- **修复部分号码「能上网但打不了电话」（PLMN / IMS 归属域适配）**：默认「自动」模式不再硬编码联通 `mnc001`，保留官方原生 IMS 配置，由系统按 SIM 卡真实 IMSI 自动匹配归属域。
- **新增手动 PLMN 归属域选项**：卡片右上角「更改」→「PLMN 归属域」，支持联通 `46001 / 46006 / 46009 / 46010`、移动 `46000 / 46002 / 46007 / 46008`、电信 `46011 / 46003 / 46005`。
- **修复「问题指南」整卡可点击区域**，并沿用原子替换写入兜底与写前快照回滚保护。

</details>

## 原理简述
美版 iPhone 18 Pro Max 采用与 iPhone 17 系列相同的 X80 基带。
本工具利用 hotd0g / worse_query 获取系统运营商配置目录的临时访问权限，在**不修改基带固件、不破坏系统签名**的前提下：
1. 写入匹配基带的官方 **PRI** 文件（6.2.162）及配套官方签名；
2. 以官方 74.0.2 IPCC（`carrier.plist` 与 `overrides` 递归深度合并）还原纯净配置底稿，完整保留 `IMSConfig.Signaling` 官方 IMS 信令参数；
3. 将 `73.0`、`74.0` 与 `74.0.2` Overlay 统一写入，并保持原生运营商 Bundle 软链指向；
4. 开启目录防回写锁，写入完成后持久保存在系统中，App 签名 7 天到期也不影响已生效配置。

许多旧工具（基于 CarrierLab 等思路）虽已能触发部分 5G 参数，但因缺乏完整的国内运营商 IMS 信令参数适配，IMS 注册与 IPv6 承载协商异常，常表现为开关飞行模式闪现一下 5G 后掉回 4G。本工具通过完整官方配置与官方 PRI 对齐大幅改善驻留稳定性。

## 使用方法
1. 用你自己的 Apple ID 自签 `Operator5GA_1.4.5_b18_sdk26.5_unsigned.ipa`（从 Releases 下载）并安装（证书 7 天有效足够完成写入）。
2. 打开 App（纯本地运行，无任何联网上报），主页自动识别卡 1 / 卡 2 运营商。
3. 点击对应卡片 **「开启 5G/5GA」**，工具会在写入前自动备份原配置并显示进度。若出现能上网但打不了电话，可先在右上角「更改」→「PLMN 归属域」切换归属域后再写入。
4. 写入成功后 **手动关机再开机**（滑动关机，等屏幕全黑约 10 秒后再按电源键开机）。
5. 开机后进入「设置 → 蜂窝网络 → 对应 SIM → 蜂窝数据选项（语音与数据）」，选择「启用 5G」或「自动 5G」，等待 1～2 分钟网络注册。
6. 如需还原：点击对应卡片的「恢复配置」（单卡独立恢复，不回滚另一张卡的配置），再手动关机重启。若旧版备份已被废弃版本污染，可进入「安全备份与恢复 → 恢复官方纯净底稿（兜底）」。

## 调试与日志
- **无需数据线（推荐）**：打开 App「日志 → 体检 → 生成体检」，点右上角**分享按钮**直接导出 `deep_diag_latest.txt` 或 `engine_log.txt`（体检报告已含 27 项内置官方素材完整性自检与备份清单摘要）。
- **数据线 USB 通道**（保持 App 在前台运行）：
  - 沙盒 `Documents/engine_log.txt`：工具执行日志。
  - 沙盒 `Documents/deep_diag_latest.txt`：详细配置体检报告。
  - 可使用 `pymobiledevice3 apps pull <bundle_id> Documents/engine_log.txt ./engine_log.txt`（house_arrest 方式）或 Xcode / 爱思文件管理读取。

## 风险声明
- 修改系统运营商配置存在导致短暂无服务、配置回滚等风险；工具虽提供自动备份与失败回滚，但**刷机风险自负**。
- iOS 系统大版本升级、抹除设备后配置可能被还原或失效，请勿在配置异常时强行升级系统。

## 转载、引用、分发与商业使用声明
- 完整声明见 [STATEMENT.md](STATEMENT.md)（2026年12月28日发布）。
- **软件分发与修改（GPL-3.0-or-later 硬性义务）**：复制、修改、打包、预装或收费分发本工具（含安装包），必须完整保留版权声明、`LICENSE`、`NOTICE.txt` 及界面署名，显著标注改动与日期，并按 GPL-3.0 第 6 条提供对应源代码；违约者按第 8 条自动终止授权。
- **视频引用与评测规范**：请在简介、字幕、置顶评论或口播显著标注：`项目：iphone18promax5ga，作者：biglod，仓库：https://github.com/biglod/iphone18promax5ga`。严禁冒充原创、官方合作或使用“独家破解”“一键通杀”“永久免卡贴解锁”等误导性表述。
- **整改期限与联系**：已发布的违规内容请在声明发布后 48 小时内补充出处或自行下架，逾期将固定证据投诉并保留发函追责权利。联系邮箱：`biglod@163.com` / [GitHub Issues](https://github.com/biglod/iphone18promax5ga/issues)。

## 开源协议与第三方致谢
本项目包含并修改了 GPL-3.0-or-later 开源组件，整体以 **GPL-3.0-or-later** 协议发布（详见 `LICENSE`、`NOTICE.txt` 与 `STATEMENT.md`）：

- **hotd0g** — by Simon Münch ([@lostfnm](https://github.com/lostfnm)), GPL-3.0-or-later  
  来源：https://github.com/lostfnm/hotd0g
- **worse_query / WQ Files (WQAccess)** — by Taj C ([@forcequitOS](https://github.com/forcequitOS)), GPL-3.0-or-later  
  来源：https://github.com/forcequitOS/worse_query
- 运营商 Bundle / Overlay 软链与配置适配思路参考自 **CarrierLab** 等社区开源项目。

作者未授权任何第三方收费代刷或倒卖本工具。二次使用与分发请遵循 GPL-3.0 协议并保留上述原作者署名与许可证。
