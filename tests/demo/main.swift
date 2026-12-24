// 悬浮窗冒烟演示：按上游 --test 的测试码依次弹 123456 / 654321 并截图
import AppKit
import Foundation

_ = NSApplication.shared
NSApp.setActivationPolicy(.accessory)

let controller = FloatingCodePanelController.shared
let dwell = Double(ProcessInfo.processInfo.environment["DEMO_DWELL"] ?? "3") ?? 3

func shot(_ name: String) {
    RunLoop.main.run(until: Date().addingTimeInterval(0.8))
    guard let num = controller.panel?.windowNumber else { print("no window"); return }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
    p.arguments = ["-x", "-o", "-l", "\(num)", "/tmp/\(name).png"]
    try? p.run()
    p.waitUntilExit()
    print("windowNumber=\(num) shot=/tmp/\(name).png")
}

controller.show(code: "123456", source: "iMessage", autoEnter: false)
shot("messauto_panel_1")
RunLoop.main.run(until: Date().addingTimeInterval(dwell))
print("after dwell 1: visible=\(controller.isVisible) code=\(controller.currentCode ?? "-")")

controller.show(code: "654321", source: "Mail", autoEnter: false)
shot("messauto_panel_2")
RunLoop.main.run(until: Date().addingTimeInterval(dwell))
print("after dwell 2: visible=\(controller.isVisible) code=\(controller.currentCode ?? "-")")

controller.close()
RunLoop.main.run(until: Date().addingTimeInterval(0.3))
print("done")
