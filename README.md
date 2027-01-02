# iphone18promax5ga（运营商 5GA 助手）

iPhone 运营商 5G / 5GA 参数配置工具（支持 iPhone 17 系列与美版 18 Pro Max X80 完整模式，以及 iPhone 14/15/16 高通兼容模式）。纯本地运行，无联网上报。

[![Latest Release](https://img.shields.io/github/v/release/biglod/iphone18promax5ga?label=Release)](https://github.com/biglod/iphone18promax5ga/releases/latest)
[![Build Unsigned IPA](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml/badge.svg)](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)
[![License: GPL-3.0-or-later](https://img.shields.io/badge/License-GPL--3.0--or--later-blue.svg)](LICENSE)
![iOS 15.0+](https://img.shields.io/badge/iOS-15.0%2B-lightgrey.svg)

[支持机型](#支持机型与运营商) · [下载安装](#下载安装) · [使用步骤](#使用步骤) · [更新摘要](#当前版本更新v152-build-24) · [常见问题](#常见问题与自救) · [诊断反馈](#诊断与反馈) · [版权声明](#风险版权声明与开源致谢)

> **版权提示**：唯一官方仓库 [`biglod/iphone18promax5ga`](https://github.com/biglod/iphone18promax5ga)，作者 `biglod`（`biglod@163.com`），以 **GPL-3.0-or-later** 开源；从未授权任何第三方收费代刷、倒卖或冒充原创。转载、引用或分发前请阅读 [STATEMENT.md](STATEMENT.md)，完整权属与版本 SHA-256 核验见 [EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)。

## 支持机型与运营商

App 主页顶部「机型模式胶囊」会自动检测并给出推荐与风险提示（`v1.5.1+` 起**全部机型允许自选正常 / 兼容模式**，并可直接点击顶部胶囊保存默认偏好）：

| 推荐档位 | 对应机型（`hw.machine`） | 行为说明 |
| --- | --- | --- |
| **X80 完整模式（推荐正常）** | iPhone 17（`18,3`）、17 Pro（`18,1`）、17 Pro Max（`18,2`）、美版 18 Pro Max（`19,3`） | 写入官方 `6.2.162` PRI + 完整官方 `74.0.2` Overlay，支持官方纯净底稿兜底还原；`iPhone19,3` 因单卡 eSIM / 副卡 / 卡贴触发非常规 PRI 时不再硬拦截 |
| **老高通兼容模式（推荐兼容）** | iPhone 14（`14,7`）、14 Plus（`14,8`）、14 Pro（`15,2`）、14 Pro Max（`15,3`）、15（`15,4`）、15 Plus（`15,5`）、15 Pro（`16,1`）、15 Pro Max（`16,2`）、16（`17,3`）、16 Plus（`17,4`）、16 Pro（`17,1`）、16 Pro Max（`17,2`） | 默认推荐**兼容模式**（不写入 PRI、不改软链，补齐 `Show5GSwitch` 与 `Enable5GAutoByDefault`）；可选实验性**正常模式（同 `v1.4.5`）**；**不支持**官方 X80 兜底还原 |
| **高危提示（推荐兼容）** | iPhone 16e（`17,5`，C1）、iPhone Air（`18,4`，C1X）、iPhone 18 Pro（`19,2`，C2）、非美版 18 Pro Max（`19,7`，C2）、iPhone 13 及更早与其他未核验机型 | 标红高危提示并推荐兼容模式；强选正常模式写入 X80 PRI 需二次确认 |

- **运营商现状**：
  - **大陆四家**：均有正常可用样本——中国移动（46000，n41 跑出 5GA）、中国广电（46015）已实测；中国联通、中国电信已有社区用户正常可用反馈（不同地区、号段或卡贴环境可能存在差异）。
  - **港澳及海外（`v1.5.0` 新增）**：**Singtel 新加坡**（`52501`，PRI `6.2.161`，保留官方 `5G+` 标识，仅 `74.0` Overlay）、**港澳漫游 5G SA**（`hkroam`，CMHK `45412` / CTM `455xx` 等，动态挂载系统 `NonPublicNetwork.bundle`）与 **CUniq HK 中国联通香港**（`45407`，PRI `0.1.161`，待更多真机反馈核验）。
- **有锁机前提**：美版**有锁**机器仍需配合原有可用的卡贴/解锁环境，**本工具不破解运营商网络锁**。

## 下载安装

当前推荐版本：**`v1.5.2 (build 24)`**（纯未签名 IPA，Xcode 26.6 + `iPhoneOS26.5.sdk` 编译，iOS 15.0+，已内置 `LICENSE` / `NOTICE.txt` / `STATEMENT.md`）：

- **Release 页面**：[运营商5GA助手 v1.5.2 (build 24)](https://github.com/biglod/iphone18promax5ga/releases/tag/v1.5.2)（`2027-01-02 14:03:47 UTC+8` 发布）
- **浏览器直链**：[Operator5GA_1.5.2_b24_sdk26.5_unsigned.ipa](https://github.com/biglod/iphone18promax5ga/releases/latest/download/Operator5GA_1.5.2_b24_sdk26.5_unsigned.ipa)
- **文件大小 / SHA-256**：`1,031,258` 字节 / `6a70c6279d4291b429dc5d94cbbfa26c1ac983bd0ab5f8bc1d59e7578797a36f`（与 `main` CI Run `53257483983` 产物字节级完全一致）
- **CI 自动构建**：[GitHub Actions（Build Unsigned IPA）](https://github.com/biglod/iphone18promax5ga/actions/workflows/build-ipa.yml)

> 历史版本下载与全部 commit / SHA-256 核验清单请见 [Releases](https://github.com/biglod/iphone18promax5ga/releases) 与 [docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)；`v1.3.4～v1.3.9` 已全部弃用下架，早期回退基线 `v1.3.3` 未签名包亦保留在 [`packages/Operator5GA_1.3.3_unsigned.ipa`](packages/Operator5GA_1.3.3_unsigned.ipa)。

## 使用步骤

1. 用自己的 Apple ID 自签下载好的 `.ipa`（支持爱思 / AltStore / SideStore / Sideloadly，iOS 15.0+，7 天证书足够完成写入）。
2. 打开 App，先点主页卡 1 上方的**机型模式胶囊**确认当前档位（`X80 完整模式` / `老高通兼容模式` / 硬拦截），核对卡 1 / 卡 2 识别是否正确。
3. 点击对应卡片 **「开启 5G/5GA」**，在原生半屏弹层内确认模式（推荐项置顶；也可提前点顶部胶囊设定默认偏好）后自动创建备份并写入。若出现能上网但打不了电话，先点副行右侧 **`PLMN 自动 ⌄`** 或右上角 **「更改 → PLMN 归属域」** 切换归属域再重刷。换卡（含 eSIM）或进卡贴菜单改配置前，先到底栏 **「工具 → 保护与日常开关」** 关闭「目录防回写锁」即可（不删已写配置）。**提醒**：卸载重装或更换签名证书/Bundle ID 会清空 App 沙盒内的本地备份，换签前建议在「工具 → 安全备份与恢复」直存「文件」备份。
4. 写入成功后**手动关机等屏幕全黑约 10 秒再开机**。
5. 开机后进入「设置 → 蜂窝网络 → 对应 SIM → 语音与数据」，选「启用 5G」或「自动 5G」，等待 1～2 分钟注册网络。
6. **如需还原**：点对应卡片 **「恢复配置」** 后关机重启（双卡同运营商时会弹窗选择是否连同共享 Overlay 一起恢复）；若 X80 机型旧版备份已被废弃版本污染，可走 **「安全备份与恢复 → 恢复官方纯净底稿（兜底）」**（老高通兼容模式不提供此项）。

## 当前版本更新（v1.5.2 build 24）

相对 `v1.5.0` 的主要改动（完整包含未单独发版的 `v1.5.1` 全部内容）：

- **机型识别修复与全机型模式自选**：明确区分 `iPhone19,3`（美版 · X80）与 `iPhone19,7`（非美版 · C2）；解除 `iPhone19,3` 因非常规 PRI（含单卡 eSIM / 卡贴包）触发的硬拦截；全部机型支持通过顶部胶囊或开启半屏 Sheet 自选「正常 / 兼容」模式（高危机型强选正常须二次确认），并持久化 `last_mode_<slot>` / `preferred_install_mode`。
- **主 / 副软链状态分级降噪**：拆分 `same` / `split_ready` / `split_mismatch` / `cross_carrier` / `one_side_missing`，双边均就绪且同网同模式时保持绿灯生效（弱提示「主副文件不同」），消除正常设备频繁误报。
- **原生 2-Tab 极简底栏 + 全量 Liquid Glass 舒展布局**：底栏升级为 `5GA` / `工具`（写入与锁操作期间防误切）；全面恢复 `UIGlassEffect` + `UICornerConfiguration` + 玻璃按钮与 `v1.4.5` 级舒展留白（左对齐 LargeTitle、`14pt` 间距、`24pt` 圆角）；主页保留独立赞赏条（广告上方）、原版赞助商大海报（零裁切）与底部居中开源署名；「工具」重构为 5 张无缝液态玻璃分组卡（排查与诊断 / 备份与恢复 / 保护与日常开关 / 开发者调试 / 关于与支持）。
- **二级页精修与安全无损瘦身**：日志 2 层顶栏、指南搜索、备份左滑操作、半屏赞赏 Sheet 与 Dynamic Type / 减弱透明度支持；UI `-Oz` + `xcrun strip -x`（`-143,504 B`）+ ZIP `compresslevel=9`，双平台编译 App 源码 **0 警告**。

完整历史变更记录见 [CHANGELOG.md](CHANGELOG.md)。

## 常见问题与自救

| 反馈问题 | 原因说明与解决办法 |
| --- | --- |
| **从 `v1.3.4～v1.3.9` 升级后卡 `LTE` / 打不了电话** | 旧版可能写脏目录或污染 `original_baseline`。覆盖装 `v1.5.2` →「工具 → 安全备份与恢复 → **恢复官方纯净底稿（兜底）**」（仅限 X80 机型）→ 关机等 10 秒重启 → 确认「更改 → PLMN 归属域」为「自动」→ 点「开启 5G/5GA」并关机重启 |
| **提示 `unicom_pri.der.pri` 等内置素材哈希校验失败** | 官方 Release 原包已校验与苹果 `Unicom_cn.ipcc` 一致。通常是下载/转存/签名工具丢包或第三方二改包所致；请从上方 Release 重新下载并核对 SHA-256，换常用工具自签覆盖安装 |
| **「独立 5G 语音（VoNR）」选项消失** | 官方 `74.0.2` 四家默认隐藏该开关。覆盖装 `v1.5.2` → 重刷对应卡 → 手动关机等 10 秒再开机 |
| **移动双卡 `74.0.2` 重启变 `74.0`，能上网打不了电话（iOS `27.3.1`）** | `v1.4.1+` 已将 `74.0` 纳入必写列表。确认「更改 → PLMN 归属域」为「自动」→ 双卡重刷并关机重启；仍异常请导出摘要/诊断包反馈 |
| **电信 + 联通通话时另一卡无信号 / 30 秒无服务** | iPhone 为 DSDS 双卡双待单通硬件机制，请开启「设置 → 蜂窝网络 → 蜂窝数据 → **允许切换蜂窝数据**」；挂断几秒后自动恢复属正常 |
| **电信卡通话时断网 / 信号全空 / 挂断后长期无服务** | ① 确认数据主卡或已开「允许切换蜂窝数据」；② 关闭电信卡「**独立 5G 语音（VoNR）**」回退 VoLTE 测试（保留 5G/5GA）；③ 确认已开通 VoLTE（`46003/46005` 可试切换 PLMN）；④ 仍异常请反馈摘要 |

## 诊断与反馈

- **无需数据线（推荐）**：打开底栏 **「工具」→「运行日志与报告」→ 点「运行体检」**，自动生成 15～22 行 **`摘要`（`diag_summary_latest.txt`）**。日志页共 5 个 Tab：`摘要 / 报告 / 执行 / 启动 / 异常`（有摘要时默认打开「摘要」；若需电脑端 `task.json` 自动化，可在「工具 → 开发者调试」手动开启默认关闭的「USB 调试通道」开关）。
  - 群聊/酷安/Issue 反馈：直接点 **「复制」** 粘贴一屏摘要，不易被截断（**提交前请自行打码敏感信息**）。
  - 需完整排查信息：点右上角分享按钮 → **「导出完整诊断包（推荐）」**。
- **数据线 USB 通道**（保持 App 前台亮屏，Bundle ID 为 `com.cbn5g.helper.orbitb7636514`）：
  - 沙盒 `Documents/` 下可读取：`diag_summary_latest.txt`（一屏摘要）、`deep_diag_latest.txt`（深度体检）、`engine_log.txt`（执行日志）、`boot_trace.log` / `boot_trace_prev.log`（启动轨迹）、`exception_last.txt`（上次异常）。
  - 示例命令：
    ```bash
    pymobiledevice3 apps pull com.cbn5g.helper.orbitb7636514 Documents/diag_summary_latest.txt ./diag_summary_latest.txt
    pymobiledevice3 apps pull com.cbn5g.helper.orbitb7636514 Documents/engine_log.txt ./engine_log.txt
    ```
- **提交反馈**：[新建 Issue](https://github.com/biglod/iphone18promax5ga/issues/new/choose)（已提供反馈模板）。

## 原理简述

本工具利用 `hotd0g` / `worse_query` 获取系统运营商配置目录的临时访问权限，**不修改基带固件、不破坏系统签名**；App 签名 7 天到期也不影响已生效配置：

- **X80 完整模式（iPhone 17 系列 / 美版 18 Pro Max）**：写入匹配基带的官方 **PRI**（`6.2.162`）及签名；以官方 `74.0.2` IPCC 深度合并还原纯净底稿并完整保留 `IMSConfig.Signaling`；统一写入 `73.0` / `74.0` / `74.0.2`（及动态识别的新版本）Overlay 并保持原生软链指向；开启 `0555 + uchg` 防回写锁。
- **老高通兼容模式（iPhone 14/15/16 高通系列）**：不写入 X80 PRI、不改动任何软链，原样保留本机原生 `DerPriFileName` / `DerPriFileVersion`，仅原地打开 `Show5GStandaloneSwitch` / `Enable5GStandaloneByDefault` / `ShowVoNRSwitch` / `SupportsVoNR` / `NRCA`（及可选手动 PLMN）。
- **硬拦截机型**：16e（C1）、iPhone Air（C1X）、18 Pro（C2 暂拦）、iPhone 13 及更早与未核验机型均直接拦截写入，避免误刷失联。

相比缺乏完整国内运营商 IMS 信令适配、容易出现「闪现 5G 后掉回 4G」的早期方案，本工具通过完整官方底稿与对应 PRI 对齐改善驻留与通话稳定性。

## 风险、版权声明与开源致谢

- **风险声明**：修改系统运营商配置可能导致短暂无服务或配置回滚，虽内置自动备份与回滚保护，**刷机风险自负**。iOS 大版本升级或抹除设备后配置可能被还原，请勿在配置异常时强行升级系统。
- **GPL-3.0-or-later 与转载规范**：本项目整体以 **GPL-3.0-or-later** 发布（详见 [LICENSE](LICENSE)、[NOTICE.txt](NOTICE.txt) 与完整声明 [STATEMENT.md](STATEMENT.md)）。
  - 复制、修改、打包、预装或收费分发本工具（含安装包），必须完整保留版权声明、`LICENSE`、`NOTICE.txt` 及界面署名，标明改动与日期，并按 GPL-3.0 第 6 条提供对应源代码；违约者按第 8 条自动终止授权。
  - 视频引用与评测请在简介、字幕、置顶评论或口播显著标注：`项目：iphone18promax5ga，作者：biglod，仓库：https://github.com/biglod/iphone18promax5ga`，严禁冒充原创或使用「独家破解」「永久免卡贴解锁」等误导表述。
  - 侵权整改/维权联系：`biglod@163.com` / [GitHub Issues](https://github.com/biglod/iphone18promax5ga/issues)。
- **第三方与社区致谢**：
  - [**hotd0g**](https://github.com/lostfnm/hotd0g) — by Simon Münch ([@lostfnm](https://github.com/lostfnm)), GPL-3.0-or-later
  - [**worse_query / WQ Files (WQAccess)**](https://github.com/forcequitOS/worse_query) — by Taj C ([@forcequitOS](https://github.com/forcequitOS)), GPL-3.0-or-later
  - **社区贡献**：`@firstlightwcx`（dawn，PR #8 / Issue #9 & #10）、`@chengbaojian6676-arch`（PR #5 CUniq HK `45407` & Singtel `52501`）、`@edwardluo2025-wq`（Issue #6 新加坡需求与真机测试支持）、`taotao5/CarrierSA`（Fork 自 `campsv/CarrierSwitch`，GPL-3.0-or-later）、`j6js/iOS-Carrier-Bundles`（commits `4bb84347`、`e3a0eee`）。
  - 运营商 Bundle / Overlay 软链与配置适配思路参考自 **CarrierLab** 等社区开源项目。

## 文档索引

- **用户与维权**：[CHANGELOG.md](CHANGELOG.md) · [STATEMENT.md](STATEMENT.md) · [docs/EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md) · [LICENSE](LICENSE) · [NOTICE.txt](NOTICE.txt)
- **开发与协作**：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · [docs/PITFALLS.md](docs/PITFALLS.md) · [AGENTS.md](AGENTS.md)
