# AGENTS.md — iphone18promax5ga（运营商 5GA 助手）项目记忆

本文件为新会话与协作者提供项目的核心事实、架构边界、不可违背的红线与验证命令。
修改代码或发布版本前，请先阅读本文件，并按需查阅 [ARCHITECTURE.md](docs/ARCHITECTURE.md)、[PITFALLS.md](docs/PITFALLS.md)、[CHANGELOG.md](CHANGELOG.md)、[STATEMENT.md](STATEMENT.md) 与 [EVIDENCE_TIMELINE.md](docs/EVIDENCE_TIMELINE.md)。

## 1. 项目概览
- **目标**：iPhone 17 系列 / 美版 iPhone 18 Pro Max（`iPhone19,3`，推荐 X80 完整模式）与 iPhone 14/15/16 高通系列（推荐兼容模式）运营商 5G / 5GA 参数配置工具；全部机型允许自选「正常 / 兼容」模式（`iPhone19,7` 非美版 18 Pro Max / C1 / C1X / C2 与 ≤iPhone 13 标红高危提示并须二次确认），纯本地运行、无联网上报，GPL-3.0-or-later。
- **技术栈**：Objective-C（ARC，iOS 15.0+）+ `Vendor/WQAccess`（hotd0g / worse_query）。
- **当前版本**：`1.5.2 (build 24)`（基于稳定基线 `v1.3.3` 干净重构；旧 `v1.3.4～v1.3.9` 已弃用）。
- **Bundle ID**：`com.cbn5g.helper.orbitb7636514`，显示名：`运营商5GA助手`。

## 2. 目录速览
- `CBN5GTool/`：App 核心源码（`AppDelegate.m` 原生 2-Tab 根控制器、`StandaloneEngine.h/.m` 核心引擎与备份、`StandaloneEngine+Internal.h` / `StandaloneEngine+Diagnostics.m` 素材自检与 USB 轮询、`UIHelpers.h/.m` 全量 Liquid Glass 与公共组件、`SecondaryViewControllers.h/.m` 工具页/指南/赞赏/日志/备份管理、`ViewController.m` 极简主页、`Assets.xcassets` 三态图标、`CBNTrace.m` 崩溃轨迹、`Info.plist` 版本元数据）。
- `Resources/`：六家运营商 Overlay 底稿（可改）、41 项苹果官方带签名原件锁定条目（35 个唯一磁盘文件，**严禁改动**）、回退图标（`AppIcon60x60@2x.png` / `@3x.png`）、双收款码（`donate_qr.jpg` 支付宝、`donate_wechat.jpg` 微信）与第三方赞助海报（`sponsor_banner.jpg`）。
- `docs/`：项目记忆与维权档案（`ARCHITECTURE.md` 架构、`PITFALLS.md` 踩坑本、`EVIDENCE_TIMELINE.md` 发布时间线与权属核验）。
- `LICENSE` / `NOTICE.txt` / `STATEMENT.md`：GPL-3.0 协议、第三方致谢与正式版权声明（构建时随附进 `.app` 包）。
- `Vendor/WQAccess/`：第三方 GPL-3.0 授权库（无必要不改动）。
- `scripts/build_ipa_macos.sh`：`macos-26` / Xcode 26 + `iPhoneOS26.5.sdk` + `actool` 正式出包脚本（解锁真 Liquid Glass）。
- `scripts/build_ipa_linux.sh`：Linux `ubuntu-24.04` 备用快速出包脚本。
- `scripts/verify_repo.py`：跨平台纯标准库静态门禁校验脚本（plist、不变量、SHA-256、ObjC 语法与选择器）。
- `stub_include/xpc/xpc.h`：面向 `iPhoneOS16.5.sdk` 缺失 `<xpc/xpc.h>` 时的最小兼容桩（必须同时含 `xpc_object_t` 与 `xpc_type_t`）。
- `.github/workflows/build-ipa.yml`：GitHub Actions 自动门禁与出包工作流（输出 Artifact `Operator5GA_<ver>_b<build>_unsigned.ipa`）。
- `build_standalone.sh`：原离线工具链构建脚本（版本号需与 `Info.plist` 同步）。
- `packages/`：历史稳定未签名安装包备用（当前含 `Operator5GA_1.3.3_unsigned.ipa`）。

