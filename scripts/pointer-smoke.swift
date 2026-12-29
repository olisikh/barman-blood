// PID-scoped synthetic events; no cursor warping or global event posting.
import AppKit
import CoreGraphics
import Foundation

func fail(_ message: String, _ code: Int32 = 1) -> Never {
    fputs("pointer smoke: \(message)\n", stderr)
    exit(code)
}
func preflight() {
    guard NSScreen.screens.count == 1 else { fail("requires exactly one active display", 77) }
    guard CGPreflightPostEventAccess() else {
        fail("SKIP: event-posting permission unavailable; no permission requested and no events sent", 77)
    }
}
struct Window {
    let id: Int
    let bounds: CGRect // Quartz global coordinates, top-left origin
}
func windows(_ pid: pid_t) -> [Window] {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
    return list.compactMap { info in
        guard (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
              let id = (info[kCGWindowNumber as String] as? NSNumber)?.intValue,
              let dict = info[kCGWindowBounds as String] as? [String: Any],
              let rect = CGRect(dictionaryRepresentation: dict as CFDictionary), rect.width > 0, rect.height > 0 else { return nil }
        return Window(id: id, bounds: rect)
    }
}
func waitUntil(_ description: String, _ condition: () -> Bool) {
    for _ in 0..<100 {
        if condition() { return }
        Thread.sleep(forTimeInterval: 0.05)
    }
    fail("timed out: \(description)")
}
func requirePointerOutside(_ pid: pid_t) {
    guard let location = CGEvent(source: nil)?.location else { fail("cannot read pointer location", 77) }
    guard windows(pid).allSatisfy({ !$0.bounds.contains(location) }) else {
        fail("SKIP: physical pointer is over a fixture window; move it away and retry", 77)
    }
}
func mouse(_ pid: pid_t, _ type: CGEventType, _ button: CGMouseButton, _ point: CGPoint, _ window: Window) {
    requirePointerOutside(pid)
    // Recheck identity just before every event: a stale window ID is never a target.
    guard windows(pid).contains(where: { $0.id == window.id && $0.bounds.contains(point) }) else {
        fail("target window disappeared or point left its bounds")
    }
    guard let event = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: point, mouseButton: button) else { fail("cannot create mouse event") }
    event.postToPid(pid)
}
func click(_ pid: pid_t, _ window: Window, _ point: CGPoint) {
    mouse(pid, .leftMouseDown, .left, point, window)
    mouse(pid, .leftMouseUp, .left, point, window)
}
func events(_ path: String) -> String { (try? String(contentsOfFile: path, encoding: .utf8)) ?? "" }

let args = CommandLine.arguments
if args.count == 2 && args[1] == "preflight" { preflight(); print("ok: one display and event-posting permission"); exit(0) }
guard args.count == 4, args[1] == "run", let pid = Int32(args[2]), pid > 1 else { fail("invalid arguments", 2) }
preflight()
let path = args[3]
var bar: Window?
waitUntil("fixture bar window") {
    let found = windows(pid).filter { $0.bounds.width > 200 && $0.bounds.height < 100 }
    if found.count == 1 { bar = found[0]; return true }
    return false
}
let owner = bar!
let point = CGPoint(x: owner.bounds.minX + 30, y: owner.bounds.midY)
click(pid, owner, point)
waitUntil("bar node click callback") {
    requirePointerOutside(pid)
    return events(path).contains("click|pointer.widget|bar-node|bar-action")
}
waitUntil("popup opens") {
    requirePointerOutside(pid)
    return windows(pid).contains { $0.id != owner.id }
}
// A second click on the same item toggles the popup shut.
click(pid, owner, point)
waitUntil("popup closes on owner click") { windows(pid).allSatisfy { $0.id == owner.id } }
mouse(pid, .rightMouseDown, .right, point, owner)
mouse(pid, .rightMouseUp, .right, point, owner)
waitUntil("menu opens") {
    requirePointerOutside(pid)
    return windows(pid).contains { $0.id != owner.id }
}
guard let escape = CGEvent(keyboardEventSource: nil, virtualKey: 53, keyDown: true) else { fail("cannot create Escape event") }
escape.postToPid(pid)
waitUntil("menu closes on Escape") { windows(pid).allSatisfy { $0.id == owner.id } }
print("ok: callback target/action, popup toggle and menu Escape via PID-targeted synthetic events")
