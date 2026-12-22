/// Only explicit transport commands are safe here. A toggle could start a paused player.
@MainActor package struct MediaTransport {
  package typealias Player = (pid: Int32, state: UInt32)
  static let playing: UInt32 = 1
  static let paused: UInt32 = 2
  private static let play: UInt32 = 0
  static let pause: UInt32 = 1
  let read: () async -> Player?
  let send: (UInt32) -> Bool

  package init(read: @escaping () async -> Player?, send: @escaping (UInt32) -> Bool) {
    self.read = read
    self.send = send
  }

  package typealias Query<Value: Sendable> = @Sendable (@escaping @Sendable (Value) -> Void) -> Void

  /// Tie the state to one player even when the system's destination changes between callbacks.
  package init(
    pid: @escaping Query<Int32>, state: @escaping Query<UInt32>,
    timeout: Duration = .milliseconds(100),
    send: @escaping (UInt32) -> Bool
  ) {
    self.init(
      read: {
        let (stream, result) = AsyncStream<Player>.makeStream()
        let deadline = Task {
          try await Task.sleep(for: timeout)
          result.finish()
        }
        defer { deadline.cancel() }
        pid { first in
          guard first > 0 else {
            result.finish()
            return
          }
          state { value in
            pid { second in
              if first == second { result.yield((first, value)) }
              result.finish()
            }
          }
        }
        var iterator = stream.makeAsyncIterator()
        return await iterator.next()
      }, send: send)
  }

  func resume(_ pid: Int32) async {
    guard let player = await read(), !Task.isCancelled, player.pid == pid,
      player.state == Self.paused
    else { return }
    _ = send(Self.play)
  }
}
