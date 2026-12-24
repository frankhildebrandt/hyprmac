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

  private let version: Date?

  init(_ path: String, version: Date?) { (self.path, self.version) = (path, version) }

  /// When somebody has last written the file behind this path. A slow drive takes its time to answer.
  static func version(of path: String) -> Date? {
    let file = URL(filePath: path).resolvingSymlinksInPath()
    return try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
  }

  var isRunning: Bool { state.withLock { if case .running = $0 { true } else { false } } }

  var failure: (any Error)? {
    state.withLock { if case .failed(let error, _) = $0 { error } else { nil } }
  }

  func end(_ failure: (any Error)?) {
    state.withLock { $0 = failure.map { .failed($0, at: .now) } ?? .done }
  }

  /// Somebody has written the file anew after it could not be read.
  func isOutdated(by version: Date?) -> Bool { failure != nil && version != self.version }

  func hasFailed(before time: ContinuousClock.Instant) -> Bool {
    state.withLock { if case .failed(_, let end) = $0 { end < time } else { false } }
  }
}
