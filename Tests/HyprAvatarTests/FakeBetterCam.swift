import Foundation
import HyprIPC

/// Plays the part of BetterCam: it sends the same data again and again to whoever connects.
final class FakeBetterCam: Sendable {
  /// Short, because the path of a socket must not be long.
  let folder = URL(filePath: "/tmp/live-\(UUID().uuidString.prefix(8))")
  /// Yields true for every connection and false when it ends.
  let viewers: AsyncStream<Bool>
  private let descriptor: Int32

  init(_ socket: String, sends data: Data) throws {
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
    let (viewers, continuation) = AsyncStream<Bool>.makeStream()
    self.viewers = viewers
    let descriptor = try LocalSocket.open(
      folder.appending(path: socket).path, listening: true)
    self.descriptor = descriptor
    listen(descriptor, 4)
    Thread.detachNewThread {
      while case let viewer = accept(descriptor, nil, nil), viewer >= 0 {
        LocalSocket.configure(viewer)
        continuation.yield(true)
        while Self.send(data, to: viewer) { usleep(50_000) }
        close(viewer)
        continuation.yield(false)
      }
    }
  }

  private static func send(_ data: Data, to viewer: Int32) -> Bool {
    data.withUnsafeBytes { write(viewer, $0.baseAddress, $0.count) } == data.count
  }

  func stop() {
    shutdown(descriptor, SHUT_RDWR)
    close(descriptor)
    try? FileManager.default.removeItem(at: folder)
  }
}
