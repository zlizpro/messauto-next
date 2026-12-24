// 验证 CGEvent 直输 / ⌘V 粘贴是否能把文本送进当前焦点输入框（用自己创建的小窗口做接收端）
import AppKit
import Foundation

_ = NSApplication.shared
NSApp.setActivationPolicy(.regular)

final class Delegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var field: NSTextField!
    func applicationDidFinishLaunching(_ notification: Notification) {
        let w = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 300, height: 90),
                         styleMask: [.titled, .closable], backing: .buffered, defer: false)
        w.title = "type-check"
        let f = NSTextField(frame: NSRect(x: 20, y: 30, width: 260, height: 24))
        f.stringValue = ""
        w.contentView?.addSubview(f)
        w.makeKeyAndOrderFront(nil)
        window = w; field = f
        NSApp.activate(ignoringOtherApps: true)
    }
}

let d = Delegate()
NSApp.delegate = d
NSApp.activate(ignoringOtherApps: true)

DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
    let ok = d.window.makeFirstResponder(d.field)
    print("makeFirstResponder:", ok, "fr:", String(describing: d.window.firstResponder), "field editable:", d.field.isEditable)
}
DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
    print("trusted:", MessAutoDelivery.isAccessibilityTrusted, "active:", NSApp.isActive,
          "key:", d.window.isKeyWindow, "firstResp:", d.window.firstResponder === d.field)
    MessAutoDelivery.typeText("123456")
    print("editor after type:", (d.window.firstResponder as? NSTextView)?.string ?? "nil")
}
DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
    print("after typeText -> field:", d.field.stringValue)
    MessAutoDelivery.copyToClipboard("654321")
}
DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
    print("pb now:", NSPasteboard.general.string(forType: .string) ?? "nil")
    MessAutoDelivery.pasteWithCommandV()
}
DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
    print("after paste -> field:", d.field.stringValue)
    MessAutoDelivery.pressReturn()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { NSApp.terminate(nil) }
}
NSApp.run()
