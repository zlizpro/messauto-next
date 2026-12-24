//
//  Permissions.swift
//  MessAutoApp
//
//  权限：完全磁盘访问（试开 chat.db）+ 辅助功能（AXIsProcessTrusted）
//  引导弹窗（NSAlert）与系统设置深链（Privacy_AllFiles / Privacy_Accessibility）。
//

import AppKit
import MessAutoCore

enum Permissions {
    enum Kind { case fullDisk, accessibility }

    static var hasFullDiskAccess: Bool { MessagesMonitor.isReadable() }
    static var hasAccessibility: Bool { MessAutoDelivery.isAccessibilityTrusted }

    static func openFullDiskAccessSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_AllFiles")
    }

    static func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    private static func open(_ string: String) {
        if let url = URL(string: string) {
            NSWorkspace.shared.open(url)
        }
    }

    /// 缺哪项就跳哪项；都齐了打开完全磁盘访问面板
    static func openSettingsForMissing() {
        let fda = hasFullDiskAccess
        let ax = hasAccessibility
        if !fda { openFullDiskAccessSettings() }
        else if !ax { openAccessibilitySettings() }
        else { openFullDiskAccessSettings() }
    }

    /// 启动时后台检测，缺哪个弹哪个（不阻塞主流程）
    static func promptMissingIfNeeded() {
        DispatchQueue.global(qos: .utility).async {
            let fda = hasFullDiskAccess
            let ax = hasAccessibility
            FileLog.shared.info("permissions: fullDiskAccess=\(fda) accessibility=\(ax)")
            DispatchQueue.main.async {
                if !fda { presentAlert(kind: .fullDisk) }
                if !ax { presentAlert(kind: .accessibility) }
            }
        }
    }

    static func presentAlert(kind: Kind) {
        let alert = NSAlert()
        if let icon = NSApp.applicationIconImage { alert.icon = icon }
        switch kind {
        case .fullDisk:
            alert.messageText = L10n.t("需要完全磁盘访问权限", "Full Disk Access Required")
            alert.informativeText = L10n.t(
                "码上需要读取「信息」「邮件」与通知中心库来提取验证码。请在 系统设置 → 隐私与安全性 → 完全磁盘访问权限 中勾选「码上」。",
                "Mashang needs to read Messages, Mail and the Notification Center database to extract verification codes. Turn on “Mashang” in System Settings → Privacy & Security → Full Disk Access.")
        case .accessibility:
            alert.messageText = L10n.t("需要辅助功能权限", "Accessibility Access Required")
            alert.informativeText = L10n.t(
                "码上需要「辅助功能」权限来把验证码自动填入输入框。请在 系统设置 → 隐私与安全性 → 辅助功能 中勾选「码上」。",
                "Mashang needs Accessibility access to fill verification codes automatically. Turn on “Mashang” in System Settings → Privacy & Security → Accessibility.")
        }
        alert.addButton(withTitle: L10n.t("打开系统设置", "Open System Settings"))
        alert.addButton(withTitle: L10n.t("稍后", "Later"))
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            switch kind {
            case .fullDisk: openFullDiskAccessSettings()
            case .accessibility: openAccessibilitySettings()
            }
        }
    }
}
