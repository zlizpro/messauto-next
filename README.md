# 码上 · MessAuto Next

独立 macOS 菜单栏 App：监听「信息」/「邮件」/ 系统通知，本地提取验证码，
投递到光标处（悬浮窗 / 剪贴板 / ⌘V / 逐字直输 / 自动回车）。

- 名称：码上（MessAuto Next）· Bundle ID `com.sining.messauto.swift`
- universal：arm64 + x86_64 · 最低 macOS 13.0
- 配置/日志：`~/Library/Application Support/messauto/{config.toml, logs/app.log}`（与上游 MessAuto 同路径同字段，新增 `listen_notifications` / `language`）

## 下载

从 [Releases](https://github.com/zlizpro/messauto-next/releases) 下载最新的 `Mashang-<版本>.zip`，解压后把「码上.app」拖进 `/Applications`。
首次运行需在 系统设置 → 隐私与安全性 勾选「码上」的 **完全磁盘访问** 与 **辅助功能**。

## 自动更新

基于 [Sparkle 2](https://sparkle-project.org)（EdDSA 签名校验）：
- 菜单「检查更新…」手动检查
- 设置 → 更新：可开关「自动检查更新」（默认开，每天后台检查一次）
- Appcast：`https://zlizpro.github.io/messauto-next/appcast.xml`（`updater/appcast.xml` 由 GitHub Pages 托管），更新包为 GitHub Release 资产

## 结构

```
Sources/MessAutoCore/    纯内核库（CodeParser / Monitors / Delivery / FloatingCodePanel / Engine / Settings）
Sources/MessAutoApp/     菜单栏壳（StatusBarController / SettingsWindow / TomlConfigStore / Permissions / L10n / LaunchAtLogin）
tests/                   独立 swiftc 测试壳（M1 24 · M2 22 · M3 24 · M35 28 · M4 22 = 120 项）
assets/                  AppIcon.icns / 源图 / 菜单栏 template
mockups/                 UI 草图与图标草稿（验收标准：ui-standalone.html）
docs/                    方案与决策文档
scripts/build_app.sh     打包脚本（universal → 码上.app → 自签）
```

## 开发

```sh
swift build                      # 主机架构调试构建
swift run Mashang --test         # 依次弹 123456 / 654321 验证悬浮窗
sh scripts/build_app.sh          # universal 打包 + 自签 → dist/码上.app
for t in M1 M2 M3 M35 M4; do sh tests/$t/run.sh; done
```

## 权限

- 完全磁盘访问：读取 `~/Library/Messages/chat.db`、`~/Library/Mail/V*`、通知中心库
- 辅助功能：CGEvent 合成（⌘V / 逐字输入 / Return）
- 首次运行需在 系统设置 → 隐私与安全性 中勾选「码上」；重新签名会让 FDA 授权失效（删条目重加）

## 许可

GPL-3.0（`LICENSE`）。移植自 [LeeeSe/MessAuto](https://github.com/LeeeSe/MessAuto)（MIT，© 2023 LeeeSe），见 `THIRD-PARTY.md`。