## 3. 绝对红线（NEVER）
1. **绝不修改 41 项 SHA-256 锁定的苹果签名原件（35 个唯一文件）**：`*_bundle_*.plist`、`*_pri.der.pri`、`cbn_official_6162.der.pri`、`*_sig_*.plist`。变更会导致签名校验失败与安装中止。
2. **绝不在自动模式硬编码 `cmcc` / `unicom` / `cuniq` / `singtel` / `cbn` 的 `IMSConfig.SIM.CarrierDomain`**：官方 `CMCC_cn.ipcc`、`Unicom_cn.ipcc`、`Unicom_hk.ipcc`、`SingTel_sg.bundle`、`CBN_cn.ipcc` 均无 `IMSConfig.SIM`；写死 `mnc000`/`mnc001` 会导致非 `46000`/`46001` 号码能上网但打不了电话。仅官方 `ChinaTelecom_USIM_cn.ipcc` 原生含 `mnc011`。
3. **六家 Overlay 底稿与写入逻辑必须保持独立 5G / VoNR 开关开启**：`Show5GStandaloneSwitch = YES`、`Enable5GStandaloneByDefault = YES`、`ShowVoNRSwitch = YES`、`SupportsVoNR = YES`、`DataIndicatorOverrideForNRMmwave = 'NRCA'`（`Singtel` 默认保留官方 `'NRPlus'`；覆盖大陆 `73.0` / `74.0` / `74.0.2` 及 `Singtel` `74.0`）。
4. **路径前缀比较必须走 `SA_NormalizePrivateVar`**：iOS 上 `stringByStandardizingPath` 会剥离 `/private` 前缀，直接比对 `@"/private/var/mobile/..."` 会静默误判。
5. **双卡同运营商共享 Overlay 禁止被 `otherRefs` 跳过写入**：仅对异网副卡做隔离保护；双移动/双联通/双电信必须同步更新共享的 `73.0` / `74.0.2` 文件。
6. **备份、恢复与内置素材红线**：恢复前必须预校验全部引用文件 SHA-256，并在写入/兜底还原前自动保存 `pre_restore_*` 安全点；`original_baseline` 不可删除且首次创建须为全量快照；`restoreFromSnapshotDirUnlocked:` 必须收集并上浮全部写入/软链错误；`SA_LoadAndVerifyBundledAsset` 严禁放宽 SHA-256 校验；`importBackupFromURL:` 必须校验 `dirs`/`links`/`overlays`/`extra_files` 全路径不越界且文件名为单段；必须保持旧版 `safe_manual_v1`（`dirs: {}`）兼容。
7. **保持零新增系统框架、零 `@available`**：`build_ipa_linux.sh` 在 Linux `clang-17 + ld64.lld + iPhoneOS16.5.sdk` 上编译，引入 `UniformTypeIdentifiers` 或 `@available`（依赖 `libclang_rt.ios.a`）会导致链接失败。
8. **ObjC 后台 block 禁直接解引用 `ws->_ivar`**：必须先绑定强引用 `typeof(self) s = ws; if (!s) return;`。
9. **严禁提交签名秘密与用户隐私**：禁止提交 `.pem` / `.p12` / `.key` / `.mobileprovision` / `_signed.ipa` / 手机日志抓包或真实手机号；向 `main` 合并或移动 release tag 前需向用户确认。
10. **推送编译前必做代码审查**：每次 `git push` 触发云端编译前，必须先完整审查本轮 `git diff` 及受影响调用链（核查函数前向声明与头文件导入、跨机型/双卡边界、回滚与目录解锁顺序、线程/内存安全、文案同步及死代码），确认无新问题且 `python scripts/verify_repo.py` 通过后再推送。

## 4. 常用验证与构建命令
- **本地静态门禁（每次改完必跑）**：
  ```bash
  python scripts/verify_repo.py
  ```
- **云端出包（GitHub Actions）**：
  推送到 `main`、`ci/**`、`build/**` 或 `v*` tag 自动触发 `.github/workflows/build-ipa.yml`（先跑 `verify_repo.py`，再编译 `arm64` 未签名 IPA 并上传 Artifact）。
- **查看/下载构建产物（需已登录 `gh` CLI）**：
  ```bash
  gh run list --repo biglod/iphone18promax5ga -L 5
  gh run view <run_id> --repo biglod/iphone18promax5ga --log-failed
  gh run download <run_id> --repo biglod/iphone18promax5ga -D build/
  ```

## 5. 发布版本同步清单
**发布与哈希一致性**：正式发布 Release 时统一先推 `main`，直接下载并上传该 `main` CI 产出的同一个 IPA（避免 `ci/**` 与 `main` 重复编译因 `LC_UUID`/时间戳差数字节），文档回填提交仅改动 `build-ipa.yml` `paths:` 之外的文件。
版本号现主要由 `Info.plist` 动态读取，升版时需同步以下位置并跑 `python scripts/verify_repo.py`：
1. `CBN5GTool/Info.plist`（`CFBundleShortVersionString`、`CFBundleVersion`）
2. `build_standalone.sh`（version/build 变量、输出名与断言）
3. `scripts/build_ipa_linux.sh`（默认 fallback version/build 字符串）
4. `CBN5GTool/StandaloneEngine.m`（`appVersionDisplay` fallback 字符串）
5. `CHANGELOG.md`、`README.md` 与 `docs/EVIDENCE_TIMELINE.md`
