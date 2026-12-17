import CoreGraphics
import Foundation

enum WindowGeometry {
  static func frame(for id: CGWindowID, pid: pid_t, in info: [String: Any]?) -> CGRect? {
    guard let info, info[kCGWindowNumber as String] as? CGWindowID == id,
      info[kCGWindowOwnerPID as String] as? pid_t == pid,
      let bounds = info[kCGWindowBounds as String] as? NSDictionary,
      let frame = CGRect(dictionaryRepresentation: bounds), !frame.isEmpty, !frame.isInfinite
    else { return nil }
    return frame
  }
}

extension NativeWindow {
  /// Only query the grabbed window. The owner can be busy tracking its title bar.
  var presentedFrame: CGRect? {
    let list = CGWindowListCopyWindowInfo(.optionIncludingWindow, number) as? [[String: Any]]
    return WindowGeometry.frame(for: number, pid: pid, in: list?.first)
  }
}
