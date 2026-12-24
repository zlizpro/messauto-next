//
//  LaunchAtLogin.swift
//  MessAutoApp
//
//  登录启动：SMAppService（macOS 13+）。
//

import Foundation
import ServiceManagement

enum LaunchAtLogin {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        guard Bundle.main.bundleURL.pathExtension == "app" else {
            FileLog.shared.info("launchAtLogin skipped (not running from an .app bundle)")
            return false
        }
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
            } else {
                if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() }
            }
            return true
        } catch {
            FileLog.shared.info("launchAtLogin \(enabled ? "register" : "unregister") failed: \(error)")
            return false
        }
    }

    /// 让系统登录项与配置保持一致
    static func sync(_ wanted: Bool) {
        if wanted != isEnabled { _ = set(wanted) }
    }
}
