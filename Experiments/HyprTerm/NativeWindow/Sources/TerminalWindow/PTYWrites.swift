import Foundation
import VTSession

/// One FIFO for keyboard bytes and VT replies, consumed only by successful writes.
struct PTYWrites {
  struct Overflow: Error {}
  private var pending = Data()
  var isEmpty: Bool { pending.isEmpty }

  mutating func enqueue(_ bytes: Data, to fd: Int32) throws {
    guard !bytes.isEmpty else { return }
    guard bytes.count <= 64 * 1024 - pending.count else { throw Overflow() }
    let first = pending.isEmpty
    pending.append(bytes)
    if first { try flush(to: fd) }
  }

  /// Try a single nonblocking write. Readiness resumes the unsent suffix.
  mutating func flush(to fd: Int32) throws {
    guard !pending.isEmpty else { return }
    let count = pending.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
    if count < 0 && (errno == EAGAIN || errno == EINTR) { return }
    if count == 0 || (count < 0 && (errno == EIO || errno == EPIPE)) { throw Failure.closed }
    pending.removeFirst(try checked(count))
  }
}
