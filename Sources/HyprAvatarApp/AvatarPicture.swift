import Foundation
import HyprIPC
import Synchronization

extension AvatarRuntime {
  /// Wait on the connection's own queue while WebKit draws, then save the picture.
  nonisolated func savedPicture() throws -> Message {
    dispatchPrecondition(condition: .notOnQueue(.main))
    let result = Mutex<Result<String, any Error>>(
      .failure(CommandError("The stage did not answer")))
    let ready = DispatchSemaphore(value: 0)
    let task = Task { @MainActor in
      let saved: Result<String, any Error>
      do { saved = .success(try await self.savePicture()) } catch { saved = .failure(error) }
      result.withLock { $0 = saved }
      ready.signal()
    }
    if ready.wait(timeout: .now() + 4) == .timedOut { task.cancel() }
    return ["file": try result.withLock { try $0.get() }]
  }
}
