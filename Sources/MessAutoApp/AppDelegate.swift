//
//  AppDelegate.swift
//  MessAutoApp
//

import AppKit
import MessAutoCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var state: AppState?
    private var statusBar: StatusBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        let state = AppState()
        self.state = state
        statusBar = StatusBarController(state: state)

        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        FileLog.shared.info("码上 \(version) launch pid=\(ProcessInfo.processInfo.processIdentifier) bundle=\(Bundle.main.bundleIdentifier ?? "-") args=\(args.joined(separator: " "))")

        state.start()

        if args.contains("--dump-messages") {
            DispatchQueue.global().async {
                let lines = DebugDump.dumpRecentMessages()
                for line in lines {
                    FileLog.shared.info("dump: \(line)")
                    fputs(line + "\n", stderr)
                }
                DispatchQueue.main.async { NSApp.terminate(nil) }
            }
            return
        }

        if args.contains("--test") {
            runTestMode()
            if args.contains("--test-exit") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { NSApp.terminate(nil) }
            }
        } else if Bundle.main.bundleURL.pathExtension == "app" && !args.contains("--no-prompt") {
            Permissions.promptMissingIfNeeded()
        }

        if args.contains("--open-settings") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                SettingsWindowController.shared.show(state: state)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        state?.commitNow()
        FileLog.shared.info("码上 terminate")
        state?.engine.stopAll()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }

    /// --test：依次弹 123456 / 654321 供本机验证悬浮窗
    private func runTestMode() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            FloatingCodePanelController.shared.show(code: "123456",
                                                    source: MessAutoCoreLocale.t("测试", "Test"),
                                                    autoEnter: false)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            FloatingCodePanelController.shared.show(code: "654321", source: "Mail", autoEnter: false)
        }
        FileLog.shared.info("messauto: --test mode (123456 → 654321)")
    }
}
