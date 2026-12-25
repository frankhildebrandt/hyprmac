import Dispatch

/// Runs work that waits for other threads, such as reading a movie, on threads of its own. The shared ones of Swift
/// are few, and the work for which it waits may need one of them.
final class BlockingExecutor: TaskExecutor {
  private let queue = DispatchQueue(
    label: "HyprAvatar.blocking", qos: .userInitiated, attributes: .concurrent)

  func enqueue(_ job: consuming ExecutorJob) {
    let job = UnownedJob(job)
    queue.async { job.runSynchronously(on: self.asUnownedTaskExecutor()) }
  }
}
