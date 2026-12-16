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

  func begin(
    _ changes: [String: CGRect], windows: [String: NativeWindow], scene: StreamScene,
    panels: [StreamPanel], animation: Animation, image: (String) -> CGImage?
  ) -> [String: StreamPreview] {
    let batch = StreamBatch(
      changes: changes, windows: windows, scene: scene, panels: panels, animation: animation,
      active: active, image: image)
    let timing = StreamSchedule(
      frameRates: batch.tiles.values.map { $0.panel.fps }, now: CACurrentMediaTime())
    var prepared: [String: StreamPreview] = [:]
    CATransaction.begin()
    CATransaction.setDisableActions(true)
    for id in changes.keys {
      guard let tile = batch.tiles[id] else {
        cancel(id)
        continue
      }
      let from = frame(id) ?? tile.actual
      guard
        let motion = StreamMotion(
          from: from, to: tile.target, in: tile.panel.area, animation: animation, schedule: timing)
      else {
        cancel(id)
        continue
      }
      let preview = StreamPreview(
        window: tile.window, panel: tile.panel, motion: motion, target: tile.target)
      let previous = active.updateValue(preview, forKey: id)
      preview.show(
        tile.image, from: from, covering: tile.actual, curve: animation.curve, replacing: previous)
      prepared[id] = preview
    }
    CATransaction.commit()
    CATransaction.flush()
    checkHandoffs()
    return prepared
  }

  func ready(_ id: String, _ prepared: StreamPreview?) async -> StreamPreview? {
    guard let preview = prepared else { return nil }
    let motion = preview.motion
    while active[id] === preview {
      if Task.isCancelled { break }
      let now = CACurrentMediaTime()
      let state = motion.readiness(at: now, visible: preview.visible) {
        preview.presentationFrame != nil && preview.panel.confirmedOnScreen()
      }
      switch state {
      case .ready where CACurrentMediaTime() < preview.handoff.end: return preview
      case .ready, .fallback:
        cancel(id)
        return nil
      case .wait(let delay):
        try? await Task.sleep(for: .seconds(delay))
      }
    }
    if active[id] === preview { cancel(id) }
    return nil
  }

  func finish(_ id: String, preview: StreamPreview, actual: CGRect?) {
    guard active[id] === preview else { return }
    guard actual?.matches(preview.handoff.target) == true else { return cancel(id) }
    preview.completed = true
    scheduleCheck(after: 0)
  }

  /// A completed AX write may precede the last visible WindowServer update.
  private func checkHandoffs() {
    timer?.cancel()
    var next: Double?
    var frames: [CGWindowID: CGRect] = [:]
    if active.values.contains(where: \.completed) {
      let scene = StreamScene.current
      for preview in active.values {
        if let frame = scene.frame(number: preview.number, pid: preview.pid) {
          frames[preview.number] = frame
          preview.maskWindow(at: frame)
        }
      }
    }
    let now = CACurrentMediaTime()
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
    if let next { scheduleCheck(after: max(0, now + next - CACurrentMediaTime())) }
  }

  /// Collect AX confirmations from the same run loop turn in a single WindowServer query.
  private func scheduleCheck(after delay: Double) {
    timer?.cancel()
    let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
    timer.schedule(deadline: .now() + delay)
    timer.setEventHandler { [weak self] in self?.checkHandoffs() }
    timer.activate()
    self.timer = timer
  }
}
