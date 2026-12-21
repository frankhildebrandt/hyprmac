import Native

extension Terminal {
  /// Ghostty reclaims whole pages as soon as either of these targets is reached.
  public func limitScrollback(lines: Int, bytes: Int) throws {
    var lines = max(0, lines)
    var bytes = max(0, bytes)
    try withHandle { terminal in
      try check(ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_BYTES, &bytes))
      try check(ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, &lines))
    }
  }

  /// Negative deltas move into history. Let Ghostty clamp both ends of the viewport.
  @discardableResult public func scrollViewport(by rows: Int) throws -> Bool {
    guard rows != 0 else { return false }
    return try scroll(
      .init(
        tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_DELTA, value: .init(delta: rows)))
  }

  public func scrollToTop() throws -> Bool {
    try scroll(.init(tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_TOP, value: .init()))
  }

  private func scroll(_ action: GhosttyTerminalScrollViewport) throws -> Bool {
    let old = try offset()
    try withHandle { try check(ghostty_terminal_scroll_viewport($0, action)) }
    return try offset() != old
  }

  public var followsOutput: Bool {
    get throws {
      var active = false
      try withHandle {
        try check(ghostty_terminal_get($0, GHOSTTY_TERMINAL_DATA_VIEWPORT_ACTIVE, &active))
      }
      return active
    }
  }

  /// Restore live output without a redraw when the viewport already follows the cursor.
  @discardableResult public func followOutput() throws -> Bool {
    guard try !followsOutput else { return false }
    return try withHandle { terminal in
      let action = GhosttyTerminalScrollViewport(
        tag: GHOSTTY_TERMINAL_SCROLL_VIEWPORT_BOTTOM, value: .init())
      try check(ghostty_terminal_scroll_viewport(terminal, action))
      return true
    }
  }

  private func offset() throws -> UInt64 {
    var bar = GhosttyTerminalScrollbar()
    try withHandle { try check(ghostty_terminal_get($0, GHOSTTY_TERMINAL_DATA_SCROLLBAR, &bar)) }
    return bar.offset
  }
}
