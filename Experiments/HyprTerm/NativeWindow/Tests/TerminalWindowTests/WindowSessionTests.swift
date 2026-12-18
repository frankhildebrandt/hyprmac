import Foundation
import Metal
import Synchronization
import TerminalWindow
import Testing

extension SessionTests {
  @Test func aCleanChildExitStopsTheReaderAndFinishesTheWindowSession() throws {
    let ready = DispatchSemaphore(value: 0)
    let stopped = DispatchSemaphore(value: 0)
    let failed = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in ready.signal() },
      event: { if $0 == .stopped { stopped.signal() } else { failed.signal() } })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("d", control: true))
    #expect(stopped.wait(timeout: .now() + 3) == .success)
    #expect(failed.wait(timeout: .now()) == .timedOut)
  }

  @Test func displayFailureIsReportedOnceAndWaitsForExplicitClosure() throws {
    let events = Mutex<[WindowSession.Event]>([])
    let failed = DispatchSemaphore(value: 0)
    let stopped = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in throw POSIXError(.EIO) },
      event: { event in
        events.withLock { $0.append(event) }
        if event == .failed { failed.signal() } else { stopped.signal() }
      })
    window.resize(width: 640, height: 360, scale: 1)
    try #require(failed.wait(timeout: .now() + 5) == .success)
    window.resize(width: 800, height: 480, scale: 1)
    window.close()
    try #require(stopped.wait(timeout: .now() + 2) == .success)
    #expect(events.withLock { $0 } == [.failed, .stopped])
  }

  @Test func eventDrivenOutputReachesTheSurfaceWithoutPollingTheView() throws {
    let ready = DispatchSemaphore(value: 0)
    let echoed = DispatchSemaphore(value: 0)
    let stopped = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        let pixels = readPixels(image)
        if pixels.contains(0xFF75_D1B4) { echoed.signal() }
        if pixels.filter({ $0 != 0xFF16_181D }).count > 300 { ready.signal() }
      },
      event: { if $0 == .stopped { stopped.signal() } })
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("ä界"))
    window.send(TerminalInput("\r"))
    #expect(echoed.wait(timeout: .now() + 3) == .success)
    window.close()
    #expect(stopped.wait(timeout: .now() + 3) == .success)
  }

  @Test func movingBetweenScalesDrawsTheLivePTYAtTheNewPixelSize() throws {
    let ready = DispatchSemaphore(value: 0)
    let echoed = DispatchSemaphore(value: 0)
    let resized = DispatchSemaphore(value: 0)
    let stopped = DispatchSemaphore(value: 0)
    let window = WindowSession(
      program: .fixture(fixture),
      display: { frame in
        let image = try testTexture(width: frame.grid.width, height: frame.grid.height)
        try frame.draw(into: image)
        let pixels = readPixels(image)
        if pixels.contains(0xFF75_D1B4) {
          if frame.grid.width == 1120, frame.grid.cellHeight > 30 {
            resized.signal()
          } else {
            echoed.signal()
          }
        }
        ready.signal()
      },
      event: { if $0 == .stopped { stopped.signal() } })
    defer {
      window.close()
      #expect(stopped.wait(timeout: .now() + 3) == .success)
    }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("ok\r"))
    try #require(echoed.wait(timeout: .now() + 2) == .success)
    window.resize(width: 1120, height: 600, scale: 2)
    #expect(resized.wait(timeout: .now() + 2) == .success)
  }
}
