// 点击验证码是否有效的自动化探针：合成 NSEvent 送到面板，看面板会不会关
import AppKit
import Foundation

_ = NSApplication.shared
NSApp.setActivationPolicy(.accessory)

let c = FloatingCodePanelController.shared
c.show(code: "123456", source: "iMessage", autoEnter: false)
RunLoop.main.run(until: Date().addingTimeInterval(0.6))

guard let panel = c.panel else { print("no panel"); exit(1) }
print("visible:", panel.isVisible, "key:", panel.isKeyWindow, "appActive:", NSApp.isActive)

let winPt = NSPoint(x: panel.frame.size.width / 2, y: panel.frame.size.height - 46)

func mk(_ t: NSEvent.EventType) -> NSEvent {
    NSEvent.mouseEvent(with: t, location: winPt, modifierFlags: [],
                       timestamp: ProcessInfo.processInfo.systemUptime,
                       windowNumber: panel.windowNumber, context: nil,
                       eventNumber: 7, clickCount: 1,
                       pressure: t == .leftMouseDown ? 1 : 0)!
}

let hit = panel.contentView?.hitTest(winPt)
print("hit:", hit.map { String(describing: type(of: $0)) } ?? "nil")

NSApp.sendEvent(mk(.leftMouseDown))
RunLoop.main.run(until: Date().addingTimeInterval(0.1))
NSApp.sendEvent(mk(.leftMouseUp))
RunLoop.main.run(until: Date().addingTimeInterval(0.5))

print("after click visible:", c.isVisible, "code:", c.currentCode ?? "nil")
