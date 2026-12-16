import AppKit

/// Three explicit window IDs on one display. Never activate, close or terminate their apps.
@MainActor
final class LiveExperiment: NSObject {
  enum Mode: String {
    case live = "--live"
    case snapshot = "--snapshot"
    case stream = "--stream"

    func leadTime(maximumFPS: Int) -> TimeInterval {
      switch self {
      case .live: 0.15
      case .snapshot: 0.033
      case .stream: maximumFPS > 0 ? 1.0 / Double(maximumFPS) : 0.033
      }
    }
  }

  private let screen: NSScreen
  private let mode: Mode
  private let windows: [LiveWindow]
  private let stages: [(name: String, targets: [CGRect])]
  private let duration: Double
  private var snapshots: Bool { mode != .live }
  private let capture: StreamCapture?
  private var preparation: Task<Void, Never>?
  private var overlay: SnapshotOverlay?
  private var applied = false
  private var signals: [DispatchSourceSignal] = []
  private var link: CADisplayLink?
  private var revealTimer: DispatchSourceTimer?
  private var retries = 0
  private var restoring = false
  private var stage = 0
  private var motions: [Motion] = []
  private var previous: [CGRect] = []
  private var busy = Set<Int>()
  private var finished = Set<Int>()
  private var stats = LiveStats()

  init(arguments: [String], mode: Mode) {
    self.mode = mode
    capture = mode == .stream ? StreamCapture() : nil
    let ids = arguments.dropFirst(2).compactMap { CGWindowID($0) }
    let screens = NSScreen.screens
    guard arguments.count == 5, let display = Int(arguments[0]),
      (1...screens.count).contains(display),
      let ms = Int(arguments[1]), (100...2000).contains(ms), Set(ids).count == 3,
      AXIsProcessTrusted()
    else { fail("Expected \(mode.rawValue) DISPLAY MS ID1 ID2 ID3 and Accessibility access.") }
    let selected = screens[display - 1]
    let top = screens[0].frame.maxY
    func convert(_ frame: CGRect) -> CGRect {
      CGRect(x: frame.minX, y: top - frame.maxY, width: frame.width, height: frame.height)
    }
    screen = selected
    duration = Double(ms) / 1000
    windows = ids.map { LiveWindow(id: $0, display: convert(selected.frame)) }
    let area = convert(selected.visibleFrame).insetBy(dx: 0, dy: 32)
    let rows = LiveLayout(area: area).rows
    let rotated = [rows[1], rows[2], rows[0]]
    let narrower = rotated.map {
      CGRect(origin: $0.origin, size: CGSize(width: floor($0.width * 0.8), height: $0.height))
    }
    stages = [("tile", rows), ("move", rotated), ("resize", narrower)]
    super.init()
  }

  func run() {
    for number in [SIGINT, SIGTERM, SIGHUP] {
      signal(number, SIG_IGN)
      let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
      source.setEventHandler { self.restore("Interrupted") }
      source.resume()
      signals.append(source)
    }
    DispatchQueue.main.asyncAfter(deadline: .now() + 15) { self.restore("Timeout") }
    print("Display max \(screen.maximumFramesPerSecond) Hz, \(duration) s per stage")
    for window in windows { print("original \(window.id) \(window.original)") }
    preparation = Task {
      do {
        try await capture?.prepare(ids: windows.map(\.id))
        await startStage()
      } catch {
        restore("Stream failed: \(error)")
      }
    }
  }

