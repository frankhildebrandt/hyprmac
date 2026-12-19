import Native

extension Terminal {
  public enum SelectionEvent: Sendable {
    case press(clicks: Int)
    case drag, release

    fileprivate var type: GhosttySelectionGestureEventType {
      switch self {
      case .press: GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_PRESS
      case .drag: GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_DRAG
      case .release: GHOSTTY_SELECTION_GESTURE_EVENT_TYPE_RELEASE
      }
    }
  }

  /// The borrowed range is valid only until the next terminal mutation.
  private func selection(in terminal: GhosttyTerminal) throws -> GhosttySelection? {
    var selection = GhosttySelection()
    let result = ghostty_terminal_get(terminal, GHOSTTY_TERMINAL_DATA_SELECTION, &selection)
    if result == GHOSTTY_NO_VALUE { return nil }
    try check(result)
    return selection
  }

  public func selectedText() throws -> String? {
    try withHandle { terminal in
      guard let selection = try selection(in: terminal) else { return nil }
      return try formatted(selection: selection)
    }
  }

  @discardableResult public func clearSelection() throws -> Bool {
    guard let gesture else { return false }
    return try withHandle { terminal in
      ghostty_selection_gesture_reset(gesture, terminal)
      guard try selection(in: terminal) != nil else { return false }
      try check(ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nil))
      return true
    }
  }

  /// Coordinates are backing pixels from the top left of the first cell.
  public func select(
    _ action: SelectionEvent, x: Double, y: Double, cellWidth: Int, cellHeight: Int
  ) throws {
    guard x.isFinite, y.isFinite, (1...65535).contains(cellWidth),
      (1...65535).contains(cellHeight)
    else { return }
    let grid = try state()
    let width = Int(grid.columns) * cellWidth
    let height = Int(grid.rows) * cellHeight
    let px = min(max(x, 0), Double(width - 1))
    let py = min(max(y, 0), Double(height - 1))
    let coordinate = GhosttyPointCoordinate(
      x: UInt16(Int(px) / cellWidth), y: UInt32(Int(py) / cellHeight))
    let point = GhosttyPoint(tag: GHOSTTY_POINT_TAG_VIEWPORT, value: .init(coordinate: coordinate))
    if gesture == nil { try check(ghostty_selection_gesture_new(nil, &gesture)) }
    var event: GhosttySelectionGestureEvent?
    try check(ghostty_selection_gesture_event_new(nil, &event, action.type))
    defer { ghostty_selection_gesture_event_free(event) }
    try withHandle { terminal in
      var ref = GhosttyGridRef()
      try check(ghostty_terminal_grid_ref(terminal, point, &ref))
      try check(
        ghostty_selection_gesture_event_set(event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_REF, &ref))
      if case .release = action {
        let result = ghostty_selection_gesture_event(gesture, terminal, event, nil)
        if result != GHOSTTY_NO_VALUE { try check(result) }
        return
      }
      var position = GhosttySurfacePosition(x: px, y: py)
      try check(
        ghostty_selection_gesture_event_set(
          event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_POSITION, &position))
      if case .press(let clicks) = action, clicks > 1 {
        let word = GHOSTTY_SELECTION_GESTURE_BEHAVIOR_WORD
        let line = GHOSTTY_SELECTION_GESTURE_BEHAVIOR_LINE
        var behaviors = GhosttySelectionGestureBehaviors(
          single_click: clicks == 2 ? word : line, double_click: word, triple_click: line)
        try check(
          ghostty_selection_gesture_event_set(
            event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_BEHAVIORS, &behaviors))
      } else if case .drag = action {
        var geometry = GhosttySelectionGestureGeometry(
          columns: UInt32(grid.columns), cell_width: UInt32(cellWidth),
          padding_left: 0, screen_height: UInt32(height))
        try check(
          ghostty_selection_gesture_event_set(
            event, GHOSTTY_SELECTION_GESTURE_EVENT_OPT_GEOMETRY, &geometry))
      }
      var selection = GhosttySelection()
      let result = ghostty_selection_gesture_event(gesture, terminal, event, &selection)
      if result == GHOSTTY_NO_VALUE {
        try check(ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_SELECTION, nil))
      } else {
        try check(result)
        try check(ghostty_terminal_set(terminal, GHOSTTY_TERMINAL_OPT_SELECTION, &selection))
      }
    }
  }
}
