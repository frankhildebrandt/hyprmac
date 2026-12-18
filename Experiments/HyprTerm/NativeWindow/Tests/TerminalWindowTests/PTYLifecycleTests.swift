import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test func aNonReadingChildDoesNotBlockTheQueueIndefinitely() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("ok\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
    let oversized = TerminalInput(String(repeating: "x", count: 128 * 1024))
    let start = ContinuousClock.now
    #expect(throws: (any Error).self) { try session.send(oversized) }
    #expect(start.duration(to: .now) < .seconds(2))
  }

  @Test func aChildDoesNotInheritTheWorkersBlockedAlarmOrHangup() throws {
    let binary = fixture
    try DispatchQueue(label: "HyprTerm.test.signal-mask").sync {
      var blocked = sigset_t()
      var prior = sigset_t()
      sigemptyset(&blocked)
      sigaddset(&blocked, SIGALRM)
      sigaddset(&blocked, SIGHUP)
      try #require(pthread_sigmask(SIG_BLOCK, &blocked, &prior) == 0)
      defer { pthread_sigmask(SIG_SETMASK, &prior, nil) }
      let grid = try #require(
        Grid(width: 824, height: 500, scale: 1, cellWidth: 10, cellHeight: 20))
      let session = try PTYSession(program: .fixture(binary), grid: grid)
      try session.expect(Data("pid=\(session.pid) 80x24".utf8))
      _ = try session.attach()
      try session.send(TerminalInput("s", control: true))
      try session.expect(Data("ready".utf8))
    }
  }

  @Test func anEmptyReadDoesNotBlockOrFailTheLiveSession() throws {
    let session = try start()
    _ = try session.attach()
    #expect(try session.receiveAvailable() == nil)
    try session.send(TerminalInput("ok\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
  }

  @Test func aMissingSuffixReachesTheFixtureDeadline() throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("ok\r"))
    let incomplete = Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m???".utf8)
    let start = ContinuousClock.now
    let error = try #require(throws: POSIXError.self) {
      try session.expect(incomplete, timeout: .milliseconds(80))
    }
    #expect(error.code == .ETIMEDOUT)
    #expect(start.duration(to: .now) < .seconds(2))
  }
}
