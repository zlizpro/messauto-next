# MessAuto Swift 复刻方案（v1）

日期：2026-12-24 · 状态：待哥拍板
参照：LeeeSe/MessAuto v1.3.0（Rust，2,846 行）+ 改造版 `~/dev/MessAutoCustom` 的踩坑经验
UI 草图：`~/dev/MessAutoSwift/mockups/ui-v1.html`（即验收标准）

## 1. 目标与范围

Swift 复刻 MessAuto 核心全功能，macOS 菜单栏工具、本地运行、中英双语：

- 监听 Mac「信息」(Messages) 和「邮件」(Mail)，本地提取验证码
- 四种投递：剪贴板 / 自动粘贴（⌘V）/ 直接输入（逐字键入，不占剪贴板）/ 自动回车
- 光标旁悬浮窗（验证码大字 + 复制/粘贴/回车）
- 菜单栏开关 7 项 + 设置窗口 + TOML 配置 + 日志 + 登录启动
- 权限引导：完全磁盘访问（FDA）+ 辅助功能（辅助功能授权）
- 测试模式 `--test`；中英双语（随系统语言）

**v1 不做**：应用内自动更新（上游 cargo-packager-updater 仓库已 404；菜单「检查更新」= 打开 GitHub Releases 页）。Sparkle 待 Developer ID 公证条件具备后再上。
**不做**：上游 TODO 里的第三方邮箱、Windows/Android。

## 2. 技术选型

- Swift 6（本机 6.4.4）+ AppKit（NSStatusItem / NSMenu / NSPanel）+ SwiftUI（设置窗口）
- 零第三方依赖，全系统框架：
  - CoreServices / FSEvents —— 文件监听
  - SQLite3（`import SQLite3`）—— 直读 `chat.db`（不调 sqlite3 子进程）
  - ApplicationServices —— CGEvent（粘贴/键入/回车）、AXIsProcessTrusted
  - ServiceManagement —— SMAppService 登录启动
  - AppKit / Foundation / os.log
- 构建：SwiftPM executable + 打包脚本手工组装 `.app`（Info.plist：`LSUIElement=true`、`CFBundleIdentifier=com.sining.messauto.swift`）
- 签名：优先 Developer ID + 公证（TCC 授权跨版本存活）；无账号则先 adhoc（沿用改造版的 TCC 重授权流程）
- 配置与数据路径（与现有 messauto 共享格式）：
  - `~/Library/Application Support/messauto/config.toml`
  - `~/Library/Application Support/messauto/logs/app.log`

## 3. 模块结构

```
MessAutoSwift (SwiftPM executable + 打包脚本)
├─ AppDelegate / StatusBarController     NSStatusItem + NSMenu（状态头、7 开关、设置/配置/日志、更新、隐藏、退出）
├─ SettingsWindow (SwiftUI)              投递 / 监听与启动 / 识别规则（关键词、正则、试一下）/ 权限徽标
├─ Monitor
│  ├─ MessagesMonitor                    FSEvents 盯 ~/Library/Messages（含 -wal）；SQLite3 直读；水位守卫
│  └─ MailMonitor                        FSEvents 盯 ~/Library/Mail/V*（动态最高版本）；.emlx / MIME 解析
├─ Core
│  ├─ CodeParser                          关键词定位 + 正则候选 + 最近候选（≤100 字符，最多 1 个连字符）
│  ├─ Config                              TOML 读写（手写迷你解析，扁平结构，~60 行）
│  └─ L10n                                String Catalog（zh-Hans / en）
├─ Delivery
│  ├─ Clipboard                           NSPasteboard
│  ├─ Keystroke                           CGEvent：⌘V / 逐字直输 / Return
│  └─ FloatingWindowController            进程内单例无边框 NSPanel（220×150）
├─ Permission                             FDA 探测（试开 chat.db）、AX 检测、NSAlert 引导
└─ LaunchAtLogin                          SMAppService
```

## 4. 按改造版经验直接做对（不复制上游 bug）

| 上游问题 | Swift 版做法 |
|---|---|
| 只盯 `NickNameCache`（新系统失效） | FSEvents 递归盯 `~/Library/Messages`，匹配 `chat.db` / `chat.db-wal` |
| 只读 `m.text`，空则丢 | 读 `text`，为空时解析 `attributedBody`（typedstream 字符串） |
| 硬编码 `Mail/V10` | 动态探测 `~/Library/Mail/V*` 最高版本 |
| 无权限时重启回扫最近 50 条（旧码风暴） | 启动只对齐 `MAX(ROWID)` 不回扫（水位守卫）；权限恢复后自愈 |
| 悬浮窗每码一个子进程、会叠堆 | 进程内单例 NSPanel：新码原地替换 + 重定位，不叠窗 |
| `osascript` 弹窗阻塞主线程 | 后台线程检测 + NSAlert |
| 自更新（已死） | 砍掉；「检查更新」打开 GitHub Releases |

## 5. 里程碑（3–5 个工作日）

| 阶段 | 内容 | 预计 |
|---|---|---|
| M0 | 项目骨架、菜单栏、配置/日志、权限检查 | 0.5 天 |
| M1 | CodeParser 移植 + 上游 25 条用例全过 | 0.5 天 |
| M2 | 短信链路：FSEvents + SQLite3 + 水位守卫 + attributedBody | 1 天 |
| M3 | 邮件链路：V* 探测 + .emlx/MIME 手写解析 + 夹具测试 | 1 天 |
| M4 | 投递四模式（CGEvent）+ 悬浮窗 NSPanel | 1 天 |
| M5 | 设置窗口 + 登录启动 + i18n + `--test` | 0.5 天 |
| M6 | 真机验收（TCC 授权、真短信/真邮件 E2E、UI 逐项核对） | 0.5 天 |

## 6. 验收标准

- 单测：解析器 25/25（上游用例原样移植）；MIME 夹具 ≥6（纯文本 / multipart / base64 / quoted-printable / GBK / 无 text/plain）；TOML round-trip
- 日志链：`FDA granted` → `watermark=<n>` → 文件事件 → `找到验证码`；辅助功能判定可见
- 真机 E2E：真短信 → 悬浮窗 → 点击直输进输入框；真邮件触发；剪贴板粘贴；自动回车
- UI 与 `mockups/ui-v1.html` 逐项一致

## 7. 风险

| 风险 | 等级 | 对策 |
|---|---|---|
| 手写 MIME 解析（Swift 无现成库） | 中 | 真实邮件夹具 + 6 类单测；失败跳过不崩 |
| TCC 授权（adhoc 重签失效） | 中 | Developer ID 签名；权限自愈 + 水位守卫；缺权限自动引导 |
| NSRegularExpression(ICU) 与 fancy-regex 语义差 | 低 | 默认式前瞻 ICU 支持；25 条用例对照 |
| macOS 26+ 系统自带 Security Code AutoFill | 低 | 产品兜底定位，不影响功能 |

## 8. 待哥拍板

1. 悬浮窗 220×150（上游 140×110，加大 + 三按钮带文字）——可否？
2. 菜单新增「设置…」窗口，同时保留「打开配置文件」——可否？
3. 签名方式：有 Developer ID 就上公证；没有先 adhoc —— 哥确认。
