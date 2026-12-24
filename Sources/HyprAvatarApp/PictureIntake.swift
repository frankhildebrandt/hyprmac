import Foundation
import HyprIPC
import Synchronization

/// Reads pictures, movies and documents in the background, so that neither the stage nor a client waits for them.
final class PictureIntake: Sendable {
  fileprivate struct Work {
    var running: Set<String> = []
    /// Copies by the path of their original. They wait for the command that shows them.
    var ready: [String: [String]] = [:]
    /// Why nothing could be read from a path. The next command that names it gets the reason.
    var failed: [String: any Error] = [:]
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
  /// What cannot be read is an error, also if that turned out only after an earlier try.
  func prepare(
    _ paths: [String], patience: Duration, read: @escaping @Sendable (String) throws -> [String]
  ) throws {
    for path in paths where work.withLock({ $0.begin(path) }) {
      queue.addOperation {
        let result = Result { try read(path) }
        self.work.withLock { $0.end(path, result) }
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
    let failures = work.withLock { work in
      paths.compactMap { work.failed.removeValue(forKey: $0) }
    }
    if let first = failures.first { throw first }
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

extension PictureIntake.Work {
  fileprivate mutating func begin(_ path: String) -> Bool {
    failed[path] == nil && running.insert(path).inserted
  }

  fileprivate mutating func end(_ path: String, _ result: Result<[String], any Error>) {
    running.remove(path)
    ready[path] = try? result.get()
    if case .failure(let error) = result { failed[path] = error }
  }
}
