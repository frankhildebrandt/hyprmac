import CoreGraphics

/// Coordinates use the global top-left origin shared by Accessibility and WindowServer.
struct LiveLayout {
  let area: CGRect

  var rows: [CGRect] {
    let gap: CGFloat = 16
    let height = floor((area.height - 4 * gap) / 3)
    return (0..<3).map { index in
      CGRect(
        x: area.minX + gap, y: area.minY + gap + CGFloat(index) * (height + gap),
        width: area.width - 2 * gap, height: height)
    }
  }
}
