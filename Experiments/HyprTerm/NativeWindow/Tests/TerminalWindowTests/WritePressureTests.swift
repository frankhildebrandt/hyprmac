import Foundation
import Synchronization
import TerminalWindow
import Testing

private let burst = TerminalInput(String(repeating: "0123456789abcdef", count: 2048))

extension SessionTests {
  @Test func aTemporarilyFullPTYReceivesEveryByteOnceInOrder() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("f", control: true))
    try session.send(burst)
    try session.send(TerminalInput("!"))
    #expect(!session.canCloseWithoutConfirmation)
    let grid = try #require(Grid(width: 720, height: 480, scale: 1, cellWidth: 10, cellHeight: 20))
    try session.resize(grid)
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mcomplete\u{1B}[0m".utf8))
    try session.send(TerminalInput("d", control: true))
    #expect(try session.waitForExit() == 0)
  }

  @Test func aWindowContinuesWritingWhenTheChildStartsReadingAgain() throws {
    let ready = DispatchSemaphore(value: 0)
    let complete = DispatchSemaphore(value: 0)
    let stopped = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        if frame.grid.width == 640 {
          ready.signal()
        } else {
          let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
          try frame.draw(into: image)
          if readPixels(image).contains(0xFF75_D1B4) { complete.signal() }
        }
      },
      event: { if $0 == .stopped { stopped.signal() } })
    defer {
      window.close()
      #expect(stopped.wait(timeout: .now() + 3) == .success)
    }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("f", control: true))
    window.send(burst)
    window.send(TerminalInput("!"))
    window.resize(width: 720, height: 480, scale: 1)
    #expect(complete.wait(timeout: .now() + 2) == .success)
  }

  @Test func aFullQueueReportsOverflowAndStillAllowsClosure() throws {
    let events = Mutex<[WindowSession.Event]>([])
    let ready = DispatchSemaphore(value: 0)
    let change = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in ready.signal() },
      event: { event in
        events.withLock { $0.append(event) }
        change.signal()
      })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("f", control: true))
    for _ in 0..<4 { window.send(burst) }
    try #require(change.wait(timeout: .now() + 2) == .success)
    window.close()
    try #require(change.wait(timeout: .now() + 2) == .success)
    #expect(events.withLock { $0 } == [.inputOverflow, .stopped])
  }
}
