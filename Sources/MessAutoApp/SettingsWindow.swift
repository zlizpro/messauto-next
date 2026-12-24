//
//  SettingsWindow.swift
//  MessAutoApp
//
//  独立设置窗（SwiftUI Form，520 宽）：
//    投递 / 监听 / 启动与语言 / 识别规则 / 自检（含权限行）。
//

import AppKit
import SwiftUI
import Combine
import MessAutoCore

final class SettingsWindowController: NSObject, NSWindowDelegate {
    static let shared = SettingsWindowController()
    private var window: NSWindow?
    private var titleObserver: AnyCancellable?
    private var state: AppState?

    func show(state: AppState) {
        self.state = state
        if let window {
            updateTitle()
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: SettingsView(state: state))
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 520, height: 760),
                         styleMask: [.titled, .closable, .miniaturizable],
                         backing: .buffered, defer: false)
        w.contentViewController = hosting
        w.isReleasedWhenClosed = false
        w.title = L10n.t("码上 设置", "Mashang Settings")
        w.center()
        w.setFrameAutosaveName("MashangSettings")
        w.delegate = self
        window = w
        titleObserver = state.$config
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updateTitle() }
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func updateTitle() {
        window?.title = L10n.t("码上 设置", "Mashang Settings")
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        titleObserver = nil
    }
}

struct SettingsView: View {
    @ObservedObject var state: AppState

    @State private var newKeyword = ""
    @State private var testInput = "【腾讯云】验证码：134560，5分钟内有效，请勿泄漏"
    @State private var testResult: String?
    @State private var autoUpdate = false

    private var cfg: AppConfig { state.config }

    private func bind<T>(_ kp: WritableKeyPath<AppConfig, T>) -> Binding<T> {
        Binding(get: { state.config[keyPath: kp] },
                set: { value in state.update { c in c[keyPath: kp] = value } })
    }

