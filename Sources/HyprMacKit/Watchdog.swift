import Foundation

@MainActor final class Watchdog {
  let policy: CrashRecovery
  private var worker: Process?
  private var pending: Task<Void, Never>?

  init(recovered: Bool) {
    policy = CrashRecovery(restartedAt: recovered ? .now : nil)
  }

  var status: String {
    if pending != nil { return "cooldown" }
    return worker?.isRunning == true ? "armed" : "off"
  }

  func stop() {
    pending?.cancel()
    pending = nil
    if let worker, worker.isRunning { worker.terminate() }
    worker = nil
  }

  func start(testPID: pid_t?) {
    guard worker == nil, pending == nil, let executable = Bundle.main.executableURL else { return }
    pending = Task {
      do { try await Task.sleep(for: policy.delay()) } catch { return }
      guard !Task.isCancelled else { return }
      pending = nil
      let child = Process()
      child.executableURL = executable
      child.arguments =
        ["--watch-parent", String(getpid())] + (testPID.map { ["--test", String($0)] } ?? [])
      child.standardInput = FileHandle.nullDevice
      do {
        try child.run()
        worker = child
      } catch {
        NSLog("Crash recovery failed to start: %@", error.localizedDescription)
      }
    }
  }
}
