import Native

extension Terminal {
  public struct LinkCandidate: Sendable {
    public let text: String
    public let byteIndex: Int
    public let hyperlink: String?
  }

  /// Follow only soft wraps, including parts of a word above or below the viewport.
  public func linkCandidate(column: Int, row: Int, limit: Int) throws -> LinkCandidate? {
    guard column >= 0, row >= 0, limit > 0 else { return nil }
    let grid = try state()
    guard column < grid.columns, row < grid.rows else { return nil }
    return try withHandle { terminal in
      var hit = try LinkCell(terminal, columns: Int(grid.columns), x: column, y: row)
      guard try hit.alignToGlyph() else { return nil }
      let hyperlink = try hit.hyperlink(limit: limit)
      let linked = hyperlink != nil
      guard let center = try hit.text(allowSpace: linked) else {
        return hyperlink.map { LinkCandidate(text: "", byteIndex: 0, hyperlink: $0) }
      }
      var remaining = limit - center.utf8.count
      guard remaining >= 0 else { return nil }
      let before = try hit.collect(forward: false, linked: linked, remaining: &remaining).reversed()
        .joined()
      let after = try hit.collect(forward: true, linked: linked, remaining: &remaining).joined()
      guard remaining >= 0 else { return nil }
      return LinkCandidate(
        text: before + center + after, byteIndex: before.utf8.count, hyperlink: hyperlink)
    }
  }
}

private struct LinkCell {
  let terminal: GhosttyTerminal
  let columns: Int
  private var coordinate: GhosttyPointCoordinate
  private var ref = GhosttyGridRef()

  init(_ terminal: GhosttyTerminal, columns: Int, x: Int, y: Int) throws {
    self.terminal = terminal
    self.columns = columns
    let viewport = GhosttyPointCoordinate(x: UInt16(x), y: UInt32(y))
    coordinate = viewport
    let point = GhosttyPoint(tag: GHOSTTY_POINT_TAG_VIEWPORT, value: .init(coordinate: viewport))
    try check(ghostty_terminal_grid_ref(terminal, point, &ref))
    try check(
      ghostty_terminal_point_from_grid_ref(terminal, &ref, GHOSTTY_POINT_TAG_SCREEN, &coordinate))
  }

  /// The second cell belongs to the glyph. The gap before a line-wrapped glyph is blank.
  mutating func alignToGlyph() throws -> Bool {
    switch try width() {
    case GHOSTTY_CELL_WIDE_SPACER_HEAD: return false
    case GHOSTTY_CELL_WIDE_SPACER_TAIL: return try advance(forward: false)
    default: return true
    }
  }

  private func width() throws -> GhosttyCellWide {
    var ref = ref
    var cell = GhosttyCell()
    var value = GHOSTTY_CELL_WIDE_NARROW
    try check(ghostty_grid_ref_cell(&ref, &cell))
    try check(ghostty_cell_get(cell, GHOSTTY_CELL_DATA_WIDE, &value))
    return value
  }

  private func hasHyperlink() throws -> Bool {
    var ref = ref
    var cell = GhosttyCell()
    var linked = false
    try check(ghostty_grid_ref_cell(&ref, &cell))
    try check(ghostty_cell_get(cell, GHOSTTY_CELL_DATA_HAS_HYPERLINK, &linked))
    return linked
  }

  func collect(forward: Bool, linked: Bool, remaining: inout Int) throws -> [String] {
    var cursor = self
    var words: [String] = []
    while remaining >= 0, try cursor.advance(forward: forward) {
      let width = try cursor.width()
      if width == GHOSTTY_CELL_WIDE_SPACER_TAIL || width == GHOSTTY_CELL_WIDE_SPACER_HEAD {
        continue
      }
      guard try cursor.hasHyperlink() == linked, let value = try cursor.text(allowSpace: linked)
      else { break }
      remaining -= value.utf8.count
      words.append(value)
    }
    return words
  }

  private mutating func advance(forward: Bool) throws -> Bool {
    let next = Int(coordinate.x) + (forward ? 1 : -1)
    if (0..<columns).contains(next) {
      coordinate.x = UInt16(next)
    } else {
      var line = GhosttyRow()
      var wraps = false
      let flag = forward ? GHOSTTY_ROW_DATA_WRAP : GHOSTTY_ROW_DATA_WRAP_CONTINUATION
      try check(ghostty_grid_ref_row(&ref, &line))
      try check(ghostty_row_get(line, flag, &wraps))
      guard wraps, forward ? coordinate.y < UInt32.max : coordinate.y > 0 else { return false }
      coordinate.x = forward ? 0 : UInt16(columns - 1)
      coordinate.y = forward ? coordinate.y + 1 : coordinate.y - 1
    }
    let point = GhosttyPoint(tag: GHOSTTY_POINT_TAG_SCREEN, value: .init(coordinate: coordinate))
    try check(ghostty_terminal_grid_ref(terminal, point, &ref))
    return true
  }

  /// Never reinterpret a malformed explicit destination as ordinary visible text.
  func hyperlink(limit: Int) throws -> String? {
    var ref = ref
    var count = 0
    let result = ghostty_grid_ref_hyperlink_uri(&ref, nil, 0, &count)
    if result == GHOSTTY_SUCCESS && count == 0 { return nil }
    guard result == GHOSTTY_OUT_OF_SPACE, count <= limit else { return "" }
    var bytes = [UInt8](repeating: 0, count: count)
    try check(ghostty_grid_ref_hyperlink_uri(&ref, &bytes, bytes.count, &count))
    return String(validating: bytes, as: UTF8.self) ?? ""
  }

  func text(allowSpace: Bool) throws -> String? {
    var ref = ref
    return try withUnsafeTemporaryAllocation(of: UInt32.self, capacity: 64) { values in
      var count = 0
      try check(ghostty_grid_ref_graphemes(&ref, values.baseAddress, values.count, &count))
      guard count > 0 else { return nil }
      let text = String(decoding: values.prefix(count), as: UTF32.self)
      return !allowSpace && text.first?.isWhitespace == true ? nil : text
    }
  }
}