    var body: some View {
        Form {
            Section {
                toggleRow(L10n.t("自动粘贴", "Auto Paste"),
                          L10n.t("检测到验证码后自动按 ⌘V 粘贴", "Paste with ⌘V when a code is detected"),
                          isOn: bind(\.autoPaste))
                toggleRow(L10n.t("自动回车", "Auto Enter"),
                          L10n.t("粘贴或输入后自动按 Return", "Press Return after paste or typing"),
                          isOn: bind(\.autoEnter))
                toggleRow(L10n.t("直接输入", "Direct Input"),
                          L10n.t("逐字键入验证码，不占用剪贴板", "Type the code without touching the clipboard"),
                          isOn: bind(\.directInput))
                toggleRow(L10n.t("悬浮窗", "Floating Window"),
                          L10n.t("在光标旁弹出验证码小窗（开启时不自动粘贴）", "Show a small code panel near the cursor (no auto paste while on)"),
                          isOn: bind(\.floatingWindow))
            } header: {
                Text(L10n.t("投递", "Delivery"))
            }

            Section {
                toggleRow(L10n.t("监听信息", "Listen Messages"),
                          L10n.t("监控「信息」(Messages)", "Watch Messages"),
                          isOn: bind(\.listenMessage))
                toggleRow(L10n.t("监听邮件", "Listen Mail"),
                          L10n.t("监控「邮件」(Mail)", "Watch Mail"),
                          isOn: bind(\.listenEmail))
                toggleRow(L10n.t("监听通知", "Listen Notifications"),
                          L10n.t("监控系统通知（其他邮箱 / 聊天 App 里的验证码）", "Watch system notifications (other mail / chat apps)"),
                          isOn: bind(\.listenNotifications))
            } header: {
                Text(L10n.t("监听", "Sources"))
            } footer: {
                Text(L10n.t("邮件类来源读本地缓存、通知源读系统通知中心库（同样需完全磁盘访问）；信息 / 邮件自己的通知自动跳过，避免重复。",
                            "Mail sources read local caches, the notification source reads the system Notification Center store (also needs Full Disk Access); Messages/Mail's own notifications are skipped to avoid duplicates."))
                    .foregroundStyle(.secondary)
            }

            Section {
                toggleRow(L10n.t("登录时启动", "Launch at Login"),
                          L10n.t("开机自动运行（SMAppService）", "Start automatically at login (SMAppService)"),
                          isOn: bind(\.launchAtLogin))
                Picker(L10n.t("语言", "Language"), selection: bind(\.language)) {
                    Text(L10n.t("跟随系统", "Follow System")).tag("system")
                    Text("简体中文").tag("zh-Hans")
                    Text("English").tag("en")
                }
            } header: {
                Text(L10n.t("启动与语言", "Launch & Language"))
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("关键词（触发词）", "Keywords (trigger words)"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    MessAutoFlowLayout(spacing: 6) {
                        ForEach(cfg.verificationKeywords, id: \.self) { kw in
                            HStack(spacing: 4) {
                                Text(kw).font(.system(size: 12)).lineLimit(1)
                                Button {
                                    removeKeyword(kw)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 8, weight: .bold))
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(.secondary)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(RoundedRectangle(cornerRadius: 6).fill(Color.secondary.opacity(0.12)))
                        }
                    }
                    HStack(spacing: 6) {
                        TextField(L10n.t("添加关键词…", "Add keyword…"), text: $newKeyword)
                            .textFieldStyle(.roundedBorder)
                            .onSubmit { addKeyword() }
                        Button(L10n.t("添加", "Add")) { addKeyword() }
                            .disabled(newKeyword.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("验证码正则", "Code regex"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        TextField("", text: bind(\.verificationRegex))
                            .textFieldStyle(.roundedBorder)
                            .font(.system(size: 12, design: .monospaced))
                        Button(L10n.t("恢复默认", "Reset")) {
                            state.update { $0.verificationRegex = CodeParser.defaultRegex }
                        }
                    }
                }
                .padding(.vertical, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text(L10n.t("试一下", "Try it"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        TextField("", text: $testInput)
                            .textFieldStyle(.roundedBorder)
                        Button(L10n.t("试一下", "Try")) { runTest() }
                    }
                    if let testResult {
                        Text(testResult)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(testResult.hasPrefix("→") ? Color.green : Color.orange)
                    }
                }
                .padding(.vertical, 2)
            } header: {
                Text(L10n.t("识别规则", "Recognition"))
            }

            Section {
                HStack(spacing: 6) {
                    statusText(L10n.t("信息库", "Messages DB"), ok: state.diagnostics.messagesDBReadable)
                    Text("·").foregroundStyle(.secondary)
                    statusText(state.diagnostics.mailDirName.map { L10n.t("邮件目录 \($0)", "Mail \($0)") }
                                  ?? L10n.t("邮件目录", "Mail dir"),
                               ok: state.diagnostics.mailReadable)
                    Text("·").foregroundStyle(.secondary)
                    statusText(L10n.t("通知库", "Notification DB"), ok: state.diagnostics.notificationsReadable)
                    Spacer()
                    Text(lastReadText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Button(L10n.t("刷新", "Refresh")) {
                        state.refreshDiagnostics()
                    }
                    .controlSize(.small)
                }
                HStack(spacing: 6) {
                    statusText(L10n.t("完全磁盘访问", "Full Disk Access"), ok: state.fdaGranted)
                    Text("·").foregroundStyle(.secondary)
                    statusText(L10n.t("辅助功能", "Accessibility"), ok: state.axGranted)
                    Spacer()
                    Button(L10n.t("系统设置…", "System Settings…")) {
                        Permissions.openSettingsForMissing()
                    }
                    .controlSize(.small)
                }
                HStack(spacing: 8) {
                    Spacer()
                    Button(L10n.t("打开日志", "Open Log")) { AppFiles.openLog() }
                    Button(L10n.t("打开配置文件", "Open Config")) { AppFiles.openConfig() }
                }
            } header: {
                Text(L10n.t("自检", "Diagnostics"))
            }

            Section {
                HStack {
                    Text(L10n.t("当前版本", "Version") + " " + Self.appVersion)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(L10n.t("检查更新…", "Check for Updates…")) {
                        Updater.shared.checkForUpdates()
                    }
                }
                Toggle(isOn: $autoUpdate) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(L10n.t("自动检查更新", "Automatically Check for Updates"))
                        Text(L10n.t("每天在后台检查一次，有新版本时弹窗提示", "Check once a day in the background and prompt when an update is available"))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text(L10n.t("更新", "Updates"))
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 760)
        .onAppear {
            state.refreshDiagnostics()
            state.engine.applySettings()
            autoUpdate = Updater.shared.automaticallyChecksForUpdates
        }
        .onChange(of: autoUpdate) { newValue in
            if Updater.shared.automaticallyChecksForUpdates != newValue {
                Updater.shared.automaticallyChecksForUpdates = newValue
            }
        }
    }

    private static var appVersion: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        let b = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? ""
        return b.isEmpty ? v : "\(v) (\(b))"
    }

    // MARK: - 小部件

    @ViewBuilder
    private func toggleRow(_ title: String, _ desc: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(desc)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func statusText(_ label: String, ok: Bool) -> some View {
        Text("\(label) \(ok ? "✓" : "✗")")
            .font(.system(size: 12))
            .foregroundStyle(ok ? Color.green : Color.orange)
    }

    private var lastReadText: String {
        guard let date = state.diagnostics.lastReadAt else {
            return L10n.t("最近读取 —", "Last read —")
        }
        return L10n.t("最近读取 ", "Last read ") + Self.relativeText(date)
    }

    private func addKeyword() {
        let kw = newKeyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !kw.isEmpty, !cfg.verificationKeywords.contains(kw) else { return }
        state.update { $0.verificationKeywords.append(kw) }
        newKeyword = ""
    }

    private func removeKeyword(_ kw: String) {
        state.update { $0.verificationKeywords.removeAll { $0 == kw } }
    }

    private func runTest() {
        let code = state.runTest(testInput)
        testResult = code.map { "→ \($0)" } ?? L10n.t("未提取到验证码", "No code extracted")
    }

    private static func relativeText(_ date: Date) -> String {
        let seconds = max(0, Int(Date().timeIntervalSince(date)))
        if seconds < 60 { return L10n.t("\(seconds) 秒前", "\(seconds)s ago") }
        let minutes = seconds / 60
        if minutes < 60 { return L10n.t("\(minutes) 分钟前", "\(minutes)m ago") }
        let hours = minutes / 60
        return L10n.t("\(hours) 小时前", "\(hours)h ago")
    }
}

/// 关键词 chips 的流式布局：按内容固有宽度排、排不下就换行（不截断长词）。
struct MessAutoFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .greatestFiniteMagnitude
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x > 0, x + s.width > maxWidth { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
        return CGSize(width: proposal.width ?? max(x - spacing, 0), height: y + rowHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for sv in subviews {
            let s = sv.sizeThatFits(.unspecified)
            if x > 0, x + s.width > bounds.width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            sv.place(at: CGPoint(x: bounds.minX + x, y: bounds.minY + y), anchor: .topLeading, proposal: ProposedViewSize(s))
            x += s.width + spacing
            rowHeight = max(rowHeight, s.height)
        }
    }
}
