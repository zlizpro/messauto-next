//
//  MessAutoEngine.swift
//  MessAutoCore
//
//  验证码总控（从檐雀插件版 MessAutoManager 抽出的纯内核版本）：
//    三个监听源（信息 / 邮件 / 通知中心）→ CodeParser → 投递（悬浮窗 / 自动粘贴 / 直输 / 回车）
//  宿主只需要：设置 settings、提供 onLog、接收 onDiagnosticsChange。
//

import Foundation

public final class MessAutoEngine {
    public struct Diagnostics: Equatable {
        public var messagesDBReadable: Bool
        public var mailDirName: String?
        public var mailReadable: Bool
        public var notificationsReadable: Bool
        public var lastReadAt: Date?

        public init(messagesDBReadable: Bool = false,
                    mailDirName: String? = nil,
                    mailReadable: Bool = false,
                    notificationsReadable: Bool = false,
                    lastReadAt: Date? = nil) {
            self.messagesDBReadable = messagesDBReadable
            self.mailDirName = mailDirName
            self.mailReadable = mailReadable
            self.notificationsReadable = notificationsReadable
            self.lastReadAt = lastReadAt
        }
    }

    public var onLog: ((String) -> Void)?
    public var onDiagnosticsChange: ((Diagnostics) -> Void)?

    public private(set) var diagnostics = Diagnostics()

    private let settingsLock = NSLock()
    private var _settings: MessAutoSettings

    /// 设置快照（加锁读写：监听源队列解析时读到的是完整的一份）
    public var settings: MessAutoSettings {
        get {
            settingsLock.lock()
            defer { settingsLock.unlock() }
            return _settings
        }
        set {
            settingsLock.lock()
            let old = _settings
            _settings = newValue
            settingsLock.unlock()
            if old != newValue { applySettings() }
        }
    }

    private let messagesMonitor: MessagesMonitor
    private let mailMonitor: MailMonitor
    private let notificationMonitor: NotificationMonitor

    private var messagesRunning = false
    private var mailRunning = false
    private var notificationsRunning = false

    private let stateLock = NSLock()
    private var lastReadAt: Date?
    private var lastDelivered: [String: Date] = [:]
    private let dedupeWindow: TimeInterval = 5

    public init(settings: MessAutoSettings = MessAutoSettings(),
                messagesMonitor: MessagesMonitor = MessagesMonitor(),
                mailMonitor: MailMonitor = MailMonitor(),
                notificationMonitor: NotificationMonitor = NotificationMonitor()) {
        self._settings = settings
        self.messagesMonitor = messagesMonitor
        self.mailMonitor = mailMonitor
        self.notificationMonitor = notificationMonitor

        FloatingCodePanelController.shared.onAction = { [weak self] s in
            self?.log("messauto action: \(s)")
        }

        messagesMonitor.onMessages = { [weak self] messages in
            guard let self else { return }
            self.noteRead()
            for m in messages { self.process(text: m.body, source: "iMessage") }
        }
        messagesMonitor.onLog = { [weak self] s in self?.log("messauto: \(s)") }

        mailMonitor.onMailText = { [weak self] text in
            guard let self else { return }
            self.noteRead()
            self.process(text: text, source: "Mail")
        }
        mailMonitor.onLog = { [weak self] s in self?.log("messauto: \(s)") }

        notificationMonitor.onNotifications = { [weak self] items in
            guard let self else { return }
            self.noteRead()
            let source = MessAutoCoreLocale.t("通知", "Notification")
            for item in items { self.process(text: item.searchableText, source: source) }
        }
        notificationMonitor.onLog = { [weak self] s in self?.log("messauto: \(s)") }
    }

    deinit { stopAll() }

    private func log(_ message: String) {
        onLog?(message)
    }

    // MARK: - 设置同步 / 启停

    /// 按 settings 启停三个监听源并刷新自检（宿主在启动与设置改动时调用）。
    public func applySettings() {
        if settings.listenMessages { startMessages() } else { stopMessages() }
        if settings.listenMail { startMail() } else { stopMail() }
        if settings.listenNotifications { startNotifications() } else { stopNotifications() }
        refreshDiagnostics()
    }

    public func stopAll() {
        stopMessages()
        stopMail()
        stopNotifications()
    }

    private func startMessages() {
        guard !messagesRunning else { return }
        messagesRunning = true
        if !messagesMonitor.start() {
            messagesRunning = false
            log("messauto: messages watcher failed to start")
        } else {
            log("messauto: messages watcher started")
        }
    }

    private func stopMessages() {
        messagesMonitor.stop()
        messagesRunning = false
    }

