# 架构说明（ARCHITECTURE）

## 1. 系统分层

```mermaid
flowchart TD
    UI["ViewController.m (主界面 / 备份管理 / 日志 / 赞赏 / 问题指南)"]
    ENG["StandaloneEngine (状态检测 / 六家及漫游安装 / 单卡恢复 / SafeBackups)"]
    TRACE["CBNTrace (启动轨迹与异常落盘)"]
    WQ["Vendor/WQAccess (hotd0g / worse_query 授权通道)"]
    RES["Resources (底稿 plist / 41项锁定条目(35文件) / 双收款码)"]
    SYS["/private/var/mobile/Library/Carrier Bundles (Overlay / BundleLinks / Preferences / PRI目录)"]
    BAK["App 沙盒 Documents (SafeBackups + CBN5GA_Standalone_v6)"]

    UI --> ENG
    UI --> TRACE
    ENG --> WQ
    ENG --> RES
    ENG --> SYS
    ENG --> BAK
```

## 2. 六家运营商与港澳漫游配置矩阵

| 运营商 | `type` | `mccmncList` | 系统原生 Bundle | 自建 PRI 载体目录 | 官方 `74.0.2` / `74.0` `IMSConfig.SIM` | 底稿文件（写入 Overlay） |
| --- | --- | --- | --- | --- | --- | --- |
| 中国广电 | `cbn` | `46015` | `CBN_cn.bundle` | `CarrierLab.bundle` | 无（动态匹配） | `cbn_official_base.plist`（兜底 `cbn_73_fallback.plist`） |
| 中国移动 | `cmcc` | `46000/02/04/07/08/13` | `CMCC_cn.bundle` | `CMCC5GA.bundle` | 无（动态匹配） | `cmcc_official_742_clean.plist` |
| 中国联通 | `unicom` | `46001/06/09/10` | `Unicom_cn.bundle` | `Unicom5GA.bundle` | 无（动态匹配） | `unicom_official_742_clean.plist` |
| CUniq HK | `cuniq` | `45407` | `Unicom_hk.bundle` | `CUniqHK5GA.bundle` | 无（动态匹配） | `cuniq_official_742_clean.plist` |
| Singtel | `singtel` | `52501` | `SingTel_sg.bundle` | `SingTel5GA.bundle` | 无（动态匹配） | `singtel_official_742_clean.plist` |
| 中国电信 | `telecom` | `46011/03/05/12` | `ChinaTelecom_USIM_cn.bundle` | `Telecom5GA.bundle` | `mnc011`（保留官方值） | `telecom_official_742_clean.plist` |
| 港澳漫游 | `hkroam` | `45412 / 455xx` | 原卡保持不变 | 无（挂载系统 `NonPublicNetwork.bundle`） | 原卡保持不变 | 原地补写开关（含 `AllowSAOnWiFiAssociation`） |

**统一策略（v1.4.0+）**：
- 大陆四家 PRI 版本均为 `6.2.162`、CUniq HK 为 `0.1.161`、Singtel 为 `6.2.161`（`overrides_V53_V54_V57.der.pri`），41 项官方签名原件锁定条目（35 个唯一磁盘文件）在 `StandaloneEngine.m` 内以 SHA-256 强校验。
- 写入 Overlay（`73.0`、`74.0` 与 `74.0.2`）时统一强制开启：
  - `Show5GStandaloneSwitch = YES`（控制设置里「独立 5G」开关可见）
  - `Enable5GStandaloneByDefault = YES`（默认启用 SA）
  - `ShowVoNRSwitch = YES`、`SupportsVoNR = YES`（控制设置里「独立 5G 语音（VoNR）」开关可见，便于通话异常时手动回退 VoLTE 排查）
  - `DataIndicatorOverrideForNRMmwave = 'NRCA'`（保留 5GA 标识）
- 电信官方 `mnc011` 与联通官方 `apns` 保持原生不盲改；仅在用户于「更改 → PLMN 归属域」手动指定具体 PLMN 时，才覆写 `IMSConfig.SIM.CarrierDomain`、补充 `SupportedSIMs` 并调整本卡 Overlay 软链（若当前软链已指向 `74.0.plist` 则优先保留 `74.0` 后缀）；默认「自动」模式下 `cmcc` 与 `unicom` 均不硬编码 `CarrierDomain`。

## 3. 安装与恢复路径
1. **广电（`installForSlot:carrierType:error:`）**：
   - 通过 `SA_LoadAndVerifyBundledAsset` 核对/写入 `CarrierLab.bundle` 4 件套（区分缺失、空文件与 SHA-256 不符）。
   - 首次创建 `original_baseline` 时保存双卡全量快照（`allKnownBackupDirs/Links/Overlays/ExtraFiles`），并写入 `install_<ts>` 写前快照与 `app_version`。
   - 对本卡所有 `46015` Overlay（含 `73.0` 与 `74.0.2`）原地修补 6 键：`DerPriFileVersion`、`DerPriFileName`、`Show5GStandaloneSwitch`、`Enable5GStandaloneByDefault`、`ShowVoNRSwitch`、`SupportsVoNR`（若缺失 `NRCA` 同步补写）。
   - 保留现有软链指向（不破坏卡贴架子）；缺失时才补齐。
   - 锁 4 个工作目录（`BundleLinks`、`Library`、`Preferences`、`Overlay`）为 `0555 + uchg`。
