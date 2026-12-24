# 码上 · MessAuto Next — 独立版方案 v2

日期：2026-12-24 · 状态：待哥拍板
依据：`plan.md`（v1 独立版）+ `plugin-only.md`（已落地的 Swift 内核）+ `../mockups/ui-standalone.html`（UI 验收草图）
取代：`plan.md` 的 v1 外壳部分（内核设计沿用，外壳/命名/架构按本文件）

## 1. 定位

独立 macOS 菜单栏 App：**码上（MessAuto Next）** — 监听「信息」/「邮件」/「系统通知」，
本地提取验证码，投递到光标处（悬浮窗 / 剪贴板 / ⌘V / 逐字直输 / 自动回车）。

- 与檐雀插件版的关系：**一套内核、两个壳**（独立 App = 主产品；檐雀插件版继续作为檐雀的功能）
- 不做：应用内自更新（「检查更新…」打开 GitHub Releases）、Sparkle（需 Developer ID 公证）、刘海 HUD、第三方邮箱源（走通知源）
- 与插件版同时开 → 双弹窗：约定同一时间只开一个（各自都是用户主动启动的）

## 2. 已定决策

| 项 | 决定 |
|---|---|
| 名称 | 码上 / MessAuto Next |
| Bundle ID | `com.sining.messauto.swift` |
| 主图标 | B2：暖橙渐变容器 + 白信封 + 「NEXT」→ `assets/AppIcon.icns`（已生成） |
| 菜单栏图标 | `assets/MenuBarIconTemplate.png` / `@2x`（18/36pt template，已生成） |
| 架构 | **universal binary：arm64 + x86_64**（大量 Intel Mac 还在用） |
| 最低系统 | **macOS 13.0**（Ventura；`SMAppService` 要求 13+） |
| 配置/日志 | 沿用 `~/Library/Application Support/messauto/{config.toml, logs/app.log}`（与上游同路径同字段，老配置直接可用） |
| 许可 | GPL-3.0（与檐雀共享内核一致）；保留上游 MIT 版权声明（THIRD-PARTY） |
| 签名 | 自签证书（**新建「MessAuto Signing」**，待哥拍板；不用 adhoc） |

## 3. 仓库与模块结构（`~/dev/MessAutoSwift` 新建 git 仓库）

```
MessAutoSwift/
├─ Package.swift                 swift-tools 5.9 · platforms: [.macOS(.v13)]
├─ Sources/
│  ├─ MessAutoCore/              纯内核库（从 eaves-sparrow/EavesSparrow/MessAuto 抽 10 文件）
│  │   ├─ CodeParser.swift          关键词+正则+最近候选（上游 24 用例）
│  │   ├─ AttributedBodyParser.swift
│  │   ├─ FileEventWatcher.swift    FSEvents 封装
│  │   ├─ MessagesMonitor.swift     chat.db 直读 + ROWID 水位守卫
│  │   ├─ MailMonitor.swift         Mail/V* 动态探测 + .emlx
│  │   ├─ MIMEParser.swift / EmlxParser.swift
│  │   ├─ NotificationMonitor.swift usernoted db + bplist + 1s 轮询兜底
│  │   ├─ MessAutoDelivery.swift    NSPasteboard / CGEvent（⌘V/直输/Return）
│  │   ├─ FloatingCodePanel.swift   172×104 无边框 NSPanel 单例
│  │   ├─ MessAutoEngine.swift      新：总控（启停三源/5s 同码去重/投递顺序/试一下），依赖下面两个协议
│  │   ├─ ConfigStore.swift         新：协议（load/save/变更回调）→ 独立版用 TOML，檐雀用 Defaults
│  │   └─ LogSink.swift             新：协议（info/error）→ 独立版写文件；檐雀接 Log.shared
│  └─ MessAutoApp/               菜单栏壳
│      ├─ main.swift / AppDelegate.swift      NSStatusItem 启动、--test、单实例
│      ├─ StatusBarController.swift           状态头 + 8 开关 + 操作项（见草图 ①）
│      ├─ SettingsWindow.swift                独立设置窗（SwiftUI Form，见草图 ②）
│      ├─ TomlConfigStore.swift               手写迷你 TOML 读写（扁平字段，兼容上游 config.toml）
│      ├─ FileLog.swift                        app.log + os.log
│      ├─ Permissions.swift                    FDA 探测（试开 chat.db）+ AX + NSAlert 引导 + 深链
│      ├─ LaunchAtLogin.swift                  SMAppService
│      └─ L10n.swift                           中英双语（跟随系统 / 简体中文 / English）
├─ Tests/                         tests/M1..M35、M4、click、typing 测试壳（120 项）+ Engine/TOML 新测试
├─ assets/                        AppIcon.icns / AppIcon-1024.png / iconset / MenuBarIconTemplate*.png
├─ scripts/build_app.sh           universal 构建 → 组装「码上.app」→ codesign → lipo 校验
├─ mockups/                       ui-standalone.html（验收标准）、ui-v1/v2、图标草稿
└─ docs/                          standalone-next.md（本文件）、plugin-only.md、plan.md、dual-version.md
```

