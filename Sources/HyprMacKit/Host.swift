import AppKit
import HyprConfig
import HyprDictation
import HyprIPC

@MainActor public final class Host: NSObject, NSApplicationDelegate {
  let watchdog: Watchdog
  public init(recovered: Bool = false) {
    watchdog = Watchdog(recovered: recovered)
    super.init()
  }

  var server: LocalServer?
  private var dictation: DictationService?
  var enabled = false
  var resumeTiling = false
  var testPID: pid_t?
  var diagnostics = HostDiagnostics()
  var desktop = Desktop()
  var recovery = DisplayRecovery()
  var displayRevision = 0
  var edgeScan: Task<Void, Never>?
  var displayRetry: Task<Void, Never>?
  var updatingDisplays = false
  var suspended = Set<String>()
  var settings = Settings()
  package let keys = HotKeys()
  let events = WindowEvents()
  let feedback = DragFeedback()
  let streams = WindowStreams()
  let launcher = Launcher()
  var history = EventLog()
  var loaded = false
  let watcher = ConfigWatch()
  var scanning = false
  var rescan = false
  var startupAttempts = 0
  var native: [String: NativeWindow] = [:]
  var targets: [String: CGRect] = [:]
  var activeTiles = Set<String>() {
    didSet {
      guard activeTiles != oldValue else { return }
      DistributedNotificationCenter.default().postNotificationName(
        Endpoint.tilingChanged(session: Paths.test), object: nil, userInfo: nil,
        deliverImmediately: true)
    }
  }
  var minimums: [String: CGSize] = [:]
  var jobs: [String: Task<Void, Never>] = [:]
  var owned = Set<String>()
  let state = StateStore(url: Paths.directory.appendingPathComponent("state.json"))
  var saveTask: Task<Void, Never>?
  var pending = Set<String>()
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

  public func applicationDidFinishLaunching(_ notification: Notification) {
    do { _ = try Paths.session(in: ProcessInfo.processInfo.environment) } catch {
      NSLog("%@", error.localizedDescription)
      exit(1)
    }
    if Paths.test != nil {
      let args = Array(CommandLine.arguments.dropFirst(watchdog.policy.restartedAt == nil ? 1 : 3))
      guard args.count == 2, args[0] == "--test", let pid = pid_t(args[1]), pid > 1 else { exit(1) }
      testPID = pid
    }
    do {
      server = try LocalServer(directory: Paths.directory) { [weak self] line in
        RPC.reply(line, mcp: false) { args in
          try DispatchQueue.main.sync {
            guard let self else { throw CommandError("Server stopping") }
            return try self.execute(args)
          }
        }
      }
      if testPID == nil { startDictation() }
      installMenu()
      if let saved = try state.load() {
        desktop = saved.desktop
        owned = saved.minimized
        resumeTiling = saved.resumeTiling
      }
      loaded = true
      events.start(self)
      if testPID == nil { try keys.install() }
      try? reload()
      try watcher.start(Paths.config) { [weak self] in try? self?.reload() }
      if resumeTiling || watchdog.policy.restartedAt != nil {
        performCommand(["desktop.enable", "true"])
      }
    } catch {
      NSLog("%@", error.localizedDescription)
      NSApp.terminate(nil)
    }
  }

  /// Tiling works without HyprVoice, so a failure here only goes to the system log.
  private func startDictation() {
    do { dictation = try DictationService() } catch {
      NSLog("Dictation service failed to start: %@", error.localizedDescription)
    }
  }

  public func applicationWillTerminate(_ notification: Notification) {
    dictation?.stop()
    guard loaded else { return }
    watchdog.stop()
    enabled = false
    restore()
    saveTask?.cancel()
    save()
    server?.stop()
  }

  public func applicationDidBecomeActive(_ notification: Notification) {
    dictation?.reset()
  }

  func quit() {
    watchdog.stop()
    enabled = false
    Task {
      for _ in 0..<30 where !pending.isEmpty { try? await Task.sleep(for: .milliseconds(50)) }
      let restoring = owned.compactMap { native[$0] }
      restore()
      for window in restoring {
        if !(await window.awaitVisibility(minimized: false)) { owned.insert(window.id) }
      }
      NSApp.terminate(nil)
    }
  }

  func save() {
    do { try state.save(desktop, minimized: owned, tiling: resumeTiling) } catch {
      diagnostics.failure = error.localizedDescription
    }
  }

  func scheduleSave() {
    saveTask?.cancel()
    saveTask = Task {
      do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
      save()
    }
  }
}
