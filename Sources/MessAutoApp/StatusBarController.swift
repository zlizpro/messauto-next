//
//  StatusBarController.swift
//  MessAutoApp
//
//  菜单栏：NSStatusItem + NSMenu（状态头 / 权限徽标 / 8 开关 / 操作项）。
//  菜单每次打开时重建（menuNeedsUpdate），保证与 config.toml 一致。
//

import AppKit
import MessAutoCore

final class StatusBarController: NSObject, NSMenuDelegate {
    private let statusItem: NSStatusItem
    private let menu = NSMenu()
    private let state: AppState

    init(state: AppState) {
        self.state = state
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        if let button = statusItem.button {
            button.image = Self.makeIcon()
            button.image?.isTemplate = true
            button.toolTip = L10n.t("码上", "Mashang")
        }
        menu.delegate = self
        menu.autoenablesItems = false
        statusItem.menu = menu
    }

    // MARK: - 图标

    private static func makeIcon() -> NSImage? {
        let img = NSImage(size: NSSize(width: 18, height: 18))
        var added = false
        for name in ["MenuBarIconTemplate", "MenuBarIconTemplate@2x"] {
            if let url = Bundle.main.url(forResource: name, withExtension: "png"),
               let data = try? Data(contentsOf: url),
               let rep = NSBitmapImageRep(data: data) {
                rep.size = NSSize(width: 18, height: 18)
                img.addRepresentation(rep)
                added = true
            }
        }
        if added {
            img.isTemplate = true
            return img
        }
        let fallback = NSImage(systemSymbolName: "envelope", accessibilityDescription: "码上")
        fallback?.isTemplate = true
        return fallback
    }

    // MARK: - NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        state.refreshFlags()
        rebuildMenu()
    }

    // MARK: - 构建菜单

    private func rebuildMenu() {
        menu.removeAllItems()
        let cfg = state.config
        let fda = state.fdaGranted
        let ax = state.axGranted

        // 状态头：码上    ● 监听中
        let listening = cfg.listenMessage || cfg.listenEmail || cfg.listenNotifications
        let name = L10n.t("码上", "Mashang")
        let status = listening ? L10n.t("● 监听中", "● Listening") : L10n.t("● 已暂停", "● Paused")
        let header = NSMutableAttributedString(
            string: name,
            attributes: [.font: NSFont.boldSystemFont(ofSize: 13), .foregroundColor: NSColor.labelColor])
        header.append(NSAttributedString(
            string: "    " + status,
            attributes: [.font: NSFont.systemFont(ofSize: 11),
                         .foregroundColor: listening ? NSColor.systemGreen : NSColor.secondaryLabelColor]))
        let headerItem = NSMenuItem()
        headerItem.attributedTitle = header
        menu.addItem(headerItem)

        // 权限徽标行
        let fdaText = L10n.t("完全磁盘访问", "Full Disk Access") + (fda ? " ✓" : " ✗")
        let axText = L10n.t("辅助功能", "Accessibility") + (ax ? " ✓" : " ✗")
        let permString = (fda && ax) ? "\(fdaText) · \(axText)" : "⚠ \(fdaText) · \(axText)"
        let permItem = NSMenuItem()
        permItem.attributedTitle = NSAttributedString(
            string: permString,
            attributes: [.font: NSFont.systemFont(ofSize: 11),
                         .foregroundColor: (fda && ax) ? NSColor.secondaryLabelColor : NSColor.systemOrange])
        if !(fda && ax) {
            permItem.target = self
            permItem.action = #selector(openPermissions(_:))
        }
        menu.addItem(permItem)

        menu.addItem(.separator())
        addToggle(L10n.t("自动粘贴", "Auto Paste"), on: cfg.autoPaste, action: #selector(toggleAutoPaste))
        addToggle(L10n.t("自动回车", "Auto Enter"), on: cfg.autoEnter, action: #selector(toggleAutoEnter))
        addToggle(L10n.t("直接输入（不占用剪贴板）", "Direct Input (no clipboard)"), on: cfg.directInput, action: #selector(toggleDirectInput))
        addToggle(L10n.t("悬浮窗", "Floating Window"), on: cfg.floatingWindow, action: #selector(toggleFloatingWindow))

        menu.addItem(.separator())
        addToggle(L10n.t("监听信息", "Listen Messages"), on: cfg.listenMessage, action: #selector(toggleListenMessage))
        addToggle(L10n.t("监听邮件", "Listen Mail"), on: cfg.listenEmail, action: #selector(toggleListenEmail))
        addToggle(L10n.t("监听通知", "Listen Notifications"), on: cfg.listenNotifications, action: #selector(toggleListenNotifications))

        menu.addItem(.separator())
        addToggle(L10n.t("登录时启动", "Launch at Login"), on: cfg.launchAtLogin, action: #selector(toggleLaunchAtLogin))

        menu.addItem(.separator())
        addAction(L10n.t("设置…", "Settings…"), action: #selector(openSettings), key: ",")
        addAction(L10n.t("打开配置文件", "Open Config File"), action: #selector(openConfigFile))
        addAction(L10n.t("打开日志", "Open Log"), action: #selector(openLogFile))

        menu.addItem(.separator())
        addAction(L10n.t("检查更新…", "Check for Updates…"), action: #selector(checkUpdates))
        addAction(L10n.t("隐藏图标（重启恢复）", "Hide Icon (Restores on Relaunch)"), action: #selector(hideIcon))

        menu.addItem(.separator())
        addAction(L10n.t("退出码上", "Quit Mashang"), action: #selector(quitApp), key: "q")
    }

    private func addToggle(_ title: String, on: Bool, action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        item.state = on ? .on : .off
        menu.addItem(item)
    }

    private func addAction(_ title: String, action: Selector, key: String = "") {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = self
        menu.addItem(item)
    }

    // MARK: - 动作

    @objc private func toggleAutoPaste() { state.update { $0.autoPaste.toggle() } }
    @objc private func toggleAutoEnter() { state.update { $0.autoEnter.toggle() } }
    @objc private func toggleDirectInput() { state.update { $0.directInput.toggle() } }
    @objc private func toggleFloatingWindow() { state.update { $0.floatingWindow.toggle() } }
    @objc private func toggleListenMessage() { state.update { $0.listenMessage.toggle() } }
    @objc private func toggleListenEmail() { state.update { $0.listenEmail.toggle() } }
    @objc private func toggleListenNotifications() { state.update { $0.listenNotifications.toggle() } }
    @objc private func toggleLaunchAtLogin() { state.update { $0.launchAtLogin.toggle() } }

    @objc private func openSettings() { SettingsWindowController.shared.show(state: state) }
    @objc private func openConfigFile() { AppFiles.openConfig() }
    @objc private func openLogFile() { AppFiles.openLog() }

    @objc private func checkUpdates() {
        if let url = URL(string: "https://github.com/zlizpro/MessAutoNext/releases") {
            NSWorkspace.shared.open(url)
        }
    }

    @objc private func hideIcon() { statusItem.isVisible = false }
    @objc private func quitApp() { NSApp.terminate(nil) }
    @objc private func openPermissions(_ sender: Any?) { Permissions.openSettingsForMissing() }
}
