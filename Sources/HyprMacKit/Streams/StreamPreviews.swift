import AppKit

@MainActor
final class StreamPreviews {
  private var active: [String: StreamPreview] = [:]
  private var timer: DispatchSourceTimer?
  private(set) var revealed = 0
  private(set) var timeouts = 0
  var count: Int { active.count }

  func frame(_ id: String) -> CGRect? {
    active[id]?.presentationFrame
  }

  func cancelAll() {
    for id in active.keys { cancel(id) }
  }

  func cancel(_ id: String) {
    active.removeValue(forKey: id)?.hide()
    if active.isEmpty {
      timer?.cancel()
      timer = nil
    }
  }

  /// Never wait for a capture. Give a prepared panel one refresh before the first AX write.
  func present(
    _ snapshot: CGImage, window: NativeWindow, target: CGRect, animation: Animation
  ) async -> StreamPreview? {
    guard let top = NSScreen.screens.first?.frame.maxY,
      let actual = StreamScene.current.uncoveredFrame(
        number: window.number, pid: window.pid,
        titleBarHeight: NSWindow.frameRect(forContentRect: .zero, styleMask: .titled).height),
      let screen = NSScreen.screens.first(where: {
        $0.visibleFrame.topLeftCoordinates(top: top).contains(actual)
      })
    else {
      cancel(window.id)
      return nil
    }
    let area = screen.visibleFrame.topLeftCoordinates(top: top)
    let from = frame(window.id) ?? actual
    let existing = active.values.first { $0.panel.area == area }?.panel
    guard let panel = existing ?? StreamPanel(screen: screen, area: area),
      let motion = StreamMotion(
        from: from, to: target, in: area, animation: animation,
        fps: screen.maximumFramesPerSecond, now: CACurrentMediaTime())
    else {
      cancel(window.id)
      return nil
    }

    let preview = StreamPreview(
      window: window, panel: panel, motion: motion, target: target)
    let previous = active.updateValue(preview, forKey: window.id)
    preview.show(
      snapshot, from: from, covering: actual, curve: animation.curve, replacing: previous)
    schedule()
    var misses = 0
    while active[window.id] === preview {
      if Task.isCancelled { break }
      let now = CACurrentMediaTime()
      switch motion.readiness(at: now, visible: preview.visible, misses: misses) {
      case .ready: return preview
      case .fallback:
        cancel(window.id)
        return nil
      case .wait(let delay):
        if now >= motion.start { misses += 1 }
        try? await Task.sleep(for: .seconds(delay))
      }
    }
    if active[window.id] === preview { cancel(window.id) }
    return nil
  }

  func finish(_ id: String, preview: StreamPreview, actual: CGRect?) {
    guard active[id] === preview else { return }
    guard actual?.matches(preview.handoff.target) == true else { return cancel(id) }
    preview.completed = true
    if let frame = StreamScene.current.frame(number: preview.number, pid: preview.pid) {
      preview.maskWindow(at: frame)
    }
    schedule()
  }

  /// A completed AX write may precede the last visible WindowServer update.
  private func schedule() {
    timer?.cancel()
    let now = CACurrentMediaTime()
    var next: Double?
    var frames: [CGWindowID: CGRect] = [:]
    if active.values.contains(where: { $0.handoff.end <= now }) {
      let scene = StreamScene.current
      for preview in active.values {
        if let frame = scene.frame(number: preview.number, pid: preview.pid) {
          frames[preview.number] = frame
          preview.maskWindow(at: frame)
        }
      }
    }
    for (id, preview) in active {
      let neighbors = active.values.filter { $0 !== preview && $0.panel === preview.panel }
      let paths = neighbors.map { other in
        frames[other.number].map { WindowTransition(from: $0, to: other.handoff.target) }
      }
      switch preview.handoff.action(
        at: now, completed: preview.completed, observed: frames[preview.number], neighbors: paths)
      {
      case .reveal:
        revealed += 1
        cancel(id)
      case .timeout:
        timeouts += 1
        cancel(id)
      case .wait(let delay):
        next = min(next ?? delay, delay)
      }
    }
    guard let next else { return }
    let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
    timer.schedule(deadline: .now() + max(0, now + next - CACurrentMediaTime()))
    timer.setEventHandler { [weak self] in self?.schedule() }
    timer.activate()
    self.timer = timer
  }

}
