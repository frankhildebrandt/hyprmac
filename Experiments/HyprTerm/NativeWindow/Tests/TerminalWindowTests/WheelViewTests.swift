import AppKit
import Metal
import TerminalWindow
import Testing

extension SessionTests {
  @Test(.timeLimit(.minutes(1)), arguments: [false, true]) @MainActor
  func theDetachedAppKitViewScrollsTheRenderedHistoryAndTypingResumesLiveOutput(shiftBypass: Bool)
    async throws
  {
    let (frames, report) = AsyncStream<(Grid, Bool, Bool)>.makeStream()
    var images = frames.makeAsyncIterator()
    let session = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        let pixels = readPixels(image)
        report.yield((frame.grid, pixels.contains(0xFF18_5080), pixels.contains(0xFF75_D1B4)))
      },
      event: { _ in report.finish() })
    defer { session.close() }
    let view = TerminalInputView(frame: NSRect(x: 0, y: 0, width: 590, height: 300))
    let editor = TerminalEditor(session: session) { _ in Issue.record("Unexpected paste") }
    view.editor = editor
    #expect(view.window == nil)
    session.resize(width: 590, height: 300, scale: 1)
    let (grid, _, _) = try #require(await images.next())
    editor.send(TerminalInput("y", control: true))
    let rows = (1...Int(grid.rows)).map { "\r\nline-\($0)" }.joined()
    let mode = shiftBypass ? "\u{1B}[?1000h" : ""
    let content = "\r\u{1B}[2K\u{1B}[48;2;24;80;128m MARK\u{1B}[0m" + rows
    editor.send(TerminalInput(mode + content + "\u{1B}[48;2;117;209;180m \u{1B}[0m"))
    while true {
      let (_, history, live) = try #require(await images.next())
      if live {
        try #require(!history)
        break
      }
    }
    let scroll = try #require(
      CGEvent(
        scrollWheelEvent2Source: nil, units: .line, wheelCount: 1,
        wheel1: 1, wheel2: 0, wheel3: 0))
    if shiftBypass { scroll.flags = [.maskShift] }
    let event = try #require(NSEvent(cgEvent: scroll))
    view.scrollWheel(with: event)
    editor.select(
      .press(clicks: 2), x: Double(grid.left + grid.cellWidth * 2), y: Double(grid.top + 1))
    let (_, history, _) = try #require(await images.next())
    try #require(history)
    #expect(await session.selectedText == "MARK")
    editor.send(TerminalInput("."))
    var sawLive = false
    for _ in 0..<3 {
      guard let (_, inHistory, _) = await images.next() else { break }
      if !inHistory {
        sawLive = true
        break
      }
    }
    #expect(sawLive)
    #expect(await session.selectedText == nil)
  }
}
