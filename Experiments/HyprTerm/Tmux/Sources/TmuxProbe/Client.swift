import Foundation

final class Client {
  private let task: Process
  private let master: FileHandle

  init(_ server: Server) throws {
    var input: Int32 = -1
    var output: Int32 = -1
    var size = winsize(ws_row: 40, ws_col: 120, ws_xpixel: 0, ws_ypixel: 0)
    guard openpty(&input, &output, nil, nil, &size) == 0 else { throw Failure("openpty") }
    master = FileHandle(fileDescriptor: input, closeOnDealloc: true)
    let slave = FileHandle(fileDescriptor: output, closeOnDealloc: true)
    defer { try? slave.close() }
    task = server.process(["-N", "attach-session"])
    task.standardInput = slave
    task.standardOutput = slave
    task.standardError = slave
    try task.run()
  }

  func receive(_ marker: String) throws {
    let deadline = ContinuousClock.now + .seconds(5)
    var descriptor = pollfd(fd: master.fileDescriptor, events: Int16(POLLIN), revents: 0)
    var buffer = [UInt8](repeating: 0, count: 8192)
    var data = Data()
    let target = Data(marker.utf8)
    while ContinuousClock.now < deadline {
      let result = poll(&descriptor, 1, 100)
      if result == 0 || (result < 0 && errno == EINTR) { continue }
      let count = read(descriptor.fd, &buffer, buffer.count)
      guard count > 0 else { break }
      data.append(contentsOf: buffer.prefix(count))
      if data.range(of: target) != nil { return }
      data = data.suffix(max(256, target.count))
    }
    throw Failure(
      "Missing \(marker), got \(String(decoding: data, as: UTF8.self).debugDescription)")
  }

  func send(_ key: UInt8) throws {
    var byte = key
    guard write(master.fileDescriptor, &byte, 1) == 1 else { throw Failure("write") }
  }

  /// The client uses the slave as stdio without a controlling terminal, so notify it explicitly.
  func resize(columns: UInt16, rows: UInt16) throws {
    var size = winsize(ws_row: rows, ws_col: columns, ws_xpixel: 0, ws_ypixel: 0)
    guard ioctl(master.fileDescriptor, TIOCSWINSZ, &size) == 0,
      kill(task.processIdentifier, SIGWINCH) == 0
    else { throw Failure("resize") }
  }

  @discardableResult
  func disconnect() -> Bool {
    defer { try? master.close() }
    guard task.isRunning, kill(task.processIdentifier, SIGKILL) == 0 else { return false }
    task.waitUntilExit()
    return task.terminationReason == .uncaughtSignal && task.terminationStatus == SIGKILL
  }

  deinit { disconnect() }
}
