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

    // MARK: - 配置修改（防抖写盘 + 应用）

    private var pendingCommit: DispatchWorkItem?

    /// UI 立即看到新配置；写盘 / 引擎应用 / 登录项同步做 250ms 防抖（避免输入框逐字触发 SQLite 探测与写盘卡顿）。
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
        scheduleCommit()
    }

    private func scheduleCommit() {
        pendingCommit?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.commitNow() }
        pendingCommit = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    /// 立即把当前配置落盘并应用到引擎（「试一下」/ 退出前调用，保证不吃到旧设置）。
    func commitNow() {
        pendingCommit?.cancel()
        pendingCommit = nil
        let c = config
        store.save(c)
        LaunchAtLogin.sync(c.launchAtLogin)
        engine.settings = c.toSettings()
        onMenuNeedsReload?()
    }

    func runTest(_ text: String) -> String? {
        if pendingCommit != nil { commitNow() }
        return engine.runTest(text: text)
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
