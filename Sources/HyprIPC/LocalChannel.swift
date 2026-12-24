import Darwin
import Foundation

/// A verified full-duplex stream. The read source owns the descriptor. All I/O and
/// cancellation run on the same queue, including the final close after pending sends.
package final class LocalChannel: @unchecked Sendable {
  package typealias Check = @Sendable (Int32) -> Bool
  private let reader: DispatchSourceRead
  private let queue = DispatchQueue(label: "HyprIPC.channel")
  private let fd: Int32
  package let lines: AsyncStream<String>

  package static func listen(
    directory: URL, verify: @escaping Check, accept: @escaping @Sendable (LocalChannel) -> Void
  ) throws -> LocalServer {
    try LocalServer(
      directory: directory, temporary: false,
      connection: { fd in
        guard verify(fd) else { return }
        let owned = fcntl(fd, F_DUPFD_CLOEXEC, 0)
        guard owned >= 0 else { return }
        accept(LocalChannel(owned))
      })
  }

  package static func connect(directory: URL, verify: @escaping Check) async throws -> LocalChannel
  {
    try await withCheckedThrowingContinuation { reply in
      DispatchQueue(label: "HyprIPC.link").async {
        reply.resume(
          with: Result {
            let path = directory.appending(path: "control.sock").path
            let fd = try LocalSocket.open(path, listening: false)
            var uid: uid_t = 0
            var gid: gid_t = 0
            guard getpeereid(fd, &uid, &gid) == 0, uid == getuid(), verify(fd) else {
              Darwin.close(fd)
              throw CommandError("Untrusted peer")
            }
            return LocalChannel(fd)
          })
      }
    }
  }

  private init(_ fd: Int32) {
    self.fd = fd
    let (stream, continuation) = AsyncStream<String>.makeStream(
      bufferingPolicy: .bufferingOldest(32))
    lines = stream
    reader = DispatchSource.makeReadSource(fileDescriptor: fd, queue: queue)
    reader.setEventHandler { [weak self] in self?.receive(continuation) }
    reader.setCancelHandler {
      Darwin.close(fd)
      continuation.finish()
    }
    reader.activate()
  }

  private var pending = Data()

  private func receive(_ stream: AsyncStream<String>.Continuation) {
    var bytes = [UInt8](repeating: 0, count: 8192)
    let count = Darwin.read(fd, &bytes, bytes.count)
    if count < 0 && (errno == EINTR || errno == EAGAIN) { return }
    guard count > 0 else { return close() }
    pending.append(contentsOf: bytes.prefix(count))
    while let end = pending.firstIndex(of: 10) {
      guard end - pending.startIndex <= LocalSocket.messageLimit,
        let line = String(data: pending[..<end], encoding: .utf8),
        case .enqueued = stream.yield(line)
      else { return close() }
      pending.removeSubrange(...end)
    }
    if pending.count > LocalSocket.messageLimit { close() }
  }

  package func send(_ line: String) {
    queue.async { [self] in
      guard !reader.isCancelled else { return }
      guard line.utf8.count <= LocalSocket.messageLimit, !line.utf8.contains(10) else {
        return close()
      }
      do { try LocalSocket.send(line, to: fd) } catch { close() }
    }
  }

  package func close() { reader.cancel() }
  deinit { reader.cancel() }
}
