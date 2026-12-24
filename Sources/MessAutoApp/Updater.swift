//
//  Updater.swift
//  MessAutoApp
//
//  Sparkle 自动更新：appcast 托管在 GitHub Pages（updater/appcast.xml → https://zlizpro.github.io/messauto-next/appcast.xml）
//  私钥 ~/.config/messauto/sparkle_private_key（EdDSA，生成用 Sparkle 的 generate_keys --account messauto）
//

import Foundation
import Sparkle

final class Updater: NSObject, SPUUpdaterDelegate, SPUStandardUserDriverDelegate {
    static let shared = Updater()

    private var controller: SPUStandardUpdaterController?

    override private init() { super.init() }

    /// 启动 Sparkle updater（幂等）。仅正常启动时调用；--test 等诊断模式不启动。
    func start() {
        guard controller == nil else { return }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: self)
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

    // MARK: - SPUUpdaterDelegate

    func updater(_ updater: SPUUpdater, didFinishLoading appcast: SUAppcast) {
        FileLog.shared.info("updater: appcast loaded items=\(appcast.items.count)")
    }

    func updater(_ updater: SPUUpdater, didFindValidUpdate item: SUAppcastItem) {
        FileLog.shared.info("updater: found valid update \(item.displayVersionString) (build \(item.versionString))")
    }

    func updaterDidNotFindUpdate(_ updater: SPUUpdater, error: Error) {
        let ns = error as NSError
        FileLog.shared.info("updater: didNotFindUpdate code=\(ns.code) reason=\(ns.userInfo["SPUNoUpdateFoundReason"] ?? "-") userInitiated=\(ns.userInfo["SPUNoUpdateFoundUserInitiated"] ?? "-")")
    }

    func updater(_ updater: SPUUpdater, didFinishUpdateCycleFor updateCheck: SPUUpdateCheck, error: Error?) {
        FileLog.shared.info("updater: cycle finished check=\(updateCheck.rawValue) error=\(error?.localizedDescription ?? "nil")")
    }

    func updater(_ updater: SPUUpdater, didAbortWithError error: Error) {
        FileLog.shared.info("updater: aborted with error \(error.localizedDescription)")
    }

    // MARK: - SPUStandardUserDriverDelegate

    var supportsGentleScheduledUpdateReminders: Bool { false }

    func standardUserDriverWillShowModalAlert() {
        FileLog.shared.info("updater: will show modal alert")
    }

    func standardUserDriverDidShowModalAlert() {
        FileLog.shared.info("updater: did show modal alert")
    }
}