**檐雀侧**：独立版验收后再把 `EavesSparrow/MessAuto/` 的重复代码替换成本地 SPM 包依赖（一次性，构建验证）；在那之前檐雀现状不动。

## 4. 与檐雀插件版的差异

| 项 | 檐雀插件版（已完成） | 码上 独立版 |
|---|---|---|
| 配置 | 檐雀 `Defaults`（`messAuto*` 键） | `config.toml`（上游字段 + 新增 `listen_notifications`） |
| 权限归属 | 授给檐雀（`com.zliz.eavesparrow`） | 授给码上自己（`com.sining.messauto.swift`）→ 首次要重新授权一次 |
| 总开关 | 有（默认关） | **无**：App 在跑即启用；暂停 = 关掉监听项或退出 |
| 菜单栏 | 檐雀 MenuBarExtra | 自有 NSStatusItem + NSMenu |
| 设置 | 檐雀 设置 → 工具 → 验证码 | 独立设置窗（⌘,） |
| 内核 | 10 个核心文件 + Manager + Settings 页 | 同内核抽成 `MessAutoCore` + 自有壳 |

## 5. config.toml 字段（兼容上游 + 新增 1 个）

```toml
auto_paste = false
auto_enter = false
direct_input = false
launch_at_login = false
listen_message = true
listen_email = true
listen_notifications = true   # 新增；缺省按 true
floating_window = true
verification_keywords = ["验证码", "动态密码", "验证", "代码", "verification code", "captcha code", "verification", "captcha", "code", "인증"]
verification_regex = "(?=[a-zA-Z0-9-]*[0-9])[a-zA-Z0-9-]{4,8}"
version = 1
```
- 读取：文件不存在 → 用默认值并创建；缺 `listen_notifications` 按 true；解析失败 → 备份并回默认
- 写入：设置窗/菜单任何改动立即写盘（无「保存」按钮）；顶层未知键尽量保留

## 6. 权限与签名（最大风险点）

1. **自签证书**「MessAuto Signing」（登录钥匙串，代码签名用途）→ 固定 designated requirement → 换版本/FDA 授权跨版本存活；**部署后不要再 adhoc 重签**
2. 完全磁盘访问：探测 = 试开 `~/Library/Messages/chat.db`；深链 `x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles`
3. 辅助功能：`AXIsProcessTrusted()`；深链 `Privacy_Accessibility`
4. 首次启动：后台线程检测，缺哪个弹哪个 NSAlert（不阻塞主流程）；「稍后」关闭，菜单状态头持续用琥珀色提醒
5. 重签后 TCC 失效的补救（写给以后的自己/哥）：系统设置里删 FDA 条目 → `+` 重新添加 `/Applications/码上.app` 再勾选

## 7. 里程碑（2–3 个工作日）

| 阶段 | 内容 | 预计 |
|---|---|---|
| S0 | `git init` + SwiftPM 骨架 + 资产/测试/文档搬迁 + Package.swift（macOS 13） | 0.25 天 |
| S1 | 内核抽包：10 文件进 MessAutoCore + `MessAutoEngine` / `ConfigStore` / `LogSink` 解耦 + 测试壳搬迁 120 项全过 + universal 构建验证 | 0.5 天 |
| S2 | 壳：NSStatusItem 菜单（8 开关 + 操作）+ 设置窗（草图 ②）+ TOML + 登录启动 + 权限引导 + 中英双语 + `--test` | 1 天 |
| S3 | 打包脚本（universal / 码上.app / 自签 / Info.plist）+ 首次授权 + 真机 E2E + UI 对稿 | 0.5 天 |

