import AppKit
import HyprIPC

extension Host {
  /// Answer a client on its own queue. Reading all windows and apps can take long, so meanwhile
  /// the main thread stays free for tiling and menus. The windows come last, because their IDs
  /// replace the ones that an overlapping request has just handed out.
  nonisolated func answer(_ args: [String]) throws -> Object {
    guard args == ["launcher.list"] else {
      return try DispatchQueue.main.sync { try execute(args) }
    }
    let apps = LauncherEntry.apps()
    let found = DispatchQueue.main.sync { launcher.query(in: self) }.windows()
    return DispatchQueue.main.sync { launcher.list(found, apps: apps, in: self) }
  }

  func execute(_ args: [String]) throws -> Object {
    let command = try Command.parse(args)
    if let update = try UpdateCommand(args, domain: "app") {
      return try AppUpdates.shared.perform(update)
    }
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
    case "app.new_terminal", TerminalToolCommand.action.name:
      guard let action = try TerminalWindowCommand(args) else {
        throw CommandError("Invalid HyprTerm request")
      }
      let launch = try TerminalLaunch(session: Paths.test)
      Task {
        do {
          try await launch.openWindow(action)
        } catch { diagnostics.failure = error.localizedDescription }
      }
    case "app.close_terminal":
      let pid = try TerminalLaunch.activePID(session: Paths.test)
      Task {
        do {
          try await TerminalWindowCommand.close.send(to: pid)
        } catch { diagnostics.failure = error.localizedDescription }
      }
    case "app.quit":
      DispatchQueue.main.async { self.quit() }
    case "config.reload": try reload()
    case "app.open": try openApp(args[1])
    case "launcher.show": launcher.toggle(in: self)
    case "launcher.list":
      return launcher.list(
        launcher.query(in: self).windows(), apps: LauncherEntry.apps(), in: self)
    case "window.activate": try activate(args[1])
    case NamedAction.run: perform(try settings.action(args[1]).steps)
    case "workspace.set_rule", "workspace.clear_rule", "workspace.set_apps", "workspace.clear_apps":
      try settings.apply(args)
      applyWorkspaceRules()
    case "animation.stream", "animation.live_resize":
      let apps =
        command.name == "animation.stream" ? \Settings.streamApps : \Settings.liveResizeApps
      if args[2] == "true" {
        settings[keyPath: apps].insert(args[1])
      } else {
        settings[keyPath: apps].remove(args[1])
      }
      apply()
    case "desktop.preview":
      settings.dragPreview = args[1] == "true"
    case "desktop.enable":
      if args[1] == "true", !AXIsProcessTrusted() {
        throw CommandError("Accessibility permission required")
      }
      if testPID == nil { try keys.replace(args[1] == "true" ? settings.bindings : [:]) }
      enabled = args[1] == "true"
      diagnostics.failure = nil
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
      let step = WorkspaceStep(rawValue: command.name)
      let previous = desktop.name
      if command.name == "desktop.reveal" {
        try revealDesktop(args[1])
      } else {
        try desktop.execute(
          args, frames: targets, gap: settings.gap, minimums: minimums,
          excluding: step != nil || command.name == "layout.ratio" ? excluded : [])
        if step != nil && previous == desktop.name { break }
        apply()
      }
      let shouldRaise =
        step != nil || command.name.hasSuffix(".focus")
        || ["window.swap", "window.move_monitor"].contains(command.name)
        || (command.name == "window.maximize" && args[2] != "off" && desktop.current.maximized)
      if shouldRaise, let id = desktop.current.focus, let window = native[id],
        !window.minimized, !desktop.hidden.contains(id), !suspended.contains(id)
      {
        window.raise()
      }
    }
    history.record(command.name, arguments: Array(args.dropFirst()))
    return ["accepted": true]
  }
}
