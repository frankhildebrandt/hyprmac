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

  /// When somebody has last written the file.
  private let version: Date?

  init(_ path: String) { (self.path, version) = (path, Self.version(of: path)) }

  private static func version(of path: String) -> Date? {
    let file = try? FileManager.default.attributesOfItem(atPath: path)
    return file?[.modificationDate] as? Date
  }

  var isRunning: Bool { state.withLock { if case .running = $0 { true } else { false } } }

  var failure: (any Error)? {
    state.withLock { if case .failed(let error, _) = $0 { error } else { nil } }
  }

  func end(_ failure: (any Error)?) {
    state.withLock { $0 = failure.map { .failed($0, at: .now) } ?? .done }
  }

  /// Somebody has written the file anew after it could not be read.
  var isOutdated: Bool { failure != nil && version != Self.version(of: path) }

  func hasFailed(before time: ContinuousClock.Instant) -> Bool {
    state.withLock { if case .failed(_, let end) = $0 { end < time } else { false } }
  }
}
