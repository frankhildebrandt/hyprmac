import CoreGraphics

extension Desktop {
  /// Only shrink the layout surface. The actual display still receives drops and window assignments.
  mutating func revealDesktop(on display: String?, icons: [CGRect]) {
    guard let display, let frame = areas[display] else {
      desktopEdge = nil
      return
    }
    let left = icons.filter { frame.contains(CGPoint(x: $0.midX, y: $0.midY)) }
      .map { $0.minX - $0.width / 2 }.min()
    let width = left.map { (frame.maxX - $0).rounded(.up) } ?? 144
    desktopEdge = (display, min(width, (frame.width / 3).rounded(.down)))
  }

  func layoutArea(on display: String) -> CGRect? {
    guard var area = areas[display] else { return nil }
    if let desktopEdge, desktopEdge.display == display { area.size.width -= desktopEdge.width }
    return area
  }
}
