import AppKit
import TerminalWindow
import Testing

extension SessionTests {
  /// The raw fixture exits with the byte after Ctrl+X, so both events must arrive in order.
  @Test(.timeLimit(.minutes(1))) @MainActor
  func aControlChordReachesTheForegroundProcessThroughTheDetachedView() async throws {
    let (ready, draw) = AsyncStream<Void>.makeStream()
    let (events, report) = AsyncStream<WindowSession.Event>.makeStream()
    let session = WindowSession(
      program: .fixture(fixture), display: { _ in draw.yield(()) },
      event: {
        report.yield($0)
        draw.finish()
      })
    defer { session.close() }
    let view = TerminalInputView(frame: .zero)
    let pasteboard = NSPasteboard.withUniqueName()
    defer { pasteboard.releaseGlobally() }
    view.editor = TerminalEditor(session: session, pasteboard: pasteboard) { _ in
      Issue.record("Unexpected paste")
    }
    #expect(view.window == nil)
    session.resize(width: 640, height: 360, scale: 1)
    var frames = ready.makeAsyncIterator()
    try #require(await frames.next() != nil)
    for (text, base, code) in [("\u{18}", "x", 7), ("\u{05}", "e", 14)] {
      let event = try #require(
        NSEvent.keyEvent(
          with: .keyDown, location: .zero, modifierFlags: .control, timestamp: 0, windowNumber: 0,
          context: nil, characters: text, charactersIgnoringModifiers: base, isARepeat: false,
          keyCode: UInt16(code)))
      view.keyDown(with: event)
    }
    var changes = events.makeAsyncIterator()
    try #require(await changes.next() == .stopped)
    #expect(await session.waitStatus == 5 << 8)
  }
}