## 8. 验收标准

- [ ] 内核测试：M1 24 + M2 22 + M3 24 + M35 28 + M4 22 = 120 项全过；新增 Engine / TOML 测试通过
- [ ] `lipo -info 码上.app/Contents/MacOS/码上` → `x86_64 arm64`；`arch -x86_64`（Rosetta）下 `--test` 冒烟通过
- [ ] 菜单栏图标 + 菜单 15 项、与设置窗/config.toml 双向同步；状态头权限徽标正确
- [ ] 设置窗与 `mockups/ui-standalone.html` 逐项一致（分区、开关数、文案、自检行、权限行）
- [ ] 真机：真短信 / 真邮件 / 通知源 → 悬浮窗 → 点大字直输进 TextEdit；复制 / 自动粘贴 / 自动回车
- [ ] 自检行三绿（信息库 · 邮件目录 V* · 通知库）+ 最近读取时间
- [ ] 深色模式、开机自启（SMAppService）、`--test` 弹 123456 / 654321
- [ ] `codesign -dvv` 显示 Authority=MessAuto Signing

## 9. 风险

| 风险 | 等级 | 对策 |
|---|---|---|
| TCC 授权：新 App 要重新授一次 FDA + 辅助功能；重签即失效 | 高 | 自签证书固定签名；部署后不重签；文档写明「删 FDA 条目重加」流程 |
| 与檐雀插件版同时开双弹窗 | 中 | 约定同时间只开一个（首启检测到对方? 不做互斥，保持简单） |
| Intel 真机 | 中 | 本机 Rosetta 冒烟；最后需哥在一台 Intel Mac 上跑一次 |
| x86_64 deprecation warning（Xcode 27） | 低 | 只是 warning；deployment target 13.0 继续构建 |
| 通知库格式未公开、随系统变 | 中 | 双候选路径 + 自检行 + 独立「监听通知」开关可关 |
| 抽包时弄坏檐雀 | 中 | 檐雀侧等独立版验收后再切；独立仓库先单测兜底 |

## 10. 待哥拍板

1. 签名：新建「MessAuto Signing」自签证书（推荐）？
2. 檐雀侧内核：独立版验收后再切本地包（推荐）？
3. UI：按 `mockups/ui-standalone.html` 动工（含菜单 15 项 / 设置 4 组 / 悬浮窗 3 来源 / 权限弹窗）？

---

## 11. 实施进度（2026-12-24）

