import Foundation
import Synchronization
import TerminalWindow
import Testing

extension SessionTests {
  @Test(arguments: [1, 126, 127])
  func aNonzeroProgramExitStillEndsTheSession(status: Int) throws {
    let ready = DispatchSemaphore(value: 0)
    let finished = DispatchSemaphore(value: 0)
    let events = Mutex<[WindowSession.Event]>([])
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in ready.signal() },
      event: { event in
        events.withLock { $0.append(event) }
        finished.signal()
      })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(ready.wait(timeout: .now() + 5) == .success)
    window.send(TerminalInput("\u{18}" + String(Unicode.Scalar(status)!)))
    try #require(finished.wait(timeout: .now() + 3) == .success)
    #expect(events.withLock { $0 } == [.stopped])
  }

  @Test func aProgramThatCannotExecReportsLaunchFailure() throws {
    let events = Mutex<[WindowSession.Event]>([])
    let finished = DispatchSemaphore(value: 0)
    let missing = fixture.deletingLastPathComponent().appending(path: UUID().uuidString)
    let window = WindowSession(
      program: .fixture(missing), display: { _ in Issue.record("Unexpected program output") },
      event: { event in
        events.withLock { $0.append(event) }
        finished.signal()
      })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    try #require(finished.wait(timeout: .now() + 5) == .success)
    #expect(events.withLock { $0 } == [.launchFailed])
  }
}
