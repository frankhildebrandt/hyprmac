import Foundation
import Synchronization
import TerminalWindow
import Testing

extension SessionTests {
  @Test func showingAWindowDrawsOnlyTheLatestHiddenSize() throws {
    let widths = Mutex<[Int]>([])
    let ready = DispatchSemaphore(value: 0)
    let shown = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        if frame.grid.width == 640 {
          ready.signal()
          return
        }
        widths.withLock { $0.append(frame.grid.width) }
        if frame.grid.width == 800 { shown.signal() }
      },
      event: { _ in })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.setVisible(false)
    window.resize(width: 720, height: 480, scale: 1)
    window.resize(width: 800, height: 500, scale: 1)
    window.setVisible(true)
    try #require(shown.wait(timeout: .now() + 3) == .success)
    #expect(widths.withLock { $0 } == [800])
  }

  @Test func aHiddenSessionStillAnswersTerminalQueriesWithoutDrawing() throws {
    let ready = DispatchSemaphore(value: 0)
    let hiddenDraws = Mutex<Int>(0)
    let stopped = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        if frame.grid.width == 640 {
          ready.signal()
        } else {
          hiddenDraws.withLock { $0 += 1 }
        }
      },
      event: { if $0 == .stopped { stopped.signal() } })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.setVisible(false)
    window.resize(width: 720, height: 480, scale: 1)
    window.send(TerminalInput("g", control: true))
    try #require(stopped.wait(timeout: .now() + 3) == .success)
    #expect(hiddenDraws.withLock { $0 } == 0)
  }

  @Test func theLastOutputBeforeEOFStillReachesTheSurface() throws {
    let counts = Mutex<[Int]>([])
    let ready = DispatchSemaphore(value: 0)
    let ended = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        let ink = readPixels(image).count { $0 != 0xFF16_181D }
        counts.withLock { $0.append(ink) }
        ready.signal()
      },
      event: { if $0 == .stopped { ended.signal() } })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("p", control: true))
    try #require(ended.wait(timeout: .now() + 3) == .success)
    let frames = counts.withLock { $0 }
    let first = try #require(frames.first)
    let last = try #require(frames.last)
    #expect(last > first)
  }
}
