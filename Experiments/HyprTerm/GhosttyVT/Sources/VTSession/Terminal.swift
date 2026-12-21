import Foundation
import Native

private struct VTError: Error {
  let code: GhosttyResult
}

func check(_ result: GhosttyResult) throws {
  guard result == GHOSTTY_SUCCESS else { throw VTError(code: result) }
}

public final class Terminal {
  private let handle: GhosttyTerminal
  var gesture: GhosttySelectionGesture?
  var mouseEncoder: GhosttyMouseEncoder?
  private var replies = Data()

  /// Only the PTY owner registers effects. Restored clients remain passive.
  public func enableReplies() throws {
    let append: GhosttyTerminalWritePtyFn = { _, context, data, count in
      guard let context, let data else { return }
      let terminal = Unmanaged<Terminal>.fromOpaque(context).takeUnretainedValue()
      terminal.replies.append(data, count: count)
    }
    let context = Unmanaged.passUnretained(self).toOpaque()
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_USERDATA, context))
    try check(
      ghostty_terminal_set(
        handle, GHOSTTY_TERMINAL_OPT_WRITE_PTY,
        unsafeBitCast(append, to: UnsafeRawPointer.self)))
  }

  /// Drain replies into the PTY owner's ordered write queue.
  public func takeReplies() -> Data {
    defer { replies = Data() }
    return replies
  }

  public init() throws {
    var terminal: GhosttyTerminal?
    try check(ghostty_terminal_new(nil, &terminal, 120, 40))
    handle = terminal!
    var limit = 65536
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_CONTINUATION_MAX_BYTES, &limit))
    var rows = 128
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_SCROLLBACK_MAX_LINES, &rows))
  }

  public init(snapshot: Data) throws {
    handle = try snapshot.withUnsafeBytes { bytes in
      var decoder: GhosttySnapshotDecoder?
      try check(
        ghostty_snapshot_decoder_new_buf(
          nil, &decoder, bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count))
      defer { ghostty_snapshot_decoder_free(decoder) }
      var terminal: GhosttyTerminal?
      try check(ghostty_snapshot_decoder_decode(decoder, &terminal))
      return terminal!
    }
  }

  deinit {
    ghostty_mouse_encoder_free(mouseEncoder)
    ghostty_selection_gesture_free(gesture, handle)
    ghostty_terminal_free(handle)
  }

  /// Borrow the native terminal for a synchronous operation in the linked Ghostty build.
  public func withHandle<T>(_ body: (GhosttyTerminal) throws -> T) rethrows -> T {
    try body(handle)
  }

  public func write(_ data: Data) {
    data.withUnsafeBytes { bytes in
      ghostty_terminal_vt_write(handle, bytes.bindMemory(to: UInt8.self).baseAddress, bytes.count)
    }
  }

  public func snapshot() throws -> Data {
    var buffer: UnsafeMutablePointer<UInt8>?
    var count = 0
    try check(ghostty_snapshot_encode_alloc(handle, nil, &buffer, &count))
    defer { ghostty_free(nil, buffer, count) }
    return Data(bytes: buffer!, count: count)
  }

  public func text() throws -> String { try formatted(selection: nil) }

  func formatted(selection: GhosttySelection?) throws -> String {
    var formatter: GhosttyFormatter?
    try check(ghostty_formatter_terminal_new(nil, &formatter, handle))
    defer { ghostty_formatter_free(formatter) }
    if var selection {
      var unwrap = true
      try check(ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_SELECTION, &selection))
      try check(ghostty_formatter_set(formatter, GHOSTTY_FORMATTER_OPT_UNWRAP, &unwrap))
    }
    var buffer: UnsafeMutablePointer<UInt8>?
    var count = 0
    try check(ghostty_formatter_format_alloc(formatter, nil, &buffer, &count))
    defer { ghostty_free(nil, buffer, count) }
    return String(decoding: UnsafeBufferPointer(start: buffer, count: count), as: UTF8.self)
  }
}

extension Terminal {
  public func setColors(foreground: UInt32, background: UInt32, cursor: UInt32? = nil) throws {
    func rgb(_ value: UInt32) -> GhosttyColorRgb {
      GhosttyColorRgb(
        r: UInt8(truncatingIfNeeded: value >> 16), g: UInt8(truncatingIfNeeded: value >> 8),
        b: UInt8(truncatingIfNeeded: value))
    }
    var fg = rgb(foreground)
    var bg = rgb(background)
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_COLOR_FOREGROUND, &fg))
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_COLOR_BACKGROUND, &bg))
    if let cursor {
      var color = rgb(cursor)
      try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_COLOR_CURSOR, &color))
    } else {
      try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_COLOR_CURSOR, nil))
    }
  }

  public func resize(
    columns: UInt16 = 80, rows: UInt16 = 24, cellWidth: UInt32 = 0, cellHeight: UInt32 = 0
  ) throws {
    try check(ghostty_terminal_resize(handle, columns, rows, cellWidth, cellHeight))
  }

  public struct State {
    public fileprivate(set) var columns: UInt16 = 0
    public fileprivate(set) var rows: UInt16 = 0
    public fileprivate(set) var x: UInt16 = 0
    public fileprivate(set) var y: UInt16 = 0
    public fileprivate(set) var visible = false
    public fileprivate(set) var alternate = false
    public fileprivate(set) var applicationCursor = false
    public fileprivate(set) var paste = false
    public fileprivate(set) var bold = false
  }

  public func state() throws -> State {
    var state = State()
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_COLS, &state.columns))
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_ROWS, &state.rows))
    var screen = GHOSTTY_TERMINAL_SCREEN_PRIMARY
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_CURSOR_X, &state.x))
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_CURSOR_Y, &state.y))
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_CURSOR_VISIBLE, &state.visible))
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_ACTIVE_SCREEN, &screen))
    state.alternate = screen == GHOSTTY_TERMINAL_SCREEN_ALTERNATE
    state.applicationCursor = try mode(1)
    state.paste = try mode(2004)
    var style = GhosttyStyle()
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_CURSOR_SGR_STYLE, &style))
    state.bold = style.flags & bold_flag != 0
    return state
  }

  public var alternateScroll: Bool {
    get throws { try mode(1007) }
  }

  public var synchronizedOutput: Bool {
    get throws { try mode(2026) }
  }

  /// Release a stalled update without injecting bytes into a partial escape sequence.
  public func endSynchronizedOutput() throws {
    var config = GhosttyTerminalModeConfig(mode: ghostty_mode_new(2026, false), value: false)
    try check(ghostty_terminal_set(handle, GHOSTTY_TERMINAL_OPT_MODE, &config))
  }

  private func mode(_ number: UInt16) throws -> Bool {
    var mode = GhosttyTerminalModeConfig(mode: ghostty_mode_new(number, false), value: false)
    try check(ghostty_terminal_get(handle, GHOSTTY_TERMINAL_DATA_MODE, &mode))
    return mode.value
  }
}
