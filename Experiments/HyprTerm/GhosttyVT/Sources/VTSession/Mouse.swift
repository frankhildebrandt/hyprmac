import Foundation
import Native

extension Terminal {
  public enum MouseButton: Sendable {
    case left, middle, right, wheelUp, wheelDown

    fileprivate var native: GhosttyMouseButton {
      switch self {
      case .left: GHOSTTY_MOUSE_BUTTON_LEFT
      case .middle: GHOSTTY_MOUSE_BUTTON_MIDDLE
      case .right: GHOSTTY_MOUSE_BUTTON_RIGHT
      case .wheelUp: GHOSTTY_MOUSE_BUTTON_FOUR
      case .wheelDown: GHOSTTY_MOUSE_BUTTON_FIVE
      }
    }
  }

  public var mouseTracking: Bool {
    get throws {
      var tracking = false
      try withHandle {
        try check(ghostty_terminal_get($0, GHOSTTY_TERMINAL_DATA_MOUSE_TRACKING, &tracking))
      }
      return tracking
    }
  }

  /// A nil report leaves the event to the local view. Ghostty decides which bytes to send.
  public func mouseReport(
    _ action: SelectionEvent, button: MouseButton, x: Double, y: Double,
    cellWidth: Int, cellHeight: Int, control: Bool = false, option: Bool = false
  ) throws -> Data? {
    try withHandle { terminal in
      guard try mouseTracking else { return nil }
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
      if mouseEncoder == nil {
        try check(ghostty_mouse_encoder_new(nil, &mouseEncoder))
        var trackCell = true
        try check(
          ghostty_mouse_encoder_set(
            mouseEncoder, GHOSTTY_MOUSE_ENCODER_OPT_TRACK_LAST_CELL, &trackCell))
      }
      let encoder = mouseEncoder
      try check(ghostty_mouse_encoder_set_from_terminal(encoder, terminal))
      try check(ghostty_mouse_encoder_set(encoder, GHOSTTY_MOUSE_ENCODER_OPT_SIZE, &size))

      var event: GhosttyMouseEvent?
      try check(ghostty_mouse_event_new(nil, &event))
      defer { ghostty_mouse_event_free(event) }
      let kind =
        switch action {
        case .press: GHOSTTY_MOUSE_ACTION_PRESS
        case .drag: GHOSTTY_MOUSE_ACTION_MOTION
        case .release: GHOSTTY_MOUSE_ACTION_RELEASE
        }
      var dragging = kind == GHOSTTY_MOUSE_ACTION_MOTION
      try check(
        ghostty_mouse_encoder_set(encoder, GHOSTTY_MOUSE_ENCODER_OPT_ANY_BUTTON_PRESSED, &dragging))
      try check(ghostty_mouse_event_set_action(event, kind))
      try check(ghostty_mouse_event_set_button(event, button.native))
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
