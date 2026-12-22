import Foundation
import NativePTY
import VTSession

public final class PTYSession {
  public let pid: pid_t
  let master: Int32
  private let owner: Terminal
  private var view: Terminal?
  private var pointerRouting = PointerRouting()
  private var writes = PTYWrites()
  var hasPendingWrites: Bool { !writes.isEmpty }
  private var reaped = false
  private let kind: PTYProgram.Kind
  private let executable: String
  private let launch = Pipe()
  struct LaunchError: Error {}

  /// Only the executable name of the foreground process group belongs in the local picker.
  public var foregroundProgram: String? {
    guard !reaped else { return nil }
    let foreground = tcgetpgrp(master)
    guard foreground > 0 else { return nil }
    return withUnsafeTemporaryAllocation(of: CChar.self, capacity: Int(MAXPATHLEN)) { buffer in
      guard let name = buffer.baseAddress, proc_name(foreground, name, UInt32(buffer.count)) > 0
      else { return nil }
      return String(validatingCString: name)
    }
  }

  /// macOS reports a physical path, including aliases such as /private/var.
  public var workingDirectory: URL? {
    guard !reaped else { return nil }
    return withUnsafeTemporaryAllocation(of: CChar.self, capacity: Int(MAXPATHLEN)) { buffer in
      guard let path = buffer.baseAddress, pty_working_directory(pid, path, buffer.count),
        let directory = String(validatingCString: path)
      else { return nil }
      return URL(filePath: directory, directoryHint: .isDirectory)
    }
  }

  public init(
    program: PTYProgram, grid: Grid, appearance: TerminalAppearance = TerminalAppearance()
  ) throws {
    kind = program.kind
    executable = URL(filePath: program.executable).resolvingSymlinksInPath().path
    owner = try grid.newTerminal(appearance)
    try owner.limitScrollback(lines: 10_000, bytes: 16 * 1024 * 1024)
    try owner.enableReplies()
    var fd: Int32 = -1
    var child: pid_t = -1
    try program.start(
      size: grid.windowSize, master: &fd, pid: &child,
      failure: launch.fileHandleForWriting.fileDescriptor)
    pid = child
    master = fd
    try launch.fileHandleForWriting.close()
    try checked(fcntl(master, F_SETFL, O_NONBLOCK))
  }

  deinit {
    if kind != .fixture && !reaped { Self.reapOnExit(pid) }
    close(master)
    if kind == .fixture, !reaped, waitpid(pid, nil, WNOHANG) == 0 {
      kill(pid, SIGKILL)
      while waitpid(pid, nil, 0) == -1 && errno == EINTR {}
    }
  }

  /// The app can outlive a closed window. Reap only its child without blocking another session.
  private static func reapOnExit(_ pid: pid_t) {
    let source = DispatchSource.makeProcessSource(identifier: pid, eventMask: .exit)
    source.setEventHandler {
      while waitpid(pid, nil, 0) == -1 && errno == EINTR {}
      source.cancel()
    }
    source.activate()
  }

  /// Only the original foreground program with no outstanding jobs may close silently.
  public var canCloseWithoutConfirmation: Bool {
    kind != .tool && !reaped && !hasPendingWrites && pty_program_is_alone(master, pid, executable)
  }

  /// Collect this child's wait status without hanging on an unresponsive fixture.
  public func waitForExit() throws -> Int32 {
    let deadline = ContinuousClock.now + .seconds(2)
    repeat {
      var status: Int32 = 0
      let result = waitpid(pid, &status, WNOHANG)
      if result == pid {
        reaped = true
        if try launch.fileHandleForReading.read(upToCount: 1)?.isEmpty == false {
          throw LaunchError()
        }
        return status
      }
      if result < 0 && errno != EINTR { throw Failure.system(errno) }
      usleep(1000)
    } while ContinuousClock.now < deadline
    throw POSIXError(.ETIMEDOUT)
  }

  public func attach() throws -> Terminal {
    let restored = try Terminal(snapshot: owner.snapshot())
    pointerRouting = PointerRouting()
    view = restored
    return restored
  }

  public func detach() { view = nil }

  func endSynchronizedOutput() throws {
    try owner.endSynchronizedOutput()
    try view?.endSynchronizedOutput()
  }

  func setColors(_ appearance: TerminalAppearance) throws {
    try appearance.applyColors(to: owner)
    if let view { try appearance.applyColors(to: view) }
  }

  public func resize(_ grid: Grid) throws {
    var size = grid.windowSize
    try checked(ioctl(master, TIOCSWINSZ, &size))
    try grid.apply(to: owner)
    if let view { try grid.apply(to: view) }
    try writes.enqueue(owner.takeReplies(), to: master)
  }

