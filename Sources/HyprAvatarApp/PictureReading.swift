import Foundation
import Synchronization

/// One pass over a file. Everybody who waits for it learns how it ended.
final class PictureReading: Sendable {
  private enum State {
    case running, done
    case failed(any Error, at: ContinuousClock.Instant)
  }

  let path: String
  private let state = Mutex(State.running)

  init(_ path: String) { self.path = path }

  var isRunning: Bool { state.withLock { if case .running = $0 { true } else { false } } }

  var failure: (any Error)? {
    state.withLock { if case .failed(let error, _) = $0 { error } else { nil } }
  }

  func end(_ failure: (any Error)?) {
    state.withLock { $0 = failure.map { .failed($0, at: .now) } ?? .done }
  }

  func hasFailed(before time: ContinuousClock.Instant) -> Bool {
    state.withLock { if case .failed(_, let end) = $0 { end < time } else { false } }
  }
}
