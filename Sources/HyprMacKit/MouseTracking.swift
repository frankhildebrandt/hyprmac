import AppKit

extension WindowEvents {
  private func window(at point: CGPoint, in host: Host) -> NativeWindow? {
    let id = host.window(at: point) ?? WindowDrag.nearestEdge(to: point, frames: host.targets)
    return id.flatMap { host.native[$0] }
  }

  private func movingWindow(at point: CGPoint, in host: Host) -> WindowDrag? {
    guard let window = window(at: point, in: host), host.jobs[window.id] == nil else { return nil }
    return window.drag.moving(to: window.presentedFrame, under: point)
  }

  func track(_ window: NativeWindow?, in host: Host) {
    press(
      window?.drag,
      canStartOnHold: { [weak host] in
        guard let host, let window else { return false }
        return host.enabled && host.mouseDown && host.jobs[window.id] == nil
      },
      onHold: { [weak host] drag in
        guard let host else { return }
        host.feedback.start(drag, host: host)
      })
  }

  func moved(_ element: AXUIElement, in host: Host) {
    guard host.testPID == nil, host.enabled, !host.updatingDisplays, host.feedback.grabbed == nil,
      host.mouseDown,
      let window = host.native.values.first(where: { CFEqual($0.element, element) }),
      host.targets[window.id] != nil, host.jobs[window.id] == nil,
      let point = CGEvent(source: nil)?.location, let frame = window.presentedFrame,
      recover(window.drag, frame: frame, at: point), let drag
    else { return }
    host.feedback.start(drag, host: host)
  }

  func mouseMonitor(for host: Host) -> Any? {
    var lastHover: String?
    return NSEvent.addGlobalMonitorForEvents(matching: [
      .mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged,
    ]) { [weak self, weak host] event in
      guard let self, let host, host.enabled, !host.updatingDisplays,
        let point = event.cgEvent?.location ?? CGEvent(source: nil)?.location
      else { return }
      switch event.type {
      case .leftMouseDown:
        track(window(at: point, in: host), in: host)
        return
      case .leftMouseDragged:
        if beginDrag(recovering: movingWindow(at: point, in: host)) != nil, let drag {
          host.feedback.start(drag, host: host)
        }
        host.feedback.pointer = point
        return
      case .leftMouseUp:
        host.feedback.stop()
        release(at: point)
        changed()
        return
      default: break
      }
      guard host.settings.focusMouse, !host.launcher.isOpen else { return }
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

extension NativeWindow {
  fileprivate var drag: WindowDrag { WindowDrag(id: id, start: frame) }
}
