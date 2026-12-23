/// Work for later, at most one per name. A new one replaces the last one of the same name.
@MainActor final class Timers {
  private var tasks: [String: Task<Void, Never>] = [:]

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
