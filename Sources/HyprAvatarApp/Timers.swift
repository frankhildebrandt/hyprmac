import Foundation

/// The time in which a talk runs: live or as fast as a film can be made.
@MainActor protocol StageClock: AnyObject {
  var now: Date { get }
  /// Work for later, at most one per name. A new one replaces the last one of the same name.
  func set(_ name: String, after seconds: Double, _ work: @escaping @MainActor () -> Void)
  func cancel(_ name: String)
}

/// The time on the wall.
@MainActor final class Timers: StageClock {
  private var tasks: [String: Task<Void, Never>] = [:]

  var now: Date { .now }

  func set(_ name: String, after seconds: Double, _ work: @escaping @MainActor () -> Void) {
    cancel(name)
    tasks[name] = Task { [weak self] in
      try? await Task.sleep(for: .seconds(seconds))
      guard !Task.isCancelled else { return }
      self?.tasks[name] = nil
      work()
    }
  }

  func cancel(_ name: String) { tasks.removeValue(forKey: name)?.cancel() }

  func cancelAll() {
    for task in tasks.values { task.cancel() }
    tasks = [:]
  }
}
