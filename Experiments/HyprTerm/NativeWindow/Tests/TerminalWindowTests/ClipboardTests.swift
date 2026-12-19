import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  @Test(
    .enabled(
      if: FileManager.default.isExecutableFile(atPath: "/opt/homebrew/opt/luajit/bin/luajit")),
    .timeLimit(.minutes(1))) @MainActor
  func copyingOnlyASelectionAndImmediatelyPastingRespectsEventOrder() async throws {
    let app = NSApplication.shared
    try #require(app.windows.isEmpty)
    defer { #expect(app.windows.isEmpty) }
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    board.setString("untouched", forType: .string)
    let (frames, report) = AsyncStream<(Grid, Bool)>.makeStream()
    var images = frames.makeAsyncIterator()
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let texture = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: texture)
        report.yield((frame.grid, readPixels(texture).contains(0xFF75_D1B4)))
      },
      event: { _ in report.finish() })
    defer { window.close() }
    let view = TerminalInputView(frame: NSRect(x: 0, y: 0, width: 640, height: 360))
    let pixels = view.convertToBacking(view.bounds)
    let scale = pixels.width / view.bounds.width
    window.resize(width: Int(pixels.width), height: Int(pixels.height), scale: scale)
    let (grid, _) = try #require(await images.next())
    let editor = TerminalEditor(session: window, pasteboard: board) { _ in
      Issue.record("Unexpected paste warning")
    }
    view.editor = editor
    #expect(view.acceptsFirstResponder)
    #expect(view.window == nil)
    await editor.copy().value
    #expect(board.string(forType: .string) == "untouched")
    let x = Double(grid.left + 1)
    let y = Double(grid.top + 1)
    func mouse(_ type: NSEvent.EventType, _ px: Double) throws -> NSEvent {
      try #require(
        NSEvent.mouseEvent(
          with: type, location: NSPoint(x: px / scale, y: 360 - y / scale), modifierFlags: [],
          timestamp: 0,
          windowNumber: 0, context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
    }
    let end = x + Double(grid.cellWidth * 3 - 2)
    view.mouseDown(with: try mouse(.leftMouseDown, x))
    view.mouseDragged(with: try mouse(.leftMouseDragged, end))
    view.mouseUp(with: try mouse(.leftMouseUp, end))
    try pressCopyThenPaste(in: view)
    editor.send(TerminalInput("\r"))
    while true {
      let (_, echo) = try #require(await images.next())
      if echo { break }
    }
    #expect(board.string(forType: .string) == "pid")
    #expect(await window.selectedText == nil)
    board.clearContents()
    editor.select(.press(clicks: 2), x: x, y: y + Double(grid.cellHeight))
    await editor.copy().value
    #expect(board.string(forType: .string) == "pid")
  }

  /// Resolve the nil menu target explicitly because the detached view has no key window.
  @MainActor private func pressCopyThenPaste(in view: TerminalInputView) throws {
    let template = URL(filePath: #filePath).deletingLastPathComponent()
      .appending(path: "../../../../../Examples/terminal.lua").standardizedFileURL
    let menu = terminalMenu(WindowSettings(config: template))
    let edit = try #require(menu.item(withTitle: "Edit")?.submenu)
    for item in edit.items { item.target = view }
    for (key, code) in [("c", UInt16(8)), ("v", UInt16(9))] {
      let press = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: .command, timestamp: 0,
          windowNumber: 0, context: nil, characters: key, charactersIgnoringModifiers: key,
          isARepeat: false, keyCode: code))
      try #require(edit.performKeyEquivalent(with: press))
    }
  }

  @Test(.timeLimit(.minutes(1))) @MainActor
  func aPasteConfirmationAppliesOnlyToTheTextThatTriggeredIt() async throws {
    let board = NSPasteboard.withUniqueName()
    defer { board.releaseGlobally() }
    let (frames, report) = AsyncStream<Grid>.makeStream()
    var images = frames.makeAsyncIterator()
    let window = WindowSession(
      program: .fixture(fixture), display: { report.yield($0.grid) },
      event: { _ in report.finish() })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    let grid = try #require(await images.next())
    let (warnings, ask) = AsyncStream<TerminalEditor.Warning>.makeStream()
    var prompts = warnings.makeAsyncIterator()
    let editor = TerminalEditor(session: window, pasteboard: board) { ask.yield($0) }
    board.setString("original\n", forType: .string)
    editor.paste()
    guard case .confirm(let text) = await prompts.next() else {
      Issue.record("Expected a confirmation before Return")
      return
    }
    board.clearContents()
    board.setString("later", forType: .string)
    editor.confirmPaste(text)
    _ = try #require(await images.next())
    editor.select(
      .press(clicks: 2), x: Double(grid.left + 1), y: Double(grid.top + grid.cellHeight + 1))
    await editor.copy().value
    #expect(board.string(forType: .string) == "original")
  }
}
