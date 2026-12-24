import Foundation

@MainActor final class Watchdog {
  let policy: CrashRecovery
  private var worker: Process?
  private var pending: Task<Void, Never>?

  private let launch: (_ testPID: pid_t?) throws -> Process

  init(
    recovered: Bool, launch: @escaping (_ testPID: pid_t?) throws -> Process = Watchdog.waitingChild
  ) {
    policy = CrashRecovery(restartedAt: recovered ? .now : nil)
    self.launch = launch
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

  /// Also replaces a child that somebody ended while tiling stayed on.
  func start(testPID: pid_t?) {
    guard worker?.isRunning != true, pending == nil else { return }
    pending = Task {
      do { try await Task.sleep(for: policy.delay()) } catch { return }
      guard !Task.isCancelled else { return }
      pending = nil
      do { worker = try launch(testPID) } catch {
        NSLog("Crash recovery failed to start: %@", error.localizedDescription)
      }
    }
  }

  /// A second copy of this app that waits for the end of this process.
  private nonisolated static func waitingChild(testPID: pid_t?) throws -> Process {
    let child = Process()
    child.executableURL = Bundle.main.executableURL
    child.arguments =
      ["--watch-parent", String(getpid())] + (testPID.map { ["--test", String($0)] } ?? [])
    child.standardInput = FileHandle.nullDevice
    try child.run()
    return child
  }
}