- **S0 完成**：`git init -b main`（本地仓库，无 remote）+ `Package.swift`（swift-tools 5.9，`.macOS(.v13)`）+ `.gitignore` + LICENSE(GPL-3.0) + THIRD-PARTY(MIT 上游声明) + README。
- **S1 完成**：10 个内核文件抽入 `Sources/MessAutoCore/`（加 `public` 标记；`NotificationMonitor.skippedBundleIDs` 加 `com.sining.messauto.swift`）；新增 `MessAutoEngine.swift`（总控：三源/去重/投递/试一下/自检）、`MessAutoSettings.swift`、`MessAutoCoreLocale`（语言覆盖，独立版语言下拉用）。`tests/*/run.sh` 改指新仓库；**120 项测试全过**（M1 24 · M2 22 · M3 24 · M35 28 · M4 22）。
- **S2 完成**：`Sources/MessAutoApp/`：`TomlConfig.swift`（AppConfig + 迷你 TOML 读写，兼容上游字段 + `listen_notifications`/`language`）、`AppState.swift`（@Published config ↔ 引擎；update 立即写盘）、`StatusBarController.swift`（NSStatusItem + NSMenu 15 项，menuNeedsUpdate 重建）、`SettingsWindow.swift`（SwiftUI Form 520 宽，四分组 + 自检）、`Permissions.swift`（NSAlert + 深链）、`LaunchAtLogin.swift`（SMAppService）、`FileLog.swift`、`L10n.swift`、`AppDelegate.swift`、`main.swift`。
- **S3 本机验证完成**：
  - 自签证书「MessAuto Signing」：`~/.config/messauto/signing/`（key/cert/p12），登录钥匙串已 import + `add-trusted-cert -r trustRoot -p codeSign`，`security find-identity -v -p codesigning` 2 条 valid（另 1 条是檐雀）。
  - `scripts/build_app.sh`：universal 构建（`swift build -c release --arch arm64 --arch x86_64`）→ `lipo -info` = **x86_64 arm64**；`vtool -show-build` 两 slice 均 **minos 13.0**；组装 `dist/码上.app`（Info.plist：CFBundleName 码上 / Executable Mashang / Identifier com.sining.messauto.swift / LSUIElement / AppIcon）；`codesign` → `Identifier=com.sining.messauto.swift`、`Authority=MessAuto Signing`、`codesign --verify --deep --strict` 通过。
  - 冒烟：`open dist/码上.app --args --test` → Quartz 窗口 owner「码上」layer 101 172×104（悬浮窗）；`arch -x86_64 .../Mashang --test --test-exit` Rosetta 跑通 exit 0。
  - 设置窗：`--open-settings` 打开 520×788；AX 树逐项核对（投递 4 / 监听 3 / 启动与语言 / 识别规则 10 chips+添加+正则+试一下 / 自检三行+权限行+按钮）全在位；「试一下」AX 点击 → `→ 134560` + 弹预览浮窗（徽标 测试）；AX 拨动自动回车开关 → config.toml 立即写盘（true→false 往返一致）。
  - 菜单：AXExtrasMenuBar 树 = 状态头「码上 ● 监听中」/ 权限行「⚠ 完全磁盘访问 ✗ · 辅助功能 ✗」/ 8 开关（✓ 与实际一致）/ 设置…/打开配置文件/打开日志/检查更新…/隐藏图标/退出码上；菜单栏图标为信封 template（截图核对）。
  - 清理：旧 `~/Library/LaunchAgents/Messauto.plist`（指向已删的 MessAutoCustom）→ 移废纸篓；config.toml `launch_at_login` 暂置 false（dev 从 dist 路径注册过 SMAppService 已注销，避免登录项指到 dist）。
- **待做（需哥参与）**：安装到 `/Applications/码上.app` → 授权 FDA + 辅助功能 → 自检三绿 → 真短信/邮件/通知 E2E → 深色模式 UI 对稿；檐雀插件总开关测试时先关（避免双弹窗）；最后把檐雀切到共享 MessAutoCore。

### 踩坑记录

- `security import` 导入 openssl 生成的 p12：**空密码会 MAC verification failed**；用非空密码（`-passout pass:messauto` → `-P messauto`）即可；本机 LibreSSL 3.3.6 不支持 `-legacy`。
- public 类型的默认参数不能引用 internal init / static（`MessAutoEngine.init` 默认参数里的三个 Monitor()）→ 把 Monitor 的 `init`、`resolveDefaultDBPath` 改 public。
- `@Published` 属性不挂 didSet：改成显式 `AppState.update()` 内写盘 + 更新引擎。
- SwiftPM `--show-bin-path` 搭配多 `--arch` 输出 `.build/out/Products/Release`（新构建系统路径）。
- x86_64 deprecation warning（Xcode 27）只是 warning；deployment target 实为 13.0（`vtool` 已验证）。

## 12. 审查 / 压测与修复（2026-12-24 13:10–13:20）

### 发现并修复的问题

| # | 问题 | 修复 |
|---|---|---|
| 1 | **日志无限增长**：旧 Rust 版留下的 `app.log` 已 **1.52 GB / 1777 万行**，且新 App 也只追加不轮转 | `FileLog` 加 5MB 轮转（`app.log` → `app.log.1`，只留一份）；旧大日志压缩归档为 `app.log.rust-20260915-20261224.gz`（59.8 MB） |
| 2 | **输入卡片顿**：设置页每个按键都同步 `store.save` + `LaunchAtLogin.sync`（SMAppService 查询）+ `engine.settings` → `applySettings` → 3 次 SQLite/目录探针（主线程） | `AppState.update` 改为 250ms 防抖（`commitNow`）；「试一下」/ 退出前强制 flush，避免吃到旧设置；UI 本身仍即时更新 |
| 3 | **通知源无自愈**：无 FDA 启动 → `watermarkReady=false` → `pollTick()` 直接 return，授权后不重启永远补不上（usernoted 容器 FSEvents 又不可靠） | `pollTick` 在未就绪时每 2s 尝试 `_establishWatermark()`（成功即 `lastDBStamp = dbStamp()` 正常轮询） |
| 4 | **settings 跨线程读写竞态**：引擎队列读 `settings`、主线程写，无同步 | `NSLock` 加锁 accessor（getter/setter 均锁；setter 比较后触发 applySettings） |

