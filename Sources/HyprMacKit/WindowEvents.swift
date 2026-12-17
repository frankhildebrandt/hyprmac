import AppKit

@MainActor final class WindowEvents {
  private var observers: [pid_t: AXObserver] = [:]
  private var delayed: Task<Void, Never>?
  private var mouse: Any?
  var testGestures: [any DispatchSourceSignal] = []
  private var lastHover: String?
  private var pressed: WindowDrag?
  var drag: WindowDrag?

  func press(_ window: WindowDrag?) {
    pressed = window
  }

  func beginDrag() -> String? {
    guard let pressed else { return nil }
    drag = pressed
    self.pressed = nil
    return pressed.id
  }

  func release(at point: CGPoint) {
    if let pressed { drag = pressed }
    if drag?.release == nil { drag?.release = point }
    pressed = nil
  }

  func start(_ host: Host) {
    host.streams.observeDisplays(
      workspace: NSWorkspace.shared.notificationCenter, application: .default)
    for name in [
      NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification,
      NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
      NSWorkspace.didActivateApplicationNotification,
    ] {
      NSWorkspace.shared.notificationCenter.addObserver(
        self, selector: #selector(changed), name: name, object: nil)
    }
    let center = NSWorkspace.shared.notificationCenter
    for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
      center.addObserver(host, selector: #selector(Host.willSleep), name: name, object: nil)
    }
    for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
      center.addObserver(host, selector: #selector(Host.didWake), name: name, object: nil)
    }
    center.addObserver(
      host, selector: #selector(Host.spacesChanged),
      name: NSWorkspace.activeSpaceDidChangeNotification, object: nil)
    NotificationCenter.default.addObserver(
      host, selector: #selector(Host.displaysChanged),
      name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
    if host.testPID != nil { installTestGestures(host) }
    if host.testPID == nil {
      mouse = NSEvent.addGlobalMonitorForEvents(matching: [
        .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
      ]) { [weak self, weak host] event in
        guard let self, let host, host.enabled, !host.updatingDisplays,
          let point = event.cgEvent?.location
        else { return }
        switch event.type {
        case .leftMouseDown:
          let id = host.window(at: point) ?? WindowDrag.nearestEdge(to: point, frames: host.targets)
          let window = id.flatMap { host.native[$0] }
          press(window.map { WindowDrag(id: $0.id, start: $0.frame) })
          return
        case .leftMouseDragged:
          if beginDrag() != nil, let drag { host.feedback.start(drag, host: host) }
          host.feedback.pointer = point
          return
        case .leftMouseUp:
          host.feedback.stop()
          release(at: point)
          changed()
          return
        default: break
        }
        guard host.settings.focusMouse else { return }
        let hit = host.window(at: point)
        if lastHover != hit {
          lastHover = hit
          if let hit, host.desktop.current.focus != hit {
            host.performCommand(["window.focus", hit])
          }
        }
      }
    }
  }

  @objc func changed() {
    delayed?.cancel()
    delayed = Task {
      do { try await Task.sleep(for: .milliseconds(140)) } catch { return }
      (NSApp.delegate as? Host)?.refresh()
    }
  }

  func watch(_ pids: Set<pid_t>) {
    for (pid, observer) in observers where !pids.contains(pid) {
      CFRunLoopRemoveSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
      observers[pid] = nil
    }
    for pid in pids where observers[pid] == nil {
      var observer: AXObserver?
      guard
        AXObserverCreate(
          pid,
          { _, _, _, _ in
            MainActor.assumeIsolated { (NSApp.delegate as? Host)?.events.changed() }
          }, &observer) == .success, let observer
      else { continue }
      let app = AXUIElementCreateApplication(pid)
      AXUIElementSetMessagingTimeout(app, 0.12)
      CFRunLoopAddSource(CFRunLoopGetMain(), AXObserverGetRunLoopSource(observer), .commonModes)
      observers[pid] = observer
      Task {
        var notifications = WindowNotifications()
        var retried = false
        while observers[pid] === observer {
          let retry = notifications.register { event in
            AXObserverAddNotification(observer, app, event as CFString, nil)
          }
          if !retry {
            if retried { changed() }
            return
          }
          retried = true
          try? await Task.sleep(for: .milliseconds(300))
        }
      }
    }
  }
}
