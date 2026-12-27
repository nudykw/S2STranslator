import CoreGraphics
import Foundation

/// List on-screen windows with their CGWindowIDs (for `screencapture -l<id>`).
/// Listing windows does not require Screen Recording permission; capturing
/// pixels does (granted to the terminal host).
///
/// Usage: swiftc -O tools/list_windows.swift -o /tmp/list_windows
///        /tmp/list_windows [filter-substring]

let args = CommandLine.arguments.dropFirst()
let filter = args.first?.lowercased()

guard let list = CGWindowListCopyWindowInfo(
    .optionAll, kCGNullWindowID
) as? [[String: Any]] else {
    FileHandle.standardError.write(Data("CGWindowListCopyWindowInfo failed\n".utf8))
    exit(1)
}

for info in list {
    guard let layer = info[kCGWindowLayer as String] as? Int,
          layer == 0,
          let number = info[kCGWindowNumber as String] as? Int,
          let owner = info[kCGWindowOwnerName as String] as? String,
          let bounds = info[kCGWindowBounds as String] as? [String: Any],
          let w = bounds["Width"] as? Double, w > 0,
          let h = bounds["Height"] as? Double, h > 0
    else { continue }
    if let filter, !owner.lowercased().contains(filter) { continue }
    let name = info[kCGWindowName as String] as? String ?? ""
    print("\(number)\t\(owner)\t\(name)\t\(Int(w))x\(Int(h))")
}
