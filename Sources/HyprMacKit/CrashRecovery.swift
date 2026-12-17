import Darwin

public struct CrashRecovery {
  var restartedAt: ContinuousClock.Instant?

  func delay(at now: ContinuousClock.Instant = .now) -> Duration {
    guard let restartedAt else { return .zero }
    return max(.zero, .seconds(60) - (now - restartedAt))
  }

  /// The low seven bits hold the terminating signal. A normal exit, Quit or Force Quit stays final.
  static func shouldRestart(status: Int) -> Bool {
    switch Int32(status & 0x7f) {
    case SIGTRAP, SIGABRT, SIGSEGV, SIGBUS, SIGILL, SIGFPE: true
    default: false
    }
  }

  /// Run before AppKit. A waiting child only becomes the app after a fatal signal.
  public static func waitForRestart() -> Bool {
    let args = CommandLine.arguments
    guard args.count > 1, args[1] == "--watch-parent" else { return false }
    guard args.count >= 3, let pid = pid_t(args[2]), pid > 1, pid == getppid() else { exit(1) }
    let queue = kqueue()
    guard queue >= 0 else { exit(1) }
    defer { close(queue) }
    var event = kevent(
      ident: UInt(pid), filter: Int16(EVFILT_PROC), flags: UInt16(EV_ADD | EV_ONESHOT),
      fflags: NOTE_EXIT | UInt32(NOTE_EXITSTATUS), data: 0, udata: nil)
    guard kevent(queue, &event, 1, nil, 0, nil) == 0 else { exit(1) }
    var result = kevent()
    while kevent(queue, nil, 0, &result, 1, nil) < 0 {
      if errno != EINTR { exit(1) }
    }
    guard result.fflags & UInt32(NOTE_EXITSTATUS) != 0, shouldRestart(status: result.data) else {
      exit(0)
    }
    return true
  }
}