2. **移动 / 联通 / 电信（`installOtherCarrierForSlot:carrierType:error:`）**：
   - 先计算 `mccList` 与 `otherRefs`（**异网隔离保护、双卡同运营商放行共享 Overlay**）。
   - 经 `SA_NormalizePrivateVar` 归一化后收集本运营商所有 `73.0` / `74.0` / `74.0.2` 目标（覆盖 iOS `27.3.1` 的 `74.0` 命名）。
   - 通过 `SA_LoadAndVerifyBundledAsset` 写入本运营商专属 PRI 载体目录（7 或 9 件套，SHA-256 强校验）。
   - 以纯净官方 `*_official_742_clean.plist` + `DerPri*` + 强制 SA/VoNR 开关统一写入，并逐键读回校验。
   - 若 `CarrierXBundle.bundle` 被误指向自建 PRI 目录，自动归位至系统原生 bundle；锁 5 个目录（含 `QPE`）为 `0555 + uchg` 并把 `mode`/`uchg` 及失败 `errno` 直接写入 `engine_log.txt`。
3. **单卡隔离恢复（`restoreForSlot:carrierType:error:`）**：
   - 合并历史快照中属于本卡/本运营商的最早记录至临时目录，校验后复用 `restoreFromSnapshotDirUnlocked:` 还原。
   - 双卡同运营商共享 Overlay 时保留共享文件并打日志提醒，整机还原走 `SafeBackups`。
4. **底层写入与回滚**：
   - `SA_WriteInPlace`：拒绝软链/非普通文件；优先原地截断覆写，遇到 root 属主 `EACCES/EPERM` 自动降级为同目录临时文件 + `rename` 原子替换。
   - `restoreFromSnapshotDirUnlocked:`：第 1 步先做全文件 SHA-256 与单段文件名预校验，任一损坏立即中止；写入期间逐条收集 `symlink` / `SA_WriteInPlace` 错误（`writeErrs`），任一失败返回 `NO` 并上浮详情。

## 4. 新备份管理模块（`SafeBackups`）
- **目录**：
  - 手动备份：`Documents/SafeBackups/manual_<yyyyMMdd_HHmmss>_<4hex>/`（`safe_manual_v1` 格式，完整记录 `dirs`/`links`/`overlays`/`extra_files` 与 SHA-256，兼容旧版 `dirs: {}` 手动备份）。
  - 自动快照：`Documents/CBN5GA_Standalone_v6/`（`original_baseline`、`install_*`、`pre_restore_*`）。
- **核心 API**（`StandaloneEngine.h`）：
  - `backupCardSummary`、`listAllBackups`、`createManualBackupWithNote:error:`、`verifyBackupAtPath:`、`verifyBundledAssets`、`restoreFromBackupPath:error:`、`restoreOfficialCleanFallbackForCarrierType:slot:error:`、`deepResetCarrierForType:slot:error:`、`cleanupOldAutoBackupsKeepRecent:error:`、`deleteBackupAtPath:error:`、`exportBackupAtPath:error:`、`importBackupFromURL:error:`。
- **可移植导出格式（`cbn5ga_backup_bundle_v1`）**：
  - 单文件 `<name>.cbnbackup.json`，包含 `format`、`exported_at`、`name`、`manifest` 与 base64 编码的 `files_b64`。
  - 导入限制：`<= 32 MB`、严格校验 `dirs`/`links`/`overlays`/`extra_files` 位于 `/private/var/mobile/Library/Carrier Bundles` 内、单段文件名、落盘后 SHA-256 复验。
- **官方纯净底稿兜底还原（`v1.4.2+`）**：不依赖可能被旧版污染的 `original_baseline`，先自动存 `pre_restore_*` 安全点，再写回官方 `iPhone17 74.0.2` 原生参数（`Show5GStandaloneSwitch = NO`、`ShowVoNRSwitch = NO`、保留电信 `mnc011`、去掉跨目录 PRI 重定向）、仅归位被误指到自建目录的 Bundle 软链（不动卡贴其它软链）、重置 PLMN 偏好到「自动」并解锁目录为 `0755`。
- **安全保护与版本标注**：所有快照记录 `app_version`（无版本旧基线标注 `旧版基线(可能已被旧版改动)`）；主页卡片走轻量 `backupCardSummary` 避免主线程递归遍历目录；恢复前自动先保存 `pre_restore_*` 回滚安全点；`original_baseline` 禁止删除。

## 5. UI 与调试
- `ViewController`：双卡卡片（状态副行直显 `74.0.2 · 独立5G · VoNR · 已锁` 或异常警告）+ `安全备份与恢复` 整卡入口 + `问题指南` 整卡入口 + 主页 `支付宝 / 微信` 赞赏卡 + `运行日志 / 体检` + 底部作者与「开源协议与版权声明」入口；启动后台执行一次 `verifyBundledAssets` 并缓存进程级授权以减负定时轮询。
- `BackupManagerViewController`：`UITableViewStyleInsetGrouped`，支持新建备注备份、导入 `.cbnbackup.json`、官方纯净底稿（常规还原 / 强力重置）、清理旧自动快照（保留基线/手动/最近 3 份自动）、完整性校验、完整恢复、导出分享、删除；操作期间禁用 `interactivePopGestureRecognizer`。
- `LogsViewController`：实时查看 `engine_log.txt` / `deep_diag_latest.txt` / `boot_trace*.log` / `exception_last.txt`，右上角支持 `.txt` 分享；底部提供 `刷新 / 复制 / 体检 / 自检`。
- **USB 诊断通道**：前台轮询 `Documents/task.json` → 输出 `Documents/result.json`（无需联网，支持 `pymobiledevice3` house_arrest 拉取）。
- **Info.plist**：`UIFileSharingEnabled = true`、`LSSupportsOpeningDocumentsInPlace = true`，可在「文件」App 直接访问导出包与日志。
