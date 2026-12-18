import Foundation
import Synchronization
import TerminalWindow
import Testing

extension SessionTests {
  @Test(.timeLimit(.minutes(1)), arguments: [1, 126, 127])
  func aNonzeroProgramExitStillEndsTheSession(status: Int) async throws {
    let (ready, draw) = AsyncStream<Void>.makeStream()
    let (events, report) = AsyncStream<(WindowSession.Event, ContinuousClock.Instant)>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in draw.yield() },
      event: { event in
        draw.finish()
        report.yield((event, .now))
      })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    var starts = ready.makeAsyncIterator()
    try #require(await starts.next() != nil)
    let deadline = ContinuousClock.now + .seconds(3)
    window.send(TerminalInput("\u{18}" + String(Unicode.Scalar(status)!)))
    var outcomes = events.makeAsyncIterator()
    let (event, time) = try #require(await outcomes.next())
    #expect(event == .stopped)
    #expect(time <= deadline)
    #expect(await window.waitStatus == Int32(status << 8))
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
