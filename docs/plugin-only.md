# 檐雀插件版方案（只做插件，v2）

日期：2026-12-24 · 状态：待哥拍板
决定：只做檐雀插件版本，不做独立 App 版（作废 `plan.md` 的独立版外壳 + `dual-version.md` 的双版本部分）
UI 草图：`mockups/ui-v2.html`（即验收标准）

## 1. 目标

在檐雀（`~/dev/eaves-sparrow`）里新增「验证码」功能模块：
监听「信息」/「邮件」→ 提取验证码 → 悬浮窗 / 自动粘贴 / 直接输入 / 自动回车。
全在檐雀 App 内（`com.zliz.eavesparrow`），无独立进程、无独立 bundle。

## 2. 架构（全部在 eaves-sparrow 仓库内）

```
EavesSparrow/MessAuto/                      新目录（檐雀用 PBXFileSystemSynchronizedRootGroup，文件自动入编译，构建验证）
├─ CodeParser.swift            关键词 + 正则 + 最近候选（≤100 字符，最多 1 个连字符）
├─ MessagesMonitor.swift       FSEvents 盯 ~/Library/Messages（含 -wal）+ SQLite3 直读 + 水位守卫 + attributedBody 兜底
├─ MailMonitor.swift           FSEvents 盯 ~/Library/Mail/V*（动态最高版本）+ .emlx / MIME 手写解析
├─ NotificationMonitor.swift   FSEvents 盯通知中心库（group.com.apple.usernoted/db2/db + -wal）→ record 表 → bplist 解析
│                              第三个监听源：其他邮箱 App / 聊天 App 的验证码通知（跳过 Mail/信息 自身，防重复）
├─ MessAutoDelivery.swift      NSPasteboard / CGEvent（⌘V、逐字输入、Return）
├─ FloatingCodePanel.swift     172×104（去掉「来自 …」行；去掉「粘贴」「回车」按钮，只剩「复制」） 无边框 NSPanel 单例（level 高于刘海窗 27，如 .popUpMenu）
├─ MessAutoManager.swift       总控：启停、事件分发、去重、权限探测、自检状态
└─ MessAutoSettingsView.swift  设置页「验证码」（SwiftUI Form，同 ClipboardSettings 风格；底部含自检行）

改动点：
- models/Constants.swift       加 Defaults 键：messAutoEnabled / autoPaste / autoEnter / directInput /
                               floatingWindow / listenMessages / listenMail / listenNotifications / keywords / regex
- managers/PermissionsCenter    PermKind 加 .fullDiskAccess（检测=试开 chat.db；深链 Privacy_AllFiles）+ 文案 + 图标
- components/Settings/SettingsView  侧栏「工具」区加「验证码」页（Notes 下面）
- AppDelegate                   didFinishLaunching 按 messAutoEnabled 启动 MessAutoManager（后台线程）
- Localizable.xcstrings        补 zh-Hans；动态文案走 L.t / PT.t
- README.md                    同步功能说明
```

不做：独立 App、PluginStore 动态下载 `.bundle`、config.toml、独立菜单栏图标（可选：檐雀 MenuBarExtra 加子菜单）、语言下拉（檐雀设置已有）。

## 3. 里程碑（~5–6 天）

| 阶段 | 内容 | 预计 |
|---|---|---|
| M1 | CodeParser + 上游 25 条用例（实际 24 条，swiftc 独立测试壳）——✅ 已完成 | 0.5 天 |
| M2 | 短信链路：FSEvents + SQLite3 + 水位守卫 + attributedBody ——✅ 已完成 | 1 天 |
| M3 | 邮件链路：V* 探测 + .emlx/MIME 手写解析 + 夹具测试 ——✅ 已完成 | 1 天 |
| M3.5 | 通知中心监听源：路径探测 + FSEvents 水位 + record 表 bplist 解析 + 源过滤/去重 ——✅ 已完成 | 0.5–1 天 |
| M4 | 投递四模式（CGEvent）+ 悬浮窗 NSPanel 单例 ——✅ 已完成 | 0.8 天 |
| M5 | 檐雀集成：设置页、Defaults、权限中心 FDA、i18n、启停、自检行 ——✅ 已完成 | 1 天 |
| M6 | 真机验收：FDA + 辅助功能授权、真短信/真邮件/通知 E2E、UI 对稿 | 0.5 天 |

## 4. 验收标准

- CodeParser 25/25；MIME 夹具 ≥6（纯文本 / multipart / base64 / quoted-printable / GBK / 无 text/plain）；xcodebuild BUILD SUCCEEDED
- 设置 → 工具 → 验证码 页可见可操作；设置 → 系统 → 权限 出现「完全磁盘访问」并可授权
- 真机：真短信 → 悬浮窗 → 点击直输进输入框；真邮件触发；**其他邮箱 App / 聊天 App 的通知触发验证码**；复制/粘贴/回车
- UI 与 `mockups/ui-v2.html` 逐项一致

