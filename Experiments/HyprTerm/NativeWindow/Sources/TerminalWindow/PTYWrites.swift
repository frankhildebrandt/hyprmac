import Foundation
import VTSession

/// One FIFO for keyboard bytes and VT replies, consumed only by successful writes.
struct PTYWrites {
  struct Overflow: Error {}
  static let pasteLimit = 1024 * 1024
  private var pending = Data()
  private var throughPaste = 0
  var isEmpty: Bool { pending.isEmpty }

  mutating func enqueue(_ bytes: Data, to fd: Int32, paste: Bool = false) throws {
    guard !bytes.isEmpty else { return }
    // Reserve the usual 64 KiB for typing and terminal replies behind a large paste.
    let limit = paste ? Self.pasteLimit : throughPaste + 64 * 1024
    guard bytes.count <= limit - pending.count else { throw Overflow() }
    let first = pending.isEmpty
    pending.append(bytes)
    if paste { throughPaste = pending.count }
    if first { try flush(to: fd) }
  }

  /// Try a single nonblocking write. Readiness resumes the unsent suffix.
  mutating func flush(to fd: Int32) throws {
    guard !pending.isEmpty else { return }
    let count = pending.withUnsafeBytes { Darwin.write(fd, $0.baseAddress, $0.count) }
    if count < 0 && (errno == EAGAIN || errno == EINTR) { return }
    if count == 0 || (count < 0 && (errno == EIO || errno == EPIPE)) { throw Failure.closed }
    pending.removeFirst(try checked(count))
    throughPaste = max(0, throughPaste - count)
  }
}
