import CoreGraphics

enum Scenario: String {
  case move, resize, reverse, swap, grid

  /// Keep the whole experiment on the primary display, including during a swap.
  func frames(in visibleFrame: CGRect) -> [(from: CGRect, to: CGRect)] {
    let width = min(960, visibleFrame.width * 0.8)
    let height = min(560, visibleFrame.height * 0.7)
    let area = CGRect(
      x: visibleFrame.midX - width / 2, y: visibleFrame.midY - height / 2,
      width: width, height: height
    )
    let tile = CGSize(width: width / 2 - 8, height: height / 2 - 8)
    let left = CGRect(
      x: area.minX, y: area.midY - tile.height / 2, width: tile.width, height: tile.height)
    let right = left.offsetBy(dx: tile.width + 16, dy: 0)

    switch self {
    case .move, .reverse:
      return [(left, right)]
    case .resize:
      let small = CGRect(
        x: area.minX, y: area.maxY - tile.height, width: tile.width, height: tile.height)
      return [(small, area)]
    case .swap:
      return [(left, right), (right, left)]
    case .grid:
      let offset = (tile.height + 16) / 2
      let cells = [
        left.offsetBy(dx: 0, dy: offset),
        right.offsetBy(dx: 0, dy: offset),
        right.offsetBy(dx: 0, dy: -offset),
        left.offsetBy(dx: 0, dy: -offset),
      ]
      return cells.indices.map { (cells[$0], cells[($0 + 1) % cells.count]) }
    }
  }
}
