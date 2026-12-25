import Darwin
import Foundation

package enum LocalSocket {
  /// The longest line that a reader accepts, so no sender may exceed it.
  package static let messageLimit = 1_048_576

  package static func open(
    _ path: String, listening: Bool, deadline: ContinuousClock.Instant? = nil
  )
    throws -> Int32
  {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    guard path.utf8.count < MemoryLayout.size(ofValue: address.sun_path) else {
      throw CommandError("Socket path too long")
    }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { throw CommandError("Cannot create socket") }
    if deadline != nil, fcntl(fd, F_SETFL, O_NONBLOCK) != 0 {
      close(fd)
      throw CommandError("Cannot configure socket")
    }
    let result = withUnsafePointer(to: &address) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { pointer in
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        return listening ? Darwin.bind(fd, pointer, size) : Darwin.connect(fd, pointer, size)
      }
    }
    if result != 0, let deadline, errno == EINPROGRESS {
      do { try wait(fd, for: POLLOUT, until: deadline) } catch {
        close(fd)
        throw error
      }
    } else if result != 0 {
      let unavailable = !listening && (errno == ENOENT || errno == ECONNREFUSED)
      close(fd)
      throw CommandError("Cannot open local socket at \(path)", unavailable: unavailable)
    }
    configure(fd)
    return fd
  }

  package static func configure(_ fd: Int32) {
    var enabled: Int32 = 1
    var timeout = timeval(tv_sec: 5, tv_usec: 0)
    setsockopt(
      fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout.size(ofValue: enabled)))
    for key in [SO_RCVTIMEO, SO_SNDTIMEO] {
      setsockopt(fd, SOL_SOCKET, key, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout)))
    }
    _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
  }

  /// Use one deadline for the entire reply. A slow trickle must not keep discovery waiting.
  private static func wait(_ fd: Int32, for event: Int32, until deadline: ContinuousClock.Instant)
    throws
  {
    let remaining = ContinuousClock.now.duration(to: deadline).components
    let milliseconds = remaining.seconds * 1000 + remaining.attoseconds / 1_000_000_000_000_000
    var descriptor = pollfd(fd: fd, events: Int16(event), revents: 0)
    guard milliseconds >= 0, poll(&descriptor, 1, Int32(clamping: milliseconds)) > 0 else {
      throw CommandError("Local endpoint timed out")
    }
  }

  static func readLine(_ fd: Int32, deadline: ContinuousClock.Instant? = nil) throws -> String {
    var bytes = [UInt8](repeating: 0, count: 4096)
    var data = Data()
    while data.count <= messageLimit {
      if let deadline { try wait(fd, for: POLLIN, until: deadline) }
      let count = Darwin.read(fd, &bytes, bytes.count)
      guard count > 0 else { throw CommandError("Missing or incomplete reply") }
      let chunk = bytes.prefix(count)
      if let end = chunk.firstIndex(of: 10) {
        data.append(contentsOf: chunk[..<end])
        guard let line = String(validating: data, as: UTF8.self) else {
          throw CommandError("Invalid UTF-8 in local message")
        }
        return line
      }
      data.append(contentsOf: chunk)
    }
    throw CommandError("Message too large")
  }

  static func send(_ line: String, to fd: Int32) throws {
    try Data((line + "\n").utf8).withUnsafeBytes { bytes in
      var offset = 0
      while offset < bytes.count {
        let n = Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
        guard n > 0 else { throw CommandError("Socket write failed") }
        offset += n
      }
    }
  }

  package static func call(_ path: String, line: String, deadline: ContinuousClock.Instant? = nil)
    throws -> String
  {
    let fd = try open(path, listening: false, deadline: deadline)
    defer { close(fd) }
    var uid: uid_t = 0
    var gid: gid_t = 0
    guard getpeereid(fd, &uid, &gid) == 0, uid == getuid() else {
      throw CommandError("Untrusted peer")
    }
    try send(line, to: fd)
    return try readLine(fd, deadline: deadline)
  }
}