### 实测结果

- **泄漏**：`leaks <pid>` → `0 leaks for 0 total leaked bytes`；RSS：启动 ~57 MB → 首次打开设置窗后 ~100 MB 稳定；反复开/关设置窗（3 + 8 次）99.6 → 100.5 MB（每轮 <0.1 MB，趋平）
- **CPU**：空闲 0.0%，5 线程（`top`）
- **通知压测**（单进程 osascript 8 连发，0.35s 间隔）：8 条全部解析、8 次 `code found`、悬浮窗始终单窗 172×104 不叠堆
- **同码去重**：两条 555666（0.5s 间隔）只投递 1 次
- **其它系统通知**：腾讯柠檬等真实 App 通知进来也正常写入 `通知库 新记录` 日志（有效 1）
- **重装**（原包移废纸篓 → ditto 新包到 /Applications）：自签 DR 稳定，**FDA / 辅助功能授权无需重勾**（日志 `permissions: fullDiskAccess=true accessibility=true`）
- 120 项单测重跑全过

### 非 App 问题（记录一下）

- 用**多个独立 `osascript` 进程**以 0.35s 间隔快速连发 8 条通知时，macOS Notification Center 写入的 `record.data` 里字符串本身就损坏（UTF-16 里出现 U+FFFD/私用区），App 收到的是乱码 → 提不出码。单进程 osascript 连发（`delay`）或正常通知完全正常。属于系统通知库侧行为，不是解析 bug。
- `com.nousresearch.hermes` 的通知正文若带「验证码/验证…」+ 数字会被通知源按规则提取（示例中曾从 Hermes 消息提取出 5 位候选）——通知源正常行为，留意即可。

## 13. 短信源真机实测（2026-12-24 13:22–13:25）

- **现象**：真短信进库（rowid 322/323，`--dump-messages` 看到 `text` 列有正文 `验证码：123789¶5分钟内有效`，CodeParser 提 `123789` 正常），但运行中的 App 没有任何 `消息库 FSEvent` 日志 → 没查库、没弹窗。
- **根因**：`~/Library/Messages` 的 FSEvents 对 **imagent 写 `chat.db-wal` 不派发事件**（eaves 插件版同样受影响，此前只做过 tmp 库单测，未真机短信验过）。
- **修复**：`MessagesMonitor` 加 **1s 轮询兜底**（stat `chat.db / -wal / -shm` 的 size+mtime 签名，变了才 `_poll()`；空闲零 SQL；`stop()`/`deinit` 取消 timer；FSEvent 保留作快路径）。同一补丁已移植到檐雀 `EavesSparrow/MessAuto/MessagesMonitor.swift`（+ `NotificationMonitor.pollTick` 自愈），檐雀 `xcodebuild Debug` → BUILD SUCCEEDED（未安装/未推送，等哥）。
- **诊断**：App 加 `--dump-messages`（读 chat.db 最近 6 条 → rowid / textLen / recovered / code / preview，读完退出）；debug 日志 env：独立版 `MASHANG_DEBUG=1`（engine 文本摘要、消息 FSEvent raw、poll 条数 / 水位），檐雀用 `MESS_AUTO_DEBUG`。

## 14. 邮件源真机实测（2026-12-24 13:27–13:32）

真机：哥用手机邮箱发普通邮件到 Apple Mail（HTML-only，Subject「测试验证码」，正文「221133 5分钟内有效 发自我的手机」）→ 没弹窗。

**诊断（三条叠加）**
1. 本地化邮箱名：第二个账号的收件箱叫 `收件箱.mbox`（不是 `INBOX.mbox`），原 `path.contains("INBOX.mbox")` 过滤会直接忽略它；且邮件后来被移到 `已删除邮件.mbox`。
2. 关键词只在 Subject：正文只有数字（无「验证码」）→ CodeParser 只看正文 → nil；需要 `MIMEParser.subject(from:)`（RFC 2047 B/Q 解码）+ 主题、正文合并。
3. `htmlToText` 去标签后留下 1922 字符的大段空白/换行 → 关键词与验证码字节距离 > 100 字节（CodeParser 上限）→ html 文本需归一化空白。

