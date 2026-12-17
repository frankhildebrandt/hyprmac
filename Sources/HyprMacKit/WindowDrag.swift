import CoreGraphics

struct WindowDrag: Equatable {
  let id: String
  let start: CGRect
  var release: CGPoint?

  /// An anchored edge distinguishes a native resize from a cross-display translation.
  func isResize(_ frame: CGRect, target: CGRect) -> Bool {
    guard start.matches(target), !frame.isEmpty else { return false }
    let widthChanged = abs(frame.width - start.width) > 1
    let heightChanged = abs(frame.height - start.height) > 1
    guard widthChanged || heightChanged else { return false }
    let anchoredX = abs(start.minX - frame.minX) <= 1 || abs(start.maxX - frame.maxX) <= 1
    let anchoredY = abs(start.minY - frame.minY) <= 1 || abs(start.maxY - frame.maxY) <= 1
    return anchoredX && anchoredY
  }

  func dropPoint(after frame: CGRect, target: CGRect? = nil) -> CGPoint? {
    if release == nil, let target, !start.matches(target) { return nil }
    let movedX = abs(start.minX - frame.minX) > 1 && abs(start.maxX - frame.maxX) > 1
    let movedY = abs(start.minY - frame.minY) > 1 && abs(start.maxY - frame.maxY) > 1
    guard movedX || movedY else { return nil }
    return release ?? CGPoint(x: frame.midX, y: frame.midY)
  }
}
