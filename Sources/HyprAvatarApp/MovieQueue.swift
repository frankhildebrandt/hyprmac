import Foundation
import HyprIPC
import Synchronization

/// Reads long movies in the background, so that neither the stage nor a client waits for them.
final class MovieQueue: Sendable {
  private let running = Mutex<Set<String>>([])

  /// Wait a moment for the movies. A client gives up after five seconds, so a longer one asks for another try.
  func prepare(
    _ movies: [String], patience: Duration = .seconds(4), read: @escaping @Sendable (String) -> Void
  ) throws {
    for movie in movies where running.withLock({ $0.insert(movie).inserted }) {
      DispatchQueue.global(qos: .userInitiated).async {
        read(movie)
        self.running.withLock { _ = $0.remove(movie) }
      }
    }
    let deadline = ContinuousClock.now + patience
    while let movie = running.withLock({ $0.first(where: movies.contains) }) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing \(movie). Send the same command again in a few seconds.")
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
  }
}
