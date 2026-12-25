/// A local model can hang or get lost in repetitions. The spoken text must not wait for it.
package enum ModelDeadline {
  package static func run(
    within limit: Duration = .seconds(20), _ work: @escaping @Sendable () async throws -> String
  ) async throws -> String {
    try await withThrowingTaskGroup(of: String.self) { group in
      group.addTask(operation: work)
      group.addTask {
        try await Task.sleep(for: limit)
        throw VoiceFailure.timeout
      }
      defer { group.cancelAll() }
      guard let text = try await group.next() else { throw CancellationError() }
      return text
    }
  }
}
