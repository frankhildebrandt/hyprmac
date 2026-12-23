import Foundation
import HyprIPC
import Synchronization

/// Reads pictures, movies and documents in the background, so that neither the stage nor a client waits for them.
final class PictureIntake: Sendable {
  private struct Work {
    var running: Set<String> = []
    /// Copies by the path of their original. They wait for the command that shows them.
    var ready: [String: [String]] = [:]
  }

  let store: PictureStore
  private let work = Mutex(Work())
  private let queue = OperationQueue()

  init(_ store: PictureStore) {
    self.store = store
    queue.maxConcurrentOperationCount = 4
    queue.qualityOfService = .userInitiated
  }

  /// Wait a moment for the files. A client gives up after five seconds, so more work asks for another try.
  /// The command itself names what cannot be read.
  func prepare(
    _ paths: [String], patience: Duration, read: @escaping @Sendable (String) throws -> [String]
  ) throws {
    let paths = Set(paths)
    for path in paths where work.withLock({ $0.running.insert(path).inserted }) {
      queue.addOperation {
        let sources = try? read(path)
        self.work.withLock {
          $0.running.remove(path)
          $0.ready[path] = sources
        }
      }
    }
    let deadline = ContinuousClock.now + patience
    while let path = work.withLock({ $0.running.first(where: paths.contains) }) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing \(path). Send the same command again in a few seconds.")
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
  }

  /// The prepared copy, or a new one if nobody has prepared it.
  func take(_ path: String) throws -> String {
    try claim(path)?.first ?? store.take(path)
  }

  func takePages(_ path: String) throws -> [String] {
    try claim(path) ?? store.takePages(path)
  }

  private func claim(_ path: String) -> [String]? {
    work.withLock { $0.ready.removeValue(forKey: path) }
  }

  /// Remove what nobody shows and nobody waits for.
  func keep(only sources: Set<String>) {
    store.keep(only: work.withLock { $0.ready.values.reduce(sources) { $0.union($1) } })
  }
}
