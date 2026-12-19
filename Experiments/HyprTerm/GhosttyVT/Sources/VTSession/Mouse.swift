import Foundation
import Native

extension Terminal {
  /// Return nil for local scrolling. Use Ghostty's negotiated mouse format for terminal programs.
  public func wheelPress(
    up: Bool, x: Double, y: Double, cellWidth: Int, cellHeight: Int,
    control: Bool, option: Bool
  ) throws -> Data? {
    try withHandle { terminal in
      var tracking = false
      try check(ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING, &tracking))
      guard tracking else { return nil }
      guard x.isFinite, y.isFinite, (1...65535).contains(cellWidth),
        (1...65535).contains(cellHeight)
      else { return Data() }
      let grid = try state()
      let width = Int(grid.columns) * cellWidth
      let height = Int(grid.rows) * cellHeight
      var size = GhosttyMouseEncoderSize()
      size.size = MemoryLayout<GhosttyMouseEncoderSize>.size
      size.screen_width = UInt32(width)
      size.screen_height = UInt32(height)
      size.cell_width = UInt32(cellWidth)
      size.cell_height = UInt32(cellHeight)
      var encoder: GhosttyMouseEncoder?
      try check(ghostty_mouse_encoder_new(nil, &encoder))
      defer { ghostty_mouse_encoder_free(encoder) }
      try check(ghostty_mouse_encoder_set_from_terminal(encoder, terminal))
      try check(ghostty_mouse_encoder_set(encoder, GHOSTTY_MOUSE_ENCODER_OPT_SIZE, &size))

      var event: GhosttyMouseEvent?
      try check(ghostty_mouse_event_new(nil, &event))
      defer { ghostty_mouse_event_free(event) }
      try check(ghostty_mouse_event_set_action(event, GHOSTTY_MOUSE_ACTION_PRESS))
      try check(
        ghostty_mouse_event_set_button(
          event, up ? GHOSTTY_MOUSE_BUTTON_FOUR : GHOSTTY_MOUSE_BUTTON_FIVE))
      let position = GhosttyMousePosition(
        x: Float(min(max(x, 0), Double(width - 1))),
        y: Float(min(max(y, 0), Double(height - 1))))
      try check(ghostty_mouse_event_set_position(event, position))
      let mods = (control ? GHOSTTY_MODS_CTRL : 0) | (option ? GHOSTTY_MODS_ALT : 0)
      try check(ghostty_mouse_event_set_mods(event, GhosttyMods(mods)))
      return try withUnsafeTemporaryAllocation(of: UInt8.self, capacity: 128) { buffer in
        var count = 0
        try check(
          ghostty_mouse_encoder_encode(encoder, event, buffer.baseAddress, buffer.count, &count))
        return Data(buffer.prefix(count))
      }
    }
  }
}
