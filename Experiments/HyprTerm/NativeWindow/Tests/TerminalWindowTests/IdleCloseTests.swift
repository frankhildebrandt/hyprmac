import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test(.timeLimit(.minutes(1)))
  func requestingCloseAtThePromptStopsTheSessionWithoutAnotherAction() async throws {
    let (frames, draw) = AsyncStream<Void>.makeStream()
    let (events, report) = AsyncStream<WindowSession.Event>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in draw.yield(()) }, event: { report.yield($0) })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    var output = frames.makeAsyncIterator()
    try #require(await output.next() != nil)
    try #require(await window.closeIfIdle())
    var changes = events.makeAsyncIterator()
    #expect(await changes.next() == .stopped)
  }

  @Test(.timeLimit(.minutes(1)))
  func decliningToCloseWithAJobLeavesTheSameSessionUsable() async throws {
    let (frames, draw) = AsyncStream<Void>.makeStream()
    let (events, report) = AsyncStream<WindowSession.Event>.makeStream()
    let window = WindowSession(
      program: .fixture(fixture), display: { _ in draw.yield(()) }, event: { report.yield($0) })
    defer { window.close() }
    window.resize(width: 640, height: 360, scale: 1)
    var output = frames.makeAsyncIterator()
    try #require(await output.next() != nil)
    window.send(TerminalInput("\nb"))
    try #require(await output.next() != nil)
    try #require(await !window.closeIfIdle())
    window.send(TerminalInput("!"))
    try #require(await output.next() != nil)
    try #require(await window.closeIfIdle())
    var changes = events.makeAsyncIterator()
    #expect(await changes.next() == .stopped)
  }

  @Test func aLoneSessionLeaderCanCloseWithoutAConfirmation() throws {
    let session = try start()
    #expect(session.canCloseWithoutConfirmation)
  }

  @Test func execCannotDisguiseAnActiveProgramAsTheOriginalShell() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("y", control: true))
    try session.send(TerminalInput("new program"))
    try session.expect(Data("new program".utf8))
    #expect(!session.canCloseWithoutConfirmation)
  }

  @Test func aReparentedJobStillAttachedToTheTerminalRequiresConfirmation() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("o", control: true))
    try session.expect(Data("orphan".utf8))
    #expect(!session.canCloseWithoutConfirmation)
  }

  @Test(arguments: ["background", "stopped", "foreground"])
  func aJobPreventsSilentClosureOnlyUntilReaped(kind: String) throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("\n" + kind.prefix(1)))
    try session.expect(Data("job".utf8))
    #expect(!session.canCloseWithoutConfirmation)
    try session.send(TerminalInput("!"))
    try session.expect(Data("done".utf8))
    #expect(session.canCloseWithoutConfirmation)
  }
}