### 自检行（设置页底部，验收标准）

一行状态：`信息库 ✓ · 邮件目录 V10 ✓ · 通知库 ✓ · 最近读取 2 分钟前` + 「刷新」按钮

- 信息库：能否打开 `~/Library/Messages/chat.db`（FDA 生效与否）
- 邮件目录：动态探测到的 `~/Library/Mail/V*` 目录名 + 可读性
- 通知库：通知中心数据库是否可读（`group.com.apple.usernoted/db2/db`，同样靠 FDA）
- 最近读取：上次成功读到新消息/事件的时间（从未=「—」）
- 任一 ✗ 时显示琥珀色原因（如「无完全磁盘访问」），macOS 升级后一眼定位哪一环坏了

## 5. 风险

| 风险 | 等级 | 对策 |
|---|---|---|
| 檐雀在活跃开发（v0.3.x），集成冲突 | 中 | 改动限定新目录 + 4 处接线；pbxproj 手改按技能逐行核对 |
| 檐雀 FDA 是整 App 权限 | 中 | 总开关默认关；权限中心单独一行说明用途；只在启用时探测 |
| 悬浮窗被刘海窗（level 27）压住 | 低 | NSPanel.level = .popUpMenu；canJoinAllSpaces |
| 手写 MIME 解析 | 中 | 真实邮件夹具 + 6 类单测 |
| 通知中心 DB 未公开、随系统变（macOS 15+ 挪到 group container；记录存 bplist） | 中 | 多候选路径探测；拷贝 db+wal 快照只读；解析失败跳过；自检行显示通知库状态；独立开关可关 |
| 通知源与邮件/短信源重复触发 | 低 | 通知源跳过 com.apple.Mail / com.apple.MobileSMS（文件源已覆盖）；同码短时去重 |
| 漏补 zh-Hans（界面全英文） | 低 | 新 UI 字符串同脚本补 xcstrings；构建后查产物 |

## 6. 待哥拍板

1. 弹窗先只做**光标旁悬浮窗**；刘海 HUD（把验证码弹在刘海里）要不要加？（可选，加到 SneakContentType 工作量 +0.5 天）
2. 设置总开关默认关（要哥去 设置→验证码 打开并授权 FDA）—— OK？
3. 菜单栏加不加「验证码」子菜单（开/关监听、开关悬浮窗）—— 可选（哥拍板：v1 不加）

## 7. 进度日志

- **M1 完成（2026-12-24, eb1d801a）**：`EavesSparrow/MessAuto/CodeParser.swift` 移植上游 parser.rs；`tests/M1/run.sh` 由 `gen_cases.py` 从上游自动抽 24 条用例 → **24/24 通过**；swiftc -swift-version 5 typecheck OK。
  - 语义对齐：关键词按列表顺序取首个出现者；候选至少 1 个 ASCII 数字；连字符 ≤1；最近候选距离 ≤100（按 UTF-8 字节，与 Rust 一致）；非法正则返回 nil 不崩。
- 自检行已入方案/草图（设置页底部：信息库 · 邮件目录 V# · 最近读取 + 刷新）。
- **M2 完成（2026-12-24, 47ad84a2）**：`MessagesMonitor.swift`（FSEvents 盯 chat.db / chat.db-wal / chat.db-shm；SQLite3 直读 ROWID 水位；守卫：启动对齐 MAX(ROWID)、读不到则首轮只建水位不回扫）+ `AttributedBodyParser.swift`（typedstream 正文恢复，移植 fork 的 attributed_body.rs）+ `FileEventWatcher.swift`（FSEvents 公用封装，后续 Mail/通知源复用）。`tests/M2/run.sh` → **22/22 通过**（attributedBody 6 · DB 水位/守卫 14 · FSEvents 2）；`swiftc -swift-version 5 -typecheck` OK。
- **M3 完成（2026-12-24, ac123cf6）**：`MailMonitor.swift`（动态探测 V* 最高版本；FSEvents 盯该目录；只处理 INBOX.mbox 里 `.emlx`，`.tmp`/`.partial.emlx` 规范化；同文件（规范路径+size+mtime）去重）+ `MIMEParser.swift`（手写：头折行合并 / Content-Type 参数 / multipart 递归 / base64 / quoted-printable / charset 走 CFStringConvertIANACharSetNameToEncoding 支持 GBK·GB2312·GB18030；优先 text/plain，无则 text/html 去标签兜底）+ `EmlxParser.swift`（首行字节数拆分，尾部 plist 忽略）。`tests/M3/run.sh` → **24/24 通过**。
  - 坑：GBK fixture 的 QP 串必须完整（漏 token 生成非法 GBK → String(data:encoding:) 返回 nil 落 latin1 乱码）；FSEvents 给规范路径 `/private/var/...`，去重 key 先 `URL(fileURLWithPath:).resolvingSymlinksInPath()`。