**修复（已装，E2E 回放通过）**
- `MailMonitor.isInboxPath(_:)`：任意 `.mbox/` 内的 .emlx，排除 junk/spam/deleted/trash/sent/draft/outbox/archive + 中文名（垃圾/已删除/废纸/寄件/草稿/归档/封存）→ 兼容 `收件箱.mbox`
- `MIMEParser.subject(from:)` + `decodeHeaderValue`（RFC 2047 B/Q）；`MailMonitor.process` 把 `subject + "\n" + body` 合并给 CodeParser（subject 在前）
- `MIMEParser.htmlToText` 空白归一化（components separatedBy whitespacesAndNewlines → join " "）
- 诊断参数：`--export-mail [N]`（把 V10 最新 N 个 .emlx 拷到 `Application Support/messauto/maildebug/`，供本地分析）；`--mail-inject-test [file.emlx]`（把真实 emlx 回放到 V10/ZZTestINBOX.mbox 验证整链，可带路径）；`--mail-clean-test`（删测试目录）
- 验证：回放哥的真邮件：`debug: [Mail] text len=29 preview=测试验证码¶96 221133 5分钟内有效 发自我的手机` → `code found (len 6) from Mail` → 悬浮窗 Mail 徽标 + 221133 ✓；M3 测试 29/29（新增 Subject 解码 / 主题+正文合并 / 收件箱·垃圾箱路径过滤 共 5 条）
- 檐雀同步已改同一套（MIMEParser.swift、MailMonitor.swift），DEBUG BUILD SUCCEEDED；未安装、未推送。

## 15. 关键词扩充 + 时限短语兜底（2026-12-24 13:36）

哥要求「两种都加」：
1. **方案 1（关键词表）**：`CodeParser.defaultKeywords` / config.toml `verification_keywords` 扩到 24 个：
   - 中文：验证码、校验码、验证代码、动态密码、动态码、安全码、确认码、登录码、激活码、验证、代码
   - 英文：verification code、verify code、captcha code、confirmation code、authentication code、one-time code、one time code、passcode、otp、verification、captcha、code；韩文 인증
   - 正则 `(?=[a-zA-Z0-9-]*[0-9])[a-zA-Z0-9-]{4,8}` 本来就覆盖 4 位数字 + 字母数字混合（如 4821 / A7B9C2 / ab12cd / 9K3M），只补测试不改规则；连字符 ≤1
2. **方案 2（放宽兜底）**：`CodeParser.fallbackKeywords`（分钟内有效/失效/使用、秒内有效/失效、内有效、expires in/expire in/valid for/expires/expire）；`extract()` 先按关键词匹配，失败且 `allowFallback=true`（默认）时再以时限短语为锚点匹配一次（同样 100 字节内最近候选）。`allowFallback: false` 可关闭。
- 测试：M1 24/24 不变；M3 37/37（新增 8 条：校验码+4位、安全码+A7B9C2、确认码+ab12cd、OTP+9K3M、passcode、中文时限兜底 221133、英文 expires 兜底、关闭兜底→nil）
- 真机 E2E：回放「无关键词」邮件（测试邮件¶221133 5分钟内有效 发自我的手机）→ `code found (len 6) from Mail` → 悬浮窗 Mail 徽标 + 221133 ✓
- 已重装 /Applications/码上.app；config.toml 的关键词表已同步更新（老配置文件不会自动继承新默认 → 本次手动更新，新装用新默认）
- 檐雀同步：CodeParser 同改 + MessAutoManager 加一次性迁移 `messAutoKeywordsMergedV2`（把新默认关键词并进已存 Defaults 列表）；DEBUG BUILD SUCCEEDED，未安装/未推送。
- 13:36 哥说装：`pkill -9 -x EavesSparrow` → 旧包移废纸篓 `EavesSparrow-old-0.3.12-20261224.app` → `ditto .xcodebuild-dd/Build/Products/Debug/EavesSparrow.app /Applications/EavesSparrow.app` → codesign --verify ok（Authority=Eaves Sparrow Signing）→ 版本仍是 0.3.12 (48) → 启动正常（cast started / LocalSend / DLNA 日志正常）。messAutoEnabled=false（插件总开关仍关，避免与码上双弹窗）；plist 显示 messAutoKeywordsMergedV2=true（迁移已跑）。

