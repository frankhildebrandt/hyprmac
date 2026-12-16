import AppKit
import ScreenCaptureKit

@MainActor
final class WindowStreams {
  private var sources: [String: WindowStream] = [:]
  private var panels: [StreamPanel] = []
  private var permission = "idle"
  private let preflight: () -> Bool
  let previews = StreamPreviews()
  var needsScreenAccess: Bool { permission == "denied" }

  init(preflight: @escaping () -> Bool = CGPreflightScreenCaptureAccess) {
    self.preflight = preflight
  }

  /// Discard the previous scene before the debounced AX rescan.
  func observeDisplays(workspace: NotificationCenter, application: NotificationCenter) {
    workspace.addObserver(
      self, selector: #selector(stop), name: NSWorkspace.activeSpaceDidChangeNotification,
      object: nil)
    application.addObserver(
      self, selector: #selector(stop), name: NSApplication.didChangeScreenParametersNotification,
      object: nil)
  }

  /// Select sources once for the whole layout and submit all previews before starting AX jobs.
  func prepare(
    _ windows: [String: NativeWindow], changes: [String: CGRect], animation: Animation
  ) -> [String: StreamPreview] {
    guard !windows.isEmpty else {
      stop()
      return [:]
    }
    guard preflight() else {
      stop()
      permission = "denied"
      return [:]
    }
    permission = "granted"
    let scene = StreamScene.current
    let frames = windows.compactMapValues { scene.frame(number: $0.number, pid: $0.pid) }
    panels = StreamPanel.prepare(for: Array(frames.values), reusing: panels)
    update(windows.filter { frames[$0.key] != nil })
    guard !changes.isEmpty else { return [:] }
    return previews.begin(
      changes, windows: windows, scene: scene, panels: panels, animation: animation,
      image: { sources[$0]?.frame.image })
  }

  func status(apps: Set<String>) -> Object {
    [
      "apps": apps.sorted(), "permission": permission,
      "active": sources.values.count { !$0.failed },
      "ready": sources.values.count { $0.frame.ready },
      "failed": sources.values.count { $0.failed },
      "panels": panels.count,
      "presenting": previews.count, "revealed": previews.revealed, "timeouts": previews.timeouts,
    ]
  }

  @objc func stop() {
    previews.cancelAll()
    panels.removeAll()
    for source in sources.values { source.stop() }
    sources.removeAll()
    permission = "idle"
  }

  private func update(_ windows: [String: NativeWindow]) {
    for id in sources.keys where windows[id] == nil {
      previews.cancel(id)
      sources.removeValue(forKey: id)?.stop()
    }

    let added = windows.filter { sources[$0.key] == nil }
    guard !added.isEmpty else { return }
    var pending: [String: WindowStream] = [:]
    for id in added.keys {
      let source = WindowStream { [weak previews] in previews?.cancel(id) }
      pending[id] = source
      sources[id] = source
    }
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
