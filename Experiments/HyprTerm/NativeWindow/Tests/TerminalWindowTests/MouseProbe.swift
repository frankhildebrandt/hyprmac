import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  typealias Mouse =
    @MainActor (NSEvent.EventType, Int, Int, NSEvent.ModifierFlags) throws -> NSEvent

  @MainActor func mouseProbe(
    expecting bytes: String, selection: String? = nil, openedLink: String? = nil,
    perform: @MainActor (TerminalInputView, Mouse) async throws -> Void
  ) async throws {
    let (frames, draw) = AsyncStream<Grid>.makeStream()
    let (events, report) = AsyncStream<WindowSession.Event>.makeStream()
    let session = WindowSession(
      program: .fixture(fixture), display: { draw.yield($0.grid) },
      event: {
        report.yield($0)
        draw.finish()
      })
    defer { session.close() }
    let view = TerminalInputView(frame: NSRect(x: 0, y: 0, width: 800, height: 360))
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    var destinations: [String] = []
    let editor = TerminalEditor(
      session: session, pasteboard: pasteboard, openLink: { destinations.append($0.address) },
      warning: { _ in Issue.record("Unexpected paste") })
    view.editor = editor
    try #require(view.window == nil)
    let pixels = view.convertToBacking(view.bounds)
    let scale = pixels.width / view.bounds.width
    session.resize(width: Int(pixels.width), height: Int(pixels.height), scale: scale)
    var images = frames.makeAsyncIterator()
    let grid = try #require(await images.next())
    func mouse(_ type: NSEvent.EventType, _ col: Int, _ row: Int, _ flags: NSEvent.ModifierFlags)
      throws -> NSEvent
    {
      let x = grid.left + (col - 1) * grid.cellWidth + 1
      let y = grid.top + (row - 1) * grid.cellHeight + 1
      let point = CGPoint(x: Double(x) / scale, y: view.bounds.height - Double(y) / scale)
      let event = try #require(
        NSEvent.mouseEvent(
          with: type, location: point, modifierFlags: flags, timestamp: 0, windowNumber: 0,
          context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
      // AppKit's factory assigns button zero even to synthetic right and middle clicks.
      let button: Int64
      switch type {
      case .rightMouseDown, .rightMouseDragged, .rightMouseUp: button = 1
      case .otherMouseDown, .otherMouseDragged, .otherMouseUp: button = 2
      default: return event
      }
      let cg = try #require(event.cgEvent)
      cg.setIntegerValueField(.mouseEventButtonNumber, value: button)
      return try #require(NSEvent(cgEvent: cg))
    }

    editor.send(TerminalInput("\u{1}" + bytes + "!"))
    let link = try mouse(.mouseMoved, 2, 1, .command)
    repeat {
      try #require(await images.next() != nil)
    } while await view.linkHint(for: link)?.address != "https://example.net/docs"
    try await perform(view, mouse)
    await editor.copy().value
    #expect(destinations == openedLink.map { [$0] } ?? [])
    #expect(await session.selectedText == selection)
    if let selection {
      #expect(pasteboard.string(forType: .string) == selection)
    }
    editor.send(TerminalInput("!"))
    var changes = events.makeAsyncIterator()
    try #require(await changes.next() == .stopped)
    let status = await session.waitStatus
    #expect(status == 0)
  }
}