## 16. 码上独立发布（2026-12-24 13:42）

- 仓库：`github.com/zlizpro/messauto-next`（private，gh repo create --private --source . --remote origin --push；main 已推 6898cbd）
- tag `v0.1.0`，Release「码上 v0.1.0」：asset `Mashang-0.1.0.zip`（788,801 bytes，sha256 ed8b08f1…，下载后 sha 与本地一致）
- 构建：`sh scripts/build_app.sh`（universal x86_64 arm64，Authority=MessAuto Signing，0.1.0 / build 1）→ `ditto -c -k --keepParent dist/码上.app ~/dev/messauto-release/Mashang-0.1.0.zip`
- Release notes：`~/dev/messauto-release/RELEASE_NOTES_v0.1.0.md`；README 加了下载/Releases 段
- 檐雀 v0.3.13（build 49）同一天已发布（见上一节），/Applications 已换 Release 构建

## 17. 自动更新（Sparkle 2）+ 仓库公开（2026-12-24 13:52）

- 仓库改 public：`gh repo edit zlizpro/messauto-next --visibility public --accept-visibility-change-consequences`
- Sparkle 2.9.1（SwiftPM `.package(url: "https://github.com/sparkle-project/Sparkle", exact: "2.9.1")`，product Sparkle 进 MessAutoApp；框架在 `.build/artifacts/sparkle/Sparkle/Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework`）
  - build_app.sh：`ditto` 嵌入 `Contents/Frameworks/Sparkle.framework` + 无 `@executable_path/../Frameworks` rpath 时 `install_name_tool -add_rpath`
  - EdDSA 密钥：`generate_keys --account messauto` → 公钥 `dvw2LmA3RjgjvbuoCvp5si3dlotX3obIpHeE8sqjOsU=`（scripts/Info.plist `SUPublicEDKey`），私钥 `~/.config/messauto/sparkle_private_key`（`-x` 导出）；`SUFeedURL = https://zlizpro.github.io/messauto-next/appcast.xml`；`SUEnableAutomaticChecks = true`
- 代码：`Sources/MessAutoApp/Updater.swift`（`SPUStandardUpdaterController` + delegate 日志：appcast loaded / didNotFindUpdate / didFindValidUpdate / cycle finished / will show modal alert；`supportsGentleScheduledUpdateReminders=false`）；菜单「检查更新…」→ `Updater.shared.checkForUpdates()`；设置新增「更新」区（当前版本 / 检查更新… / 自动检查更新 Toggle）；`--test`/`--mail-inject-test` 不启动 updater
- 发布基建：`updater/appcast.xml`；`.github/workflows/static.yml`（Pages 部署 updater/）；`gh api -X POST repos/zlizpro/messauto-next/pages -f build_type=workflow`；`scripts/sparkle_appcast.py`（sign_update 从 `.build/artifacts/.../bin` 找）；`scripts/release.sh <ver> <build> [--notes-file]`（构建→zip `~/dev/messauto-release/Mashang-<ver>.zip`→appcast→push main/tag→等 feed→gh release create→资产校验）
- 版本：**0.1.1 (2)** 首次带 Sparkle；**0.1.2 (3)** 加 delegate 日志 + 去 gentle reminder 警告
- E2E 实测：/Applications 装 0.1.1 → 菜单「检查更新…」→ `AXWindow id=SUUpdateAlert`「A new version of 码上 is available! 码上 0.1.2 is now available—you have 0.1.1.」→ 点 **Install Update** → `SUStatus` Ready to Install → **Install and Relaunch** → /Applications 自动变 0.1.2 (3) 且重启（PID 换新），FDA/辅助功能仍 ✓，codesign verify ok、universal、Sparkle.framework 在
- 坑：0.1.1 尚未加 delegate 时 log 里只有 `updater: checkForUpdates()`（看不到结果）；加 delegate 后确认 up-to-date 弹窗 `You're up to date! 码上 0.1.1 is currently the newest version available.`；AX 里更新窗 id 为 SUUpdateAlert / SUStatus；AXPress「Install and Relaunch」返回 -25204 是因为 app 已重启（其实已成功）


