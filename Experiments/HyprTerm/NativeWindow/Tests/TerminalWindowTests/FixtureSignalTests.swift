import Darwin
import Foundation
import TerminalWindow
import Testing

extension SessionTests {
  @Test(arguments: [SIGHUP, SIGALRM])
  func theFixtureExitsOnHangupOrAlarmWhileAwaitingResize(signal: Int32) throws {
    let session = try start()
    _ = try session.attach()
    try session.send(TerminalInput("ok\r"))
    try session.expect(Data("\r\n\u{1B}[38;2;117;209;180mok\u{1B}[0m".utf8))
    defer {
      if waitpid(session.pid, nil, WNOHANG) == 0 { kill(session.pid, SIGWINCH) }
    }
    try waitForResizePhase(session.pid)
    try #require(waitpid(session.pid, nil, WNOHANG) == 0)
    try #require(kill(session.pid, signal) == 0)
    let status = try session.waitForExit()
    #expect(status & 0x7f == signal)
  }

  /// After writing the complete echo the single-threaded fixture blocks only for resize.
  private func waitForResizePhase(_ pid: pid_t) throws {
    let deadline = ContinuousClock.now + .seconds(1)
    var info = proc_taskinfo()
    let bytes = Int32(MemoryLayout.size(ofValue: info))
    repeat {
      try #require(proc_pidinfo(pid, PROC_PIDTASKINFO, 0, &info, bytes) == bytes)
      if info.pti_numrunning == 0 { return }
      usleep(1000)
    } while ContinuousClock.now < deadline
    throw POSIXError(.ETIMEDOUT)
  }
}
