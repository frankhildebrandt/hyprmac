import AppKit

@MainActor public final class Host: NSObject, NSApplicationDelegate {
  let watchdog: Watchdog
  public init(recovered: Bool = false) {
    watchdog = Watchdog(recovered: recovered)
    super.init()
  }

  var server: LocalServer?
  var enabled = false
  var resumeTiling = false
  var testPID: pid_t?
  var failure: String?
  var desktop = Desktop()
  var recovery = DisplayRecovery()
  var displayRevision = 0
  var edgeScan: Task<Void, Never>?
  var displayRetry: Task<Void, Never>?
  var updatingDisplays = false
  var suspended = Set<String>()
  var settings = Settings()
  let keys = HotKeys()
  let events = WindowEvents()
  let streams = WindowStreams()
  var history = EventLog()
  var loaded = false
  let watcher = ConfigWatch()
  var configError = ""
  var scanning = false
  var rescan = false
  var startupAttempts = 0
  var native: [String: NativeWindow] = [:]
  var targets: [String: CGRect] = [:]
  var minimums: [String: CGSize] = [:]
  var jobs: [String: Task<Void, Never>] = [:]
  var owned = Set<String>()
  let state = StateStore(url: Paths.directory.appendingPathComponent("state.json"))
  var saveTask: Task<Void, Never>?
  var pending = Set<String>()
  let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

  public func applicationDidFinishLaunching(_ notification: Notification) {
    if Paths.test != nil {
      let args = Array(CommandLine.arguments.dropFirst(watchdog.policy.restartedAt == nil ? 1 : 3))
      guard args.count == 2, args[0] == "--test", let pid = pid_t(args[1]), pid > 1 else { exit(1) }
      testPID = pid
    }
    do {
      server = try LocalServer(directory: Paths.directory) { [weak self] line in
        DispatchQueue.main.sync {
          RPC.reply(line, mcp: false) { args in
            guard let self else { throw CommandError("Server stopping") }
            return try self.execute(args)
          }
        }
      }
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

  public func applicationWillTerminate(_ notification: Notification) {
    guard loaded else { return }
    watchdog.stop()
    enabled = false
    restore()
    saveTask?.cancel()
    save()
    server?.stop()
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
      failure = error.localizedDescription
    }
  }

  func scheduleSave() {
    saveTask?.cancel()
    saveTask = Task {
      do { try await Task.sleep(for: .milliseconds(180)) } catch { return }
      save()
    }
  }

  func execute(_ args: [String]) throws -> Object {
    let command = try Command.parse(args)
    switch command.name {
    case "desktop.status": return status()
    case "events.since": return try history.since(args[1])
    case "app.permissions", "app.screen_permissions":
      let section = command.name == "app.permissions" ? "Accessibility" : "ScreenCapture"
      guard
        let url = URL(
          string: "x-apple.systempreferences:com.apple.preference.security?Privacy_" + section),
        NSWorkspace.shared.open(url)
      else {
        throw CommandError("Cannot open privacy settings")
      }
    case "app.login":
      try LoginItem.set(args[1] == "true")
    case "app.quit":
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { self.quit() }
    case "config.reload": try reload()
    case "animation.stream", "animation.live_resize":
      let apps =
        command.name == "animation.stream" ? \Settings.streamApps : \Settings.liveResizeApps
      if args[2] == "true" {
        settings[keyPath: apps].insert(args[1])
      } else {
        settings[keyPath: apps].remove(args[1])
      }
      apply()
    case "desktop.enable":
      if args[1] == "true", !AXIsProcessTrusted() {
        throw CommandError("Accessibility permission required")
      }
      if testPID == nil { try keys.replace(args[1] == "true" ? settings.bindings : [:]) }
      enabled = args[1] == "true"
      failure = nil
      resumeTiling = enabled
      save()
      updateIcon()
      startupAttempts = enabled ? 3 : 0
      if enabled {
        watchdog.start(testPID: testPID)
        refresh()
      } else {
        watchdog.stop()
        pauseDisplayWork()
        events.watch([])
        restore()
      }
      history.record(command.name, arguments: [args[1]])
      return ["enabled": enabled]
    case "desktop.refresh":
      streams.stop()
      targets.removeAll()
      minimums.removeAll()
      refresh()
    default:
      guard enabled else { throw CommandError("Tiling is paused") }
      guard !updatingDisplays else { throw CommandError("Waiting for displays to settle") }
      if command.name == "desktop.reveal" {
        try revealDesktop(args[1])
      } else {
        try desktop.execute(args, frames: targets)
        apply()
      }
      if command.name.hasSuffix(".focus"), let id = desktop.current.focus, let window = native[id],
        !window.minimized, !desktop.hidden.contains(id)
      {
        window.raise()
      }
    }
    history.record(command.name, arguments: Array(args.dropFirst()))
    return ["accepted": true]
  }
}
