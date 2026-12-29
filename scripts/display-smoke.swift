// Read-only WindowServer inspection. No events, display changes, or permission requests.
import AppKit
import CoreGraphics
import Foundation

func fail(_ message: String, _ code: Int32 = 1) -> Never {
    fputs("display smoke: \(message)\n", stderr)
    exit(code)
}

func displayBounds(_ screen: NSScreen) -> CGRect? {
    guard let display = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else { return nil }
    let bounds = CGDisplayBounds(display.uint32Value)
    return bounds.isNull ? nil : bounds
}
let displays = NSScreen.screens.compactMap(displayBounds)
guard let first = displays.first, displays.contains(where: { $0 != first }) else {
    fail("SKIP: requires at least two extended displays", 77)
}
let args = CommandLine.arguments
if args.count == 2 && args[1] == "preflight" { exit(0) }
guard args.count == 3, let pid = Int32(args[1]), pid > 1, ["all", "active"].contains(args[2]) else {
    fail("expected PID and all or active", 2)
}

let height = 37.0
func barBounds(_ display: CGRect) -> CGRect {
    CGRect(x: display.minX, y: display.minY, width: display.width, height: height)
}
let expected = displays.map(barBounds)
guard let active = NSScreen.main.flatMap(displayBounds) else { fail("SKIP: no active screen", 77) }
let expectedActive = barBounds(active)
func almostEqual(_ observed: CGRect, _ expected: CGRect) -> Bool {
    abs(observed.minX - expected.minX) <= 0.5 && abs(observed.minY - expected.minY) <= 0.5 &&
    abs(observed.width - expected.width) <= 0.5 && abs(observed.height - expected.height) <= 0.5
}
var bars: [CGRect] = []
for _ in 0..<120 {
    let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    bars = windows.compactMap { info in
        guard (info[kCGWindowOwnerPID as String] as? NSNumber)?.int32Value == pid,
              (info[kCGWindowLayer as String] as? NSNumber)?.intValue == Int(CGWindowLevelForKey(.floatingWindow)),
              let raw = info[kCGWindowBounds as String] as? [String: Any],
              let rect = CGRect(dictionaryRepresentation: raw as CFDictionary),
              abs(rect.height - height) <= 0.5 else { return nil }
        return rect
    }
    let correct = args[2] == "all"
        ? bars.count == expected.count && expected.allSatisfy { frame in bars.contains { almostEqual(frame, $0) } }
        : bars.count == 1 && almostEqual(bars[0], expectedActive)
    if correct {
        print("ok: \(args[2]) display selection: \(bars.count) bar(s) at the physical top edge")
        exit(0)
    }
    Thread.sleep(forTimeInterval: 0.05)
}
fail("\(args[2]): expected top-edge bounds \(args[2] == "all" ? expected : [expectedActive]), found \(bars)")
