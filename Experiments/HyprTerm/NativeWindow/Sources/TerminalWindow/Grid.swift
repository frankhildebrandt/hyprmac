/// Fit complete cells into the drawable, keeping all offsets in backing pixels.
public struct Grid: Equatable, Sendable {
  public let columns: UInt16
  public let rows: UInt16
  public let left: Int
  public let top: Int

  public init?(width: Int, height: Int, scale: Double, cellWidth: Int, cellHeight: Int) {
    guard width > 0, height > 0, (1...4).contains(scale), cellWidth > 0, cellHeight > 0
    else { return nil }
    columns = UInt16(clamping: (width - Int(24 * scale)) / cellWidth)
    rows = UInt16(clamping: (height - Int(20 * scale)) / cellHeight)
    guard columns > 0, rows > 0 else { return nil }
    left = (width - Int(columns) * cellWidth) / 2
    top = (height - Int(rows) * cellHeight) / 2
  }
}
