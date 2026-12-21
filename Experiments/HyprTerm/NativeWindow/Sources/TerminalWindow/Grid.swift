import Darwin
import VTSession

/// Fit complete cells into the drawable, keeping all offsets in backing pixels.
public struct Grid: Equatable, Sendable {
  public let width: Int
  public let height: Int
  public let columns: UInt16
  public let rows: UInt16
  public let left: Int
  public let top: Int
  public let cellWidth: Int
  public let cellHeight: Int

  public init?(width: Int, height: Int, scale: Double, cellWidth: Int, cellHeight: Int) {
    guard width > 0, height > 0, width <= UInt16.max, height <= UInt16.max,
      (1...4).contains(scale), cellWidth > 0, cellHeight > 0
    else { return nil }
    self.width = width
    self.height = height
    self.cellWidth = cellWidth
    self.cellHeight = cellHeight
    columns = UInt16(clamping: (width - Int(24 * scale)) / cellWidth)
    rows = UInt16(clamping: (height - Int(20 * scale)) / cellHeight)
    guard columns > 0, rows > 0 else { return nil }
    left = (width - Int(columns) * cellWidth) / 2
    top = (height - Int(rows) * cellHeight) / 2
  }

  /// Margins are part of the drawable, but never part of the PTY's reported size.
  func hasSameTerminalSize(as other: Grid) -> Bool {
    columns == other.columns && rows == other.rows
      && cellWidth == other.cellWidth && cellHeight == other.cellHeight
  }

  var windowSize: winsize {
    winsize(
      ws_row: rows, ws_col: columns,
      ws_xpixel: columns * UInt16(cellWidth), ws_ypixel: rows * UInt16(cellHeight))
  }

  func apply(to terminal: Terminal) throws {
    try terminal.resize(
      columns: columns, rows: rows, cellWidth: UInt32(cellWidth), cellHeight: UInt32(cellHeight))
  }

  /// Link hits and program clicks exclude all padding, including the odd pixel at the trailing edge.
  func containsCell(x: Double, y: Double) -> Bool {
    (Double(left)..<Double(left + Int(columns) * cellWidth)).contains(x)
      && (Double(top)..<Double(top + Int(rows) * cellHeight)).contains(y)
  }

  /// The text layer is centered inside the drawable, independently of its backing scale.
  public func select(
    _ event: Terminal.SelectionEvent, x: Double, y: Double, in terminal: Terminal
  ) throws {
    try terminal.select(
      event, x: x - Double(left), y: y - Double(top), cellWidth: cellWidth, cellHeight: cellHeight)
  }

  func newTerminal(_ appearance: TerminalAppearance = TerminalAppearance()) throws -> Terminal {
    let terminal = try Terminal()
    try appearance.applyColors(to: terminal)
    try apply(to: terminal)
    return terminal
  }
}
