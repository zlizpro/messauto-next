//
//  AppState.swift
//  MessAutoApp
//
//  独立版状态：config.toml ↔ 设置窗 ↔ 菜单 ↔ MessAutoEngine。
//

import Foundation
import AppKit
import Combine
import MessAutoCore

final class AppState: ObservableObject {
    @Published private(set) var config: AppConfig
    @Published var diagnostics = MessAutoEngine.Diagnostics()
    @Published var fdaGranted = false
    @Published var axGranted = false

    let engine: MessAutoEngine
    private let store = TomlConfigStore()
    var onMenuNeedsReload: (() -> Void)?

    init() {
        let loaded = TomlConfigStore().load()
        config = loaded
        engine = MessAutoEngine(settings: loaded.toSettings())
        L10n.language = loaded.language

        engine.onLog = { msg in FileLog.shared.info(msg) }
        engine.onDiagnosticsChange = { [weak self] d in
            DispatchQueue.main.async {
                self?.diagnostics = d
                if self?.fdaGranted != d.messagesDBReadable {
                    self?.fdaGranted = d.messagesDBReadable
                }
            }
        }
    }

    // MARK: - 启停

    func start() {
        LaunchAtLogin.sync(config.launchAtLogin)
        engine.applySettings()
        refreshDiagnostics()
    }

    func refreshDiagnostics() {
        refreshFlags()
        engine.refreshDiagnostics()
    }

    /// 只刷新两个权限探针（菜单打开时调用，轻量）
    func refreshFlags() {
        let fda = MessagesMonitor.isReadable()
        let ax = MessAutoDelivery.isAccessibilityTrusted
        if fda != fdaGranted { fdaGranted = fda }
        if ax != axGranted { axGranted = ax }
    }

    // MARK: - 配置修改（立即写盘 + 应用）

    func update(_ mutate: (inout AppConfig) -> Void) {
        var c = config
        mutate(&c)
        // 直接输入 与 自动粘贴 互斥：打开直接输入时关掉自动粘贴（同上游）
        if c.directInput && !config.directInput {
            c.autoPaste = false
        }
        guard c != config else { return }
        L10n.language = c.language
        config = c
        store.save(c)
        LaunchAtLogin.sync(c.launchAtLogin)
        engine.settings = c.toSettings()
        onMenuNeedsReload?()
    }

    func runTest(_ text: String) -> String? {
        engine.runTest(text: text)
    }
}

/// 打开配置文件 / 日志（不存在时先创建）
enum AppFiles {
    static func openConfig() {
        if !FileManager.default.fileExists(atPath: TomlConfigStore.configURL.path) {
            let store = TomlConfigStore()
            store.save(store.load())
        }
        NSWorkspace.shared.open(TomlConfigStore.configURL)
    }

    static func openLog() {
        FileLog.shared.ensureFile()
        NSWorkspace.shared.open(TomlConfigStore.logURL)
    }
}
