import CoreGraphics

enum Direction: String, CaseIterable {
  case left, right, up, down

  /// Project the direction onto positive X. Prefer the closest aligned edge, then the center.
  func neighbor(of rect: CGRect, among frames: [String: CGRect]) -> String? {
    let source = projected(rect)
    return frames.compactMap { id, frame -> (CGFloat, CGFloat, CGFloat, String)? in
      let target = projected(frame)
      guard target.minX >= source.maxX,
        target.maxY > source.minY, target.minY < source.maxY
      else { return nil }
      return (target.minX - source.maxX, abs(target.midY - source.midY), target.minY, id)
    }.min(by: <)?.3
  }

  private func projected(_ rect: CGRect) -> CGRect {
    switch self {
    case .right: return rect
    case .left: return CGRect(x: -rect.maxX, y: rect.minY, width: rect.width, height: rect.height)
    case .down: return CGRect(x: rect.minY, y: rect.minX, width: rect.height, height: rect.width)
    case .up: return CGRect(x: -rect.maxY, y: rect.minX, width: rect.height, height: rect.width)
    }
  }
}
