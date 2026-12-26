import Darwin
import Foundation
import HyprIPC

/// A connection to BetterCam. A slow receiver holds up only `queue`, never the stage.
final class OutputConnection: Sendable {
  private let descriptor: Int32
  private let queue = DispatchQueue(label: "camera-output", qos: .userInteractive)
  private let reader: any DispatchSourceRead

  /// macOS may ask the user before it opens the socket, which must not hold up the stage.
  static func open(_ path: String) async -> OutputConnection? {
    await withCheckedContinuation { reply in
      DispatchQueue.global(qos: .userInitiated).async {
        let descriptor = try? LocalSocket.open(path, listening: false)
        reply.resume(returning: descriptor.map(OutputConnection.init))
      }
    }
  }

  private init(_ descriptor: Int32) {
    self.descriptor = descriptor
    reader = DispatchSource.makeReadSource(fileDescriptor: descriptor, queue: .main)
    // The queue may still be writing. A closed number could already belong to another file.
    reader.setCancelHandler { [queue] in queue.async { Darwin.close(descriptor) } }
  }

  /// BetterCam says once how many pictures it wants in a second. After that it can only hang up.
  @MainActor func follow(
    ordered: @escaping @MainActor (_ pace: Int) -> Void, ended: @escaping @MainActor () -> Void
  ) {
    reader.setEventHandler { [reader, descriptor] in
      var pace: UInt8 = 0
      let count = recv(descriptor, &pace, 1, MSG_DONTWAIT)
      if count < 0, errno == EINTR || errno == EAGAIN { return }
      MainActor.assumeIsolated {
        guard count > 0 else {
          reader.cancel()
          return ended()
        }
        ordered(Int(pace))
      }
    }
    reader.activate()
  }

  /// False if the packet has not left completely. The connection is of no use after that.
  func send(_ packet: Data) async -> Bool {
    await withCheckedContinuation { reply in
      queue.async { [reader, descriptor] in
        reply.resume(returning: !reader.isCancelled && Self.write(packet, to: descriptor))
      }
    }
  }

  private static func write(_ packet: Data, to descriptor: Int32) -> Bool {
    packet.withUnsafeBytes { bytes in
      var offset = 0
      while offset < bytes.count {
        let count = Darwin.write(descriptor, bytes.baseAddress! + offset, bytes.count - offset)
        if count < 0, errno == EINTR { continue }
        guard count > 0 else { return false }
        offset += count
      }
      return true
    }
  }

  /// Wakes a writer that waits for a slow receiver.
  func close() {
    shutdown(descriptor, SHUT_RDWR)
    reader.activate()
    reader.cancel()
  }
}
