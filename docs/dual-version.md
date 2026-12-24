# 双版本方案：独立 App + 檐雀插件

日期：2026-12-24 · 状态：待哥拍板
配套：`plan.md`（独立版，M0–M6 不变）、`../mockups/ui-v1.html`（独立版 UI 验收稿）

## 结论

可行，推荐 **「一套内核、两套壳」**：
- 独立版成本不变（成功率 ~95%）
- 檐雀插件版 = 共享同一内核，增量 ~1–1.5 天（成功率 ~90%，主要变量是檐雀侧集成和 FDA 授权）

## 架构

```
~/dev/MessAutoSwift   (新仓库，GPL-3.0 兼容)
├─ MessAutoCore (Swift Package)
│   CodeParser / MessagesMonitor / MailMonitor / MIMEParser /
│   ConfigStore(协议) / Clipboard / Keystroke / FloatingPanel / PermissionProbe
├─ MessAutoApp (executable)   ← 独立版：菜单栏 + 设置窗 + 悬浮窗（草图 ①–④）
└─ 同步 vendored 到檐雀：EavesSparrow/Vendor/MessAutoCore（本地 SPM 包，同 LyricsKit 做法）
```

檐雀插件 = **编译进檐雀的功能模块**（檐雀插件分级第 2 级 Feature toggle）：

- `EavesSparrow/MessAuto/`：`MessAutoPlugin.swift`（start/stop 监控）、`MessAutoSettings.swift`（设置侧栏页）、`MessAutoHUD.swift`（可选）
- `PermissionsCenter`：`PermKind` 加 `.fullDiskAccess`（深链 `Privacy_AllFiles`）+ 状态检测（试开 chat.db）
- `SettingsView` 侧栏「工具」区加「验证码」页（内容 = 草图 ③ 设置窗口）
- 设置存檐雀 Defaults（core 的 ConfigStore 换成 UserDefaults 实现）
- 悬浮窗复用 core 的 NSPanel 单例；刘海 HUD 可选（需扩 SneakContentType）
- 不另起菜单栏图标（用檐雀自己的 MenuBarExtra，可加子菜单）
- **不走 PluginStore 动态下载 .bundle**：纯 Swift 代码编译进主程序；pluginization.md 已判定第 3 级（NSBundle Swift .bundle）ABI/签名/崩溃隔离成本高

## 檐雀侧改动清单（~8 处）

1. `Vendor/MessAutoCore`（本地 SPM 包 + pbxproj XCLocalSwiftPackageReference）
2. `EavesSparrow/MessAuto/` 新目录 3–4 个文件（插件控制器 / 设置页 / HUD）
3. `PermissionsCenter`：PermKind.fullDiskAccess、图标、检测、深链
4. `SettingsView` 侧栏条目 + 页
5. `AppDelegate`：启动时按开关挂载监控（后台线程，不阻塞）
6. `Localizable.xcstrings` 补 zh-Hans
7. README / THIRD-PARTY 同步
8. pbxproj 接线（PBXFileSystemSynchronizedRootGroup 同步组下新文件可能自动入编译，仍要构建验证）

## 关键差异

| 项 | 独立版 | 檐雀插件版 |
|---|---|---|
| 权限 | FDA + 辅助功能给自己（bundle `com.sining.messauto.swift`） | **FDA 是整 App 权限**：授给檐雀（`com.zliz.eavesparrow`） |
| 签名 | 自签证书（同檐雀 v0.2.2 做法，新做 `MessAuto Signing` 或复用檐雀证书）→ TCC 跨版本稳定，不用付费 Developer ID | 檐雀已有自签证书，DR 稳定 |
| 设置存储 | `~/Library/Application Support/messauto/config.toml`（兼容现有） | 檐雀 Defaults（不与独立版共享） |
| 菜单栏 | NSStatusItem（草图 ①） | 檐雀 MenuBarExtra（可加子菜单） |
| 弹窗 | 悬浮窗 NSPanel | 同左（+ 可选刘海 HUD） |
| 共存 | 两版同开会双弹窗 → 约定同一时间只开一个（或做互斥） | 同左 |
| License | GPL-3.0（与檐雀共享内核一致）；上游 MessAuto 是 MIT 无冲突 | 檐雀本来就是 GPL-3.0 |

## 工作量

- M0–M6 独立版不变（3–5 天）
- 新增 **M7 檐雀插件版（1–1.5 天）**：Vendor 接入 + 设置页 + 权限中心 FDA + 启动/停止 + 真机验证
- 总计 4.5–6.5 天；成功率：独立 ~95% / 檐雀 ~90%（与檐雀版本演进耦合是主要风险）

## 待哥拍板

1. 檐雀插件 = 编译进主程序的功能模块（设置页开关）—— OK？
2. 插件版设置存檐雀 Defaults（不共享 config.toml）—— OK？
3. 弹窗先共用悬浮窗；刘海 HUD 要不要做（可选）？
4. 共存策略：同一时间只开一个（还是做互斥）？
5. 独立版签名改用自签证书（TCC 跨版本稳定）代替 adhoc —— OK？
