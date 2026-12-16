import CoreGraphics

struct WindowDrag: Equatable {
  let id: String
  let start: CGRect
  var release: CGPoint?

  func dropPoint(after frame: CGRect, target: CGRect? = nil) -> CGPoint? {
    if release == nil, let target, !start.matches(target) { return nil }
    let movedX = abs(start.minX - frame.minX) > 1 && abs(start.maxX - frame.maxX) > 1
    let movedY = abs(start.minY - frame.minY) > 1 && abs(start.maxY - frame.maxY) > 1
    guard movedX || movedY else { return nil }
    return release ?? CGPoint(x: frame.midX, y: frame.midY)
  }
}
