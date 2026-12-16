import ScreenCaptureKit

@MainActor
final class WindowStreams {
  private var sources: [String: WindowStream] = [:]
  private var permission = "idle"

  func status(apps: Set<String>) -> Object {
    [
      "apps": apps.sorted(), "permission": permission,
      "active": sources.values.count { !$0.failed },
      "ready": sources.values.count { $0.frame.ready },
      "failed": sources.values.count { $0.failed },
    ]
  }

  func stop() {
    for source in sources.values { source.stop() }
    sources.removeAll()
    permission = "idle"
  }

  func update(_ windows: [String: NativeWindow]) {
    guard !windows.isEmpty else { return stop() }
    guard CGPreflightScreenCaptureAccess() else {
      stop()
      permission = "denied"
      return
    }
    permission = "granted"
    for id in sources.keys where windows[id] == nil {
      sources.removeValue(forKey: id)?.stop()
    }

    let added = windows.filter { sources[$0.key] == nil }
    guard !added.isEmpty else { return }
    let pending = added.mapValues { _ in WindowStream() }
    sources.merge(pending) { old, _ in old }
    Task {
      let content = try? await SCShareableContent.excludingDesktopWindows(
        true, onScreenWindowsOnly: true)
      for (id, source) in pending {
        guard sources[id] === source, let window = added[id] else { continue }
        source.start(
          content?.windows.first {
            $0.windowID == window.number && $0.isOnScreen
              && $0.owningApplication?.processID == window.pid
              && $0.owningApplication?.bundleIdentifier == window.bundle
          })
      }
    }
  }
}