  private func startStage() async {
    guard !restoring else { return }
    guard stage < stages.count else { return restore(nil) }
    previous = windows.compactMap(\.observed)
    guard previous.count == windows.count else { return restore("Window unavailable") }
    if stage == 0 && previous != windows.map(\.original) {
      return restore("Windows changed during setup")
    }
    let begin = CACurrentMediaTime()
    if snapshots {
      do {
        let images: [CGImage]
        if let capture {
          images = try capture.images()
        } else {
          images = try await SnapshotCapture.images(for: windows.map(\.id))
        }
        guard !restoring else { return }
        overlay = try SnapshotOverlay(
          windows: windows, frames: previous, targets: stages[stage].targets, images: images)
      } catch {
        return restore("Snapshot failed: \(error)")
      }
    }
    let lead = mode.leadTime(maximumFPS: screen.maximumFramesPerSecond)
    let start = CACurrentMediaTime() + lead
    motions = zip(previous, stages[stage].targets).map {
      Motion(from: $0, to: $1, start: start, duration: duration, curve: .ease)
    }
    stats = LiveStats()
    finished.removeAll()
    if let overlay {
      overlay.show(motions: motions)
      print(
        String(
          format: "planned_start_ms=%.2f lead_ms=%.2f flush_margin_ms=%.2f",
          (start - begin) * 1000, lead * 1000, (start - CACurrentMediaTime()) * 1000))
      retries = 0
      reveal()
    }
    link = screen.displayLink(target: self, selector: #selector(tick))
    link?.add(to: .main, forMode: .common)
  }

  @objc private func tick(_ sender: CADisplayLink) {
    let time = snapshots ? CACurrentMediaTime() : sender.targetTimestamp
    guard !restoring else { return }
    let started = time >= motions[0].start
    guard started || mode == .stream else { return }
    let final = time >= motions[0].start + duration
    if let overlay {
      if mode == .stream && busy.isEmpty && finished.isEmpty {
        guard !final else { return restore("Overlay unavailable before animation end") }
        guard overlay.readyForWindowChanges(since: motions[0].start) else { return }
      }
      if started && !final {
        let frames = overlay.presentationFrames
        if frames.count == windows.count { stats.record(now: time, observed: frames) }
      }
    } else if !final {
      let now = CACurrentMediaTime()
      let observed = windows.compactMap(\.observed)
      guard observed.count == windows.count else { return restore("Window disappeared") }
      stats.record(now: now, observed: observed)
    }
    for i in windows.indices where !busy.contains(i) && !finished.contains(i) {
      let target = snapshots ? motions[i].to : motions[i].frame(at: time)
      busy.insert(i)
      Task { await write(target, at: i, final: final || snapshots) }
    }
  }

  /// A busy window skips ticks. Its next write always samples the current timeline.
  private func write(_ target: CGRect, at i: Int, final: Bool) async {
    guard !restoring else { return }
    let begin = CACurrentMediaTime()
    applied = true
    let result = await windows[i].apply(target, from: previous[i])
    busy.remove(i)
    guard !restoring else { return }
    stats.writes[i].append((CACurrentMediaTime() - begin) * 1000)
    switch result {
    case .success: previous[i] = target
    case .cannotComplete:
      stats.timeouts[i] += 1
      if let actual = windows[i].observed { previous[i] = actual }
    default: return restore("AX \(windows[i].id): \(result.rawValue)")
    }
    if final {
      stats.late[i] = max(0, CACurrentMediaTime() - (motions[i].start + duration)) * 1000
      finished.insert(i)
    }
    if snapshots {
      if CACurrentMediaTime() >= motions[0].start + duration { reveal() }
    } else if finished.count == windows.count {
      completeStage()
    }
  }

  /// The last AX completion can arrive between display ticks. Avoid waiting for the next one.
  private func reveal() {
    guard !restoring, overlay != nil else { return }
    revealTimer?.cancel()
    let handoff = SnapshotHandoff(end: motions[0].start + duration, targets: stages[stage].targets)
    let now = CACurrentMediaTime()
    let frames = now < handoff.end ? [] : observedFrames(logMismatch: retries == 0)
    switch handoff.action(at: now, observed: frames, completed: finished.count == windows.count) {
    case .wait(let delay):
      if now >= handoff.end {
        retries += 1
        let ready = handoff.readyWindows(frames, finished: finished)
        overlay?.expose(ready, handoff: handoff)
      }
      let timer = DispatchSource.makeTimerSource(flags: .strict, queue: .main)
      timer.setEventHandler { [weak self] in self?.reveal() }
      timer.schedule(deadline: .now() + delay, leeway: .nanoseconds(0))
      revealTimer = timer
      timer.activate()
    case .timeout:
      restore("Snapshot target missed")
    case .reveal:
      let verified = CACurrentMediaTime()
      overlay?.hide()
      overlay = nil
      let hidden = CACurrentMediaTime()
      print(
        String(
          format: "reveal_late_ms=%.2f geometry_ms=%.2f hide_ms=%.2f retries=%d",
          (hidden - handoff.end) * 1000, (verified - now) * 1000, (hidden - verified) * 1000,
          retries))
      completeStage()
    }
  }

  private func observedFrames(logMismatch: Bool) -> [CGRect] {
    let frames = windows.compactMap(\.observed)
    if logMismatch && frames.count == windows.count {
      for i in windows.indices {
        let error = frames[i].frameError(to: stages[stage].targets[i])
        if error > 1 { print("pending \(windows[i].id) error_pt=\(error)") }
      }
    }
    return frames
  }

  private func completeStage() {
    revealTimer?.cancel()
    revealTimer = nil
    link?.invalidate()
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.finishStage() }
  }

  private func finishStage() {
    guard !restoring else { return }
    let current = stages[stage]
    guard stats.report(name: current.name, windows: windows, targets: current.targets) else {
      return restore("Target missed in \(current.name)")
    }
    stage += 1
    Task { await startStage() }
  }

  private func restore(_ failure: String?) {
    guard !restoring else { return }
    restoring = true
    preparation?.cancel()
    revealTimer?.cancel()
    link?.invalidate()
    overlay?.hide()
    overlay = nil
    Task {
      let cleanup = Task { await capture?.stop() }
      if applied {
        for window in windows { await window.restore() }
      }
      try? await Task.sleep(for: .milliseconds(500))
      await cleanup.value
      let changed = windows.filter { $0.observed != $0.original }
      if !changed.isEmpty { fail("Check restoration of windows \(changed.map(\.id)).") }
      print("Restored all three window frames.")
      if let failure { fail(failure) }
      exit(0)
    }
  }
}
