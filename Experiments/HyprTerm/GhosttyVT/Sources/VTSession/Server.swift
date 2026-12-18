import Foundation
import Native

/// Serialize PTY reads, resizes and snapshots. Every read belongs to either
/// the snapshot or the following stream on a newly accepted socket.
public func serve(binary: String, path: String) throws -> Int32 {
  let terminal = try Terminal()
  try terminal.enableReplies()
  var master: Int32 = -1
  let child = try checked(launch_fixture(binary, &master))
  var reaped = false
  defer {
    close(master)
    if !reaped {
      kill(child, SIGKILL)
      _ = reap_fixture(child)
    }
  }

  umask(0o177)
  let listener = try checked(session_socket(path, true))
  defer {
    close(listener)
    unlink(path)
  }
  try writeAll(Data([1]), to: STDOUT_FILENO)
  var client: Channel?
  var reportRemaining = 0

  func detach() throws {
    client = nil
    try writeAll(Data([2]), to: STDOUT_FILENO)
  }

  var buffer = [UInt8](repeating: 0, count: 16384)
  while true {
    var fds = [STDIN_FILENO, master, listener, client?.fd ?? -1].map {
      pollfd(fd: $0, events: Int16(POLLIN), revents: 0)
    }
    let count = poll(&fds, 4, 30000)
    if count < 0 && errno == EINTR { continue }
    try checked(count)
    if count == 0 { return 1 }
    if fds[0].revents != 0 {
      var step = [UInt8](repeating: 0, count: 2)
      guard client == nil, read(STDIN_FILENO, &step, 2) == 2 else { return 1 }
      reportRemaining = Int(step[1])
      try writeAll(Data([step[0]]), to: master)
    }

    if fds[1].revents != 0 {
      let n = read(master, &buffer, buffer.count)
      if n == 0 || (n < 0 && errno == EIO) {
        reaped = true
        return reap_fixture(child)
      }
      let bytes = Data(buffer.prefix(try checked(n)))
      terminal.write(bytes)
      try writeAll(terminal.takeReplies(), to: master)
      if reportRemaining > 0 {
        let report = bytes.prefix(reportRemaining)
        try writeAll(report, to: STDOUT_FILENO)
        reportRemaining -= report.count
      }
      do { try client?.sendFrame(bytes) } catch { try detach() }
    }
    if fds[3].revents != 0, let peer = client {
      var key: UInt8 = 0
      if read(peer.fd, &key, 1) == 1 {
        if key == 0 {
          var size = winsize(ws_row: 24, ws_col: 80, ws_xpixel: 0, ws_ypixel: 0)
          try checked(ioctl(master, TIOCSWINSZ, &size))
          try terminal.resize()
          try writeAll(terminal.takeReplies(), to: master)
          do { try peer.sendFrame(Data()) } catch { try detach() }
        } else {
          try writeAll(Data([key]), to: master)
        }
      } else {
        try detach()
      }
    }
    if fds[2].revents != 0 {
      let next = try Channel(accept(listener, nil, nil))
      let snapshot = try terminal.snapshot()
      do {
        try next.sendFrame(snapshot)
        client = next
      } catch { continue }
    }
  }
}
