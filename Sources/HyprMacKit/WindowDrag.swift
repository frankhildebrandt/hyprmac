import CoreGraphics

struct WindowDrag: Equatable {
  let id: String
  let start: CGRect
  var release: CGPoint?

  /// macOS also accepts a press a few points outside a resizable window.
  static func nearestEdge(to point: CGPoint, frames: [String: CGRect]) -> String? {
    frames.filter { !$0.value.contains(point) && $0.value.distance(to: point) <= 6 }
      .min { $0.value.distance(to: point) < $1.value.distance(to: point) }?.key
  }

  /// Hovering over a stationary tile during a drag from another app is not a window move.
  func moving(to frame: CGRect?, under point: CGPoint) -> Self? {
    guard let frame, frame.contains(point), dropPoint(after: frame) != nil else { return nil }
    return self
  }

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
