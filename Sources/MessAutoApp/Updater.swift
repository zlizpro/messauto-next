//
//  Updater.swift
//  MessAutoApp
//
//  Sparkle 自动更新：appcast 托管在 GitHub Pages（updater/appcast.xml → https://zlizpro.github.io/messauto-next/appcast.xml）
//  私钥 ~/.config/messauto/sparkle_private_key（EdDSA，生成用 Sparkle 的 generate_keys --account messauto）
//

import Foundation
import Sparkle

final class Updater {
    static let shared = Updater()

    private var controller: SPUStandardUpdaterController?

    private init() {}

    /// 启动 Sparkle updater（幂等）。仅正常启动时调用；--test 等诊断模式不启动。
    func start() {
        guard controller == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        FileLog.shared.info("updater: Sparkle started (autoCheck=\(controller?.updater.automaticallyChecksForUpdates ?? false), feed=\(Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String ?? "-"))")
    }

    var automaticallyChecksForUpdates: Bool {
        get {
            start()
            return controller?.updater.automaticallyChecksForUpdates ?? false
        }
        set {
            start()
            controller?.updater.automaticallyChecksForUpdates = newValue
            FileLog.shared.info("updater: automaticallyChecksForUpdates=\(newValue)")
        }
    }

    var lastUpdateCheckDate: Date? {
        start()
        return controller?.updater.lastUpdateCheckDate
    }

    func checkForUpdates() {
        start()
        FileLog.shared.info("updater: checkForUpdates()")
        controller?.checkForUpdates(nil)
    }
}