  public func send(_ input: TerminalInput) throws {
    guard view != nil else { throw Failure.closed }
    let bytes = try input.bytes(in: owner)
    try writes.enqueue(bytes, to: master)
  }

  /// Forward a program gesture or update the local selection. Return whether a redraw is due.
  func pointer(_ gesture: PointerGesture, grid: Grid) throws -> Bool {
    guard let view else { return false }
    let (action, x, y) = (gesture.action, gesture.point.x, gesture.point.y)
    switch try pointerRouting.target(for: gesture, in: grid, view: view) {
    case .selection:
      try grid.select(action, x: x, y: y, in: view)
      if case .release = action { return false }
      return true
    case .program:
      guard
        let report = try view.mouseReport(
          action, button: gesture.button, x: x - Double(grid.left), y: y - Double(grid.top),
          cellWidth: grid.cellWidth, cellHeight: grid.cellHeight,
          control: gesture.modifiers.contains(.control), option: gesture.modifiers.contains(.option)
        )
      else { return false }
      try writes.enqueue(report, to: master)
      if case .press = action { return try view.clearSelection() }
      return false
    case nil: return false
    }
  }

  /// Only local wheel events may send input to a program that requested mouse reporting.
  public func wheel(
    rows: Int, grid: Grid, x: Double, y: Double, control: Bool = false, option: Bool = false
  ) throws -> Bool {
    guard let view, rows != 0, (-64...64).contains(rows) else { return false }
    let report = try view.mouseReport(
      .press(clicks: 1), button: rows < 0 ? .wheelUp : .wheelDown,
      x: x - Double(grid.left), y: y - Double(grid.top),
      cellWidth: grid.cellWidth, cellHeight: grid.cellHeight, control: control, option: option)
    let step: Data
    if let report {
      step = report
    } else if try view.alternateScroll, try view.state().alternate {
      let arrow = TerminalInput(rows < 0 ? "\u{F700}" : "\u{F701}")
      step = try arrow.bytes(in: owner)
    } else {
      return try view.scrollViewport(by: rows)
    }
    var data = Data()
    for _ in 0..<abs(rows) { data.append(step) }
    try writes.enqueue(data, to: master)
    return false
  }

  public enum PasteResult: Sendable { case sent, confirmationRequired, tooLarge }

  public func paste(_ text: String, confirmed: Bool = false) throws -> PasteResult {
    guard view != nil else { throw Failure.closed }
    guard text.utf8.count <= PTYWrites.pasteLimit else { return .tooLarge }
    guard let bytes = try owner.pasteBytes(text, allowLineBreaks: confirmed) else {
      return .confirmationRequired
    }
    do {
      try writes.enqueue(bytes, to: master, paste: true)
      return .sent
    } catch is PTYWrites.Overflow {
      return .tooLarge
    }
  }

  func flush() throws { try writes.flush(to: master) }

  /// Dispatch readiness can be stale by the time the event handler runs.
  public func receiveAvailable() throws -> Data? {
    var buffer = [UInt8](repeating: 0, count: 16384)
    let count = read(master, &buffer, buffer.count)
    if count < 0 && (errno == EAGAIN || errno == EINTR) { return nil }
    if count == 0 || (count < 0 && errno == EIO) { throw Failure.closed }
    try checked(count)
    let data = Data(buffer.prefix(count))
    owner.write(data)
    try writes.enqueue(owner.takeReplies(), to: master)
    view?.write(data)
    return data
  }
}

extension PTYSession {
  /// Collect a bounded fixture response, including partial UTF-8 and VT sequences.
  public func expect(_ expected: Data, timeout: Duration = .seconds(5)) throws {
    let deadline = ContinuousClock.now + timeout
    var received = Data()
    while received.count < expected.count {
      let remaining = deadline - ContinuousClock.now
      guard remaining > .zero else { throw POSIXError(.ETIMEDOUT) }
      let ms = (remaining / .milliseconds(1)).rounded(.up)
      let events = hasPendingWrites ? POLLIN | POLLOUT : POLLIN
      var fd = pollfd(fd: master, events: Int16(events), revents: 0)
      let ready = poll(&fd, 1, Int32(exactly: ms) ?? .max)
      if ready < 0 && errno == EINTR { continue }
      guard try checked(ready) > 0 else { continue }
      if fd.revents & Int16(POLLOUT) != 0 { try flush() }
      guard let data = try receiveAvailable() else { continue }
      received.append(data)
      guard expected.starts(with: received) else { throw Failure.invalid }
    }
  }
}
