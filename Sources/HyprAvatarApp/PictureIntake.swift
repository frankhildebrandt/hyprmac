import Foundation
import HyprIPC
import Synchronization

/// Reads pictures, movies and documents in the background, so that neither the stage nor a client waits for them.
final class PictureIntake: Sendable {
  private struct Work {
    /// Running ones, and failed ones until somebody has got the reason.
    var readings: [String: PictureReading] = [:]
    /// Copies by the path of their original. They wait for the command that shows them.
    var ready: [String: [String]] = [:]
  }

  let store: PictureStore
  /// How long a client may take to come back for the reason of a failure.
  private let memory: Duration
  private let work = Mutex(Work())
  let queue = OperationQueue()

  init(_ store: PictureStore, memory: Duration = .seconds(60)) {
    (self.store, self.memory) = (store, memory)
    queue.maxConcurrentOperationCount = 4
    queue.qualityOfService = .userInitiated
  }

  /// Wait a moment for the files. A client gives up after five seconds, so more work asks for another try.
  /// What cannot be read is an error, also if that turned out only after an earlier try.
  func prepare(
    _ paths: [String], patience: Duration, read: @escaping @Sendable (String) throws -> [String]
  ) throws {
    let readings = paths.map { reading($0, read) }
    let deadline = ContinuousClock.now + patience
    while let late = readings.first(where: \.isRunning) {
      guard ContinuousClock.now < deadline else {
        throw CommandError(
          "HyprAvatar is still preparing \(late.path). Send the same command again in a few seconds."
        )
      }
      Thread.sleep(forTimeInterval: 0.02)
    }
    guard let failure = readings.lazy.compactMap(\.failure).first else { return }
    work.withLock { work in
      for reading in readings where work.readings[reading.path] === reading {
        work.readings[reading.path] = nil
      }
    }
    throw failure
  }

  /// Join the pass that is already there, or start one.
  private func reading(
    _ path: String, _ read: @escaping @Sendable (String) throws -> [String]
  ) -> PictureReading {
    let version = PictureReading.version(of: path)
    let (reading, isNew) = work.withLock { work in
      let past = ContinuousClock.now - memory
      work.readings = work.readings.filter { !$0.value.hasFailed(before: past) }
      if let known = work.readings[path], !known.isOutdated(by: version) { return (known, false) }
      let reading = PictureReading(path, version: version)
      work.readings[path] = reading
      return (reading, true)
    }
    if isNew { queue.addOperation { [self] in run(reading, read) } }
    return reading
  }

  private func run(_ reading: PictureReading, _ read: (String) throws -> [String]) {
    do {
      let sources = try read(reading.path)
      work.withLock {
        $0.ready[reading.path] = sources
        $0.readings[reading.path] = nil
      }
      reading.end(nil)
    } catch { reading.end(error) }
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

  /// Remove what nobody shows and nobody waits for. A running pass may already have saved a part of its files, so
  /// the next call after it tidies up.
  func keep(only sources: Set<String>) {
    work.withLock { work in
      guard !work.readings.values.contains(where: \.isRunning) else { return }
      store.keep(only: work.ready.values.reduce(sources) { $0.union($1) })
    }
  }
}
