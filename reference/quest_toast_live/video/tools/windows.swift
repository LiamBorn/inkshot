import CoreGraphics
import Foundation
// Lists on-screen windows: id, owner, layer, bounds (points), name (needs Screen Recording permission)
let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as! [[String: Any]]
for w in list {
    let owner = w[kCGWindowOwnerName as String] as? String ?? "?"
    let layer = w[kCGWindowLayer as String] as? Int ?? -1
    let id = w[kCGWindowNumber as String] as? Int ?? -1
    let name = w[kCGWindowName as String] as? String ?? ""
    let b = w[kCGWindowBounds as String] as? [String: Any] ?? [:]
    if layer == 0 {
        print(id, owner, "|", name, "|", b["X"] ?? 0, b["Y"] ?? 0, b["Width"] ?? 0, b["Height"] ?? 0)
    }
}
let displays = UnsafeMutablePointer<CGDirectDisplayID>.allocate(capacity: 8)
var count: UInt32 = 0
CGGetActiveDisplayList(8, displays, &count)
for i in 0..<Int(count) { print("display", displays[i], CGDisplayBounds(displays[i]), "main", CGDisplayIsMain(displays[i])) }
print("screen-capture access:", CGPreflightScreenCaptureAccess())
