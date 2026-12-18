import Darwin
import Foundation

package enum LocalSocket {
  static func open(_ path: String, listening: Bool) throws -> Int32 {
    var address = sockaddr_un()
    address.sun_family = sa_family_t(AF_UNIX)
    address.sun_len = UInt8(MemoryLayout<sockaddr_un>.size)
    guard path.utf8.count < MemoryLayout.size(ofValue: address.sun_path) else {
      throw CommandError("Socket path too long")
    }
    withUnsafeMutableBytes(of: &address.sun_path) { $0.copyBytes(from: path.utf8) }
    let fd = socket(AF_UNIX, SOCK_STREAM, 0)
    guard fd >= 0 else { throw CommandError("Cannot create socket") }
    let result = withUnsafePointer(to: &address) {
      $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { pointer in
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        return listening ? Darwin.bind(fd, pointer, size) : Darwin.connect(fd, pointer, size)
      }
    }
    guard result == 0 else {
      let unavailable = !listening && (errno == ENOENT || errno == ECONNREFUSED)
      close(fd)
      throw CommandError("Cannot open local socket at \(path)", unavailable: unavailable)
    }
    configure(fd)
    return fd
  }

  static func configure(_ fd: Int32) {
    var enabled: Int32 = 1
    var timeout = timeval(tv_sec: 5, tv_usec: 0)
    setsockopt(
      fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout.size(ofValue: enabled)))
    for key in [SO_RCVTIMEO, SO_SNDTIMEO] {
      setsockopt(fd, SOL_SOCKET, key, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout)))
    }
    _ = fcntl(fd, F_SETFD, FD_CLOEXEC)
  }

  static func readLine(_ fd: Int32) throws -> String {
    var bytes = [UInt8](repeating: 0, count: 4096)
    var data = Data()
    while data.count <= 1024 * 1024 {
      let count = Darwin.read(fd, &bytes, bytes.count)
      guard count > 0 else { throw CommandError("Missing or incomplete reply") }
      let chunk = bytes.prefix(count)
      if let end = chunk.firstIndex(of: 10) {
        data.append(contentsOf: chunk[..<end])
        return String(decoding: data, as: UTF8.self)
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

  package static func call(_ path: String, line: String) throws -> String {
    let fd = try open(path, listening: false)
    defer { close(fd) }
    try send(line, to: fd)
    return try readLine(fd)
  }
}
