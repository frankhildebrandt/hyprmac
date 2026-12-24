import Foundation
import Synchronization

/// Wait for asynchronous work on a thread that may block. A failure and a delay are errors. Without a patience it
/// takes as long as it takes.
func waitFor<Value: Sendable>(
  patience: Double = .infinity, priority: TaskPriority? = nil, orThrow late: any Error,
  _ work: @escaping @Sendable () async throws -> Value
) throws -> Value {
  let result = Mutex<Result<Value, any Error>>(.failure(late))
  let done = DispatchSemaphore(value: 0)
  let task = Task.detached(priority: priority) {
    let value: Result<Value, any Error>
    do { value = .success(try await work()) } catch { value = .failure(error) }
    result.withLock { $0 = value }
    done.signal()
  }
  guard done.wait(timeout: .now() + patience) == .success else {
    task.cancel()
    throw late
  }
  return try result.withLock { try $0.get() }
}
