import AppKit

@MainActor final class WindowEvents {
  private var observers: [pid_t: AXObserver] = [:]
  private var delayed: Task<Void, Never>?
  private var mouse: Any?
  var testButtonDown = false
  var testGestures: [any DispatchSourceSignal] = []
  private var hold: Task<Void, Never>?
  private var pressed: WindowDrag?
  var drag: WindowDrag?

  /// Title-bar tracking can consume the intermediate mouse-dragged events.
  func press(
    _ window: WindowDrag?, canStartOnHold: @escaping () -> Bool = { true },
    onHold: ((WindowDrag) -> Void)? = nil
  ) {
    hold?.cancel()
    pressed = window
    guard let window, let onHold else { return }
    hold = Task {
      do { try await Task.sleep(for: .milliseconds(80)) } catch { return }
      if canStartOnHold(), beginDrag() != nil { onHold(window) }
    }
  }

  func beginDrag(recovering fallback: @autoclosure () -> WindowDrag? = nil) -> String? {
    hold?.cancel()
    guard pressed != nil || drag == nil || drag?.release != nil,
      let pressed = pressed ?? fallback()
    else { return nil }
    drag = pressed
    self.pressed = nil
    return pressed.id
  }

  /// AX can report movement while the title bar consumes the mouse sequence.
  func recover(_ move: WindowDrag, frame: CGRect, at point: CGPoint) -> Bool {
    guard pressed == nil || pressed?.id == move.id, move.moving(to: frame, under: point) != nil
    else { return false }
    return beginDrag(recovering: move) != nil
  }

  func release(at point: CGPoint) {
    hold?.cancel()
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
      mouse = mouseMonitor(for: host)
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
          { _, element, notification, _ in
            MainActor.assumeIsolated {
              guard let host = NSApp.delegate as? Host else { return }
              if notification as String == kAXWindowMovedNotification {
                host.events.moved(element, in: host)
              }
              host.events.changed()
            }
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
