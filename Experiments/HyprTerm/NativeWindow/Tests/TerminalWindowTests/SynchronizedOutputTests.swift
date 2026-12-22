import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  enum Update: CaseIterable { case normal, resize, reveal, missingEnd }

  @Test(.timeLimit(.minutes(1)), arguments: Update.allCases)
  func aSynchronizedClearStaysOffscreenUntilTheReplacementArrives(during: Update) async throws {
    let (frames, report) = AsyncStream<(width: Int, replacement: Bool)>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        report.yield((frame.grid.width, readPixels(image).contains(0xFF75_D1B4)))
      }, event: { _ in report.finish() })
    defer { window.close() }
    var images = frames.makeAsyncIterator()
    window.resize(width: 640, height: 360, scale: 1)
    try #require(await images.next()?.replacement == false)
    window.send(TerminalInput("b", control: true))
    let deadline = ContinuousClock.now + .seconds(2)
    while await window.foregroundProgram != "cat" {
      try #require(ContinuousClock.now < deadline)
      try await Task.sleep(for: .milliseconds(1))
    }
    switch during {
    case .normal, .missingEnd: break
    case .resize:
      window.resize(width: 720, height: 360, scale: 1)
      window.resize(width: 800, height: 360, scale: 1)
    case .reveal:
      window.setVisible(false)
      window.setVisible(true)
    }
    let end = during == .missingEnd ? "" : "\u{1B}[?2026l"
    window.send(TerminalInput("\u{1B}[48;2;117;209;180m   " + end))
    let next = try #require(await images.next())
    #expect(ContinuousClock.now < deadline)
    #expect(next.replacement)
    #expect(next.width == (during == .resize ? 800 : 640))
  }
}