    private func startMail() {
        guard !mailRunning else { return }
        mailRunning = true
        if !mailMonitor.start() {
            mailRunning = false
            log("messauto: mail watcher failed to start")
        } else {
            log("messauto: mail watcher started")
        }
    }

    private func stopMail() {
        mailMonitor.stop()
        mailRunning = false
    }

    private func startNotifications() {
        guard !notificationsRunning else { return }
        notificationsRunning = true
        if !notificationMonitor.start() {
            notificationsRunning = false
            log("messauto: notification watcher failed to start")
        } else {
            log("messauto: notification watcher started")
        }
    }

    private func stopNotifications() {
        notificationMonitor.stop()
        notificationsRunning = false
    }

    // MARK: - 解析 + 投递

    private func process(text: String, source: String) {
        // 调试：MASHANG_DEBUG=1 时打印通知/邮件文本摘要（不含正文全文）
        if ProcessInfo.processInfo.environment["MASHANG_DEBUG"] != nil {
        let preview = text.prefix(50).replacingOccurrences(of: "\n", with: "¶")
        log("messauto debug: [\(source)] text len=\(text.count) preview=\(preview)")
        }
        guard let code = CodeParser.extract(from: text,
                                            keywords: settings.keywords,
                                            regex: settings.regex) else { return }
        deliver(code: code, source: source)
    }

    /// 投递一条验证码：悬浮窗 → 直输 → 剪贴板(+自动粘贴 / 自动回车)。5s 内同码去重。
    public func deliver(code: String, source: String) {
        let now = Date()
        stateLock.lock()
        if let last = lastDelivered[code], now.timeIntervalSince(last) < dedupeWindow {
            stateLock.unlock()
            return
        }
        // 去重表只保留窗口内的条目，避免长期运行无限增长
        lastDelivered = lastDelivered.filter { now.timeIntervalSince($0.value) < dedupeWindow }
        lastDelivered[code] = now
        stateLock.unlock()

        let autoEnter = settings.autoEnter
        log("messauto: code found (len \(code.count)) from \(source)")

        if settings.floatingWindow {
            FloatingCodePanelController.shared.show(code: code, source: source, autoEnter: autoEnter)
            return
        }
        if settings.directInput {
            // 键入/回车的等待放后台队列，不阻塞调用线程
            DispatchQueue.global(qos: .userInitiated).async {
                MessAutoDelivery.typeText(code)
                if autoEnter {
                    usleep(60_000)
                    MessAutoDelivery.pressReturn()
                }
            }
            return
        }
        MessAutoDelivery.copyToClipboard(code)
        if settings.autoPaste {
            DispatchQueue.global(qos: .userInitiated).async {
                usleep(40_000)
                MessAutoDelivery.pasteWithCommandV()
                if autoEnter {
                    usleep(60_000)
                    MessAutoDelivery.pressReturn()
                }
            }
        } else if autoEnter {
            MessAutoDelivery.pressReturn()
        }
    }

    /// 设置里「试一下」：用当前关键词 + 正则提取；成功且悬浮窗开时弹一次预览（来源 测试）。
    public func runTest(text: String) -> String? {
        guard let code = CodeParser.extract(from: text,
                                            keywords: settings.keywords,
                                            regex: settings.regex) else { return nil }
        if settings.floatingWindow {
            FloatingCodePanelController.shared.show(code: code,
                                                    source: MessAutoCoreLocale.t("测试", "Test"),
                                                    autoEnter: false)
        }
        return code
    }

    // MARK: - 自检

    private func noteRead() {
        stateLock.lock()
        lastReadAt = Date()
        stateLock.unlock()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.diagnostics.lastReadAt = self.lastReadAt
            self.onDiagnosticsChange?(self.diagnostics)
        }
    }

    /// 重测三项可读性（信息库 / 邮件目录 / 通知库）并刷新状态。
    public func refreshDiagnostics() {
        let messagesReadable = MessagesMonitor.isReadable()
        let mailDir = MailMonitor.latestVersionDirectory(in: MailMonitor.defaultBaseDir)
        let mailReadable = mailDir.map { MailMonitor.isReadable(dir: $0) } ?? false
        let notificationsReadable = NotificationMonitor.isReadable()
        stateLock.lock()
        let last = lastReadAt
        stateLock.unlock()
        let d = Diagnostics(messagesDBReadable: messagesReadable,
                            mailDirName: mailDir.map { ($0 as NSString).lastPathComponent },
                            mailReadable: mailReadable,
                            notificationsReadable: notificationsReadable,
                            lastReadAt: last)
        if Thread.isMainThread {
            diagnostics = d
            onDiagnosticsChange?(d)
        } else {
            DispatchQueue.main.async { [weak self] in
                self?.diagnostics = d
                self?.onDiagnosticsChange?(d)
            }
        }
    }
}
