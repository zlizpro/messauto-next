// M4 测试：MessAutoDelivery（剪贴板/事件）+ FloatingCodePanel（几何/面板属性/单例控制器）
import Foundation
import AppKit

var passed = 0
var failed = 0
func check(_ condition: Bool, _ name: String) {
    if condition { passed += 1; print("  ✓ \(name)") }
    else { failed += 1; print("  ✗ \(name)") }
}

print("A. MessAutoDelivery")
MessAutoDelivery.copyToClipboard("123456")
check(NSPasteboard.general.string(forType: .string) == "123456", "复制到剪贴板")
MessAutoDelivery.copyToClipboard("654321")
check(NSPasteboard.general.string(forType: .string) == "654321", "覆盖剪贴板")
_ = MessAutoDelivery.isAccessibilityTrusted // 只验证可读不崩
MessAutoDelivery.typeText("123456")          // 无辅助功能授权时系统会静默丢弃，这里只验不崩
MessAutoDelivery.pasteWithCommandV()
MessAutoDelivery.pressReturn()
check(true, "typeText / paste / return 调用不崩")
MessAutoDelivery.typeText("")
check(true, "空字符串 typeText 不崩")

print("B. 悬浮窗几何（panelFrame）")
let screen = NSRect(x: 0, y: 0, width: 1440, height: 900)
let f1 = FloatingCodePanelController.panelFrame(near: NSPoint(x: 100, y: 500), screenFrame: screen)
check(f1.size == NSSize(width: 172, height: 104), "尺寸 172×104")
check(f1.origin == NSPoint(x: 114, y: 382), "光标右下：\(f1.origin)")
let f2 = FloatingCodePanelController.panelFrame(near: NSPoint(x: 1400, y: 500), screenFrame: screen)
check(f2.origin.x == 1400 - 172 - 14, "靠右边缘 → 翻到光标左侧")
let f3 = FloatingCodePanelController.panelFrame(near: NSPoint(x: 100, y: 50), screenFrame: screen)
check(f3.origin.y == 50 + 14, "靠下边缘 → 翻到光标上方")
var allInside = true
for cx in stride(from: -200.0, through: 1700.0, by: 137.0) {
    for cy in stride(from: -100.0, through: 1000.0, by: 113.0) {
        let f = FloatingCodePanelController.panelFrame(near: NSPoint(x: cx, y: cy), screenFrame: screen)
        if f.minX < 8 - 0.01 || f.maxX > 1440 - 8 + 0.01 || f.minY < 8 - 0.01 || f.maxY > 900 - 8 + 0.01 {
            allInside = false
        }
    }
}
check(allInside, "任意光标位置都夹在屏幕内（留 8pt 边）")

print("C. 面板属性")
_ = NSApplication.shared
let p = FloatingCodePanelController.makePanel()
check(p.level == .popUpMenu, "level = .popUpMenu（高于刘海窗 27）")
check(p.styleMask.contains(.borderless) && p.styleMask.contains(.nonactivatingPanel), "borderless + nonactivatingPanel")
check(!p.isOpaque && p.hasShadow, "非透明 + 有阴影")
check(p.frame.size == NSSize(width: 172, height: 104), "初始尺寸 172×104")
check(p.collectionBehavior.contains(.canJoinAllSpaces), "canJoinAllSpaces")
check(!p.canBecomeKey && !p.canBecomeMain, "canBecomeKey=false（不抢 key/前台）/ canBecomeMain=false")
check(p.isMovableByWindowBackground, "可拖动")
check(FloatingCodePanelController.lifetime == 600, "10 分钟自动关闭（lifetime=600）")

print("D. 单例控制器 show / close")
func pump(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date().addingTimeInterval(seconds))
}
let controller = FloatingCodePanelController.shared
controller.show(code: "123456", source: "iMessage", autoEnter: false)
pump(0.3)
check(controller.isVisible, "show 后可见")
check(controller.currentCode == "123456", "currentCode = 123456")
check(controller.panel?.frame.size == NSSize(width: 172, height: 104), "面板尺寸 172×104")
controller.show(code: "654321", source: "Mail", autoEnter: false)
pump(0.2)
check(controller.currentCode == "654321", "新码原地替换（单例）")
controller.close()
pump(0.2)
check(!controller.isVisible && controller.currentCode == nil, "close 后隐藏并清 currentCode")

print("M4 测试: 通过 \(passed) · 失败 \(failed)")
exit(failed == 0 ? 0 : 1)
