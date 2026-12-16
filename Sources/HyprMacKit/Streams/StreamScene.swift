import CoreGraphics
import Foundation

struct StreamScene {
  struct Window {
    let number: CGWindowID
    let pid: pid_t
    let frame: CGRect
  }

  let windows: [Window]

  static var current: StreamScene {
    read(excluding: getpid())
  }

  static func read(excluding owner: pid_t?) -> StreamScene {
    let list =
      CGWindowListCopyWindowInfo(
        [.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [Object]
    return StreamScene(info: list ?? [], excluding: owner)
  }

  func frame(number: CGWindowID, pid: pid_t) -> CGRect? {
    windows.first { $0.number == number && $0.pid == pid }?.frame
  }

  /// WindowServer lists windows from front to back.
  func uncoveredFrame(number: CGWindowID, pid: pid_t, titleBarHeight: CGFloat = 0) -> CGRect? {
    guard let index = windows.firstIndex(where: { $0.number == number && $0.pid == pid })
    else { return nil }
    let frame = windows[index].frame
    let titleBar = frame.divided(atDistance: titleBarHeight, from: .minYEdge).slice
    for front in windows[..<index] where !front.frame.intersection(frame).isEmpty {
      guard front.pid == pid, titleBar.contains(front.frame) else { return nil }
    }
    return frame
  }
}

extension StreamScene {
  init(info: [Object], excluding owner: pid_t?) {
    windows = info.compactMap { item in
      guard let number = item[kCGWindowNumber as String] as? CGWindowID,
        let pid = item[kCGWindowOwnerPID as String] as? pid_t, pid != owner,
        item[kCGWindowLayer as String] as? Int == 0,
        item[kCGWindowIsOnscreen as String] as? Bool == true,
        (item[kCGWindowAlpha as String] as? Double ?? 0) > 0,
        let bounds = item[kCGWindowBounds as String] as? NSDictionary,
        let frame = CGRect(dictionaryRepresentation: bounds), !frame.isEmpty
      else { return nil }
      return Window(number: number, pid: pid, frame: frame)
    }
  }
}
