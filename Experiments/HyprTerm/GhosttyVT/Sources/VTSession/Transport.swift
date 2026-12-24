import Foundation
import Native

public enum Failure: Error, Equatable {
  case system(Int32)
  case closed
  case invalid
}

@discardableResult
public func checked<T: SignedInteger>(_ value: T) throws -> T {
  guard value >= 0 else { throw Failure.system(errno) }
  return value
}

public func writeAll(_ data: Data, to fd: Int32) throws {
  try data.withUnsafeBytes { bytes in
    var sent = 0
    while sent < bytes.count {
      let count = Darwin.write(fd, bytes.baseAddress! + sent, bytes.count - sent)
      if count < 0 && errno == EINTR { continue }
      guard count != 0 else { throw Failure.closed }
      sent += try checked(count)
    }
  }
}

final class Channel {
  let fd: Int32

  init(_ descriptor: Int32) throws {
    fd = try checked(descriptor)
    var enabled: Int32 = 1
    var timeout = timeval(tv_sec: 5, tv_usec: 0)
    try checked(
      setsockopt(
        fd, SOL_SOCKET, SO_NOSIGPIPE, &enabled, socklen_t(MemoryLayout.size(ofValue: enabled))))
    for option in [SO_RCVTIMEO, SO_SNDTIMEO] {
      try checked(
        setsockopt(fd, SOL_SOCKET, option, &timeout, socklen_t(MemoryLayout.size(ofValue: timeout)))
      )
    }
  }

  deinit { close(fd) }

  func sendFrame(_ bytes: Data) throws {
    var size = UInt32(bytes.count).bigEndian
    try withUnsafeBytes(of: &size) { try writeAll(Data($0), to: fd) }
    try writeAll(bytes, to: fd)
  }

  func receive() throws -> Data {
    var size: UInt32 = 0
    try withUnsafeMutableBytes(of: &size) { try fill($0) }
    guard size.bigEndian <= 8 << 20 else { throw Failure.invalid }
    var body = Data(count: Int(size.bigEndian))
    try body.withUnsafeMutableBytes { try fill($0) }
    return body
  }

  private func fill(_ bytes: UnsafeMutableRawBufferPointer) throws {
    var offset = 0
    while offset < bytes.count {
      let count = Darwin.read(fd, bytes.baseAddress! + offset, bytes.count - offset)
      if count < 0 && errno == EINTR { continue }
      guard count != 0 else { throw Failure.closed }
      offset += try checked(count)
    }
  }
}
