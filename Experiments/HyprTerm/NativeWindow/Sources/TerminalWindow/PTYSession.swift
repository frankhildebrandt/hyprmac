import Foundation
import NativePTY
import VTSession

public final class PTYSession {
  public let pid: pid_t
  private let master: Int32
  private let owner: Terminal
  private var view: Terminal?
  private var reaped = false

  public init(fixture: URL, grid: Grid) throws {
    owner = try Terminal()
    try owner.enableReplies()
    try grid.apply(to: owner)
    var fd: Int32 = -1
    var child: pid_t = -1
    let error = start_pty(fixture.path, grid.windowSize, &fd, &child)
    guard error == 0 else { throw POSIXError(POSIXErrorCode(rawValue: error) ?? .EIO) }
    pid = child
    master = fd
  }

  deinit {
    close(master)
    if !reaped, waitpid(pid, nil, WNOHANG) == 0 {
      kill(pid, SIGKILL)
      while waitpid(pid, nil, 0) == -1 && errno == EINTR {}
    }
  }

  /// Collect this child's wait status without hanging on an unresponsive fixture.
  public func waitForExit() throws -> Int32 {
    let deadline = ContinuousClock.now + .seconds(2)
    repeat {
      var status: Int32 = 0
      let result = waitpid(pid, &status, WNOHANG)
      if result == pid {
        reaped = true
        return status
      }
      if result < 0 && errno != EINTR { throw Failure.system(errno) }
      usleep(1000)
    } while ContinuousClock.now < deadline
    throw POSIXError(.ETIMEDOUT)
  }

  public func attach() throws -> Terminal {
    let restored = try Terminal(snapshot: owner.snapshot())
    view = restored
    return restored
  }

  public func detach() { view = nil }

  public func resize(_ grid: Grid) throws {
    var size = grid.windowSize
    try checked(ioctl(master, TIOCSWINSZ, &size))
    try grid.apply(to: owner)
    if let view { try grid.apply(to: view) }
    try writeAll(owner.takeReplies(), to: master)
  }

  public func send(_ input: TerminalInput) throws {
    guard view != nil else { throw Failure.closed }
    let bytes = try input.bytes(applicationCursor: owner.state().applicationCursor)
    try writeAll(bytes, to: master)
  }

  public func receive(timeout: Int32) throws -> Data {
    var fd = pollfd(fd: master, events: Int16(POLLIN), revents: 0)
    guard poll(&fd, 1, timeout) > 0 else { throw POSIXError(.ETIMEDOUT) }
    var buffer = [UInt8](repeating: 0, count: 16384)
    let count = read(master, &buffer, buffer.count)
    guard count > 0 else { throw POSIXError(.EIO) }
    let data = Data(buffer.prefix(count))
    owner.write(data)
    try writeAll(owner.takeReplies(), to: master)
    view?.write(data)
    return data
  }
}