- **M3.5 完成（2026-12-24, 4ef7e140）**：`NotificationMonitor.swift`（两个候选路径：macOS 15+ group container / DARWIN_USER_DIR；rec_id 水位 + 启动守卫；record join app → record.data bplist `req.titl/subt/body`，容忍 `title/subtitle` 别名与无 `req`；跳过 com.apple.mail / com.apple.mobilesms / com.zliz.eavesparrow；只读直开失败则拷贝 db+wal+shm 快照只读）。`tests/M35/run.sh` → **28/28 通过**。
- **M4 完成（2026-12-24, 20bc0f5b）**：`MessAutoDelivery.swift`（NSPasteboard 复制 / CGEvent ⌘V 粘贴 / unicode 逐字直输 / Return；`AXIsProcessTrusted` 可查）+ `FloatingCodePanel.swift`（SwiftUI `FloatingCodeView` 172×104（去掉「来自 …」行；去掉「粘贴」「回车」按钮，只剩「复制」）（M4 初版 220×150，哥反馈偏大后缩） + borderless nonactivatingPanel NSPanel（level .popUpMenu、canJoinAllSpaces、hasShadow、可拖动）+ 单例控制器 `show(code:source:autoEnter:)` 切主线程 + 光标附近定位（`panelFrame` 纯函数夹屏）+ 新码原地替换 + 600s 自动关；点大字直输，复制/粘贴/回车三按钮）。`tests/M4/run.sh` → **22/22 通过**。
- **M5 完成（2026-12-24, c31c58a0）**：`MessAutoDefaults.swift`（11 个 `messAuto*` Defaults 键，总开关默认关）、`MessAutoManager.swift`（按设置启停三源 → CodeParser → 投递；5s 同码去重；`Diagnostics` 自检 + `refreshDiagnostics()`）、`MessAutoSettingsView.swift`（功能/投递/监听/识别规则（关键词 chips、正则、试一下）/自检 Form 页）；`PermissionsCenter` 加 `PermKind.fullDiskAccess`（探测=`MessagesMonitor.isReadable()`，深链 `Privacy_AllFiles`）；`SettingsView` 侧栏 Tools 加「Verification Codes」（xcstrings zh-Hans「验证码」）；`EavesSparrowApp` didFinishLaunching 调 `MessAutoManager.shared.applySettings()`；三个 Monitor 加 `isReadable` 探针；pbxproj 用 `PBXFileSystemSynchronizedRootGroup`（`FA9900000000000000000001`，path=MessAuto）自动纳入编译；README 加一行。**xcodebuild Debug → BUILD SUCCEEDED**，产物 zh-Hans.lproj `"Verification Codes" => "验证码"`。
- **M6 真机验证（2026-12-24, 进行中）**：Debug 构建装到 /Applications（旧 0.3.11 挪 ~/.Trash），授 FDA + 辅助功能，自检三项绿；通知源实测链路通（osascript 通知 → 1s 轮询 → CodeParser → 悬浮窗）；修两个真机坑：① FSEvents 在 `group.com.apple.usernoted/db2` 不派发 → 通知源加 1s DispatchSourceTimer 轮询兜底（db/-wal/-shm 签名变了才 poll）；② 点面板会变 key + 檐雀变前台 → CGEvent 直输打到面板自己 → `canBecomeKey=false`。修后实测：点验证码大字，TextEdit 文档收到 999111（日志 panelKey=false appActive=false front=文本编辑）。提交 cc12edb3。剩：信息/邮件源真事件 E2E（需真实短信/邮件）、设置页 UI 对稿、清理 DEBUG 钩子/日志。
- **M6 UI 对稿（2026-12-24, 0406908a）**：设置→验证码页与 `mockups/ui-v2.html` 逐项核对：分区顺序（功能/投递/监听/识别规则/自检）、开关 7 项、页脚文案、关键词 chips、正则、试一下（实测出 → 134560）、自检行（信息库 ✓·邮件目录 V10 ✓·通知库 ✓·最近读取·刷新）、权限行（完全磁盘访问 ✓·辅助功能 ✓·权限中心…）、权限页 FDA 行、「新」徽标均对齐；修：关键词 chips 由 LazyVGrid（长词截断成 verifica…）改 FlowLayout；监听页脚文案对齐草图长文案；侧栏加「新」徽标（xcstrings New→新）。
- 待办：M6 真机验收（FDA + 辅助功能授权、真短信/真邮件/通知 E2E、UI 对稿）。
- **M3.6 Spark 源：2026-12-24 哥取消**（不做）；Spark / 其他邮箱的验证码走通知源（M3.5）。
